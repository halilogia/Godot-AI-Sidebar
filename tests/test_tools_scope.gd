@tool
extends RefCounted

## Bu depo ortak eklenti alanıdır. Tek bir oyuna ait betik `tools/` altına kaydedilemez,
## o oyunun kendi `tools/` klasöründe durur. Oyun adları diskteki `GitHub/games` klasöründen
## okunur, klasör yoksa (CI) yalnız kendini sınayan kısım koşar.

const GAMES_DIR = "../../games"
const SHORTEST_NAME = 5  # Daha kısa adlar sıradan sözcüklerle karışır.

static func plain(text: String) -> String:
	return text.to_lower().replace(" ", "").replace("-", "").replace("_", "")

## Bir oyunun adıyla başlayan ya da o oyunun klasörünü gösteren dosyaları döndürür (saf).
static func single_game_files(sources: Dictionary, games: Array) -> Array:
	var found: Array = []
	for path in sources:
		var name = plain(str(path).trim_prefix("tools/"))
		var text = str(sources[path]).replace("\\", "/")
		for game in games:
			if name.begins_with(plain(game)) or text.contains("games/" + str(game) + "/") or text.contains("games/" + str(game) + "\""):
				found.append("%s -> %s" % [path, game])
				break
	return found

static func _games(root: String) -> Array:
	var names: Array = []
	for folder in DirAccess.get_directories_at(root):
		var inner = root.path_join(folder)
		if FileAccess.file_exists(inner.path_join("project.godot")):
			names.append(folder)
			continue
		# Birkaç oyunu bir arada tutan klasör.
		for child in DirAccess.get_directories_at(inner):
			if FileAccess.file_exists(inner.path_join(child).path_join("project.godot")):
				names.append(child)
	return names.filter(func(name): return plain(name).length() >= SHORTEST_NAME)

static func run() -> Dictionary:
	var errors: Array = []
	var samples = {"tools/my_game_icons.py": "", "tools/shot.py": "C:\\x\\games\\My Game\\art", "tools/ui_shots.gd": "any project"}
	if single_game_files(samples, ["My Game"]) != ["tools/my_game_icons.py -> My Game", "tools/shot.py -> My Game"]:
		errors.append("T1 (self check) failed")
	var home = ProjectSettings.globalize_path("res://")
	var listing: Array = []
	OS.execute("git", ["-C", home, "ls-files", "tools"], listing)
	var sources: Dictionary = {}
	for path in "".join(listing).split("\n", false):
		sources[path] = FileAccess.get_file_as_string("res://" + path)
	var found = single_game_files(sources, _games(home.path_join(GAMES_DIR).simplify_path()))
	if not found.is_empty():
		errors.append("T2 (single game files, move them to that game's own tools/) failed: " + str(found))
	return {"name": "ToolsScopeTests", "passed": 2 - errors.size(), "failed": errors.size(), "errors": errors}
