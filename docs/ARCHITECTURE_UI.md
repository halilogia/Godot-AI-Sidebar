# Mimari Ayrıntılar — Presentation (ui/)

> Özet: [ARCHITECTURE.md](../ARCHITECTURE.md). Bu dosya ARCHITECTURE.md'den taşınan tam UI katmanı notlarını korur.

### 1. 🎨 Presentation Katmanı (`ui/`)

AgentRunner sinyallerini presenter'lar dinler; görev akışını controller'lar yönetir; ChatDock yalnızca sahne düğümlerini bağlar ve birimleri birbirine kompoze eder. Bileşenler (`components/`) veri bilmez, yalnızca görünümdür. Faz 1 refactor'ının gerekçesi: `docs/REFACTOR_PLAN.md`.

**Dock (kompozisyon)**
* **[`chat_dock.gd`](../addons/godot_sidebar_ai/ui/docks/chat_dock.gd):** Sahne referansları, birimlerin kurulumu ve bağlanması (`attach_agent_host` → `_connect_agent_runner`), dil/ikon yenileme ve sohbet gezinmesi (New, History yükleme, Clear, karşılama kartı). Provider'a doğrudan dokunmaz; model listesi ve AGY hazırlık olaylarını `AgentHost`'tan dinler, ayar kaydında provider'ı host'a yeniden kurdurur.
* **[`chat_dock_theme.gd`](../addons/godot_sidebar_ai/ui/docks/chat_dock_theme.gd):** ChatDock sahne düğümlerine tema ve stil uygular; mantık içermez.

**Controllers (akış ve durum)**
* **[`task_controller.gd`](../addons/godot_sidebar_ai/ui/controllers/task_controller.gd):** Girişten gönderme (slash komut / kuyruk / "devam et" / yeni task), task başlatma ve devam ettirme, kuyruk dağıtımı, pause checkpoint + Paused rozeti, task bitişi ve hata orkestrasyonu.
* **[`model_bar_controller.gd`](../addons/godot_sidebar_ai/ui/controllers/model_bar_controller.gd):** Model listesi (önbellek + provider), seçili modelin kaydı, onay modu butonu (MANUAL → AUTO → FULL_AUTO; `approve_mode_spec` ile ikon + renkli hap). Onay modu yalnızca bu butonda görünür, durum rozeti tekrar etmez.
* **[`chat_session_store.gd`](../addons/godot_sidebar_ai/ui/controllers/chat_session_store.gd):** Aktif oturumun kalıcı durumu (UI yok): kaydet/yükle, temizle, pause checkpoint.
* **[`notifier.gd`](../addons/godot_sidebar_ai/ui/controllers/notifier.gd):** Bildirim (`AISidebarNotifier`): ajan soru sorunca, onay / plan onayı beklerken, görev bitince ya da hatayla durunca editör arka plandaysa `DisplayServer.window_request_attention()` ile görev çubuğu uyarısı. Odaktayken uyarmaz; Ayarlar → Genel → Bildirimler (`notifications`).
* **[`rewind_controller.gd`](../addons/godot_sidebar_ai/ui/controllers/rewind_controller.gd):** "Buraya geri dön" (`AISidebarRewindController`): bu oturumda gönderilen her kullanıcı mesajı için kayıt (mesajın bağlamdaki yeri, o ana kadar uygulanan ChangeSet sayısı, görev sayısı). Balondaki düğme onay ister; mesajdan sonraki ChangeSet'ler sondan başa `rollback()` edilir, bağlam / görev kaydı / oturumun yerel kayıtları kısalır, akışta balon ve sonrası kalkar, metin giriş kutusuna döner. Sıkıştırmayla özete giren mesaja ve ajan çalışırken dönülmez; sahne düğüm değişiklikleri editörün Undo'sunda kalır.
* **[`chat_export_actions.gd`](../addons/godot_sidebar_ai/ui/controllers/chat_export_actions.gd):** Export (md + json), Copy Chat, task başına kopyalama, History panelinden eski oturum export'u ve hata raporu penceresini açma (`open_bug_report`: sohbet kaydı dışa aktarmayla aynı biçimde, panel görüntüsü pencere açılmadan).

