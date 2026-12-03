@tool
extends VBoxContainer
class_name AISidebarDevlogSettingsView

## Ayarlar → Devlog: sürüm etiketi (git tag v...) atılınca devlog klibini otomatik çeken git kancası
## ve oyun kayıtlarına (res://recordings / Devlog) hızlı erişim.

const AISidebarI18n = preload("res://addons/godot_sidebar_ai/core/i18n/i18n.gd")
const AISidebarTheme = preload("res://addons/godot_sidebar_ai/ui/theme/sidebar_theme.gd")
const AISidebarThemeBuilder = preload("res://addons/godot_sidebar_ai/ui/theme/sidebar_theme_builder.gd")
const AISidebarSettingsUi = preload("res://addons/godot_sidebar_ai/ui/components/settings_ui_kit.gd")
const GameCapture = preload("res://addons/godot_sidebar_ai/core/capture/game_capture.gd")

var _badge: Label
var _enable: CheckBox
var _note: Label
var _last_label: Label
var _last_btn: Button
var _last_path: String = ""
var _loading := false

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", AISidebarTheme.px(AISidebarTheme.SPACE_MD))

	# 1. Otomatik Devlog Kartı
	_badge = AISidebarSettingsUi.badge("", AISidebarThemeBuilder.TONE_MUTED)
	var auto_card := AISidebarSettingsUi.card(self, AISidebarI18n.get_text("devlog_settings_title"), "", _badge)
	_enable = CheckBox.new()
	_enable.text = AISidebarI18n.get_text("devlog_settings_enable")
	_enable.toggled.connect(_on_toggled)
	auto_card.add_child(_enable)
	_note = AISidebarSettingsUi.status_label()
	auto_card.add_child(_note)

	# 2. Kayıtlar Klasörleri ve Son Kayıt Kartı
	var rec_card := AISidebarSettingsUi.card(self, AISidebarI18n.get_text("devlog_recordings_title"))
	var btn_row := AISidebarSettingsUi.row(rec_card)
	var btn_recordings := AISidebarSettingsUi.button(AISidebarI18n.get_text("devlog_btn_recordings_dir"), GameCapture.open_recordings_dir)
	var btn_devlog := AISidebarSettingsUi.button(AISidebarI18n.get_text("devlog_btn_devlog_dir"), GameCapture.open_devlog_dir)
	btn_row.add_child(btn_recordings)
	btn_row.add_child(btn_devlog)

	var last_row := AISidebarSettingsUi.row(rec_card)
	_last_label = AISidebarSettingsUi.hint_label("")
	_last_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	last_row.add_child(_last_label)
	_last_btn = AISidebarSettingsUi.button(AISidebarI18n.get_text("devlog_btn_show_file"), _on_show_last_recording)
	last_row.add_child(_last_btn)

func refresh() -> void:
	_loading = true
	_enable.button_pressed = GameCapture.hook_installed(GameCapture.project_dir())
	_loading = false
	_update_badge()
	AISidebarSettingsUi.set_status(_note, "")
	_refresh_last_recording()

func _refresh_last_recording() -> void:
	_last_path = GameCapture.get_last_recording()
	if _last_path.is_empty():
		_last_label.text = AISidebarI18n.get_text("devlog_no_recordings")
		_last_btn.visible = false
	else:
		_last_label.text = AISidebarI18n.get_text("devlog_last_recording", {"name": _last_path.get_file()})
		_last_btn.visible = true

func _on_show_last_recording() -> void:
	if not _last_path.is_empty():
		OS.shell_show_in_file_manager(_last_path)

func _update_badge() -> void:
	if _enable.button_pressed:
		AISidebarSettingsUi.set_badge(_badge, AISidebarI18n.get_text("devlog_settings_badge_on"), AISidebarThemeBuilder.TONE_SUCCESS)
	else:
		AISidebarSettingsUi.set_badge(_badge, AISidebarI18n.get_text("devlog_settings_badge_off"), AISidebarThemeBuilder.TONE_MUTED)

func _on_toggled(on: bool) -> void:
	if _loading:
		return
	var proj := GameCapture.project_dir()
	if not on:
		GameCapture.remove_release_hook(proj)
		AISidebarSettingsUi.set_status(_note, AISidebarI18n.get_text("devlog_settings_removed"))
		_update_badge()
		return
	var err := GameCapture.install_release_hook(proj, OS.get_executable_path())
	if err != "":
		_loading = true
		_enable.button_pressed = false
		_loading = false
		var key := "devlog_settings_err_no_git" if err == "no_git" else ("devlog_settings_err_foreign" if err == "foreign_hook" else "devlog_settings_err_write")
		AISidebarSettingsUi.set_status(_note, AISidebarI18n.get_text(key), true)
	elif not GameCapture.has_manifest(proj):
		AISidebarSettingsUi.set_status(_note, AISidebarI18n.get_text("devlog_settings_installed_no_manifest"))
	else:
		AISidebarSettingsUi.set_status(_note, AISidebarI18n.get_text("devlog_settings_installed"))
	_update_badge()
