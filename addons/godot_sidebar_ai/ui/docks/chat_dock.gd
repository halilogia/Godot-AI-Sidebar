@tool
extends Control

## Godot AI Sidebar - Profesyonel AI IDE Sohbet ve Orkestrasyon Paneli (SRP).
## Cursor / Claude Code tarzı doğal konuşma, katlanabilir aktivite kartları, diff ve geri alma sunar.

const AISidebarConfig = preload("res://addons/godot_sidebar_ai/core/config/api_config.gd")
const AISidebarMotion = preload("res://addons/godot_sidebar_ai/ui/theme/sidebar_motion.gd")
const AISidebarChangeSetDialog = preload("res://addons/godot_sidebar_ai/ui/dialogs/change_set_dialog.gd")
const AISidebarAgentHost = preload("res://addons/godot_sidebar_ai/core/agent/agent_host.gd")
const AISidebarAgentContext = preload("res://addons/godot_sidebar_ai/core/agent/agent_context.gd")
const AISidebarAgentRunner = preload("res://addons/godot_sidebar_ai/core/agent/agent_runner.gd")
const AISidebarI18n = preload("res://addons/godot_sidebar_ai/core/i18n/i18n.gd")

# Modüler UI Bileşenleri
const AISidebarIconHelper = preload("res://addons/godot_sidebar_ai/ui/components/icon_helper.gd")
const AISidebarInputComposer = preload("res://addons/godot_sidebar_ai/ui/components/input_composer.gd")
const AISidebarChatSession = preload("res://addons/godot_sidebar_ai/core/chat/chat_session.gd")
const AISidebarHistoryPanel = preload("res://addons/godot_sidebar_ai/ui/components/history_panel.gd")
const AISidebarUITelemetryTools = preload("res://addons/godot_sidebar_ai/core/tools/primitive/ui_telemetry_tools.gd")
const AISidebarTheme = preload("res://addons/godot_sidebar_ai/ui/theme/sidebar_theme.gd")
const AISidebarWelcomeCard = preload("res://addons/godot_sidebar_ai/ui/components/welcome_card.gd")
const AISidebarChatDockTheme = preload("res://addons/godot_sidebar_ai/ui/docks/chat_dock_theme.gd")
const AISidebarPlanChecklistTracker = preload("res://addons/godot_sidebar_ai/ui/presenters/plan_checklist_tracker.gd")
const AISidebarMessageQueuePanel = preload("res://addons/godot_sidebar_ai/ui/components/message_queue_panel.gd")
const AISidebarChatExportActions = preload("res://addons/godot_sidebar_ai/ui/controllers/chat_export_actions.gd")
const AISidebarChatSessionStore = preload("res://addons/godot_sidebar_ai/ui/controllers/chat_session_store.gd")
const AISidebarSessionReplayRenderer = preload("res://addons/godot_sidebar_ai/ui/presenters/session_replay_renderer.gd")
const AISidebarAgentStreamPresenter = preload("res://addons/godot_sidebar_ai/ui/presenters/agent_stream_presenter.gd")
const AISidebarAgentActivityPresenter = preload("res://addons/godot_sidebar_ai/ui/presenters/agent_activity_presenter.gd")
const AISidebarAgentInteractionPresenter = preload("res://addons/godot_sidebar_ai/ui/presenters/agent_interaction_presenter.gd")
const AISidebarModelBarController = preload("res://addons/godot_sidebar_ai/ui/controllers/model_bar_controller.gd")
const AISidebarTaskController = preload("res://addons/godot_sidebar_ai/ui/controllers/task_controller.gd")
const AISidebarGoalController = preload("res://addons/godot_sidebar_ai/ui/controllers/goal_controller.gd")
const AISidebarGoalBanner = preload("res://addons/godot_sidebar_ai/ui/components/goal_banner.gd")
const AISidebarContextMeter = preload("res://addons/godot_sidebar_ai/ui/components/context_meter.gd")
const AISidebarRewindController = preload("res://addons/godot_sidebar_ai/ui/controllers/rewind_controller.gd")
const AISidebarNotifier = preload("res://addons/godot_sidebar_ai/ui/controllers/notifier.gd")
const AISidebarMessageBubble = preload("res://addons/godot_sidebar_ai/ui/components/message_bubble.gd")
const AISidebarHelpDialog = preload("res://addons/godot_sidebar_ai/ui/dialogs/help_dialog.gd")
const AISidebarSkillsPanel = preload("res://addons/godot_sidebar_ai/ui/components/skills_panel.gd")

@onready var title_label: Label = $MainLayout/HeaderBar/TitleLabel
@onready var status_badge: Label = $MainLayout/HeaderBar/StatusBadge
@onready var new_chat_btn: Button = $MainLayout/HeaderBar/NewChatBtn
@onready var history_btn: Button = $MainLayout/HeaderBar/HistoryBtn
@onready var export_btn: Button = $MainLayout/HeaderBar/ExportBtn
@onready var copy_task_btn: Button = $MainLayout/HeaderBar/CopyTaskBtn
@onready var model_bar: HBoxContainer = get_node_or_null("MainLayout/ModelBar")
@onready var model_selector: OptionButton = $MainLayout/ModelBar/ModelSelector
@onready var provider_selector: OptionButton = $MainLayout/ModelBar/ProviderSelector
@onready var approve_mode_btn: Button = $MainLayout/ModelBar/ApproveModeBtn
@onready var refresh_models_btn: Button = $MainLayout/ModelBar/RefreshModelsBtn
@onready var settings_btn: Button = $MainLayout/ModelBar/SettingsBtn