**Presenters (AgentRunner sinyalleri → görünüm)**
* **[`agent_stream_presenter.gd`](../addons/godot_sidebar_ai/ui/presenters/agent_stream_presenter.gd):** Streaming asistan balonu, tool-call zarfı süzme, thinking / eylem özeti kartları, bekleme sayacı, bekleme göstergesi ve durum rozeti.
* **[`agent_activity_presenter.gd`](../addons/godot_sidebar_ai/ui/presenters/agent_activity_presenter.gd):** Activity grubu, tool çalıştırma/tamamlama satırları, doğrulama, runtime gözlemi, otomatik teşhis, adım ilerlemesi, AI ekran görüntüsü önizlemesi.
* **[`agent_interaction_presenter.gd`](../addons/godot_sidebar_ai/ui/presenters/agent_interaction_presenter.gd):** Kullanıcı kararı isteyen kartlar: netleştirme, tool onayı, plan (onay → checklist), değişiklikler, diff ve undo.
* **[`markdown_renderer.gd`](../addons/godot_sidebar_ai/ui/presenters/markdown_renderer.gd):** Saf Markdown → BBCode dönüştürücü; köşeli parantezleri kaçırır (metin BBCode enjekte edemez), kod blokları tek kutu + eş genişlikli yazı tipi.
* **[`tool_presentation.gd`](../addons/godot_sidebar_ai/ui/presenters/tool_presentation.gd):** Tool adları için insan okunur başlıklar, teknik detay metni, hata özeti, runtime hata özeti.
* **[`session_replay_renderer.gd`](../addons/godot_sidebar_ai/ui/presenters/session_replay_renderer.gd):** History'den yüklenen oturumu kart akışı olarak yeniden kurar.
* **[`plan_checklist_tracker.gd`](../addons/godot_sidebar_ai/ui/presenters/plan_checklist_tracker.gd):** Onaylı planın adımlarını tool olaylarıyla deterministik olarak eşleyip ilerletir.

