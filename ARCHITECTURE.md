# 🏛️ Godot AI Sidebar — Mimari Özet

Bu belge eklentinin katmanlarını, bağımlılık kurallarını ve dosya haritasını özetler.
Dosya bazlı ayrıntılı notlar (eski tam metin korunarak) üç belgeye ayrıldı:

- [docs/ARCHITECTURE_UI.md](docs/ARCHITECTURE_UI.md) — Presentation (`ui/`) katmanı
- [docs/ARCHITECTURE_CORE.md](docs/ARCHITECTURE_CORE.md) — Application, Domain, planlama, ortak tipler
- [docs/ARCHITECTURE_RUNTIME.md](docs/ARCHITECTURE_RUNTIME.md) — Runtime, Infrastructure, MCP köprüsü, skill/kural, çekim

---

## 🎯 Mimari İlkeler

1. **Clean Architecture:** Bağımlılık yönü daima dıştan içe doğrudur. `ui/` ağ, dosya veya sahne
   mutasyonu yapmaz; `core/` karar verir. UI Provider veya `NetworkManager` oluşturmaz.
2. **Single Responsibility (1 Dosya = 1 İş):** Her dosya tek sorumluluk taşır
   (`context_compactor.gd` yalnız özetler, `mention_manager.gd` yalnız `@mention` tarar).
3. **Engine Safety & Undo/Redo:** Ajanın yaptığı tüm sahne/düğüm mutasyonları
   `EditorUndoRedoManager`'a kaydedilir (**Ctrl+Z**).
4. **Dayanıklı Ağ:** 9Router / OpenAI SSE akışlarında `finish_reason: "stop"` ve soket
   kapanışı (`Status: 8`) kayıpsız tamamlanma sayılır; yeniden deneme ve TLS desteği vardır.
5. **Headless preload kuralı:** `class_name` kaydına güvenmek yerine `preload("res://...")`
   kullanılır; bütün kod `godot --headless` altında çalışır ve test edilebilir.

---

## 📐 Katmanlar ve Sorumlulukları

Giriş noktası [`plugin.gd`](addons/godot_sidebar_ai/plugin.gd): eklentiyi etkinleştirir,
`AgentHost`'u kurup dock'a enjekte eder, dock'u editöre yerleştirir, MCP köprüsünü ve
`EditorDebuggerPlugin`'i kaydeder.

| Katman | Dizin | Sorumluluk |
| :--- | :--- | :--- |
| Presentation | `ui/` | Dock, bileşenler, presenter'lar, controller'lar, diyaloglar, tema |
| Application | `core/agent/`, `core/chat/`, `core/commands/`, `core/skills/` | Durum makinesi, bağlam, planlama, oturum, komutlar, skill/kural |
| Domain | `core/tools/`, `core/mutations/`, `core/verification/`, `core/security/` | Araçlar, Undo/Redo, doğrulama, yol/izin/yazıcı politikaları |
| Runtime | `core/runtime/` | `EditorDebuggerPlugin` köprüsü, canlı ağaç, girdi, ölçüm, hata dinleyici |
| Infrastructure | `core/network/`, `core/providers/`, `core/config/`, `core/state/` | SSE/ağ, OpenAI uyumlu + AGY sağlayıcıları, ayarlar, zeminleme |
| Bridge | `core/bridge/` | MCP Streamable HTTP köprüsü, dış ajan gateway, Blender istemcisi |
| Capture / Dev | `core/capture/`, `core/dev/`, `core/diagnostics/` | Ekran/klip servisi, editör duman testi, hata raporu |

```mermaid
graph TD
    UI["ui/ (ChatDock, bileşenler, presenter, controller, tema)"] --> HOST["agent_host.gd"]
    HOST --> RUNNER["agent_runner.gd"]
    HOST --> CTX["agent_context.gd + context_compactor.gd"]
    HOST --> PROV["ai_provider.gd (OpenAI / AGY)"]
    RUNNER --> TM["tool_manager.gd"]
    RUNNER --> VERIFY["verification_pipeline.gd"]
    TM --> MUT["editor_mutation_service.gd"]
    TM --> SEC["path_policy.gd / permission_policy.gd / writer_lock.gd"]
    TM --> RT["runtime_debugger.gd → debugger_plugin.gd ⇄ runtime_bridge.gd"]
    BRIDGE["mcp_bridge_server.gd → mcp_protocol.gd → external_agent_gateway.gd"] --> TM
    PROV --> NET["network_manager.gd + sse_parser.gd"]
```