@onready var input_area: VBoxContainer = get_node_or_null("MainLayout/InputArea")
@onready var chat_scroll: ScrollContainer = $MainLayout/ChatScroll
@onready var message_stream: VBoxContainer = $MainLayout/ChatScroll/MessageStream
@onready var jump_to_bottom_btn: Button = $MainLayout/InputArea/ButtonsBar/JumpToBottomBtn

@onready var mention_container: PanelContainer = $MainLayout/InputArea/MentionContainer
@onready var mention_list: ItemList = $MainLayout/InputArea/MentionContainer/MentionList
@onready var input_field: TextEdit = $MainLayout/InputArea/InputField
@onready var clear_btn: Button = $MainLayout/InputArea/ButtonsBar/ClearBtn
@onready var send_btn: Button = $MainLayout/InputArea/ButtonsBar/SendBtn

@onready var settings_dialog: AcceptDialog = $SettingsDialog
@onready var change_set_dialog: AISidebarChangeSetDialog = $ChangeSetDialog

## Ajan katmanı (provider, context, runner); plugin.gd kurar ve _ready'den önce enjekte eder.
var agent_host: AISidebarAgentHost = null
var agent_context: AISidebarAgentContext
var agent_runner: AISidebarAgentRunner

## Model listesi / seçimi ve onay modu butonu.
var model_bar_controller: AISidebarModelBarController = AISidebarModelBarController.new()

# Sohbet Oturumu ve Geçmiş Yönetimi (Chat Management)
## Aktif oturumun kalıcı durumu (kaydet/yükle/temizle/checkpoint).
var sessions: AISidebarChatSessionStore = AISidebarChatSessionStore.new()
var history_panel: AISidebarHistoryPanel = null
## Export / Copy Chat / per-task copy / history export eylemleri.
var _export_actions: AISidebarChatExportActions = null

# Kuyruktaki Mesajlar (FIFO Message Queue)
var queue_panel: AISidebarMessageQueuePanel = AISidebarMessageQueuePanel.new()

## Görev akışı: gönder, slash, kuyruk, devam et, task bitişi/hata; _ready'de kurulur.
var tasks: AISidebarTaskController = null
## /goal: hedef denetleyicisi ve giriş alanının üstündeki hedef şeridi.
var goals: AISidebarGoalController = null
var goal_banner: AISidebarGoalBanner = AISidebarGoalBanner.new()
## Giriş kutusunun üstünde bağlam göstergesi (yalnız sağlayıcının bildirdiği token sayıları).
var context_meter: AISidebarContextMeter = AISidebarContextMeter.new()
## Kullanıcı mesajına geri dönüş ("Buraya geri dön").
var rewind: AISidebarRewindController = AISidebarRewindController.new()
## Editör arka plandayken soru / onay / bitişte görev çubuğu uyarısı.
var notifier: AISidebarNotifier = AISidebarNotifier.new()
## Giriş alanı davranışı (klavye, autocomplete, görsel eki); _ready'de kurulur.
var composer: AISidebarInputComposer = null
## Cevap akışı, thinking/reasoning kartları ve bekleme rozeti; _ready'de kurulur.
var stream: AISidebarAgentStreamPresenter = null

## Activity grubu, tool satırları, doğrulama/runtime/debug ve screenshot önizlemesi.
var activity: AISidebarAgentActivityPresenter = AISidebarAgentActivityPresenter.new()
## Onaylı plan checklist'inin tool olaylarıyla ilerletilmesi.
var checklist_tracker: AISidebarPlanChecklistTracker = AISidebarPlanChecklistTracker.new()
## Soru, onay, plan ve değişiklik kartları (kararlar AgentRunner'a iletilir).
var interaction: AISidebarAgentInteractionPresenter = AISidebarAgentInteractionPresenter.new()
## Skill yönetimi (başlıktaki Skills düğmesi).
var skills_btn: Button = null
## Başlıktaki Yardım düğmesi ve penceresi (komutlar, bahsetmeler, kısayollar, kılavuz bağlantısı).
var help_btn: Button = null
var help_dialog: AISidebarHelpDialog = null
var skills_panel: AISidebarSkillsPanel = null
## Başlıktaki oyun ekran görüntüsü / klip düğmeleri (devlog için) ve arkadaki servis.
var shot_btn: Button = null
var clip_btn: Button = null
var capture: AISidebarGameCapture = null
var auto_scroll_enabled: bool = true
var welcome_card: AISidebarWelcomeCard = null


func _exit_tree() -> void:
	if agent_host:
		agent_host.stop_provider_process()

func _notification(what: int) -> void:
	# InputArea yoksa kuyruk paneli, hedef şeridi ve bağlam göstergesi ağaca hiç eklenmez; sahipsiz kalmasın.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(queue_panel) and queue_panel.get_parent() == null:
		queue_panel.free()
	if what == NOTIFICATION_PREDELETE and is_instance_valid(goal_banner) and goal_banner.get_parent() == null:
		goal_banner.free()
	if what == NOTIFICATION_PREDELETE and is_instance_valid(context_meter) and context_meter.get_parent() == null:
		context_meter.free()