**Components (görünüm)**
* **[`message_bubble.gd`](../addons/godot_sidebar_ai/ui/components/message_bubble.gd):** Rol bazlı mesaj balonu; seçilebilir metin, kopyalama, Markdown ve `res://` bağlantıları.
* **[`approval_card.gd`](../addons/godot_sidebar_ai/ui/components/approval_card.gd):** Dosya yazma/silme gibi riskli işlemlerde kullanıcıdan onay isteyen kart.
* **[`clarification_card.gd`](../addons/godot_sidebar_ai/ui/components/clarification_card.gd):** Ajan kritik bir belirsizlikte durduğunda (`WAITING_FOR_CLARIFICATION`) gösterilen soru kartı; seçenek butonları ve serbest metin.
* **[`plan_card.gd`](../addons/godot_sidebar_ai/ui/components/plan_card.gd):** Implementation planını (`WAITING_FOR_PLAN_APPROVAL`) gösterir; `[Planı Uygula]` / `[İptal]` kararını toplar.
* **[`task_checklist.gd`](../addons/godot_sidebar_ai/ui/components/task_checklist.gd):** Onaylı planın yüksek seviye adım listesi (ActivityGroup'tan ayrı).
* **[`activity_group.gd`](../addons/godot_sidebar_ai/ui/components/activity_group.gd):** Tool çağrılarını ve doğrulama adımlarını katlanabilir grupta toplar.
* **[`changes_card.gd`](../addons/godot_sidebar_ai/ui/components/changes_card.gd):** Uygulanan değişiklikleri (+/- satır) gösterir; `[View Diff]` ve `[Undo]`.
* **[`runtime_card.gd`](../addons/godot_sidebar_ai/ui/components/runtime_card.gd):** Oyun çalıştırma ve runtime hata sonuçları.
* **[`telemetry_card.gd`](../addons/godot_sidebar_ai/ui/components/telemetry_card.gd):** Task sonu tek satır özet; tıklayınca süre dökümü, task kopyalama.
* **[`error_card.gd`](../addons/godot_sidebar_ai/ui/components/error_card.gd):** Hata kartı ve Retry butonu.
* **[`reasoning_card.gd`](../addons/godot_sidebar_ai/ui/components/reasoning_card.gd):** Eylem özeti paneli ("Model ne yapıyor?"); ham reasoning göstermez.
* **[`thinking_card.gd`](../addons/godot_sidebar_ai/ui/components/thinking_card.gd):** Provider'ın gönderdiği thinking metni; varsayılan kapalı.
* **[`screenshot_card.gd`](../addons/godot_sidebar_ai/ui/components/screenshot_card.gd):** AI ekran görüntüsü önizlemesi (thumbnail, kaynak, görsel gönderim durumu).
* **[`welcome_card.gd`](../addons/godot_sidebar_ai/ui/components/welcome_card.gd):** Boş sohbette hızlı başlangıç önerileri.
* **[`pending_indicator.gd`](../addons/godot_sidebar_ai/ui/components/pending_indicator.gd):** İlk model yanıtı beklenirken akışın sonundaki canlı gösterge (aşama + süre, iptal ipucu).
* **[`input_composer.gd`](../addons/godot_sidebar_ai/ui/components/input_composer.gd):** Giriş alanı davranışı: Enter / Shift+Enter / Ctrl+V, `@` ve `/` autocomplete, pano görseli eki.
* **[`message_queue_panel.gd`](../addons/godot_sidebar_ai/ui/components/message_queue_panel.gd):** Ajan çalışırken gönderilen mesajların FIFO kuyruğu ve paneli.
* **[`history_panel.gd`](../addons/godot_sidebar_ai/ui/components/history_panel.gd):** Geçmiş oturumları listeleme, arama, yeniden adlandırma, silme, export.
* **[`status_icon.gd`](../addons/godot_sidebar_ai/ui/components/status_icon.gd):** Durum glifini (✓ ✕ ▶ ! ☐) boyalı Lucide ikonuna çevirir; glif veride aynen kalır.
* **[`icon_helper.gd`](../addons/godot_sidebar_ai/ui/components/icon_helper.gd):** Lucide SVG yükleme ve renge boyama (`get_tinted_icon`); import sistemine bağlı değildir.

**Dialogs ve tema**
* **[`help_dialog.gd`](../addons/godot_sidebar_ai/ui/dialogs/help_dialog.gd):** Başlıktaki Yardım düğmesinin penceresi (`AISidebarHelpDialog`): başlarken, slash komutları (komut kaydından her açılışta üretilir, açıklamalar `SlashCommandManager.describe` ile seçili dilde), `@` bahsetmeleri, klavye, onay modları, diğer özellikler, `docs/USER_GUIDE*.md` bağlantısı ve "Hata bildir".
* **[`context_meter.gd`](../addons/godot_sidebar_ai/ui/components/context_meter.gd):** Giriş kutusunun üstündeki bağlam göstergesi (`AISidebarContextMeter`): `kullanılan / pencere (%)` ince çubukla (`METER`, eşiklerde `METER_WARNING` / `METER_DANGER`), oturum toplamları (giden, önbellekten, gelen, istek). Pencere bilinmiyorsa yalnız sayı; sağlayıcı hiç bildirmediyse görünmez.
* **[`bug_report_dialog.gd`](../addons/godot_sidebar_ai/ui/dialogs/bug_report_dialog.gd):** Hata bildirme penceresi (`AISidebarBugReportDialog`; Yardım, Ayarlar → Genel ve `/bug` açar): açıklama, rapora eklenecekler (sohbet kaydı, panel görüntüsü, log), "Raporu oluştur"; ardından klasörü aç, issue metnini kopyala, GitHub'da yeni issue sayfasını aç. Kendiliğinden hiçbir şey göndermez.
* **[`settings_dialog.gd`](../addons/godot_sidebar_ai/ui/dialogs/settings_dialog.gd):** Ayarlar penceresinin kabuğu: sol menü ve sayfalar (Sağlayıcı, Model & Parametreler, Genel, Kurallar, Skill'ler, Dış Ajan). Sayfalar her açılışta kodla `settings_ui_kit.gd` ile kurulur; kaydet config.json'a yazar.
* **[`change_set_dialog.gd`](../addons/godot_sidebar_ai/ui/dialogs/change_set_dialog.gd):** Değişiklik ve diff görüntüleme / onay penceresi.
* **[`sidebar_theme.gd`](../addons/godot_sidebar_ai/ui/theme/sidebar_theme.gd):** Tasarım belirteçleri (`AISidebarTheme`): renk (metin, ton: uyarı / hata / bilgi / başarı, bağlam katmanları), boşluk, köşe, yazı ve ikon boyları, StyleBox fabrikaları. Ölçek: `ui_scale` (editör ölçeği, `plugin.gd` atar) ve `fs()` / `px()` / `bb()`; yazı boyu, boşluk ve ikon editörle büyür. Palet: renkler açık ve koyu paletten (`PALETTE_DARK` / `PALETTE_LIGHT`) gelir; `use_editor_palette()` editörün temel renginden seçer, `plugin.gd` editör ayarı değişince paneli yeniden boyar (`ChatDock.refresh_theme`).
* **[`sidebar_theme_builder.gd`](../addons/godot_sidebar_ai/ui/theme/sidebar_theme_builder.gd):** Belirteçlerden Godot `Theme` üretir (`AISidebarThemeBuilder`): adlı tip varyasyonları (`AISidebarCard`, `AISidebarCardWarning`, `AISidebarTitle`, `AISidebarHint`, `AISidebarPrimaryButton` …; Tailwind'deki bileşen sınıfları gibi). İki yoğunluk: COMPACT (dock, `chat_dock_theme.gd` köke verir) ve FORM (Ayarlar, Skills, Yardım ve diff pencereleri; pencere paneli de temada). Kartlar hafif gölgeli. Her varyasyon, tanımlamadığı öğeleri temel tipinden kaynak temadan (editörde editör teması) devralır; böylece yazı tipleri ve ikonlar editörle aynıdır. Arayüzün tamamı (dock iskeleti, balonlar, kartlar, listeler, pencereler) bu varyasyonlarla çizilir; tek tek stil ve yazı boyu geçersiz kılması yoktur (`tests/test_ui_quality.gd`). Rengi veriden seçilen rozet ve haplar (kapsam, risk, onay modu) sınırlı ton kümesinden (`TONES`) üretilen `badge(ton)` / `pill(ton)` varyasyonlarıyla çizilir.
* **[`sidebar_motion.gd`](../addons/godot_sidebar_ai/ui/theme/sidebar_motion.gd):** Arayüz hareketinin tek birimi (`AISidebarMotion`; süre ve yumuşatma belirteçleri). Hareketler kullanıldıkları yerle: `fade_in` (yeni sohbet kartı, Ayarlar sayfası), `reveal` (açılır bölümler: etkinlik, düşünme, görev listesi, runtime, özet), `pulse` (ajan çalışırken durum rozeti). Yalnız saydamlık değişir; bir düğümde aynı anda tek hareket. Ayarlar → Genel → Arayüz animasyonları (`ui_animations`) kapatır; kapalıyken, ağaç dışında ve görüntü araçlarında sonuç anında uygulanır. `ui/` altında başka yerde tween kurulmaz (`tests/test_ui_quality.gd`).

