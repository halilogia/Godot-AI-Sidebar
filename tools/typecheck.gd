@tool
extends SceneTree

## Godot AI Core - Headless GDScript Compilation & Scene Load Validator
## Eklenti (addons/godot_sidebar_ai), test (tests) ve araç (tools) altındaki tüm .gd ve .tscn dosyalarını
## Godot GUI açılmadan statik olarak yükleyip derler, sözdizimi ve sahne hatalarını yakalar.
## `_initialize` kullanılır (`_init` değil): projenin autoload'ları ancak bu noktada kayıtlı olur,
## yoksa `Art.x()` gibi autoload çağrıları "Identifier not found" diye yanlış hata verir.

func _initialize() -> void:
	print("==================================================")
	print("  GDScript Static Typecheck & Compilation Validator")
	print("==================================================")
	
	var gd_files: Array[String] = []
	var tscn_files: Array[String] = []
	
	_collect_files("res://addons/godot_sidebar_ai", gd_files, tscn_files)
	_collect_files("res://tests", gd_files, tscn_files)
	# tools/ (typecheck, uyarı raporu, README görselleri) da derlenir; scripts/ (demo) kapsam dışıdır.
	_collect_files("res://tools", gd_files, tscn_files)
	# Başka bir projede çalıştırırken ek klasörler: `-- res://scripts res://data` (kullanıcı argümanları; yalnız res:// yolları).
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("res://"):
			_collect_files(arg, gd_files, tscn_files)

	print("Bulunan dosyalar: %d GDScript (.gd), %d Sahne (.tscn)\n" % [gd_files.size(), tscn_files.size()])
	
	var passed_gd = 0
	var failed_gd = 0
	var errors: Array[String] = []
	
	# 1. GDScript derleme denetimi.
	# NOT: load() parse-hatalı script'te bile non-null GDScript döner; gerçek
	# hüküm reload() dönüşüdür (OK=0). İkisi de geçmeli (fail-closed).
	var self_path = (get_script() as Script).resource_path
	for f in gd_files:
		# Çalışan betik kendini reload edemez (ERR_ALREADY_IN_USE); koşuyor olması derlendiğinin kanıtı.
		if f == self_path:
			passed_gd += 1
			continue
		var script = load(f)
		var ok_load = script is GDScript
		var ok_reload = false
		if ok_load:
			# keep_state ile canlı class_name autoload'u aynı kaynak yolunda derle.
			var err := (script as GDScript).reload(true)
			# Autoload betiklerinin canlı örneği vardır, yerinde reload edilemez
			# (GDScript önbelleği CACHE_MODE_IGNORE'da da aynı nesneyi verir):
			# kaynağı yolsuz yeni bir GDScript'te derleyip onun hükmüne bak.
			if err == ERR_ALREADY_IN_USE:
				var fresh := GDScript.new()
				fresh.source_code = FileAccess.get_file_as_string(f)
				err = fresh.reload()
			ok_reload = err == OK
		if ok_load and ok_reload:
			passed_gd += 1
		else:
			failed_gd += 1
			errors.append("GDScript Derleme Hatası: " + f + " (load=" + str(ok_load) + " reload_ok=" + str(ok_reload) + ")")
			
	# 2. TSCN sahne yükleme ve instantiate denetimi
	var passed_tscn = 0
	var failed_tscn = 0
	for s in tscn_files:
		var scene = load(s)
		if scene is PackedScene:
			var inst = (scene as PackedScene).instantiate()
			if inst:
				passed_tscn += 1
				inst.queue_free()
			else:
				failed_tscn += 1
				errors.append("Sahne Instantiate Hatası: " + s)
		else:
			failed_tscn += 1
			errors.append("Sahne Yükleme Hatası: " + s)
			
	print("--------------------------------------------------")
	print("Sonuç:")
	print(" - GDScript Dosyaları : %d/%d başarılı" % [passed_gd, gd_files.size()])
	print(" - Sahne Dosyaları    : %d/%d başarılı" % [passed_tscn, tscn_files.size()])
	print("--------------------------------------------------")
	
	if failed_gd == 0 and failed_tscn == 0:
		print("🎉 [TYPECHECK SUCCESS] Tüm GDScript ve Sahne dosyaları sözdizimi açısından kusursuz!")
		quit(0)
	else:
		printerr("❌ [TYPECHECK FAILED] %d hata tespit edildi:" % errors.size())
		for e in errors:
			printerr("   * " + e)
		quit(1)

## Bağımsız parse probu: load + reload hükmü (load() bozuk dosyada da
## non-null döner; reload() gerçek parse sonucunu verir).
static func probe_parse(path: String) -> bool:
	var script = load(path)
	if not (script is GDScript):
		return false
	return (script as GDScript).reload(true) == OK

func _collect_files(dir_path: String, gd_files: Array[String], tscn_files: Array[String]) -> void:
	var dir = DirAccess.open(dir_path)
	if not dir:
		return
	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		if not file_name.begins_with("."):
			var full_path = dir_path + "/" + file_name
			if dir.current_is_dir():
				_collect_files(full_path, gd_files, tscn_files)
			else:
				if file_name.ends_with(".gd"):
					gd_files.append(full_path)
				elif file_name.ends_with(".tscn"):
					tscn_files.append(full_path)
		file_name = dir.get_next()
	dir.list_dir_end()