## Provider'ı config'e göre yeniden kurdurur; eski provider'dan kalan hazırlık durumu sıfırlanır.
## Çalışan görev önce kullanıcı adına durdurulur (Paused; "devam et" ile yeni provider'da sürer):
## eski provider'ın isteğine yanıt verecek kimse kalmayabilir.
func rebuild_provider() -> void:
	if tasks:
		tasks.stop_by_user()
	if stream:
		stream.agy_preparing = false
	if agent_host:
		agent_host.rebuild_provider()

func _ready() -> void:
	_export_actions = AISidebarChatExportActions.new()
	_export_actions.get_session = func(): return sessions.current
	_export_actions.status_badge = status_badge
	_export_actions.export_btn = export_btn
	_export_actions.copy_task_btn = copy_task_btn
	add_child(_export_actions)
	stream = AISidebarAgentStreamPresenter.new()
	stream.add_component = add_stream_component
	stream.on_meta_clicked = _on_meta_clicked
	stream.on_user_bubble = rewind.record
	rewind.sessions = sessions
	rewind.is_busy = func() -> bool: return agent_runner != null and agent_runner.is_running()
	rewind.set_input_text = func(t: String) -> void:
		if input_field:
			input_field.text = t
			input_field.grab_focus()
	add_child(rewind)
	stream.set_status = set_status_badge
	stream.scroll_if_following = _scroll_if_following
	stream.answer_text_started.connect(activity.close_group)
	add_child(stream)
	activity.add_component = add_stream_component
	activity.on_meta_clicked = _on_meta_clicked
	activity.set_status = set_status_badge
	activity.supports_vision = func(): return agent_host != null and agent_host.supports_vision()
	activity.stream = stream
	activity.checklist_tracker = checklist_tracker
	interaction.add_component = add_stream_component
	interaction.on_meta_clicked = _on_meta_clicked
	interaction.scroll_if_following = _scroll_if_following
	interaction.refresh_ui = update_ui_language
	interaction.stream = stream
	interaction.activity = activity
	interaction.checklist_tracker = checklist_tracker
	interaction.change_set_dialog = change_set_dialog
	model_bar_controller.model_selector = model_selector
	model_bar_controller.provider_selector = provider_selector
	if provider_selector:
		provider_selector.custom_minimum_size.x = AISidebarTheme.px(AISidebarTheme.SELECT_MIN_WIDTH)
	model_bar_controller.on_provider_switched = _on_provider_switched
	model_bar_controller.approve_mode_btn = approve_mode_btn
	model_bar_controller.set_status = set_status_badge
	_setup_history_panel()
	_setup_queue_ui()
	composer = AISidebarInputComposer.new(input_area, input_field, mention_container, mention_list)
	composer.setup_attachment_ui()
	tasks = AISidebarTaskController.new()
	tasks.input_field = input_field
	tasks.status_badge = status_badge
	tasks.composer = composer
	tasks.queue_panel = queue_panel
	tasks.sessions = sessions
	tasks.export_actions = _export_actions
	tasks.history_panel = history_panel
	tasks.stream = stream
	tasks.activity = activity
	tasks.interaction = interaction
	tasks.checklist_tracker = checklist_tracker
	tasks.add_component = add_stream_component
	tasks.on_meta_clicked = _on_meta_clicked
	tasks.refresh_ui = update_ui_language
	tasks.hide_welcome = _hide_welcome_card
	tasks.update_header = _update_header_title
	tasks.save_session = _save_current_session
	tasks.clear_chat = _on_clear_pressed
	tasks.open_bug_report = func() -> void: _export_actions.open_bug_report(self)
	add_child(tasks)
	goals = AISidebarGoalController.new()
	goals.banner = goal_banner
	goals.start_prompt = func(p: String, d: String) -> void: tasks.start_task_prompt(p, d, [])
	goals.post_message = _post_assistant_message
	goals.is_busy = func() -> bool: return agent_runner != null and agent_runner.is_running()
	goals.stop_run = func() -> void:
		tasks.stop_by_user()
		update_ui_language()
	add_child(goals)
	tasks.goal = goals
	goal_banner.stop_requested.connect(goals.stop)
	AISidebarChatDockTheme.apply(self)
	if not Engine.is_editor_hint():
		return
		
	AISidebarUITelemetryTools.register_sidebar_dock(self)
	
	# 1. Ajan katmanı: plugin.gd (kompozisyon kökü) kurar ve enjekte eder. Önce bağlanılır,
	# sonra provider kurulur; böylece pre_warm'ın hazırlık olayı rozete ulaşır.
	if agent_host:
		attach_agent_host(agent_host)
		rebuild_provider()

	# 2. UI Olayları
	if new_chat_btn:
		new_chat_btn.pressed.connect(_on_new_chat_pressed)
	if history_btn:
		history_btn.pressed.connect(_on_toggle_history_pressed)
		_setup_skills_button()
		_setup_capture_buttons()
	if clear_btn:
		clear_btn.pressed.connect(_on_clear_pressed)
	if send_btn:
		send_btn.pressed.connect(tasks.submit_input)
	if settings_btn:
		settings_btn.pressed.connect(_on_settings_pressed)
	if approve_mode_btn:
		approve_mode_btn.pressed.connect(model_bar_controller.on_approve_mode_pressed)
	# Build / Plan seçimi mesajla ilgili: yazma alanının altında, Gönder'in hemen solunda.
	if send_btn:
		var plan_btn := Button.new()
		plan_btn.focus_mode = Control.FOCUS_ALL
		plan_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		send_btn.get_parent().add_child(plan_btn)
		send_btn.get_parent().move_child(plan_btn, send_btn.get_index())
		plan_btn.pressed.connect(model_bar_controller.on_plan_mode_pressed)
		model_bar_controller.plan_mode_btn = plan_btn
	if refresh_models_btn:
		refresh_models_btn.pressed.connect(refresh_models)
	if export_btn:
		export_btn.pressed.connect(_export_actions.export_chat)
	if copy_task_btn:
		copy_task_btn.pressed.connect(_export_actions.copy_chat)
	composer.connect_input_signals()
	composer.send_requested.connect(tasks.submit_input)

	# 4. Oturumu Başlat (Her açılışta daima temiz ve yeni bir sohbet başlat)
	_start_new_chat_session()
	if provider_selector:
		provider_selector.item_selected.connect(model_bar_controller.on_provider_selected)
	if model_selector:
		model_selector.item_selected.connect(model_bar_controller.on_model_selected)
		model_selector.item_selected.connect(func(_i: int) -> void: if agent_host: agent_host.refresh_budget_window())
	if settings_dialog:
		settings_dialog.settings_saved.connect(_on_settings_saved)
		settings_dialog.connect("bug_report_requested", func() -> void: _export_actions.open_bug_report(self))
	if jump_to_bottom_btn:
		jump_to_bottom_btn.pressed.connect(_on_jump_to_bottom_pressed)
	if chat_scroll:
		var v_bar: VScrollBar = chat_scroll.get_v_scroll_bar()
		if v_bar:
			v_bar.value_changed.connect(_on_scroll_value_changed)
			# İçerik büyüyünce (kart açılır, akış uzar) en alttaki kullanıcı en altta kalır.
			v_bar.changed.connect(_scroll_if_following)

	mouse_filter = Control.MOUSE_FILTER_PASS
	if has_node("MainLayout"):
		$MainLayout.mouse_filter = Control.MOUSE_FILTER_PASS
	if chat_scroll:
		chat_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	if message_stream:
		message_stream.mouse_filter = Control.MOUSE_FILTER_PASS
		AISidebarMotion.fade_children_of(message_stream)

	# 5. Başlangıç Yüklemesi
	update_ui_language()
	set_status_badge(AISidebarI18n.get_text("status_ready"), AISidebarTheme.COLOR_SUCCESS)
	model_bar_controller.load_profiles()
	model_bar_controller.load_cached_models()
	if agent_host and agent_host.has_provider():
		agent_host.fetch_models()
	_announce_config_recovery.call_deferred()

