@tool
extends RefCounted
class_name AISidebarPathPolicy

## Dosya ve Yol Güvenlik Politikası (Path Security & Permission Policy) (SRP).
## Path traversal (..) saldırılarını engeller ve korumalı dosyaları (blacklist) muhafaza eder.

const PROTECTED_PREFIXES: Array[String] = [
	"res://.git",
	"res://addons/godot_sidebar_ai",
	"res://.godot",
	"res://.import"
]

const PROTECTED_EXACT_FILES: Array[String] = [
	"res://project.godot",
	"res://export_presets.cfg"
]

## Eklentinin kendi ayar/token klasörü (api_config.gd): kullanıcı projesi dosyaları
## üzerinden okunamaz, yazılamaz veya silinemez.
const PROTECTED_USER_PREFIXES: Array[String] = [
	"user://godot_sidebar_ai"
]

static func normalize_path(raw_path: String) -> String:
	var path: String = raw_path.strip_edges().replace("\\", "/")
	var lower_path: String = path.to_lower()
	
	# Protokol öneki normalizasyonu (res:/, res:///, user:\ vb.)
	var prefix: String = "res://"
	if lower_path.begins_with("user://") or lower_path.begins_with("user:/") or lower_path.begins_with("user:"):
		prefix = "user://"
		for p: String in ["user:///", "user://", "user:/", "user:"]:
			if lower_path.begins_with(p):
				path = path.substr(p.length())
				break
	else:
		for p: String in ["res:///", "res://", "res:/", "res:"]:
			if lower_path.begins_with(p):
				path = path.substr(p.length())
				break
		
	# Path Traversal (..) Temizliği
	var segments: PackedStringArray = path.split("/")
	var clean_segments: Array[String] = []
	
	for s: String in segments:
		s = s.strip_edges()
		if s == "" or s == ".":
			continue
		elif s == "..":
			if clean_segments.size() > 0:
				clean_segments.pop_back()
		else:
			clean_segments.append(s)
			
	return prefix + "/".join(clean_segments)

static func _is_under_prefix(lower_path: String, lower_prefix: String) -> bool:
	return lower_path == lower_prefix or lower_path.begins_with(lower_prefix + "/")

static func is_safe_to_read(raw_path: String) -> Dictionary:
	var norm: String = normalize_path(raw_path)
	var lower: String = norm.to_lower()
	if _is_under_prefix(lower, "res://.git"):
		return {"safe": false, "reason": "Git iç dizinine erişim yasaktır."}
	for prefix: String in PROTECTED_USER_PREFIXES:
		if _is_under_prefix(lower, prefix.to_lower()):
			return {"safe": false, "reason": "Korumalı kullanıcı ayar klasörüne (" + prefix + ") erişim yasaktır."}
	return {"safe": true, "path": norm}

static func is_safe_to_write(raw_path: String) -> Dictionary:
	var norm: String = normalize_path(raw_path)
	var lower: String = norm.to_lower()
	
	for exact: String in PROTECTED_EXACT_FILES:
		if lower == exact.to_lower():
			return {
				"safe": false,
				"reason": "Kritik proje yapılandırma dosyası (" + exact + ") doğrudan yazılamaz/ezilemez." + (" Ana sahne, input action ve autoload için manage_project_settings aracını kullanın." if exact.ends_with("project.godot") else "")
			}
			
	for prefix: String in PROTECTED_PREFIXES:
		if _is_under_prefix(lower, prefix.to_lower()):
			return {
				"safe": false,
				"reason": "Korumalı eklenti veya sistem klasörüne (" + prefix + ") yazma izni yoktur."
			}
			
	for prefix: String in PROTECTED_USER_PREFIXES:
		if _is_under_prefix(lower, prefix.to_lower()):
			return {
				"safe": false,
				"reason": "Korumalı kullanıcı ayar klasörüne (" + prefix + ") yazma izni yoktur."
			}
			
	return {"safe": true, "path": norm}

static func is_safe_to_delete(raw_path: String) -> Dictionary:
	var norm: String = normalize_path(raw_path)
	var lower: String = norm.to_lower()
	if lower == "res://" or lower == "res://scenes" or lower == "res://scripts":
		return {"safe": false, "reason": "Kök dizinler veya ana klasörler silinemez."}
	return is_safe_to_write(norm)
