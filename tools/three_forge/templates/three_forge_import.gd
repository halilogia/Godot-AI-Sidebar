@tool
extends EditorScenePostImport
## Three.js Forge post-importer: enables linear COLOR_0 vertex colors and loops standard motion cycles.

const LOOP_CLIPS := ["idle", "run", "walk", "sway", "spin"]

func _post_import(scene: Node) -> Object:
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := part.mesh
		if mesh == null:
			continue
		for surface in mesh.get_surface_count():
			if (mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR) == 0:
				continue
			var material := mesh.surface_get_material(surface) as BaseMaterial3D
			if material:
				material.vertex_color_use_as_albedo = true
				material.vertex_color_is_srgb = false
	for player: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
		for anim_name: StringName in player.get_animation_list():
			var low := String(anim_name).to_lower()
			for cycle in LOOP_CLIPS:
				if low == cycle or low.begins_with(cycle + "_"):
					var anim := player.get_animation(anim_name)
					if anim:
						anim.loop_mode = Animation.LOOP_LINEAR
					break
	return scene