## Ayar dosyası eksik ya da bozuk olup yedekten geri yüklendiyse bunu bir kez söyler.
func _announce_config_recovery() -> void:
	var recovery := AISidebarConfig.last_recovery
	if recovery.is_empty():
		return
	AISidebarConfig.last_recovery = ""
	if recovery == "restored_corrupt":
		_post_assistant_message(AISidebarI18n.get_text("config_restored_corrupt"))
	else:
		_post_assistant_message(AISidebarI18n.get_text("config_restored_missing"))

## Ajan katmanını dock birimlerine bağlar: context ve runner presenter / controller'lara verilir,
## host'un model listesi ve hazırlık olayları ile runner sinyalleri dinlenir.
func attach_agent_host(host: AISidebarAgentHost) -> void:
	agent_host = host
	agent_context = host.context
	sessions.context = agent_context
	_export_actions.agent_context = agent_context
	checklist_tracker.context = agent_context
	activity.context = agent_context
	interaction.context = agent_context
	tasks.context = agent_context
	if goals:
		goals.context = agent_context
	host.models_fetched.connect(model_bar_controller.on_models_fetched)
	host.models_failed.connect(func(msg: String) -> void: set_status_badge(msg, AISidebarTheme.COLOR_ERROR))
	host.readiness_changed.connect(_on_provider_readiness_changed)
	host.budget_changed.connect(context_meter.update_budget)
	agent_runner = host.runner
	interaction.runner = agent_runner
	tasks.runner = agent_runner
	_connect_agent_runner()

