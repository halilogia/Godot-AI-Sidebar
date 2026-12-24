extends SceneTree

# Bakes Borda's maps into small reliefs for the briefing table.
# godot --headless --path <Borda> -s <this> -- <out folder> <0 normal | 1 bomb>
# Writes strip<n>.png (one cell per map: colour, height in alpha) and prints the marks.
# Join the two strips with map_reliefs.py. Run again after a layout changes.
const W := 144
const H := 96
const CUT := 4.2 # Metres. Everything above is cut off, so roofs do not hide the streets.
var out := ""
var bomb := false

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	bomb = args[1]=="1"
	_run()

func _run():
	await process_frame
	var maps = load("res://src/maps/map_catalog.gd")
	var stage := SubViewport.new()
	stage.own_world_3d = true
	root.add_child(stage)
	var count:int = maps.entries(bomb).size()
	var strip := Image.create(W*count,H,false,Image.FORMAT_RGBA8)
	for id in count:
		var arena = maps.create(id,bomb)
		stage.add_child(arena)
		await physics_frame
		await physics_frame
		strip.blit_rect(_relief(arena),Rect2i(0,0,W,H),Vector2i(W*id,0))
		var points := []
		for p in arena.objective_sites()+([] if bomb else arena.flag_bases())+[arena.spawn_point(0,1),arena.spawn_point(0,-1)]:
			var c := _cell(arena.bounds,Vector2(p.x,p.z))
			points.append([snappedf(c.x/W,.001),snappedf(c.y/H,.001)])
		print("MARK ",JSON.stringify(points))
		arena.free()
	strip.save_png("%s/strip%d.png"%[out,int(bomb)])
	quit()

# The long side of a map runs along the table. Two turns, never a mirror image.
func _cell(b:Vector2,p:Vector2) -> Vector2:
	var wide := b.x>b.y
	var scale := minf(W*.5/(b.x if wide else b.y),H*.5/(b.y if wide else b.x))
	var q := Vector2(p.x,p.y) if wide else Vector2(-p.y,p.x)
	return q*scale+Vector2(W,H)*.5

func _world(b:Vector2,c:Vector2) -> Vector2:
	var wide := b.x>b.y
	var scale := minf(W*.5/(b.x if wide else b.y),H*.5/(b.y if wide else b.x))
	var q := (c-Vector2(W,H)*.5)/scale
	return q if wide else Vector2(q.y,-q.x)

func _relief(arena) -> Image:
	var low := []; var low_tint := []; var top := []; var top_tint := []
	for list in [low,top]:
		list.resize(W*H)
		list.fill(-99.)
	for list in [low_tint,top_tint]:
		list.resize(W*H)
		list.fill(Color("56636b"))
	for node in arena.find_children("*","MeshInstance3D",true,false):
		if not node.mesh is ArrayMesh or node.name in ["Skyline","Hillside","Harbour","Surroundings"]: continue
		for s in node.mesh.get_surface_count():
			var arrays:Array = node.mesh.surface_get_arrays(s)
			if arrays[Mesh.ARRAY_COLOR]==null: continue
			var v:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var tint:PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var index = arrays[Mesh.ARRAY_INDEX]
			var form:Transform3D = node.global_transform
			for i in range(0,index.size() if index else v.size(),3):
				var ia:int = index[i] if index else i
				var ib:int = index[i+1] if index else i+1
				var ic:int = index[i+2] if index else i+2
				_fill(arena.bounds,form*v[ia],form*v[ib],form*v[ic],tint[ia],low,low_tint,top,top_tint)
	var picture := Image.create(W,H,false,Image.FORMAT_RGBA8)
	var space:PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
	for y in H:
		for x in W:
			var p := _world(arena.bounds,Vector2(x+.5,y+.5))
			if absf(p.x)>arena.bounds.x or absf(p.y)>arena.bounds.y: continue
			var k := y*W+x
			var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x,CUT,p.y),Vector3(p.x,-1.,p.y),1)
			ray.hit_from_inside = true
			var hit := space.intersect_ray(ray)
			var height := maxf(0.,low[k])
			var tint:Color = low_tint[k]
			if not hit.is_empty():
				height = maxf(height,hit.position.y)
				if hit.position.y>=CUT-.02: tint = top_tint[k]
			if height<.05: height = 0.
			tint.a = .06+.94*clampf(height/CUT,0.,1.)
			picture.set_pixel(x,y,tint)
	return picture

func _fill(b:Vector2,p:Vector3,q:Vector3,r:Vector3,tint:Color,low:Array,low_tint:Array,top:Array,top_tint:Array):
	var a := _cell(b,Vector2(p.x,p.z))
	var c := _cell(b,Vector2(q.x,q.z))
	var d := _cell(b,Vector2(r.x,r.z))
	var area := (c-a).cross(d-a)
	if absf(area)<.0001: return
	var from := a.min(c).min(d).clamp(Vector2.ZERO,Vector2(W,H))
	var to := a.max(c).max(d).clamp(Vector2.ZERO,Vector2(W,H))
	for y in range(ceili(from.y-.5),floori(to.y-.5)+1):
		for x in range(ceili(from.x-.5),floori(to.x-.5)+1):
			if x<0 or y<0 or x>=W or y>=H: continue
			var m := Vector2(x+.5,y+.5)
			var wa := (c-m).cross(d-m)/area
			var wb := (d-m).cross(a-m)/area
			var wc := 1.-wa-wb
			if wa<0. or wb<0. or wc<0.: continue
			var height := p.y*wa+q.y*wb+r.y*wc
			var k := y*W+x
			if height>top[k]:
				top[k] = height
				top_tint[k] = tint
			if height<=CUT and height>low[k]:
				low[k] = height
				low_tint[k] = tint