### 🔌 Dış Ajan Köprüsü (MCP)

Claude Code, Cursor, Codex gibi dış ajanlar editörün araçlarını **MCP Streamable HTTP**
üzerinden kullanır (`127.0.0.1:6570/mcp`, Bearer token, `POST` yalnız). Köprü eklenti
içinde çalışır, varsayılan kapalıdır, `/mcp on` ya da Ayarlar → Dış Ajan ile açılır.
`external_agent_gateway.gd` 43 araç sunar: 37 salt okuma/oyun/runtime aracı, 5 geri
alınabilir sahne mutasyonu ve `sync_project`. Dış ajanın her çağrısı iç ajanla aynı
`ToolManager` → `PermissionPolicy` → `PathPolicy` → doğrulama hattından geçer. Protokol
sürümü **2026-07-28**'dir; eski `initialize` el sıkışması (2025-03-26 – 2025-11-25) da
desteklenir. `tools/mcp_proxy.mjs` (Node) stdio köprüsünün yanı sıra Three.js Forge
araçlarını (`three_forge_init`, `three_forge_bake`, `three_forge_status`,
`three_forge_preview`) sunar.

### 📚 Skill'ler, Kurallar, Araçlar

- **Agent Skills** (`SKILL.md`): yerleşik 13 skill (`addons/godot_sidebar_ai/skills/`),
  kullanıcı (`~/.agents/skills/`) ve proje (`.agents/skills/`, `.claude/skills/`).
  Öncelik proje > kullanıcı > yerleşik; proje skill'leri kullanıcı açana kadar kapalıdır.
- **AGENTS.md / kurallar:** global (`~/.agents/AGENTS.md`, `~/.agents/rules/*.md`) ve proje
  (`AGENTS.md`, `GEMINI.md`, `.agents/AGENTS.md`, `.agents/rules/*.md`); her turda eklenir.
- **Araçlar:** `tool_manager.gd` ilkel ve intent araçlarını yönlendirir. `run_headless_tests`
  (`test_runner_tools.gd`) projedeki test betiklerini keşfeder (`discover`, salt okuma) ve
  doğrulanmış `res://` `.gd` betiklerini zaman aşımıyla headless çalıştırır (`run`).
- **Onay:** `permission_policy.gd` risk sınıfları (`READ_ONLY`, `WRITE`,
  `EXTERNAL_SENSITIVE`) ve `MANUAL` / `AUTO` / `FULL_AUTO` modları; `run_headless_tests`
  keşfi otomatik, çalıştırması onaylıdır.

### 🎬 Oyun Çekimi (`core/capture/`)

Dock başlığındaki **Ekran** ve **Klip** düğmeleri `game_capture.gd` servisini çağırır:
oyun ayrı bir Godot sürecinde açılır (`capture_shot.gd` PNG, `capture_clip.gd` film modu +
ffmpeg MP4). Çıktı `<proje>/../../Devlog/<proje adı>/` altına gider. Ayarlar → Devlog
kancası `git tag` atıldığında `game_clip.ps1 -Release` ile devlog klibini üretir.

---

## 🧪 Test Mimarisi

1. **Headless derleme ve sahne doğrulama:** `pwsh ./typecheck.ps1` (tüm `.gd`/`.tscn`
   statik olarak yüklenir; dosya sayısı komut çıktısındadır).
2. **Birim/entegrasyon paketi:** `godot --headless --path . -s res://tests/test_runner.gd`
   (güncel paket/assertion sayısı `pwsh ./verify.ps1` çıktısındadır).
3. **Tek komut:** `pwsh ./verify.ps1` — typecheck + uyarı cırcırı + birim testleri;
   `-Editor` gerçek editör duman testi, `-Live` canlı 9Router testi.
4. **Planlama akışı:** `godot --headless --path . -s res://tests/integration/test_planning_flow.gd`.
5. **Canlı 9Router:** `godot --headless --path . -s res://tests/integration/test_real_9router_live.gd`.
6. **Three.js Forge MCP:** `node tests/test_three_forge_mcp.mjs`.