## AgentRunner sinyallerini presenter'lara ve ChatDock orkestrasyonuna bağlar.
func _connect_agent_runner() -> void:
	agent_runner.state_changed.connect(_on_agent_state_changed)
	agent_runner.thinking_received.connect(stream.on_thinking_received)
	agent_runner.chunk_received.connect(stream.on_chunk_received)
	agent_runner.text_received.connect(stream.on_text_received)
	agent_runner.changes_applied.connect(rewind.on_changes_applied)
	rewind.context = agent_context
	agent_runner.tool_executing.connect(activity.on_tool_executing)
	agent_runner.tool_completed.connect(activity.on_tool_completed)
	if goals:
		agent_runner.tool_completed.connect(goals.on_tool_completed)
	agent_runner.approval_requested.connect(interaction.on_approval_requested)
	agent_runner.clarification_requested.connect(interaction.on_clarification_requested)
	agent_runner.plan_proposed.connect(interaction.on_plan_proposed)
	agent_runner.changes_applied.connect(interaction.on_changes_applied)
	agent_runner.verification_started.connect(activity.on_verification_started)
	agent_runner.verification_completed.connect(activity.on_verification_completed)
	agent_runner.runtime_observation_received.connect(activity.on_runtime_observation)
	agent_runner.debugging_started.connect(activity.on_debugging_started)
	agent_runner.error_occurred.connect(tasks.on_error)
	agent_runner.task_completed.connect(tasks.on_task_completed)
	agent_runner.clarification_requested.connect(func(_q: String, _o: Array, _id: String) -> void: notifier.notify("question"))
	agent_runner.approval_requested.connect(func(_t: String, _a: Dictionary, _c: Variant) -> void: notifier.notify("approval"))
	agent_runner.plan_proposed.connect(func(_p: Variant) -> void: notifier.notify("plan"))
	agent_runner.task_completed.connect(func(_m: Dictionary) -> void: notifier.notify("done"))
	agent_runner.error_occurred.connect(func(_e: String) -> void: notifier.notify("error"))
	if notifier.get_parent() == null:
		add_child(notifier)
	agent_runner.step_progress.connect(activity.on_step_progress)

func _setup_history_panel() -> void:
	if history_panel or not has_node("MainLayout"):
		return
	history_panel = AISidebarHistoryPanel.new()
	history_panel.name = "HistoryPanel"
	history_panel.visible = false
	$MainLayout.add_child(history_panel)
	$MainLayout.move_child(history_panel, 2)
	
	history_panel.session_selected.connect(_on_history_session_selected)
	history_panel.new_chat_requested.connect(_on_new_chat_pressed)
	history_panel.session_deleted.connect(_on_history_session_deleted)
	history_panel.session_renamed.connect(_on_history_session_renamed)
	history_panel.session_export_requested.connect(_export_actions.export_history_session)
	history_panel.close_requested.connect(_on_history_close_requested)

func _setup_queue_ui() -> void:
	if not has_node("MainLayout/InputArea"):
		return
	var input_area = $MainLayout/InputArea
	input_area.add_child(queue_panel)
	input_area.move_child(queue_panel, 0)
	input_area.add_child(goal_banner)
	input_area.move_child(goal_banner, 0)
	input_area.add_child(context_meter)
	input_area.move_child(context_meter, input_area.get_node("InputField").get_index())

## Sohbete asistan mesajı ekler (hedef sonucu gibi yerel bildirimler).
func _post_assistant_message(text: String) -> void:
	var bubble := AISidebarMessageBubble.new("assistant", text)
	bubble.meta_clicked.connect(_on_meta_clicked)
	add_stream_component(bubble)

## Başlıkta geçmiş düğmesinin yanına Skills düğmesi ve yönetim paneli.
func _setup_skills_button() -> void:
	skills_btn = Button.new()
	skills_btn.flat = history_btn.flat
	skills_btn.focus_mode = Control.FOCUS_NONE  # focus: başlık araç çubuğu; tıklamak yazma odağını mesaj kutusundan almasın
	history_btn.get_parent().add_child(skills_btn)
	history_btn.get_parent().move_child(skills_btn, history_btn.get_index())
	skills_panel = AISidebarSkillsPanel.new()
	add_child(skills_panel)
	skills_btn.pressed.connect(func() -> void: skills_panel.popup_centered())
	help_btn = Button.new()
	help_btn.flat = history_btn.flat
	help_btn.focus_mode = Control.FOCUS_NONE  # focus: başlık araç çubuğu; tıklamak yazma odağını mesaj kutusundan almasın
	history_btn.get_parent().add_child(help_btn)
	history_btn.get_parent().move_child(help_btn, skills_btn.get_index())
	help_dialog = AISidebarHelpDialog.new()
	add_child(help_dialog)
	help_btn.pressed.connect(func() -> void: help_dialog.open_help())
	help_dialog.bug_report_requested.connect(func() -> void: _export_actions.open_bug_report(self))

## Başlıkta Yardım düğmesinin soluna oyun ekran görüntüsü ve dikey klip (devlog) düğmeleri.
func _setup_capture_buttons() -> void:
	capture = AISidebarGameCapture.new()
	capture.name = "GameCapture"
	capture.finished.connect(_on_capture_finished)
	add_child(capture)
	for kind: String in [AISidebarGameCapture.KIND_SHOT, AISidebarGameCapture.KIND_CLIP]:
		var b := Button.new()
		b.flat = history_btn.flat
		b.focus_mode = Control.FOCUS_NONE  # focus: başlık araç çubuğu; tıklamak yazma odağını mesaj kutusundan almasın
		history_btn.get_parent().add_child(b)
		history_btn.get_parent().move_child(b, help_btn.get_index())
		b.pressed.connect(_on_capture_pressed.bind(kind))
		if kind == AISidebarGameCapture.KIND_SHOT:
			shot_btn = b
		else:
			clip_btn = b

func _on_capture_pressed(kind: String) -> void:
	if capture.is_busy():
		_post_assistant_message(AISidebarI18n.get_text("capture_busy"))
		return
	if capture.start(kind):
		var started := "capture_started_shot" if kind == AISidebarGameCapture.KIND_SHOT else "capture_started_clip"
		_post_assistant_message(AISidebarI18n.get_text(started, {"dir": AISidebarGameCapture.output_dir(AISidebarGameCapture.project_dir())}))
	else:
		_post_assistant_message(AISidebarI18n.get_text("capture_failed", {"detail": "start"}))

func _on_capture_finished(kind: String, path: String, ok: bool, detail: String) -> void:
	if not ok:
		_post_assistant_message(AISidebarI18n.get_text("capture_failed", {"detail": detail}))
		return
	var key := "capture_done_shot"
	if kind == AISidebarGameCapture.KIND_CLIP:
		key = "capture_done_clip_avi" if detail == "no_ffmpeg" else "capture_done_clip"
	_post_assistant_message(AISidebarI18n.get_text(key, {"path": path}))
	OS.shell_show_in_file_manager(path)

## Editör teması (açık / koyu) değişince: tema yeniden üretilir, varyasyonlu bütün düğümler kendiliğinden
## yeni renkleri alır; boyalı ikonlar yeniden çizilir.
func refresh_theme() -> void:
	AISidebarChatDockTheme.apply(self)
	update_ui_language()

func update_ui_language() -> void:
	if welcome_card and is_instance_valid(welcome_card):
		welcome_card.refresh_texts()
	context_meter.refresh_texts()
	if skills_btn:
		AISidebarIconHelper.apply_icon(skills_btn, "sparkles")
		skills_btn.text = "" if skills_btn.icon else AISidebarI18n.get_text("skills_btn_short")
		skills_btn.tooltip_text = AISidebarI18n.get_text("skills_title")
	if shot_btn:
		AISidebarIconHelper.apply_icon(shot_btn, "camera")
		shot_btn.text = "" if shot_btn.icon else AISidebarI18n.get_text("capture_shot_short")
		shot_btn.tooltip_text = AISidebarI18n.get_text("capture_shot_tooltip")
	if clip_btn:
		AISidebarIconHelper.apply_icon(clip_btn, "video")
		clip_btn.text = "" if clip_btn.icon else AISidebarI18n.get_text("capture_clip_short")
		clip_btn.tooltip_text = AISidebarI18n.get_text("capture_clip_tooltip")
	if help_btn:
		AISidebarIconHelper.apply_tinted_icon(help_btn, "message-circle-question-mark", AISidebarTheme.COLOR_TEXT_SECONDARY, AISidebarTheme.ICON_SIZE_LG)
		help_btn.text = "" if help_btn.icon else AISidebarI18n.get_text("help_btn_short")
		help_btn.tooltip_text = AISidebarI18n.get_text("help_title")
	if export_btn:
		AISidebarIconHelper.apply_icon(export_btn, "download")
		export_btn.tooltip_text = AISidebarI18n.get_text("tooltip_export_chat")
	if copy_task_btn:
		AISidebarIconHelper.apply_icon(copy_task_btn, "copy")
		copy_task_btn.tooltip_text = AISidebarI18n.get_text("tooltip_copy_chat")
	if history_btn:
		AISidebarIconHelper.apply_icon(history_btn, "history")
		history_btn.text = "" if history_btn.icon else AISidebarI18n.get_text("history_btn_short")
		history_btn.tooltip_text = AISidebarI18n.get_text("history_title")
	if new_chat_btn:
		new_chat_btn.text = AISidebarI18n.get_text("btn_new_short")
		new_chat_btn.tooltip_text = AISidebarI18n.get_text("history_btn_new")
	if jump_to_bottom_btn:
		jump_to_bottom_btn.text = AISidebarI18n.get_text("btn_jump_latest")
		
	if title_label:
		title_label.text = AISidebarI18n.get_text("app_title")
	if model_selector:
		model_selector.tooltip_text = AISidebarI18n.get_text("tooltip_model")
	if provider_selector:
		provider_selector.tooltip_text = AISidebarI18n.get_text("tooltip_provider")
	if refresh_models_btn:
		refresh_models_btn.tooltip_text = AISidebarI18n.get_text("tooltip_refresh")
		AISidebarIconHelper.apply_icon(refresh_models_btn, "refresh")
	if settings_btn:
		settings_btn.tooltip_text = AISidebarI18n.get_text("tooltip_settings")
		AISidebarIconHelper.apply_icon(settings_btn, "settings")
	if input_field:
		input_field.placeholder_text = AISidebarI18n.get_text("input_placeholder")
	if clear_btn:
		clear_btn.text = AISidebarI18n.get_text("btn_clear")
		AISidebarIconHelper.apply_icon(clear_btn, "trash")
		
	if send_btn:
		if agent_runner and agent_runner.is_running():
			send_btn.text = AISidebarI18n.get_text("btn_stop")
			AISidebarIconHelper.apply_icon(send_btn, "stop")
			send_btn.tooltip_text = AISidebarI18n.get_text("tooltip_stop_task")
		else:
			send_btn.text = AISidebarI18n.get_text("btn_send")
			AISidebarIconHelper.apply_icon(send_btn, "send")
			send_btn.tooltip_text = ""
		AISidebarChatDockTheme.apply_send_button(send_btn, agent_runner != null and agent_runner.is_running())
			
	model_bar_controller.update_approve_mode_ui()
	model_bar_controller.update_plan_mode_ui()

func refresh_models() -> void:
	if agent_host and agent_host.has_provider():
		set_status_badge(AISidebarI18n.get_text("status_refreshing"), AISidebarTheme.COLOR_WARNING)
		agent_host.fetch_models()