---

## 🗂️ Dosya Haritası (`addons/godot_sidebar_ai/`)

Her `.gd` dosyası burada adıyla geçer (`tests/test_docs_coverage.gd` bunu zorunlu kılar).

- **Kök:** `plugin`
- **core/agent:** `agent_context`, `agent_host`, `agent_runner`, `agent_status`, `agent_telemetry`, `completion_policy`, `context_budget`, `context_compactor`, `goal_session`, `pending_interaction`, `planning_policy`
- **core/bridge:** `blender_client`, `external_agent_gateway`, `mcp_bridge_control`, `mcp_bridge_server`, `mcp_http`, `mcp_protocol`
- **core/capture:** `capture_clip`, `capture_shot`, `game_capture`
- **core/chat:** `chat_exporter`, `chat_manager`, `chat_session`, `mention_manager`, `task_checkpoint`, `task_transcript`
- **core/commands:** `slash_command_manager`
- **core/config:** `api_config`, `settings_catalog`
- **core/dev:** `demo_bench`, `editor_integration`, `editor_smoke`
- **core/diagnostics:** `bug_report`
- **core/i18n:** `i18n`
- **core/mutations:** `editor_mutation_service`
- **core/network:** `network_manager`, `sse_parser`
- **core/providers:** `agy_cli_provider`, `agy_login`, `ai_provider`, `openai_compatible_provider`
- **core/runtime:** `debugger_plugin`, `editor_output`, `runtime_bridge`, `runtime_debugger`, `runtime_input`, `runtime_metrics`, `runtime_physics_doctor`, `runtime_probe`, `runtime_signals`, `runtime_state`, `runtime_ui_audit`, `source_mapper`
- **core/security:** `path_policy`, `permission_policy`, `writer_lock`
- **core/skills:** `customization_budget`, `rules_registry`, `skill_parser`, `skill_registry`
- **core/state:** `diagnosis_context`, `editor_state_snapshot`
- **core/tools:** `tool_base`, `tool_manager`
- **core/tools/intent:** `game_intent_tools`
- **core/tools/primitive:** `api_tools`, `blender_tools`, `editor_tools`, `goal_tools`, `output_tools`, `project_settings_tools`, `rules_tools`, `runtime_input_tools`, `scene_tools`, `script_tools`, `skill_tools`, `test_runner_tools`, `ui_audit_rules`, `ui_audit_scenario`, `ui_component_builder`, `ui_component_tools`, `ui_telemetry_tools`, `ui_theme_scaffold`
- **core/types:** `change_set`, `implementation_plan`, `runtime_observation`, `tool_result`, `type_parser`, `vision_input`, `visual_observation`
- **core/verification:** `project_validator`, `tscn_validator`, `verification_pipeline`
- **ui/components:** `activity_group`, `approval_card`, `blender_settings_view`, `changes_card`, `clarification_card`, `context_meter`, `devlog_settings_view`, `error_card`, `goal_banner`, `history_panel`, `icon_helper`, `input_composer`, `mcp_settings_view`, `message_bubble`, `message_queue_panel`, `pending_indicator`, `plan_card`, `reasoning_card`, `rules_view`, `runtime_card`, `screenshot_card`, `settings_general_pages`, `settings_ui_kit`, `skills_panel`, `skills_view`, `status_icon`, `task_checklist`, `telemetry_card`, `thinking_card`, `welcome_card`
- **ui/controllers:** `chat_export_actions`, `chat_session_store`, `goal_controller`, `model_bar_controller`, `notifier`, `rewind_controller`, `task_controller`
- **ui/dialogs:** `bug_report_dialog`, `change_set_dialog`, `help_dialog`, `settings_dialog`
- **ui/docks:** `chat_dock`, `chat_dock_theme`
- **ui/presenters:** `agent_activity_presenter`, `agent_interaction_presenter`, `agent_stream_presenter`, `markdown_renderer`, `plan_checklist_tracker`, `session_replay_renderer`, `tool_presentation`
- **ui/theme:** `sidebar_motion`, `sidebar_theme`, `sidebar_theme_builder`