func _on_settings_pressed() -> void:
	if settings_dialog:
		settings_dialog.open_settings()

func _on_settings_saved() -> void:
	update_ui_language()
	# Profil ya da sağlayıcı değişmiş olabilir: seçici ve etkin profilin model listesi yeniden yüklenir.
	model_bar_controller.load_profiles()
	_on_provider_switched()

## Etkin sağlayıcı profili değişti (Ayarlar ya da model çubuğundaki seçici): önce o profilin kayıtlı
## model listesi gösterilir, sağlayıcı yeniden kurulur ve güncel liste çekilir.
func _on_provider_switched() -> void:
	model_bar_controller.load_cached_models()
	rebuild_provider()
	refresh_models()
	if agent_host and agent_host.has_provider():
		agent_host.refresh_budget_window()

# --- Chat Management Olayları ve Yardımcıları ---

func set_history_view_visible(is_visible: bool) -> void:
	if history_panel:
		history_panel.visible = is_visible
		if is_visible:
			history_panel.set_active_session(sessions.current_id())
			history_panel.refresh_list()
	if chat_scroll:
		chat_scroll.visible = not is_visible
	if input_area:
		input_area.visible = not is_visible
	if model_bar:
		model_bar.visible = not is_visible

func _on_new_chat_pressed() -> void:
	set_history_view_visible(false)
	_start_new_chat_session()

func _on_toggle_history_pressed() -> void:
	if not history_panel:
		return
	set_history_view_visible(not history_panel.visible)

func _on_history_session_selected(session_id: String) -> void:
	set_history_view_visible(false)
	if sessions.is_current(session_id):
		return
	_load_session_by_id(session_id)

func _on_history_session_deleted(session_id: String) -> void:
	if sessions.is_current(session_id):
		_start_new_chat_session()

func _on_history_session_renamed(session_id: String, new_title: String) -> void:
	if sessions.rename_if_current(session_id, new_title):
		_update_header_title()

func _on_history_close_requested() -> void:
	set_history_view_visible(false)

func _start_new_chat_session() -> void:
	tasks.stop_by_user()
		
	if sessions.has_live_messages():
		_save_current_session()
		
	sessions.start_new()
	if agent_host:
		agent_host.reset_budget()
		
	queue_panel.clear_all()
	if goals:
		goals.reset()
	_clear_ui_stream()
	_show_welcome_card_if_empty()
	_update_header_title()
	if history_panel:
		history_panel.set_active_session(sessions.current_id())
	set_status_badge(AISidebarI18n.get_text("status_ready"), AISidebarTheme.COLOR_SUCCESS)

## Kaydet + başlığı yenile (kayıt başlığı ilk mesajdan üretebilir).
func _save_current_session() -> void:
	sessions.save()
	_update_header_title()

func _load_session_by_id(session_id: String) -> void:
	if not sessions.is_current(session_id) and sessions.has_live_messages():
		_save_current_session()
		
	tasks.stop_by_user()
		
	if not sessions.load_by_id(session_id):
		_start_new_chat_session()
		return
	var loaded = sessions.current
	if agent_host:
		agent_host.reset_budget()
		
	queue_panel.clear_all()
	if goals:
		goals.reset()
	_clear_ui_stream()
	rebuild_stream_from_session(loaded)
	_show_welcome_card_if_empty()
	if sessions.has_resumable_checkpoint():
		tasks.show_paused_badge(int(loaded.checkpoint.get("current_step", 0)), int(loaded.checkpoint.get("max_steps", 20)))
	_update_header_title()
	if history_panel:
		history_panel.set_active_session(loaded.id)
		if history_panel.visible:
			history_panel.refresh_list()
	set_status_badge(AISidebarI18n.get_text("status_ready"), AISidebarTheme.COLOR_SUCCESS)
	if auto_scroll_enabled:
		_scroll_to_bottom()

func rebuild_stream_from_session(sess: AISidebarChatSession) -> void:
	if not message_stream or not sess:
		return
	for comp in AISidebarSessionReplayRenderer.build(sess, _on_meta_clicked):
		add_stream_component(comp)

func _clear_ui_stream() -> void:
	if message_stream:
		for child in message_stream.get_children():
			child.queue_free()
	activity.reset()
	checklist_tracker.reset()
	interaction.reset()
	stream.reset()
	rewind.reset()
	welcome_card = null

func _show_welcome_card_if_empty() -> void:
	if sessions.current == null or sessions.current.messages.is_empty():
		if welcome_card == null or not is_instance_valid(welcome_card):
			welcome_card = AISidebarWelcomeCard.new()
			welcome_card.prompt_selected.connect(_on_welcome_prompt_selected)
			add_stream_component(welcome_card)

func _hide_welcome_card() -> void:
	if welcome_card and is_instance_valid(welcome_card):
		welcome_card.queue_free()
		welcome_card = null

func _on_welcome_prompt_selected(prompt_text: String) -> void:
	if input_field:
		input_field.text = prompt_text
		input_field.grab_focus()
		input_field.set_caret_column(prompt_text.length())

## AGY provider hazirlik durumu degisti (STARTING / INITIALIZING / READY).
## Yalnizca bilgilendirici rozet metni guncellenir; ajan durumu DEGISTIRILMEZ.
func _on_provider_readiness_changed(state: int, _message: String) -> void:
	if not agent_host or not agent_host.has_readiness_state():
		return
	stream.agy_preparing = not agent_host.is_provider_ready()
	if stream.agy_preparing:
		set_status_badge(AISidebarI18n.get_text("status_agy_preparing"), AISidebarTheme.COLOR_WARNING)
	elif agent_runner and agent_runner.is_running():
		# Ajan calisiyor: thinking rozetine geri don (timer zaten isliyor).
		set_status_badge(AISidebarI18n.get_text("status_thinking"), AISidebarTheme.COLOR_WARNING)
	else:
		# Ajan beklemede: hazirlik bitti, bos durum rozetini geri yukle.
		set_status_badge(AISidebarI18n.get_text("status_ready"), AISidebarTheme.COLOR_SUCCESS)

func _update_header_title() -> void:
	if title_label:
		var sess = sessions.current
		if sess and not sess.title.is_empty() and sess.title != "New Chat":
			title_label.text = AISidebarI18n.get_text("dock_title_session", {"title": sess.title})
			title_label.tooltip_text = sess.title
		else:
			title_label.text = AISidebarI18n.get_text("dock_title")
			title_label.tooltip_text = AISidebarI18n.get_text("dock_title_tooltip")

func _on_clear_pressed() -> void:
	composer.clear_attached_image()
	stream.user_vision_inputs.clear()
	composer.hide_popup()
	tasks.stop_by_user()
	sessions.clear_contents()
	queue_panel.clear_all()
	if goals:
		goals.reset()
	_clear_ui_stream()
	_update_header_title()

func _on_jump_to_bottom_pressed() -> void:
	_scroll_to_bottom()
	if jump_to_bottom_btn:
		jump_to_bottom_btn.visible = false

func _on_scroll_value_changed(val: float) -> void:
	if not chat_scroll:
		return
	var v_bar = chat_scroll.get_v_scroll_bar()
	if not v_bar:
		return
	var max_val = v_bar.max_value - v_bar.page
	var is_near_bottom = (max_val - val) < 40.0
	auto_scroll_enabled = is_near_bottom
	if jump_to_bottom_btn:
		jump_to_bottom_btn.visible = not is_near_bottom

## Kullanıcı en alttaysa (otomatik kaydırma açık) akışı aşağı kaydırır.
func _scroll_if_following() -> void:
	if auto_scroll_enabled:
		_scroll_to_bottom()

func _scroll_to_bottom() -> void:
	if not chat_scroll:
		return
	chat_scroll.set_deferred("scroll_vertical", 999999)

func add_stream_component(comp: Control) -> void:
	if not message_stream:
		return
	message_stream.add_child(comp)
	if stream:
		stream.on_component_added(comp)
	# Task Checklist her zaman stream'in en altında kalır (aynı instance taşınır).
	if comp != checklist_tracker.checklist:
		_move_checklist_to_bottom()
	if auto_scroll_enabled:
		_scroll_to_bottom()

## Checklist'i message stream'in en sonuna taşır; yoksa/boşsa no-op.
func _move_checklist_to_bottom() -> void:
	if checklist_tracker.checklist == null or not is_instance_valid(checklist_tracker.checklist):
		return
	if message_stream == null:
		return
	if checklist_tracker.checklist.get_parent() != message_stream:
		return
	if checklist_tracker.checklist.step_count() <= 0:
		return
	message_stream.move_child(checklist_tracker.checklist, -1)

# --- Ajan Sinyal Dinleyicileri (Presentation) ---

func _on_agent_state_changed(new_state: AISidebarAgentRunner.AgentState, state_desc: String) -> void:
	update_ui_language()
	stream.on_state_changed(new_state, state_desc)
	# Ajan çalışırken durum rozeti yavaşça nabız atar (animasyon kapalıysa sabit kalır).
	AISidebarMotion.pulse(status_badge, agent_runner != null and agent_runner.is_running())
	# Durdurulan task devam ettirilebilir durumdaysa boşta rozeti "Hazır" değil "Paused" kalır
	# (runner stop sonrası IDLE'a geçer; aksi halde Paused rozeti hemen ezilirdi).
	if new_state == AISidebarAgentRunner.AgentState.IDLE or new_state == AISidebarAgentRunner.AgentState.COMPLETED:
		if sessions.has_resumable_checkpoint():
			var cp = sessions.current.checkpoint
			tasks.show_paused_badge(int(cp.get("current_step", 0)), int(cp.get("max_steps", 20)))

func _on_meta_clicked(meta: Variant) -> void:
	var m_str = str(meta)
	if m_str.begins_with("file:"):
		var fpath = m_str.trim_prefix("file:")
		if Engine.is_editor_hint() and ClassDB.class_exists("EditorInterface"):
			if fpath.ends_with(".gd"):
				var res = load(fpath)
				if res is Script and EditorInterface.has_method("edit_script"):
					EditorInterface.edit_script(res)
			elif fpath.ends_with(".tscn"):
				if EditorInterface.has_method("open_scene_from_path"):
					EditorInterface.open_scene_from_path(fpath)

func set_status_badge(txt: String, color: Color) -> void:
	if status_badge:
		status_badge.text = txt
		status_badge.add_theme_color_override("font_color", color)
