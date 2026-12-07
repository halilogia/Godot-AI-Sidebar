# 📝 Changelog

Tüm önemli değişiklikler bu dosyada kronolojik olarak listelenmektedir.

Biçim: [Keep a Changelog](https://keepachangelog.com/tr/1.0.0/), 
Sürümleme: [Semantic Versioning](https://semver.org/lang/tr/).

---

## [Unreleased]

- **Eklenti denetimi, `run_headless_tests` aracı ve ölü kod temizliği:**
  - `addons/godot_sidebar_ai/core/tools/primitive/test_runner_tools.gd` (`run_headless_tests`) eklendi, `tool_manager.gd` ve `permission_policy.gd` (`discover` otomatik onaylı, `run` onaylı) ile bağlandı ve `tests/test_headless_test_runner.gd` eklendi.
  - `capture_shot.gd` içindeki oyun-özel kodlar kaldırıldı; `debugger_plugin.gd` statik tip uyarıları düzeltildi; `sidebar_motion.gd` içine `is_inside_tree()` koruması, `editor_tools.gd` içine `AISidebarPathPolicy.is_safe_to_read()` denetimi, `chat_dock.gd` ve `settings_dialog.gd` içine düğüm temizliği eklendi; `plugin.cfg` dock açıklaması (`right dock panel`) düzeltildi.
  - Kullanılmayan `runtime_observer.gd`, `context_collector.gd`, `ui/icons/` (12 dosya), yetim `.uid`/`.import` dosyaları ve 21 kullanılmayan i18n anahtarı kaldırıldı; `ARCHITECTURE.md`, `tools/typecheck_baseline.json` ve `tests/test_i18n.gd` güncellendi (`.\verify.ps1` exit 0, 129 suite, 958 assertion).

- **`tools/game_shot.gd` sahne seçimi:** İsteğe bağlı 5. argüman (`res://...tscn`) ana sahne yerine o sahneyi açıp çeker. Paralel çalışan ajanlar kendi özelliklerinin demo sahnesini `project.godot`'a dokunmadan görüntüleyebilir. Argümansız davranış değişmedi.

- **`tools/game_playtest.gd` yutulan tuş:** `screenshot` adımından hemen sonraki `press`/`hold`/`key` kaybolmuyor. `frame_post_draw`'dan dönen eşyordam tuşu, düğümlerin `_process`'i bittikten sonra basıyordu. Bu yüzden `is_action_just_pressed` onu hiç görmüyordu ve senaryo bir adım kayıyordu. Girdi adımları artık `process_frame` ile kare başına hizalanır.

- **`godot-2d-pixel-lighting` tuzakları:** Fragment'teki `COLOR`'ın zaten doku × köşe rengi olduğu (`c * COLOR` renkleri karesine çıkarır, atlas hücresinde siler), alt-piksel rüzgârın `round()`'da kaybolması ve kalibrasyonu, çimenin oyuncunun önüne y-sıralı ikinci geçişle çizilmesi eklendi.

- **`tools/game_playtest.gd` fiziksiz aktör:** `player` grubundaki düz `Node2D` / `Node3D` (kendi hareket kodlu, CharacterBody kullanmayan top-down oyunlar) artık aktör olarak bulunur; hareket ölçümü ve `-ExpectMove` bu oyunlarda da çalışır.

- **`tools/typecheck.gd` autoload desteği:** Başka bir projede (`-- res://scripts`) çalışırken autoload singleton'larına (`Art`, `Daylight` vb.) başvuran betikler artık "Identifier not found" ile yanlış başarısız olmaz: doğrulama `_init` yerine autoload'lar kaydedildikten sonra `_initialize`'da koşar. Canlı örneği olan autoload betiğinin kendisi yerinde `reload()` edilemediğinde (`ERR_ALREADY_IN_USE`), kaynağı yolsuz yeni bir `GDScript`'te derlenip o hüküm kullanılır; gerçek parse hataları yine yakalanır.

- **`godot-2d-pixel-lighting` skill'i:** Godot 4.7 Forward+ için ışıklı piksel-art 2D tarifi: düşük çözünürlüklü HDR dünya SubViewport'u + tam sayı ölçek + alt-piksel kamera, `BG_CANVAS` glow, normal haritalı `CanvasTexture` sprite'lar, güneş (`DirectionalLight2D`) ve gün döngüsü, izdüşümlü gölgeler (tek `CanvasGroup`), piksel satırı rüzgârı, god ray, bulut gölgesi, vinyet; bilinen tuzaklar (15 ışık sınırı, `Sky` autoload çakışması, `CanvasModulate` / CanvasLayer, ışık maskeleri) ve `game_shot.ps1` ile doğrulama.

- **Oyun arayüzü önce / sonra hattı (`tools/ui_states.gd`, `tools/ui_before_after.ps1`, `tools/agy_revert.ps1`):** `ui_states.gd`, oyunun projesindeki bir senaryoyu (`extends RefCounted`, `func run(shot)`) koşar. Senaryo `shot.add / wait / frames / save(ad, başlık) / drop` çağırır. Beklemeler duraklatılmış oyunda da sayar, `drop` duraklatmayı kaldırır, zaman aşımında takılan adımı söyleyip çıkar ve başlıkları `titles.json`'a yazar. `ui_before_after.ps1`, projenin geçici bir kopyasında "önce" hâlini kurar: `-BeforeRef` ile git ref'i, asıl reponun index'ine dokunmadan geçici index kullanır; `-AgySince` ile Antigravity düzenlemelerini geri alır; `-BeforeDir` ile hazır klasörü alır. Ardından aynı senaryoyu iki projede çeker, `ui_compare.gd` ile farkları çerçeveler ve ÖNCE / SONRA başlıklı, satır başlıklı tek PNG yazar. `agy_revert.ps1`, Antigravity kayıtlarındaki `edit_file` / `replace_file_content` çağrılarını bir zamandan sonrası için yeniden eskiye geri alır; geri alınamayan tüm dosya yazımlarını listeler.

- **`tools/ui_compare.gd` çoklu fark bölgesi:** Fark artık tek dış kutu değil, ayrı bölgeler olarak çerçevelenir (`diff_regions`: 8 px hücre, komşu kümeleme). Bölge hesabında kanal başına 0.05'ten küçük renk oynaması (ışık titreşimi, sis) sayılmaz; değişen pikseli 24'ten ve en büyük kümenin %4'ünden az olan kümeler (parçacık gürültüsü) atılır. Canlı arka planlı oyun ekranlarında (HUD, ana menü) çerçeve artık bütün ekranı değil, değişen öğeyi gösterir. Bölge kalmazsa eski tek kutuya düşer.

- **Evrensel oyun test sürücüsü (`tools/game_playtest.gd`, `tools/game_playtest.ps1`):** Herhangi bir Godot 4 projesinde sıfır konfigürasyonla ana sahneyi açar, `InputMap`'ten hareket/eylem/zıplama tuşlarını (çalışma anında eklenenler dahil; yoksa `ui_*`), sahne ağacından aktörü (`CharacterBody2D/3D`, `RigidBody`, `player` grubu) ve tıklanabilir butonları (`BaseButton` ya da `pressed` sinyalli özel Control) keşfeder; gerçek fare tıklaması ve `InputEventAction` gönderir, aktör ve buton yokken (sinematik/diyalog) Enter/Space/Esc ile ilerler. FPS (ort/min/p1), aktör mesafesi (girdiyle/toplam), düğüm sayısı, ziyaret edilen sahneler, `Logger` ile yakalanan hata/uyarı ve ekran görüntüsü ile `playtest_report.json` (`verdict: PASS/FAIL`) üretir. `playtest_scenario.json` (wait/press/hold/click/key/screenshot/autopilot/wait_for/expect/scene) verilirse adımlar uygulanır. `-Headless`, `-Scenario`, `-Strict`, `-ExpectMove` desteklenir; çıkış kodu 0/1. `find_godot.ps1` WinGet paket dizinini de arar.

- **Otomatik Film Yapıcı & Oynanış Kaydı (`plugin.gd`, `debugger_plugin.gd`, `tools/record.bat`):** Eklenti açıldığında `editor/movie_writer/movie_file = "res://recordings/gameplay.avi"` ve 30 FPS varsayılanını projeye otomatik yapılandırır; böylece Godot film şeridi ikonuna tıklandığında çıkan "film dosyası yolu belirtilmedi" uyarısı önlenir. Oyun oturumu sonlandığında (`_on_session_stopped`) kaydedilen AVI dosyası FFmpeg ile otomatik olarak hafif H.264 MP4 formatına dönüştürülür. Ayrıca tek tıkla 30s oynanış kaydı alan `tools/record.bat` eklendi.

- **Statik tip düzeltmesi (`agy_login.gd`):** `start_login` fonksiyonundaki dinamik sözlük `unsafe_cast` uyarısı giderildi, sıkı tip uyarı cırcırı ve 128 birim test paketi (951 assertion) %100 doğrulandı.

- **AGY için Google hesabı girişi (`agy_login.gd`, Ayarlar → Sağlayıcı):** Antigravity sağlayıcısı seçiliyken "Google ile giriş yap" (agy'yi kendi konsol penceresinde açar, OAuth tarayıcıda tamamlanır) ve "Girişi doğrula" (iş parçacığında `agy --print ok --print-timeout 30s`; sonuç: giriş tamam / giriş gerekli / agy bulunamadı) düğmeleri eklendi. Önceden giriş yoksa agy headless modda sessizce bekliyor, kullanıcı nedenini göremiyordu. Kimlik bilgisi okunmaz/saklanmaz. `tests/test_agy_login.gd` eklendi, i18n golden güncellendi.

- **CI autofix (`.github/workflows/ci-autofix.yml`):** when CI fails on a push, Claude reproduces the failure, fixes the root cause with a test and opens a PR from `ci-autofix/<sha>`. It never pushes to the default branch and may not skip tests, loosen checks or add suppression comments. Needs the `CLAUDE_CODE_OAUTH_TOKEN` secret; without it the job skips.

* **UI Araçlarında GDScript 2.0 Statik Tip Güvenliği ve Uyarı Cırcırı Düzeltmeleri (2026-11-02):**
  - Altı UI aracı betiğinde (`ui_audit_rules.gd`, `ui_audit_scenario.gd`, `ui_component_builder.gd`, `ui_component_tools.gd`, `ui_telemetry_tools.gd`, `ui_theme_scaffold.gd`) `unsafe_call_argument` ve `unsafe_cast` uyarılarına neden olan dinamik `Variant` dönüşümleri güvenli primitif çağrılar ve tip denetimli yapılarla güncellendi.
  - Strict typecheck ratchet ve 127 birim test paketi (943 assertion) eksiksiz doğrulandı.

* **Masaüstü Oyun Arayüz Denetimi, Senaryo Koşucusu, Headless CLI ve Oyun Bileşenleri (2026-10-31):**
  - `audit_ui_touch`: Platform profili eklendi (`desktop`: 28 px hedef / 4 px aralık, `mobile`: 44 px / 8 px; proje varsayılanı `godot_ai_sidebar/ui_audit/platform` ayarından okunur).
  - `audit_ui_layout` (`ui_audit_rules.gd`): Görünüm dışına taşan kontroller için P1 `OUTSIDE_VIEWPORT` (kaydırılan/kırpılan ve dünya uzayı arayüzü muaf), gerçek yazı rengi ile en yakın StyleBoxFlat / StyleBoxTexture (ortalama doku rengi) / ColorRect arka planı arasındaki WCAG oranını ölçen `TEXT_LOW_CONTRAST` (`< 3:1` P1, `< 4.5:1` gövde metni P2, `>= 24 px` büyük metin `3:1`) ve etkileşimli düğmelerle çakışan metin/düğmeler için `TEXT_OVERLAPS_INTERACTIVE` (P1/P2) ile `INTERACTIVE_OVERLAP` (P1) kuralları eklendi.
  - Gizli paneller ve çoklu durum denetimi (`ui_audit_scenario.gd`): `audit_ui_layout` ve `audit_ui_touch` araçlarına `states` dizisi ve `scenario_path` JSON desteği eklendi; her durum (`show`, `hide`, `set`, `call`, `audit`) sırayla uygulanır, yerleşimin oturması beklenir, denetlenir ve sahneyi kirletmeden geri alınır.
  - Headless CLI ve temiz eklenti dizini (`tools/ui_audit.ps1`, `tools/ui_audit.gd`, `api_config.gd`): Herhangi bir Godot projesini kalıcı olarak değiştirmeden dışarıdan denetleyen `tools/ui_audit.ps1 -Project <yol> [-Scenario <dosya>] [-Platform desktop]` aracı eklendi; `AISidebarConfig` ayar yazımı `res://addons/godot_sidebar_ai/` yerine `user://godot_sidebar_ai/config.json` konumuna taşındı.
  - `scaffold_ui_theme` ve `scaffold_ui_component`: Tema aracına `parchment` (parşömen/pafta) paleti, özel `tokens_path` ve `token_map` (belirteç adı eşleme) eklendi; bileşen şablonlarına oyun arayüzü kalıpları (`framed_panel`, `resource_strip`, `list_row`, `event_popup`) eklendi. `tests/test_ui_audit_rules.gd` eklendi.

* **UI Güvenilirlik Katmanı: öncelikli denetim, telemetri standardı, tema belirteçleri, bileşen şablonları (2026-10-31):** `audit_ui_layout` / `audit_ui_touch` bulguları P0 (etkileşim bozuk: `mouse_filter=IGNORE` düğme, saydam ya da sıfır boyutlu tıklanabilir kontrol, düğmenin üstünde çizilen STOP paneli) / P1 (yerleşim kırık) / P2 (bakım) önceliğiyle döner, `passed` P0/P1 varsa false olur ve `scene_path` ile `.tscn`'den Container otorite ihlali okunur. `inspect_ui_layout` ve `capture_ui_preview` aynı `ui-telemetry/1` bbox şemasını (düz / ağaç biçim, yerleşim otoritesi, görünüm taşmaları) verir. `scaffold_ui_theme` belirteçten Theme + `.tokens.json` + WCAG kontrast raporu üretir (`ui_theme_scaffold.gd`). Yeni `scaffold_ui_component` aracı (WRITE sınıfı) Healthbar / DialogueBox / InventoryGrid / PauseMenu sahnesini kendi denetiminden geçirip yazar (`ui_component_tools.gd`, `ui_component_builder.gd`). `tests/test_ui_reliability.gd` (R0-R6, T1-T4, K1-K4, C0-C6).

* **game_shot.ps1 `-Views` artık iletiliyor (2026-10-31):** Parametre tanımlıydı ama projenin `tools/capture.gd` betiğine geçirilmiyordu; her çağrı bütün görünümleri çekiyordu. Artık `-Views` değeri (görünüm adları ve `k=v` seçenekleri) betiğe aynen eklenir.

* **AI Destekli UI ve Arayüz Araçları — Red-Team Nihai İyileştirmeleri (2026-10-30):** ChatGPT Web Kırmızı Takım nihai denetiminde tespit edilen tüm kök nedenler çözüldü (`core/tools/primitive/ui_telemetry_tools.gd`, `permission_policy.gd`):
  - `audit_ui_layout`: Yanlış pozitif üreten çalışma zamanı `position` kontrolü tamamen kaldırıldı (CenterContainer, Alignment gibi meşru yerleşimler artık asla hata sayılmaz); Container'dan kopan `top_level` düğümleri (`CONTAINER_CHILD_TOP_LEVEL`) ve anchor ihlalleri denetlenir.
  - `audit_ui_touch`: Ebeveyn sınırı kaldırıldı; farklı konteynerlerdeki butonlar arası mesafe Euclidean metriğiyle global uzayda hesaplanır; örtüşen paneller için `POTENTIAL_OVERLAY_BLOCKER` uyarısı eklendi.
  - `capture_ui_preview`: Aşırı bellek tüketimini önlemek için 4096x4096 piksel sınırı (`PREVIEW_TOO_LARGE`) eklendi; disk yazma işlemi nedeniyle izin seviyesi `permission_policy.gd` içinde `WRITE` sınıfına alındı.
  Birim testleri (`test_ui_telemetry.gd`) güncellendi; 895 test (125 test paketi) %100 yeşil doğrulandı.

* **Antigravity eklentisi: çift başlı mimari, Faz 1-2 (2026-10-30):** Unity'nin resmi Antigravity eklentisine karşılık Godot AI Sidebar artık Antigravity'ye de eklenti olarak paketlenir: `~/.gemini/config/plugins/godot-ai-sidebar/` (repo dışı; `plugin.json` "Godot Engine" v1.0.0 ve önerilen istemler, `mcp_config.json` ile `http://127.0.0.1:6570/mcp` köprüsüne bağlanır, token `GODOT_SIDEBAR_TOKEN` ortam değişkeninden okunur, `rules/AGENTS.md`: GDScript 2.0, cerrahi düzenleme, Undo/Redo, doğrulama). Sidebar'ın 11 skill'i eklentiye kopyalanır (`tools/sync_antigravity_plugin.ps1`, yalnız repodaki skill'lerin üzerine yazar) ve yedi yeni skill eklendi, her biri `SKILL.md` + `references/recipes.md`: `godot-navigation-ai`, `godot-2d-physics`, `godot-3d-physics`, `godot-ui` (yönlendirici), `godot-ui-theme`, `godot-2d-pixel-perfect`, `godot-audio-buses`. Yeni skill'ler şimdilik yalnız eklentide; sidebar'ın `addons/.../skills/` klasörüne alınmadılar. Eklentinin Antigravity'de yüklenip `/mcp on` ile gerçek bağlantısı henüz denenmedi (token başlığında ortam değişkeni genişletmesi Antigravity sürümüne bağlı). ROADMAP Faz 11.

* **Devlog klip kalitesi (2026-10-22):** klipler bulanık çıkıyordu çünkü Godot'nun AVI yazıcısı MJPEG'dir ve varsayılan kalitesi 0.75'tir (bloklu kareler), ardından ffmpeg bu kareyi bir kez daha sıkıştırıyordu. Film modu çalışırken geçici `override.cfg`'ye `movie_writer/mjpeg_quality=1.0` yazılıyor (`game_clip.ps1` ve dock servisi), H.264 kodlaması `-crf 14 -preset slow` oldu (eski: 18 / medium). Aynı sahne 1080x1920'de keskin ve temiz çıkıyor (7,5 sn ≈ 12 MB). Dock servisi için testler eklendi (`test_game_capture` 50 doğrulama).

* **Ayarlar → Devlog: otomatik klip kancasını aç / kapa (2026-10-21):** yeni Devlog sayfasındaki onay kutusu projenin `.git/hooks/reference-transaction` kancasını kurar / kaldırır; açıkken `git tag v...` atılınca oyunun devlog klibi (projenin `tools/devlog/clips.json` manifestindeki yeni özellik klipleri) ayrı pencerede otomatik çekilir. Durum config'te değil kancanın kendisinde tutulur, başka bir kancanın üzerine yazılmaz, proje git deposu değilse nedeni söylenir. Kanca eklentideki kendi kendine yeten `core/capture/game_clip.ps1`'i çağırır (`-GodotPath` olarak editörün godot'sunu verir); `tools/game_clip.ps1` artık aynı betiği çağıran ince bir sarmalayıcıdır. `AISidebarGameCapture`'a `install_release_hook` / `remove_release_hook` / `hook_installed`, `AISidebarDevlogSettingsView`, TR/EN metinler, 11 yeni test (`test_game_capture` 48 doğrulama), ARCHITECTURE §8 ve i18n golden özeti; `test_runner` 125/125.

* **Dock'ta oyun ekran görüntüsü ve klip düğmeleri (2026-10-21):** başlıkta iki yeni düğme (kamera ve video ikonu). **Ekran** oyunu kendi pencerelerinde açıp 3 sn sonra PNG kaydeder; **Klip** Godot film modu ile 10 sn dikey (1080x1920, 30 fps) video çeker ve ffmpeg varsa MP4'e çevirir (projede `tools/devlog_clip.gd` varsa kamera koreografisi odur). Çıktı repo dışına, `<proje>/../../Devlog/<proje adı>/` altına gider ve bitince sohbete yol yazılıp klasör açılır. Servis `core/capture/game_capture.gd` (`AISidebarGameCapture`), betikler `capture_shot.gd` / `capture_clip.gd`; film modu boyutu pencereden değil projenin temel çözünürlüğünden aldığı için geçici `override.cfg` yazılıp geri alınır. TR/EN metinler, `camera.svg` / `video.svg` (Lucide), `tests/test_game_capture.gd` (37 doğrulama), ARCHITECTURE §8 ve i18n golden özeti güncellendi; `test_runner` 125/125.

* **Devlog otomatik kancası (2026-10-21):** `tools/install_release_hook.ps1 -Project <proje>` projenin git deposuna `reference-transaction` kancası kurar: `git tag v0.4` gibi bir sürüm etiketi yazılınca `game_clip.ps1 -Release <etiket>` ayrı pencerede otomatik başlar (her commit'te değil). `DEVLOG_AUTO=0` kapatır, `DEVLOG_DRY_RUN=1` komutu yalnız `.git\devlog_hook.log`'a yazar; başka bir kanca varsa üzerine yazmaz, `-Remove` kaldırır.

* **Devlog sürüm modu (2026-10-21):** `tools/game_clip.ps1 -Release <etiket>` projenin `tools\devlog\clips.json` manifestindeki `"added": "unreleased"` klipleri (her yeni özellik için bir girdi) tek tek çeker, `devlog_<etiket>.mp4` olarak birleştirir, `devlog_<etiket>.md`'ye "bu sürümde yeni" listesini yazar ve manifestte o klipleri sürüme işaretler; `-Only a,b` ile yalnız adı geçenler çekilir (deneme, manifest değişmez). Devlog böylece hep o sürümün yeni özelliklerini gösterir.

* **Evrensel oyun videosu aracı (2026-10-21):** `tools/game_clip.ps1` herhangi bir Godot projesinin oyun videosunu (devlog / Instagram / Shorts) çeker: Godot film modu (`--write-movie`) ile AVI yazar, ffmpeg ile H.264 MP4'e çevirir (`game_shot.ps1`'in video karşılığı). Koreografi projede `tools/devlog_clip.gd` varsa onunla (`-Clip <ad>`), yoksa `tools/game_clip.gd` yedek betiğiyle (ana sahne `-Seconds` saniye) yapılır; çözünürlük varsayılan 1080x1920 dikey. Film modu çıktı boyutunu pencereden değil projenin temel çözünürlüğünden aldığı için araç geçici bir `override.cfg` yazar ve iş bitince geri alır. Çıktı repo dışına, `Desktop\GitHub\Devlog\<proje>\` altına gider. GrandStrategy3D'de 540x960 deneme klibi doğrulandı.

* **Sistem istemi sadeleştirildi (2026-10-01):** rol cümlesi ("kıdemli ... mimarısın") ve modelin zaten bildiği genel "Modülerlik & SRP" maddesi çıkarıldı; yalnız sistemimize özgü kurallar kaldı (önce varsay, dosya-öncelikli, skill'ler, kanıtla doğrulama, bitirme disiplini). İstem 4,6 bin karakterden 4,3 bine indi. Gemini ile gerileme koşusu temiz (8 adım, hatasız, oyun çalışıyor). `AGENTS.md`'deki tek devasa köprü maddesi kısa alt maddelere bölündü (içerik aynı).

---

## [3.1.0] - 2026-10-01 (Blender köprüsü, yeni skill'ler, çalışma zamanı düzeltmeleri)

Bu sürüm [3.0.1]'deki düzeltmeleri de içerir (3.0.1 ayrıca etiketlenmedi). Özet: Ayarlar → Blender (isteğe bağlı), `godot-animation` / `godot-shaders` / `godot-tilemap-levels` / `godot-blender-assets` skill'leri, `set_runtime_property` düzeltmesi, gerçek editörde duman testi 22/22, `verify.ps1` yeşil (841 doğrulama).

### Demo benchmark bulguları (2026-09-28/29): ajan güvenilirliği ve gözlem araçları
* **Yazma kurtarma:** Yalnız sözdizimi hatası yazımı engeller; derlenmeyen kod (tanımsız sınıf, bağımlılık sırası) diske yazılır ve `WRITTEN_WITH_ERRORS` olarak raporlanır. `write_files` dosya dosya uygulanır (tek bozuk dosya bütün toplu yazımı silmez). Her yazma sonucu `operation_status`, `disk_state`, `verification_status`, `retry_strategy` taşır; reddedilen dosyayı yamamaya kalkan ajana nedeni söylenir; derlenmeyen dosya kalmışken görev bitmez.
* **`audit_runtime_ui`:** Çalışan oyunun metin düğümlerini ölçer: ekran dışı, kutudan geniş, üst üste binen ve arka planda düşük WCAG kontrastlı (<3:1) metin. Ajanın gözle yakalayamadığı arayüz hataları (demolarda görülen kontrastsız etiket, örtüşen kart) düğüm adıyla listelenir. Bitirme kuralına bağlı: ajan bitirmeden önce bir kez çağırır.
* **Claude Code eklentisi (tek satır kurulum):** depo aynı zamanda bir Claude Code pazaryeri (`.claude-plugin/marketplace.json`); eklenti kökü `addons/godot_sidebar_ai` (7 skill + `/godot-connect` komutu; skill'ler tek kaynak, kopya yok). `claude plugin marketplace add halilogia/Godot-AI-Sidebar && claude plugin install godot-ai-sidebar@godot-ai-sidebar`. `/godot-connect` proje ayarından köprü portunu ve token'ı okuyup MCP sunucusunu kaydeder. `claude plugin validate` geçti, yerel pazaryerinden kurulum denendi (8 bileşen, ~836 jeton sürekli maliyet).
* **Araç boşlukları (Claude + MCP FPS testinde bulundu):** ekran görüntüsünde `save_path` proje içi mutlak yolu kabul eder (dışı açık hata verir) ve sonuç `absolute_path` taşır; `inspect_runtime_tree` çok kardeşli düzeyleri 40'ta keser ve türe göre özetler (`omitted_children`, `omitted_by_type`); `audit_runtime_ui` hiç Label bulamazsa nedenini açıklar (`draw_string` ile çizilen HUD ölçülemez, skill artık HUD metni için Label ister); dışarıdan `project.godot`a yazılan ana sahne `play_game` tarafından diskten benimsenir.
* **MCP köprüsü 2026-07-28 seviyesine getirildi (2025-06-18 / 2025-11-25 istemcileri de çalışır):** `server/discover`; istek başına `_meta` sürümü (desteklenmeyen sürüm `-32022`); `Mcp-Method` / `Mcp-Name` / `MCP-Protocol-Version` başlık doğrulaması (uyuşmazlık `400` + `-32020`); her sonuçta `resultType` ve sunucu kimliği; `tools/list` için `ttlMs` + `cacheScope` ve deterministik sıra; her araçta `annotations` (`readOnlyHint`, `destructiveHint`, `idempotentHint`, `openWorldHint`, `title`: istemciler salt okunur araçlar için onay sormaz); sonuçlarda `structuredContent`. Hata düzeltmesi: Godot çıktısındaki ANSI renk dizileri ve denetim karakterleri (`get_output`) JSON'u bozup istemcinin ayrıştırmasını kırıyordu; artık temizleniyor. Yeni araçlar (`audit_runtime_ui`, `diagnose_physics`, `set_runtime_property`) ve talimat metni köprüde.
* **`set_runtime_property`:** Çalışan oyunda bir özelliği ya da script değişkenini ayarlar (proje dosyası değişmez; eski ve yeni değer döner). "Skoru 99 yap, kazanma ekranı çıkıyor mu?" gibi kilit durumları saniyeler içinde denemek için; benchmark'ta platformer ajanı aynı duruma yürüyerek varmaya çalışırken zaman aşımına düşmüştü. Sonuç enjeksiyon olarak işaretlenir.
* **`diagnose_physics`:** Çalışan oyunda çarpışma / tetikleyici hatalarını ölçer (layer-mask uyuşmazlığı, devre dışı ya da eksik shape, kapalı monitoring, hiçbir cisimle eşleşmeyen Area). Benchmark'ta ajanın dakikalarca aradığı "Area layer 1'i dinliyor, oyuncu layer 2'de" hatasını tek çağrıda bulur.
* **Bitirme disiplini:** Sistem istemi ve runtime-verification skill'i: çalışan çekirdek oyunda dur, istenmemiş özellik ekleme; 120. adımda tek seferlik "bitir" uyarısı. `manage_project_settings` `1280.0` gibi tam sayı değerini tam sayı ayarına kabul eder. Sentetik tıklamalar `get_local_mouse_position()` ile okunan konumu da günceller.
* **Yeni araçlar:** `file_info` (dosya diskte mi), `find_files` (ad / yol kalıbıyla arama), `search_code` (içerik araması), `wait_for_runtime` (oyunun içinde koşul bekleme; `timeout_ms` 0 anlık doğrulama), `get_runtime_performance` (FPS, kare süresi, düğüm / yetim düğüm büyümesi), `trace_runtime_signals` (sinyal olayları), `get_output` (editör ve oyunun Output çıktısı; sırlar maskelenir). `send_input` artık `steps` (dizi), `actions` (aynı anda birden çok action) ve `drag` destekliyor.
* **Oyun donmaları giderildi:** Ajanın oyununda betik hatası oyunu hata ayıklayıcıda durduruyordu (`send_input` / `wait_for_runtime` zaman aşımı). `play_game` artık hata molalarını yoksaydırır; beklemeler gerçek saatle yapılır (`Engine.time_scale = 0` engellemez). Oyun çalışırken günlük dosyası kilitli olduğundan `get_runtime_errors` "temiz" görünüyordu: hatalar artık oyunun kendi hata dinleyicisinden alınır ve `send_input` sonucunda `new_runtime_errors` olarak görünür.
* **Çoklu sağlayıcı profilleri, kullanıcı düzeyinde:** 9Router, OpenRouter, OpenCode Zen, Ollama vb. yan yana kaydedilir (`%APPDATA%\Godot\godot_ai_sidebar\providers.json`, bütün projelerde aynı liste); model çubuğunda sağlayıcı seçici; profil şablonları. Adres ve anahtar yalnız Ayarlar'daki profil formundan değişir.
* **Düzeltme: HTTPS sağlayıcılar hiç çalışmıyordu:** Ağ katmanı `https://` adresine TLS olmadan bağlanıyordu ("400 plain HTTP request was sent to HTTPS port"); yalnız yerel `http://` uçları çalışıyordu. Artık TLS ile bağlanır.
* **Sağlayıcı dayanıklılığı:** 5xx / 429 / ağ hataları ve akışa gömülü upstream hataları 5, 15, 30, 60, 120 sn beklemeyle yeniden denenir; boş yanıt geçici hata sayılır; modelin araç adına karıştırdığı kendi biçimi (`<tool_call>…`) temizlenir; HTML kaçışlı işaretler (`&gt;=`) ve metin olarak gelen sayılar `wait_for_runtime`'da anlaşılır.
* **`validate_project` proje ayarlarını da denetler:** Var olmayan bir dosyayı gösteren autoload ya da ana sahne kaydı hata sayılır.
* **Bağlam:** Eski araç sonuçları ve eski `write_files` içerikleri modele gönderilen geçmişten atılır (istek boyutu 606 KB'tan 100 KB civarına), ekran görüntüsü base64'ü modele gitmez.
* **Yeni skill'ler:** `godot-visual-polish` (kompozisyon, arayüz teması, ışık, vuruş efekti, tür notları; kod örnekleri çalıştırılarak doğrulandı); `godot-runtime-verification` yeni araçlara göre güncellendi.
* **Geliştirici araçları:** `tools/demo_queue.ps1 -Loop -Provider … -Model …` (otomatik demo döngüsü, kota / kesintide bekleyip yeniden dener), `tools/demo_bench.ps1`, `tools/demo_score.ps1` (`demos/SCORES.md`), `tools/game_shot.gd`, `tools/capture_window.ps1`, gerçek editör senaryoları I1–I9 (`tools/editor_smoke.ps1`).

### Eklenenler
* **`godot-animation` ve `godot-shaders` skill'leri:** hareket için Tween / AnimationPlayer / AnimationTree seçimi (AnimationPlayer klipleri `.tscn` içine yazılır; biçim gerçek sahneden alındı, çalışırken doğrulandı: anahtar değeri, çağrı izi, durum makinesi, Tween) ve shader'lar için doğrulanmış tarifler (vuruş parlaması, gürültüyle erime, toon + kenar ışığı, su dalgası; gerçek render ile derlendi). İkisi de 'çalıştır, `get_output` ve ekran görüntüsüne bak' ile biter. Ayrı araç eklenmedi: dosya-öncelikli ilke.
* **`godot-tilemap-levels` skill'i (Faz 7 'TileMap & Seviye'):** `TileMapLayer` ile 2D seviye: sanat dosyası olmadan koddan çizilen TileSet (duvar çarpışmasıyla), rastgele yürüyüşle mağara / zindan üretimi, zemin hücrelerinde doğma, kamera sınırları, `AStarGrid2D`; örnekler Godot 4.7'de çalıştırılarak doğrulandı (kaydedilen sahnenin çizili görüntüyü base64 gömdüğü uyarısıyla).
* Uyarı tabanı (`tools/typecheck_baseline.json`) gerçek sayılara indirildi (yalnız düşüş).
* **Blender köprüsü (Ayarlar → Blender):** Sidebar'ın kendi ajanı artık 3B modelleri, propları, karakterleri ve animasyonları koddan değil Blender'da (Blender Copilot ile) yapabiliyor. Ayarlar → Blender'da adres ve token girilip açılınca iki araç görünür: `blender_tools` (Blender'ın araç listesi / bir aracın şeması) ve `blender_call` (bir Blender aracını çalıştırır); `export_gltf` sonucundaki `.glb` `res://assets/blender/` altına kopyalanır (`godot_path`). Köprü kapalıyken araçlar ve istemci hiç görünmez. Yerleşik `godot-blender-assets` skill'i süreci anlatır. Yalnız yerel adres kabul edilir. Testler: `tests/test_blender_bridge.gd`; gerçek Blender'la uçtan uca deneme (44 araç, hata yolları) ve demo koşusu yapıldı. `tools/demo_bench.ps1` için `-BlenderUrl` / `-BlenderToken` eklendi.
* **`get_godot_class_info` aracı:** Ajan bir Godot sınıfının yöntem, özellik, sinyal ya da sabitinden emin değilse uydurmak yerine çalışan motorun gerçek API'sine bakıyor (kurulu sürüm, ör. 4.7.2). Sistem istemi ve köprü talimatı bunu söylüyor. İnternet gerekmez.
* **Plan yalnız istenince (`/plan`):** Ajan artık her "oyuncu / harita / sistem" isteğinde plan ekranı açmıyor, doğrudan işe başlıyor. Önce plan istediğin işte `/plan istek` yaz; her istekte plan istersen Ayarlar → Genel → Planlama → "Her istekte önce plan yap". Önceden plan kararı kelime listesiyle veriliyordu ve oyun isteklerinin çoğu plana düşüyordu.
* **Buraya geri dön:** Kendi mesaj balonundaki geri al düğmesi sohbeti o mesajdan önceki haline döndürür: ajanın o mesajdan sonra yaptığı dosya değişiklikleri geri alınır, sonraki mesajlar silinir ve mesaj düzenlemen için giriş kutusuna döner. Onay penceresi kaç dosya değişikliğinin geri alınacağını söyler. Sahnedeki düğüm değişiklikleri buna dahil değil (Ctrl+Z).

### Eylem / Plan modu (yayınlanmadı)
* **Bildirimler:** Başka bir penceredeyken ajan soru sorunca, onay / plan onayı beklerken ya da işi bitince (veya hatayla durunca) görev çubuğundaki Godot simgesi yanıp söner. Editöre bakarken uyarmaz. Ayarlar → Genel → Bildirimler ile kapatılır.
* **Bildirim sesi:** İsteğe bağlı kısa bir "ding" (Ayarlar → Genel → Bildirim sesi; varsayılan kapalı).
* **`sync-example.bat` hep canlı bağlantı kuruyor:** Proje bir kez seçilince eklenti repo her değiştiğinde kendiliğinden güncel kalıyor; bir defalık kopya için `-Copy`.
* **Sabit adım sınırı kaldırıldı:** Ajan bir istekte "en fazla 20 işlem" ile kesilmiyor; büyük işi bitene kadar sürdürüyor. Bozuk döngüleri tekrar, hata düzeltme ve boş yanıt korumaları ile Durdur düğmesi kesiyor. Ayarlar'daki "Bir istekte en fazla işlem" alanı kalktı, eski değer ayar dosyasından temizleniyor. Adım göstergesi yalnız "Adım 3".
* **Model çubuğunda Eylem / Plan düğmesi:** Eylem (varsayılan) = ajan büyük işi kendi içinde aşamalara bölüp (veri → scriptler → sahneler → UI → doğrulama) doğrudan yapar, plan onayı için durmaz. Plan = önce inceler, görünür plan sunar, onayını bekler. `/plan` tek istek için Plan. Ayarlar → Genel → Planlama ile aynı ayar.
* **Soru politikası:** Ajan yalnız eksik bilgi sonucu ciddi değiştiriyorsa, varsayım güvenli değilse ve yanlış seçim pahalıysa soruyor; sabit bir soru sınırı yok. Yalnız arada hiç iş yapmadan üst üste üçüncü kez soru sorarsa engelleniyor ("varsayımını söyle ve devam et"). Tam Otomatik modda da gerekirse soru sorabiliyor.

### Düzeltmeler (yayınlanmadı)
* **`set_runtime_property` vektörü metin olarak kabul ediyor:** `"(776, 176)"`, `"Vector2(776, 176)"`, `[776, 176]`, `{x, y}` ve renk için `"1, 0.5, 0.25"` çalışır; `position.x` bileşenine `"776"` metni de verilebilir. Önce yalnız gerçek sayı kabul ediliyordu, tile-cave demosunda model aracın kendi açıklamasına uyup yedi denemeyi boşa harcadı (`tests/test_ui_audit.gd` S1b).
* **Derleme hatası gerçek satırı söylüyor:** `write_files` ve `create_or_update_script` bir betiği derleyemeyince modele yalnız "Derleme kodu: 43" dönüyordu; model 43'ü satır numarası sanıp uzun uzun satır sayıyordu. Artık gerçek satır ve mesaj dönüyor (ör. `line 4: Cannot assign a value of type String…`).
* **Plan aracı yalnız istenince:** Model normal isteklerde plan aracını görmüyor; plan yalnız `/plan` ya da planlama açıkken.
* Düşünce kartındaki kısaltma notu anlaşılır ve iki dilli ("düşünce çok uzun, burada kısaltıldı; hata değil").

### Değişenler
* **Daha az soru, daha çok iş:** Ajan artık açık yazılmış bir istekte (ör. "HOI4 tarzı arayüz yap") netleştirme sorusu sormuyor; en yakın yorumu seçip varsayımını tek cümleyle söyleyerek başlıyor. Soru yalnız iki yorum birbirini dışlıyor ve istekte hiçbir ipucu yoksa. Önceden her mesajla giden kural "harita / sistem" gibi isteklerde soru sormayı zorunlu kılıyordu.

## [3.0.1] - 2026-09-27 (Düzeltme: sağlayıcı değişince donma, /goal tamamlanma kontrolü, bağlam sıkıştırması)

### Değişenler
* **Varsayılan sağlayıcı OpenAI uyumlu:** Yeni kurulumda Antigravity CLI yerine OpenAI uyumlu sağlayıcı (9Router adresi) seçili geliyor; `agy` kurulu olmayan kullanıcı ilk açılışta hata görmüyor. Mevcut ayarlar değişmez.

### Düzeltmeler
* **Uzun cevap paneli taşırmıyor:** Netleştirme sorusuna uzun bir seçenekle cevap verilince "Yanıtlandı: …" satırı sarılmıyor, paneli sağa taşırıp daraltılamaz hale getiriyordu. Artık sarılıyor.
* **Sağlayıcı değiştirince editör donmuyor:** Antigravity CLI yanıt vermeden beklerken (ör. Google girişini beklerken) Ayarlar'dan sağlayıcı değiştirilince editör kalıcı olarak donuyordu. Süreç artık önce (alt süreçleriyle) kapatılıyor, sonra bağlantısı; kapanış anında bitiyor.
* **Sağlayıcı değişince model listesi hemen güncelleniyor:** Kaydedince eski sağlayıcının modelleri hemen kalkıyor ve "Modeller çekiliyor" görünüyor. Liste alınamazsa hata üstteki rozette görünüyor (önceden sessizce eski liste kalıyordu). Seçili model yeni listede yoksa ilk model seçiliyor; önceden seçici başka, istek başka modeli kullanabiliyordu.
* **`/goal` hatayla biten turda "tamamlandı" saymıyor:** Ajan "tamamlandı" dese bile tur hatayla bittiyse hedef başarılı sayılmıyor; bir sonraki tur doğruluyor.
* **Bağlam sıkıştırması kullanıcının şartlarını silmiyor:** Uzun görevlerde eski adımlar özetlenirken kullanıcının istekleri ve şartları ("save JSON olsun", "UI mavi olmasın") özette aynen kalıyor; önceden tek bir genel cümleye iniyordu.

## [3.0.0] - 2026-09-27 (Dış ajan köprüsü, skill ve kurallar, /goal, yeni arayüz, hata bildirme, bağlam bütçesi, validate_project)

* **MCP sınırları ayrıştırıldı:** HTTP transport, MCP/JSON-RPC protokolü ve Godot araç politikası artık ayrı modüllerdir. Yeni `ExternalAgentGateway` Godot kabiliyetlerine tek giriş noktasıdır; `/mcp` lifecycle facade üzerinden yönetilir. İstemci davranışı ve mevcut güvenlik kontrolleri korunmuştur.

### Değişenler
* **Ayarlar penceresi yeniden tasarlandı:** Bütün sayfalar aynı kart, yazı ve düğme düzenini kullanıyor; yazı boyu editörün yazı boyuna göre ölçekleniyor, pencere daha geniş ve ekrana sığacak şekilde açılıyor. Sol menüde yalnız seçili sayfa vurgulu görünüyor (önceden üzerine gelinen öğe de seçili gibi duruyordu). Önceden İngilizce arayüzde de Türkçe kalan kart başlıkları artık çevriliyor.
* **Etkinlik satırları iki dilde:** Araç başlıkları ("Script okundu: …", "Oyun başlatıldı"), çalışıyor / doğrulanıyor satırları, "Seçilen: …", geri alma sonucu, "Runtime hatası yok" ve görsel ekli boş istemin varsayılan metni artık seçili dilde; önceden İngilizce ya da yalnız Türkçeydi. Runtime kartının renkleri temadan geliyor (açık temada da okunur).
* **Bağlam bütçesi:** Giriş kutusunun üstünde bağlamın ne kadar dolduğu görünüyor (`3.4k / 1.0M`, ince çubuk) ve oturumda giden, önbellekten gelen ve alınan token'lar. Sayılar tahmin değil, sağlayıcının kendi bildirdiği değerler (OpenAI uyumlu uç noktalarda Ayarlar → Sağlayıcı → Gelişmiş → Token kullanımını iste; Antigravity CLI kendiliğinden bildirir). Modelin bağlam penceresi sağlayıcının model listesinden gelir ya da Ayarlar → Model & Parametreler'den girilir. Bağlam %80'i geçince eski adımlar bir sonraki istekten önce özetlenir, %95'te uyarı çıkar. Sıkıştırma artık bir araç sonucunu kendi çağrısından ayırmıyor.
* **Hata bildirme:** Yardım penceresinde, Ayarlar → Genel'de ve `/bug` komutuyla "Hata bildir". Ne olduğunu yazıp rapora neyin gireceğini seçersiniz (sohbet ve görev kaydı, panelin ekran görüntüsü, oyun logunun son satırları); eklenti bilgisayarınızda tek bir zip hazırlar ve issue metnini panoya kopyalar. Klasörü açma ve GitHub'da yeni issue sayfasını açma düğmeleri var; hiçbir şey kendiliğinden gönderilmez. API anahtarı ve token'lar rapora yazılmaz.
* **Ayarlar daha anlaşılır:** Açıklamalar teknik terimsiz, ne işe yaradığını ve ne zaman dokunulacağını söyleyecek şekilde yeniden yazıldı (iki dilde). Kurallar sayfasındaki token çubuğu yenilendi: yuvarlak uçlu, aralıklı bölümler; her katman için renk noktası, ad ve sağa hizalı değer; başlıkta toplam.
* **`validate_project` aracı:** Bütün projeyi gerçek bağlamında derler (`class_name`, `preload`, tipler) ve sahne / kaynak bağımlılıklarını denetler; her hatayı dosya, satır ve mesajla verir. Sidebar ajanı (terminali yok) ve MCP ile bağlanan dış ajanlar için; `validate_script` tek dosyalık hızlı denetim olarak kalır. Editör önbelleğine dokunmaz, betik çalıştırmaz.
* **Sağlayıcı ve bağlantı hataları iki dilde:** "Antigravity CLI başlatılamadı", "Modeller çekilemedi", "Yetkilendirme hatası (HTTP 401)", "Model boş yanıt döndürdü", "Seçili model görsel desteğine sahip değil" gibi hata kartı metinleri ve görev listesindeki adım hatası artık seçili dilde; önceden İngilizce arayüzde de Türkçe kalıyordu.
* **Ajan durum ve hata metinleri iki dilde, kararlar koda bağlı:** "Maksimum ajan adım limitine ulaşıldı", "Araç çalıştırılıyor: …", "Kullanıcı onayı bekleniyor" gibi ajan metinleri İngilizce arayüzde artık İngilizce. Durdurulan bir görevin "devam" ile sürdürülüp sürdürülemeyeceği ve adım sınırı gösterimi önceden bu metinlerde kelime aranarak kararlaştırılıyordu; artık ajanın verdiği durma koduna bakıyor (eski kayıtlı oturumlar için eski kontrol yedek).
* **Ayar dosyası güvenliği:** `config.json` artık güvenli yazılıyor (yarım dosya kalmaz) ve her kayıttan önce son sağlam hali `config.json.bak`'a yedekleniyor. Dosya kaybolursa ya da bozulursa ayarlar yedekten kendiliğinden geri geliyor ve panel bunu söylüyor (bozuk dosya `config.json.corrupt` olarak saklanıyor). Dosyada biçim sürümü var; eski sürümün ayarları yeni biçime taşınıyor. Önceden dosya kaybolunca bütün ayarlar sessizce varsayılana dönüyordu.
* **Canlı hareket:** Ajan çalışırken üstteki durum rozeti yavaşça nabız atıyor; etkinlik, düşünme, görev listesi, runtime ve özet bölümleri açılıp kapanırken yumuşakça belirip soluyor. Ayarlar → Genel → Arayüz animasyonları ile kapatılabilir.
* **Gerçek editörde duman testi:** `tools/editor_smoke.ps1` editörü açıp panelin yüklendiğini, Ayarlar ve Yardım'ın açıldığını denetler, panelin editördeki gerçek görüntülerini kaydeder ve editörü kapatır; kişisel ayar dosyası ve `project.godot` önceki haline döner.
* **Arayüz görüntü arşivi ve karşılaştırma:** `tools/ui_snapshot.ps1` her sürümün arayüz görüntülerini `ui_snapshots/<commit>/` altına kaydeder (Türkçe, İngilizce, açık tema), `-Compare` iki arşivi karşılaştırıp değişen ekranları yan yana ve farklı bölgeyi işaretli verir. Görüntü araçları artık animasyonları kapalı çeker, böylece aynı kod aynı görüntüyü verir.
* **Editörün ekran görüntüsü görüntü olarak:** `take_editor_screenshot` artık görüntünün kendisini döndürüyor (sidebar ajanı ve MCP ile bağlanan dış ajanlar editörü gerçekten görebiliyor) ve `region: "sidebar"` ile yalnız AI panelini kırpabiliyor; dosyanın mutlak yolu da sonuçta.
* **Klavye ve okunabilirlik:** Kartlardaki eylem düğmeleri (onay, plan, soru seçenekleri, tekrar dene, geri al, kuyruk, geçmiş, Ayarlar) Tab ile gezilip Enter / Boşluk ile kullanılabiliyor ve odakta görünür bir halka çiziliyor. Koyu temada Gönder / Durdur gibi dolgulu düğmelerin zemini biraz koyulaştı; beyaz yazı artık okunabilirlik eşiğini (WCAG AA) geçiyor.
* **Açık editör teması desteği:** Panel ve pencereler editörün açık / koyu temasını izliyor (Ayarlar → Arayüz → Tema → Temel renk); tema değişince panel kendiliğinden yeniden boyanıyor. Önceden panel her zaman koyuydu.
* **Arayüzün tamamı temada:** Başlık, model çubuğu, giriş alanı, mesaj balonları, etkinlik listesi, düşünme kartları, görev listesi, geçmiş paneli, kuyruk ve ek önizlemesi de tema varyasyonlarından çiziliyor; editörde yazı tipleri ve ikonlar editör temasıyla aynı.
* **Onay kartı yeniden tasarlandı:** Gönder düğmesine benzeyen mavi dolgulu Onayla kalktı. Kart riskin rengini taşıyor (yazma kehribar, silme kırmızı; soldaki vurgu şeridi ve ikon çipi), başlıkta risk rozeti (Yazma / Silme / Kalıcı), gövdede işlem fiili ve seçilip kopyalanabilen eş genişlikli yol ya da kural kutusu, altında sonucun ne olacağı ("Dosya diskten silinir; bu işlem geri alınamaz."). Onayla tonlu ve sağa yaslı (silmede "Sil"), Reddet sade, Farkı gör bağlantı. Sonuçlanan kart sadeleşir.
* **Arayüz tek bir tasarım sistemine geçti:** Sohbet kartları (onay, soru, plan, değişiklik, hata, runtime, özet, karşılama), Ayarlar, Skills ve fark penceresi aynı temadan (adlı tip varyasyonları) stil alıyor; kart tonu içeriğin anlamını gösteriyor (soru ve onay kehribar, hata kırmızı, plan mavi), birincil eylem vurgulu düğme. Yazı, boşluk ve ikonlar editörün ölçeğiyle büyüyor (yüksek DPI ekranda küçük kalmıyor). Kartlarda hafif gölge; yeni kartlar ve Ayarlar sayfaları kısa bir geçişle beliriyor (Ayarlar → Genel → Arayüz animasyonları ile kapatılabilir). "Dil & Onaylar" sayfası "Genel" oldu ve Görünüm kartı eklendi.
* **Durum rozeti ve onay kartı dili:** Üstteki durum rozeti ("Ready", "Thinking…", "Waiting Approval", "Step 3 / 20", "Refreshing…" …) ve onay kartındaki işlem açıklaması ("Delete file: …") Türkçe arayüzde İngilizce kalıyordu; artık seçili dilde. i18n testi durum rozetine yazılan sabit metni de yakalıyor. Panel açılırken rozet de artık seçili dilde başlıyor.
* **Çevrilmemiş metinler:** Plan kartının durum satırları, fark penceresinin başlığı ve düğmeleri, dışa aktarma penceresi ve görev listesi başlığı artık seçili dilde.
* **Kural dosyalarını açma dosya gezgininde:** Kurallar sayfasındaki "Klasörde göster" ve "Proje / Global kural klasörünü aç" düğmeleri dosyayı bir uygulamada açmak yerine dosya gezgininde seçili olarak gösteriyor (dosya yoksa önce oluşturuluyor).
* **Arayüz kalitesi standardı:** Renk ve yazı boyları tema belirteçlerinden geliyor; yeni kodda sabit piksel yazı boyu ve tema dışı renk kullanımı testle engelleniyor. `tools/ui_shots.gd` Ayarlar penceresini iki dilde, geniş ve dar pencerede görüntüleyip PNG kaydediyor. Dar pencerede kaydırma çubuğunun kartların üstüne binmesi ve uzun seçenekli açılır listelerin (onay modu) pencereyi ekranın dışına itmesi düzeltildi.
* **Sistem istemi Kurallar sayfasında:** Ayrı "Sistem Promptu" sayfası kalktı. Kurallar sayfası modelin her turda aldığı katmanları birlikte gösteriyor: bağlam yükü (token), yerleşik kurallar (sistem istemi: düzenleyici, "Güncel varsayılan" / "Özelleştirilmiş" rozeti, boyut, varsayılanı geri yükle), global ve proje kural dosyaları, kural ekleme. Skill'ler ve Dış Ajan (MCP) kendi sayfalarında; "Görünüm & Dil" sayfasının adı içeriğine uygun olarak "Dil & Onaylar" oldu.

### Düzeltilenler
* **`validate_script` derleme hatalarını başarı gibi döndürüyordu:** Dosyanın kendi yolu artık doğrulayıcıya aktarılıyor; hata sonucu MCP araç başarısızlığı olarak dönüyor ve eksik `file_path` açıkça reddediliyor. Sonuç, editör bağlamındaki bellek içi derlemenin kapsamını ayrıca belirtiyor.
* **Dış ajan yazarken sidebar ajanının "yaptım" demesi:** Dış ajan sahneyi değiştirirken sidebar ajanı "biraz sonra tekrar dene" mesajı alıyor, bekleyemediği için tekrar deniyor ve sonunda değişikliği yapmış gibi rapor ediyordu. Artık değişikliğin yapılmadığını, tekrar denememesini ve durumu size söylemesini net olarak alıyor.
* **Oyunu ikinci kez çalıştırınca runtime araçlarının çalışmayı bırakması:** İlk durdurmadan sonra çalışan oyunun ekran görüntüsü ve canlı sahne ağacı okunamıyordu ("debugger bağlı değil"); editör aynı hata ayıklama oturumunu yeniden kullanıyor, eklenti ise onu ilk durdurmada unutuyordu.
* **Çalışan oyunun log'unun (print'ler ve başlangıç hataları) görülmemesi:** Oyun her açılışta yeni bir log dosyası başlatıyor; eklenti eski dosyanın uzunluğundan okumaya devam ettiği için yeni dosyanın başını kaçırıyordu. Başlangıçtaki hatalar da gözden kaçabiliyordu.

### Eklenenler
* **Kullanım kılavuzu ve Yardım:** `docs/USER_GUIDE.md` (Türkçe) ve `docs/USER_GUIDE.en.md` (İngilizce) adım adım kılavuz: kurulum, sağlayıcı, panel, kartlar, onay modları, bütün slash komutları, `@` bahsetmeleri, klavye, hedef modu, kurallar, skill'ler, MCP köprüsü, Ayarlar ve sorun giderme. Panel başlığındaki yeni **Yardım** düğmesi aynı özeti gösterir; komut listesi eklentiden üretildiği için her zaman güncel. Komut açıklamaları (öneri listesi, `/help`) artık seçili dilde.
* **Hedef modu (`/goal`):** `/goal hedef` ile ajan, hedef kanıtla tamamlanana kadar tur tur çalışır. Her turun sonunda `report_goal` ile durumu bildirir (tamamlandı + kanıt / sürüyor + sıradaki adım / engellendi + neden); kanıtsız "tamamlandı" kabul edilmez. Engel bildirirse, tur sınırı dolarsa ya da durdurursanız sonuç sohbete yazılır. Giriş alanının üstündeki şerit hedefi, tur sayacını ve Durdur düğmesini gösterir; `/goal` durumu gösterir, `/goal stop` durdurur. Tur sınırı Ayarlar → Model & Parametreler → Hedef modu. Tur olayları sohbet dışa aktarımında görünür.
* **Headless ve CI doğrulama skill'i:** `godot-headless-ci`, projeye özgü import, derleme, test ve CI yönergelerini bulup kanıta dayalı sonuç raporlamayı tarif ediyor; özel testlerde yarıda kalan kontrolleri, PowerShell'da boş çıktı yakalamayı ve Godot log yönlendirmesini ele alıyor.
* **`sync_project` değişiklik özeti:** Sonuç artık bildirilen dosya yolları/sayısı ile yeniden yüklenen açık sahneleri ve süreyi gösteriyor; per-file import başarısı iddiasında bulunmuyor.

### Değiştirilenler
* **Doğrulama talimatlarının sınırı:** Yerleşik geliştirme/runtime skill'leri, sidebar sistem istemi ve MCP yönergeleri araç şemasını önce okumayı ve `validate_script` sonucunu headless/runtime kanıtı yerine koymamayı söylüyor.

* **`class_name` içeren geçerli script'lerin doğrulamada "hata 43" alması:** Script kontrolü, kendi dosyasına kayıtlı sınıf adını "global sınıfı gölgeliyor" diye reddediyordu; oyun bu script'lerle sorunsuz çalışsa da hem sidebar ajanının dosya yazımı hem `validate_script` bunları hatalı sayıyordu.
### Eklenenler
* **Sistem istemi güncellendi (yerleşik kural katmanı):** Varsayılan istem artık kuralları ve skill'leri (katman sırası, `activate_skill`, `add_rule` yalnız kullanıcı isteyince) ve kanıtla doğrulamayı (hata kontrolü, ekran görüntüsü, canlı düğüm / `script_vars`, `send_input`) anlatıyor; sidebar ajanında olmayan `sync_project` ve terminal gerektiren "headless doğrulamayı çalıştır" talimatları düzeltildi. Özelleştirmeler sayfası sistem istemini "Yerleşik" katman olarak ve token kullanımında gösterir; kayıtlı isteminiz güncel varsayılandan farklıysa bunu söyler (yeni sürüm için Sistem Promptu → Varsayılan Promptu Geri Yükle).
* **Kurallar: global / proje ayrımı, `/learn`, `@rules`, Özelleştirmeler sayfası:** Global kurallar (`~/.agents/AGENTS.md`, `~/.agents/rules/`) bütün projelerinizde, proje kuralları (`AGENTS.md`, `GEMINI.md`, `.agents/AGENTS.md`, `.agents/rules/`) yalnız o oyunda geçerlidir; Antigravity'nin `/learn` ile yazdığı kurallar da okunur. `/learn kural` bir kuralı kalıcı olarak kaydeder (argümansız `/learn` konuşmadaki düzeltmelerden kural önerir; `--global` bütün projeler için), kaydetmeden önce onay ister. Mesajda `@rules` kuralları o istekte öne çıkarır, `@skill:ad` bir skill'i çağırır. Ayarlar → **Özelleştirmeler** hangi kural dosyalarının yüklendiğini, kuralların / skill'lerin / araçların modele eklediği yaklaşık token yükünü gösterir; buradan kural ekleyip dosyaları açabilir, skill'leri yönetebilirsiniz.
* **Ayarlar'da Skill'ler ve Dış Ajan (MCP) sayfaları:** Skill yönetimi ve MCP köprüsü artık Ayarlar penceresinden de yönetilir: skill'leri aç / kapa, yeni skill, içe aktar, sil; köprüyü aç / kapat, durumunu ve adresini gör, Claude Code bağlantı komutunu tek tıkla kopyala. `/mcp` ve başlıktaki Skills düğmesi kısayol olarak kalır. Daha önce yalnız `config.json`'dan değişebilen ayarlar da Ayarlar'a geldi: köprü portu, yanıt akışı, modelin görüntü desteği (otomatik / var / yok) ve "silmeden önce sor" / "üzerine yazmadan önce sor" onayları. Hiçbir kodun okumadığı `auto_safe_edits` ayarı kaldırıldı.
* **Skill'ler (v3.1, Agent Skills standardı):** Başlıktaki **Skills** düğmesiyle skill'leri görebilir, açıp kapatabilir, yenisini oluşturabilir, başka bir yerden klasör içe aktarabilir ve silebilirsiniz. Ajan açık skill'lerin adını ve açıklamasını görür, görev uyduğunda ilgili skill'in talimatlarını kendisi yükler; `/skill ad istek` ile siz de başlatabilirsiniz. Eklentiyle beş yerleşik Godot skill'i gelir (özellik geliştirme, sahne yazımı, hata ayıklama ve onarım, runtime doğrulama, refactor). Skill'ler standart `SKILL.md` klasörleridir: `~/.agents/skills` (kullanıcı) ve projede `.agents/skills` / `.claude/skills` taranır; aynı skill'ler Claude Code, Cursor, Codex gibi araçlarda da çalışır. Proje skill'leri depodan geldiği için siz açana kadar kapalıdır.
* **Çalışan oyuna tuş, input action ve tıklama gönderme (`send_input`):** Ajan (sidebar ya da köprüye bağlı dış ajan) oyuna tuş basabilir, Input Map'teki bir action'ı tetikleyebilir ya da bir düğüme (buton, il, birim) veya ekranın bir noktasına tıklayabilir; sonra etkisini ekran görüntüsü ya da düğüm durumuyla doğrular. Tıklama ve tuş gerektiren testler artık elle yapılmak zorunda değil. Yalnız editörden başlatılmış oyuna gider, proje dosyalarına dokunmaz.
* **Çalışan oyunda script değişkenlerini okuma:** `inspect_runtime_node` artık düğümün script değişkenlerini de (`@export` dahil) döndürür: sayılar, metinler, diziler, sözlükler; düğüm referansları yol, kaynaklar dosya yolu olarak. Ajan oyun durumunu (ör. bir ilin sahibi, hazine) doğrudan okuyabilir; durumu düğüm adlarına yazma gibi geçici çözümlere gerek kalmaz.
* **Araç açıklamaları tek dilde (İngilizce):** Modelin gördüğü araç ve parametre açıklamaları Türkçe / İngilizce karışıktı; hepsi İngilizce ve tutarlı oldu (sidebar ajanı ve köprü aynı açıklamaları kullanır). Kullanıcının gördüğü arayüz metinleri değişmedi.
* **Proje kuralları (`AGENTS.md`):** Oyun projesinin kökünde `AGENTS.md` varsa ajan her görevde onu okur ve kurallarına uyar. Aynı dosyayı Codex, Cursor, Copilot gibi araçlar kendileri okur; köprüye bağlanan ajana da okuması söylenir.
* **Dış ajan köprüsü (MCP, v3.0 ilk sürüm):** Claude Code gibi ajanlar artık açık Godot editörünü kullanabilir. Sidebar'da `/mcp on` yazın; Claude Code bağlantı komutu panoya kopyalanır, oyun projenizin klasöründe terminale yapıştırın. Ajan sahne ağacını ve düğümleri okuyabilir, scriptleri doğrulayabilir, dosya yazdıktan sonra editöre taratabilir (`sync_project`), oyunu başlatıp durdurabilir, runtime hatalarını ve canlı ağacı görebilir, ekran görüntüsü alabilir. Köprü yalnız bu bilgisayardan erişilebilir (127.0.0.1 + gizli token) ve eklentinin güvenlik politikalarından geçer; sahne / dosya değiştiren araçlar bu sürümde dışarı açık değildir. Kapatmak için `/mcp off`.
* **Dış ajan sahne değişiklikleri (v3.0.1):** Köprü açıkken dış ajan açık sahneye düğüm ekleyebilir, özellik değiştirebilir, sahne örnekleyebilir, script bağlayabilir ve sahneyi kaydedebilir; her değişiklik Ctrl+Z ile geri alınır. Ajan her değişiklikte hangi sahneyi değiştirdiğini belirtmek zorundadır; editörde başka bir sahne açıksa değişiklik yapılmaz. (Kısa süre var olan ayrı `/mcp write off | ask | auto` modu ve onay kartı kaldırıldı: izin `/mcp on` ile verilir, onay dış ajanın kendi izin sisteminde kalır.)
* **Dış ajana dosya-öncelikli çalışma kuralı:** Köprü, bağlanan ajana sahneleri ve scriptleri dosya olarak yazmasını, tek tek düğüm araçlarını yalnız açık sahnedeki küçük düzenlemeler için kullanmasını söyler. `sync_project`, ajanın yazdığı ve editörde açık olan sahneyi diskten yeniden yükler; böylece sonraki kayıt ajanın dosyasını eski kopyayla ezmez.
* **Grand strateji benchmark'ı (v3.2 altyapı):** `benchmarks/grand-strategy-slice/` tek istemlik bir grand strateji dikey kesiti, kanıt türüyle kabul kriterleri ve boş benchmark projesi kuran bir script içerir. (Kısa süre `integrations/claude-code/skills/` altında duran Claude Code'a özgü skill paketi kaldırıldı; skill'ler eklentinin kendi özelliği olarak tasarlanacak.)
* **Tek aktif yazıcı:** Sidebar ajanı ile dış ajan aynı anda sahne / dosya değiştiremez; sonra gelen taraf "başka bir ajan yazıyor" hatası alır. Okuma, oyunu çalıştırma ve ekran görüntüsü etkilenmez.

---

## [2.8.0] - 2026-09-26 (Refactor Faz 1–5: ChatDock / AgentRunner bölünmesi, test ve tip denetimi altyapısı, i18n, düzeltmeler)

### Yeniden yapılanma (davranış değişmeden)
* `ui/docks/chat_dock.gd` 2349 satırdan ~600 satıra indi; sorumluluklar ayrı birimlere taşındı: `ChatDockTheme`, `ToolPresentation`, `PlanChecklistTracker`, `MessageQueuePanel`, `InputComposer`, `ChatExportActions`, `ChatSessionStore`, `SessionReplayRenderer`, `AgentStreamPresenter`, `AgentActivityPresenter`, `AgentInteractionPresenter`, `ModelBarController`, `TaskController`. Plan ve kararlar: `docs/REFACTOR_PLAN.md`.
* Daha önce testsiz olan alanlar teste bağlandı: AgentRunner ↔ dock sinyal bağlantıları, gönder / kuyruk / durdur / devam et hattı, model çubuğu.
* Provider ve `NetworkManager` artık arayüz tarafından değil, `plugin.gd`'nin kurduğu `AgentHost` (`core/agent/agent_host.gd`) tarafından oluşturuluyor; ChatDock bu birimi enjekte olarak alıyor. Provider seçimi, ayar kaydında provider değişimi, AGY hazırlık rozeti ve Refresh ilk kez test altında.
* AgentRunner'ın telemetri sayaçları, süre dağılımı ve task sonu metrikleri `AgentTelemetry` (`core/agent/agent_telemetry.gd`) birimine taşındı; bekleme / LLM süresi muhasebesi ve metrik sözlüğünün tamamı ilk kez test altında.
* Bekleyen kullanıcı kararları (tool onayı, netleştirme sorusu, plan) `PendingInteraction` (`core/agent/pending_interaction.gd`) birimine taşındı; karar fonksiyonlarının koruma koşulları ve temizlik kuralları test altında.
* Model yanıtını işleyen 201 satırlık `_on_provider_response` adımlara bölündü (boş yanıt, tool dağıtımı, çağrı başına korumalar, icra, tamamlama kapısı); her dal önce 13 senaryoluk birebir iz testiyle sabitlendi.
* Aynı süreçte iki bağımsız `AgentRunner` / `AgentHost` testi: context, telemetri, bekleyen kararlar, tekrar koruması, açılan araçlar ve Stop birbirine karışmıyor (alt ajanlar ve CLI / MCP köprüsü için önkoşul).
* Arayüz metinleri koddan `addons/godot_sidebar_ai/i18n/tr.json` ve `en.json` dosyalarına taşındı (i18next biçimi, `_one` / `_other` çoğul ekleri, seçili dil → İngilizce → anahtar yedek zinciri); yeni `ui/` kodunda sabit görünür metin testle engelleniyor.
* TSCN/TRES yapısal doğrulayıcısı `VerificationPipeline`'dan ayrı bir birime (`core/verification/tscn_validator.gd`) taşındı; her hata kodu ve sonuç metni önce sabitleme testiyle kilitlendi. `chat_exporter.gd`, `editor_tools.gd` ve `scene_tools.gd` değerlendirildi ve gerekçesiyle bölünmedi.

### Düzeltilenler
* `/clear` sohbeti gerçekten temizliyor (Clear butonuyla aynı yol).
* Stop sonrası "Paused" rozeti artık hemen "Hazır" ile ezilmiyor.
* Sahte "Düşünülüyor" balonu kaldırıldı; thinking kartı cevabın üstünde kalıyor.
* Mesajdaki `[b]`, `[url=…]` gibi metinler BBCode olarak yorumlanıp silinmiyor.
* Runtime kartı modele giden uzun teşhis metni yerine kısa hata satırı gösteriyor.
* Normal kod blokları Output'a "Parse JSON failed" hatası bastırmıyor.
* Hata kartındaki Retry, görevi normal hattan yeniden başlatıyor: slash komutlarında modele doğru istem gidiyor, yeni transcript görevi açılıyor, görsel eki korunuyor.
* `/help` gibi yerel komutlar sohbet kaydında kalıyor ve History'den yüklenince görünüyor; modele gönderilmiyor.
* Uzun model düşünceleri (thinking) kesilmiyor: kart 3000 yerine 20.000 karaktere kadar gösteriyor, transcript / export 1000 yerine 16.000 karaktere kadar saklıyor.
* Kod blokları komşu satırları örtmüyor; kalın / kod metni gövdeyle aynı boyutta.
* Onay modu ekranda iki kez yazmıyor: durum rozeti yalnızca "Hazır" gösteriyor, mod model çubuğundaki butonda.
* Ajan çalışırken ayarlar kaydedilirse görev "Paused" olarak durduruluyor ("devam et" ile yeni provider'da sürüyor); eski isteğin cevabı yeni provider'a karışmıyor, AGY'ye geçişte ajan asılı kalmıyor.
* `/analyze`, `/fix` gibi ajanı başlatan slash komutları ekli görseli artık modele gönderiyor (ajan meşgulse kuyruğa görselle alınıyor); `/help` gibi yerel komutlar eki silmiyor.
* Eski sürümlerde `/clear` kullanılmış oturumlar History'den yüklenince `/clear`'ın yerel yanıtı artık modele gönderilmiyor.
* Kuyrukta birden fazla mesaj varken görev hatayla bitince (veya hatadan hemen sonra Retry'a basılınca) kuyruktaki bir mesaj kaybolmuyor ve çalışan görevin kaydı "iptal" görünmüyor.
* Ajanı durdurmak (Stop) artık kullanıcının F5 ile açtığı oyunu kapatmıyor; yalnızca ajanın kendi başlattığı oyun durduruluyor.
* Telemetri kartı ve export'taki dosya süresi (`file_time`) artık cerrahi düzenleme (`replace_file_content`) ve dosya silme (`delete_file`) sürelerini de içeriyor.
* History replay'de yanıtlanmış `ask_user` kartı akışı durdurmuyor; uzun başlıklar header butonlarını taşırmıyor.
* `write_files` ile aynı pakette birbirini kullanan betikler yazılırken sözdizimi hatalı bir betik artık "doğrulandı" sayılıp diske yazılmıyor; paket içi bağımlılık gerçekten derlenerek kontrol ediliyor.
* Ekran görüntüsü araçları (`take_viewport_screenshot`, `take_editor_screenshot`, `take_runtime_screenshot`) artık korumalı dosyalara (`project.godot`, eklenti klasörü, `.git`) veya proje dışına kaydedemiyor.
* `create_scene` / `add_node` Node olmayan bir tipte (`Resource` gibi) sessizce boş sonuç döndürmek yerine anlaşılır bir `INVALID_CLASS` hatası veriyor.
* Tam `.tscn` içeriğiyle oluşturulan sahnede sonuç mesajı artık varsayılan "Root (Node2D)" değil, sahnenin gerçek kök düğümünü gösteriyor.
* Sohbet export'unda mesaj alanı boş (`null`) olan bir tool sonucu, Markdown'daki tool bölümünü yarıda kesmiyor.
* Türkçe arayüzde kalan İngilizce metinler çevrildi: onay / netleştirme / plan / hata kartları, değişiklik kartı, kuyruk paneli, telemetri başlığı, etkinlik grubu, görev listesi, History paneli, ayar ipuçları ve üst çubuk. İngilizce arayüz aynı kaldı; yalnızca daha önce İngilizce modda da Türkçe görünen karşılama kartı, ek görseli, ipuçları ve onay diyaloğu artık İngilizce. "Changes (1 files)" gibi tekil/çoğul hataları düzeldi. README görselleri güncellendi.
* Kuyruk panelindeki satır numarası ve iptal butonu tema renklerini kullanıyor.
* Dar dock'ta arayüz sağdan taşmıyor: uzun netleştirme seçenekleri ve hızlı başlangıç önerileri satır kaydırıyor (seçenekler artık alt alta, tam genişlikte), görev listesi ve telemetri başlıkları "…" ile kısalıyor ve tam metin ipucunda görünüyor.
* Ayarlardan dil değiştirilince karşılama kartı da yeni dile geçiyor; hızlı başlangıç önerileri artık çevriliyor (İngilizce arayüzde Türkçe kalıyordu).

### Eklenenler
* Asistan cevaplarında ve plan kartında Markdown (başlık, kalın, italik, kod, liste, alıntı).
* Model yanıtı beklenirken akışta canlı bekleme göstergesi (aşama + süre, uzun bekleyişte iptal ipucu).
* Emoji yerine tek renkli Lucide ikonları (`AISidebarStatusIcon`, boyanabilir SVG'ler).
* Onay modu butonu ikonlu renkli hap: Manuel (el, sarı), Auto (kalkan, yeşil), Full Auto (şimşek, mor); ipucu modu açıklıyor (TR/EN).
* README için gerçek arayüz bileşenlerinden ekran görüntüsü üreten `tools/readme_shots.gd`.

---

## [2.7.0] - 2026-09-22 (AI UI Telemetry, Headless Static Typecheck & Centralized Design System)

### 🌟 Eklenenler & İyileştirmeler
* **Merkezi Tasarım Sistemi & Semantik Tokenlar (`AISidebarTheme`):**
  - Modern VS Code ve Cursor tarzı derin slate ve midnight dark (`#07080b`, `#111317`, `#181d28`) arayüz teması.
  - Rol bazlı (`user`, `assistant`, `command`) dinamik mesaj kartları ve StyleBoxFlat factory metotları.
  - Ghost buton stili (`create_ghost_button_style`), odak bordürleri (`create_input_focus_style`) ve dinamik Send/Stop aksan butonu.
  - Tüketici emojileri (`⏳`, `▶`, `🐞`, `❌`, `⚡`) temizlendi; profesyonel minimalist durum göstergeleri semantik durum tokenlarına bağlandı (`COLOR_SUCCESS`, `COLOR_WARNING`, `COLOR_ERROR`, `COLOR_ACCENT`).
* **AI-Native UI Layout Telemetri Motoru (`inspect_ui_layout`):**
  - Salt-okunur (read-only) güvenlik profiliyle LLM'nin hem açık sahneyi (`@edited_scene`) hem de kendi arayüzünü (`@sidebar`, `@sidebar/HistoryPanel`, `@sidebar/QueueContainer`) denetleyebilmesi sağlandı.
  - Konteyner kümülatif taşma kontrolü (`UI_CONTAINER_OVERFLOW` aggregate min dimensions).
  - Efektif görünürlük kontrolü (`_is_node_effectively_visible`) ve StyleBoxFlat / font boyutu tema analizi (`include_theme_details`).
* **Headless GDScript Derleme ve Sahne Doğrulayıcı (`typecheck.ps1` & `tools/typecheck.gd`):**
  - Godot editörünü açmadan eklenti (`addons/godot_sidebar_ai/`) ve test (`tests/`) altındaki tüm 113 GDScript ve 4 Sahne dosyasını statik olarak yükleyip derleyen sözdizimi doğrulayıcı.
  - Dinamik binary çözümleme (PATH, `$env:GODOT_BIN`, dinamik masaüstü araması) ve VS Code `Ctrl+Shift+B` derleme entegrasyonu.
* **Birim & Entegrasyon Test Güvencesi:**
  - `tests/test_ui_telemetry.gd` ve `tests/test_ui_components.gd` genişletildi; 54 test paketi ve 291 assertion %100 yeşil (`ALL PASS`).

---

## [2.6.0] - 2026-08-27 (Chat Management, Persistence & History Drawer)

### 🌟 Eklenenler & İyileştirmeler
* **Chat Management & Oturum Kalıcılığı (`AISidebarChatManager` & `AISidebarChatSession`):**
  - Tüm konuşmalar Godot projesine bağlı `user://sidebar_ai_chats/` dizininde izole JSON dosyaları halinde saklanır.
  - Asla API key, token veya hassas veri diske yazılmaz.
  - Mesajlar, araç çağrıları, araç sonuçları, netleştirmeler ve seans telemetrisi eksiksiz kaydedilir.
* **`+ New Chat` (Yeni Sohbet Başlatma):**
  - Aktif konuşmayı otomatik kaydeder, çalışan ajan varsa durdurur, girdi/kuyruk state'ini temizler ve temiz bir oturum başlatır.
* **`📚 History` (Geçmiş Sohbetler Çekmecesi):**
  - Başlık çubuğundaki `📚` butonuyla açılıp kapanabilen `AISidebarHistoryPanel` eklendi.
  - Gerçek zamanlı arama filtresi (`LineEdit`), oluşturulma/güncellenme zamanı ve mesaj sayısı göstergesi.
  - Aktif konuşma yeşil rozet ve vurgu çerçevesiyle öne çıkarılır.
* **Sohbet Değiştirme (Chat Switching & State Restoration):**
  - Geçmişten bir sohbet seçildiğinde mesaj balonları, araç geçmişi ve telemetri kartı hatasız olarak UI'da yeniden oluşturulur.
  - Eski approval, clarification veya runtime hata döngüleri kesinlikle yeniden tetiklenmez (`isolated context`).
* **Sohbet Yeniden Adlandırma & Silme:**
  - `✏️` butonu ile başlık değiştirme, ilk kullanıcı mesajından otomatik başlık türetme (`35 karaktere kadar`).
  - `🗑️` butonu ve `ConfirmationDialog` ile güvenli kalıcı silme.
* **Birim Testleri:**
  - `tests/test_chat_management.gd` eklendi (13 test); toplam test paketi 49'a ve doğrulama sayısı 233'e yükseldi (`%100 ALL PASS`).

---

## [2.5.0] - 2026-08-27 (Agent Clarification & Ask User Interactive Flow)

### 🌟 Eklenenler & İyileştirmeler
* **Ajan Netleştirme / Soru Sorma Sistemi (`ask_user`):**
  - Sonucu kökten değiştirecek ve aktif editör bağlamından çıkarılamayan bir belirsizlik olduğunda AI tahmin yürütmek yerine görevi duraklatıp (`WAITING_FOR_CLARIFICATION`) kullanıcıya soru sorar (Örn: "Sahne oluştur ve slime yap" $\rightarrow$ "2D mi 3D mi?").
  - Önemsiz detaylarda (hız, renk, boyut vb.) veya tek makul seçenek olduğunda soru sormadan makul varsayımla devam eden net karar politikası uygulandı.
* **Dinamik Clarification UI Kartı (`AISidebarClarificationCard`):**
  - Soru metni, tek tıkla seçilebilir hızlı seçenek butonları (`[2D] [3D]`), serbest metin giriş alanı (`LineEdit`) ve `Send` butonu.
  - Yanıt verildiğinde kart kontrolleri kilitlenir ve `✓ Answered: {answer}` geri bildirimi gösterilir.
* **Kesintisiz Görev Devamı (No Task Duplication):**
  - Kullanıcı yanıt verdiğinde yeni bağımsız bir görev başlatılmaz; mevcut ajan görevi kaldığı adımdan (`step`), telemetri ve bağlam bütünlüğüyle devam eder.
* **Durum & Kuyruk Güvenliği:**
  - `WAITING_FOR_CLARIFICATION` ve `WAITING_FOR_APPROVAL` durumları birbirinden tamamen izole edilmiştir.
  - Soru bekleyen görev varken kuyruktaki (`_message_queue`) sonraki görevler yanlışlıkla tetiklenmez.
  - `Stop` / `Clear` komutları netleştirme bekleyen görevi güvenli şekilde iptal eder.
* **Birim Testleri:**
  - `tests/test_agent_clarification.gd` eklendi; toplam test paketi 48'e ve doğrulama sayısı 220'ye yükseldi (`%100 ALL PASS`).

---

## [2.4.0] - 2026-08-27 (Enter=Send, Queued Messages FIFO & Chat Export 2.0)

### 🌟 Eklenenler & İyileştirmeler
* **Enter = Send UX Standardı:**
  - `Enter` ve `Ctrl+Enter` mesajı gönderir (veya kuyruğa alır).
  - `Shift+Enter` çok satırlı (multiline) metin girişi için yeni satır ekler.
  - `@mention` popup açıkken `Enter` ve `Tab` öneriyi seçer; `Esc` kapatır; `Yukarı/Aşağı` gezinir.
* **Queued Messages (FIFO Sıralı Mesaj Kuyruğu):**
  - AI bir görev üzerinde çalışırken (veya onay beklerken) kullanıcı yeni mesajlar gönderebilir.
  - Yeni mesajlar `_message_queue` kuyruğuna alınır ve girdi kutusunun üstünde `📋 Queued Messages (X)` kartında listelenir.
  - Kullanıcı istediği sırada bekleyen mesajı `✕` butonuyla iptal edebilir veya `Clear All` ile tümünü temizleyebilir.
  - Aktif görev tamamlandığında kuyruktaki sıradaki mesaj otomatik olarak başlatılır.
  - Kullanıcı `Stop` veya `Clear` yaptığında kuyruk güvenli şekilde duraklatılır veya temizlenir.
* **Gelişmiş Chat Export 2.0 (`chat_exporter.gd`):**
  - İnsan ve AI tarafından kolayca ayrıştırılabilen zengin Markdown ve JSON dışa aktarım desteği.
  - Hiyerarşik başlıklar: `## 👤 User` (multimodal görsel rozetleri dahil), `## 🤖 Godot AI` (Reasoning/Planning blokları dahil), `#### ⚡ Tool Executed` (girintili JSON argümanları), `### ⚙️ Tool Result` (dosya hedefleri, runtime teşhis hataları, durum rozetleri) ve `## 📊 Session Telemetry`.
  - Hatalı veya eksik veri girişlerine karşı %100 Null-Safe yapı.
* **Kapsamlı Test Paketi:**
  - `tests/test_ui_ux_queue_and_input.gd` ve genişletilmiş `tests/test_chat_exporter.gd` ile toplam test paketi 47'ye ve doğrulama sayısı 210'a ulaştı (`%100 ALL PASS`).

---

## [2.3.0] - 2026-08-27 (Viewport Screenshot & Multimodal Vision Loop)

### 🌟 Eklenenler
* **`take_viewport_screenshot` Aracı:** Godot editörünün aktif 2D veya 3D sahne viewport ekran görüntüsünü alan, token tasarrufu için ölçeklendiren ve diske kaydeden araç eklendi.
* **Otomatik Multimodal Vision Pipeline:** Viewport görüntüsü alındığında görsel otomatik olarak `AISidebarVisionInput` nesnesine dönüştürülüp modelin bir sonraki promptuna `image_url` parçası olarak enjekte edilir ("sahneyi gör ve düzelt" döngüsü).
* **Vision Intent Routing:** "gör", "viewport", "hiza", "screenshot" gibi görsel niyet anahtar kelimeleriyle dinamik araç eşleşmesi sağlandı.
* **Headless & Birim Testleri:** `tests/test_viewport_screenshot.gd` eklendi; toplam test paketi 46'ya ve assertion sayısı 198'e yükseldi (`%100 ALL PASS`).

---

## [2.2.0] - 2026-08-27 (Real 9Router Protocol Alignment & Live Diagnostics)

### 🌟 Eklenenler & Düzeltmeler
* **Gerçek 9Router SSE Protokol Uyumu:** 9Router / Gemini 3.7 Flash'ın akış bitiminde `finish_reason: "stop"` / `"tool_calls"` gönderip soketi kapatması (`Status: 8 / ResponseAborted`) durumunda veriyi kayıpsız kurtaran `is_buffer_complete` mimarisi uygulandı.
* **Canlı Entegrasyon & Teşhis Aracı (`tests/integration/test_real_9router_live.gd`):** Gerçek 9Router (`http://127.0.0.1:20128/v1`) ve `ag/gemini-3.7-flash-low` ile çalışan canlı TTFT, chunk sayısı ve kapanış durumu ölçüm aracı eklendi.
* **Test Paketi Genişletmesi:** 45 test paketi ve 192 assertion'a ulaşıldı (`%100 ALL PASS`).
* **Gizli API Anahtarı Koruması:** `.env` ve ortam değişkeni (`GODOT_AI_TEST_API_KEY`) desteği eklendi; `.gitignore` güncellendi.

---

## [2.1.0] - 2026-08-27 (Surgical Editing, Streaming, @Mention & Context Compactor)

### 🌟 Eklenenler
* **Cerrahi Dosya Düzenleme (`replace_file_content`):** Büyük scriptlerde küçük değişiklikleri satır satır diff ve atomik syntax doğrulaması ile yapabilen cerrahi araç eklendi.
* **Canlı LLM SSE Streaming:** Gelen token chunk'larını anında sohbet baloncuğuna akıtan ve "AI yazıyor..." göstergesi sunan streaming motoru entegre edildi.
* **`@mention` Dosya & Düğüm Otomatik Tamamlama:** Sohbet kutusuna `@` yazıldığında proje dosyalarını ve sahne ağacı düğümlerini listeyen `AISidebarMentionManager` eklendi.
* **Akıllı Context Compactor (`AISidebarContextCompactor`):** Uzun görevlerde eski araç çıktılarını 1-2 satırlık yapılandırılmış özetlere indirgeyerek %70+ token tasarrufu sağlayan sıkıştırma motoru eklendi (aktif son 2 araç tam korunur).
* **UI Metin Seçimi & Kopyalama:** Chat panellerinde fareyle metin seçimi, `Ctrl+C` kısayolu ve sağ tık kopyalama menüsü aktifleştirildi.

---

## [2.0.0] - 2026-08-26 (Godot AI Core Architecture Overhaul)

### 🌟 Eklenenler
* **Clean Architecture & Katı SRP:** Proje katmanlara ayrıldı (`types`, `security`, `state`, `mutations`, `agent`, `providers`, `network`, `tools`, `ui`, `tests`).
* **Merkezi Undo/Redo Servisi (`AISidebarMutationService`):** `add_node`, `delete_node`, `set_property`, `connect_signal`, `attach_script` ve `reparent_node` işlemlerine tam `EditorUndoRedoManager` desteği eklendi.
* **Güvenlik Kalkanı (`AISidebarPathPolicy`):** Path traversal (`../`) engellendi, `project.godot`, `.git/**` ve eklenti sistem dosyaları korumaya alındı.
* **Sağlayıcı Soyutlaması (`AISidebarAIProvider`):** OpenAI uyumlu modeller (`OpenAICompatibleProvider`), 9Router, OpenRouter, yerel Ollama ve LM Studio ile çalışacak şekilde ayrıştırıldı.
* **Bağımsız Ağ Motoru (`AISidebarNetworkManager`):** `HTTPRequest` düğümleri Presentation katmanından çıkarıldı, altyapı servisine taşındı.
* **Editör Zemin Bilgisi (`AISidebarEditorStateSnapshot`):** Aktif sahne adı, dosyası ve seçili düğümler prompt bağlamına otomatik eklendi.
* **Ajan Durum Makinesi (`AISidebarAgentRunner`):** `IDLE`, `PLANNING`, `EXECUTING`, `OBSERVING`, `VERIFYING`, `COMPLETED`, `ERROR`, `RECOVERING`, `CANCELLED` durumları ve Stagnation koruması eklendi.
* **Diff & ChangeSet Modeli (`AISidebarChangeSet`):** Kod değişiklikleri için satır satır diff üreten domain modeli eklendi.
* **Headless Birim Test Paketi (`tests/test_runner.gd`):** Godot 4.7 CLI üzerinden çalışan 45 test paketi ve 192 assertion eklendi.
* **GNU GPL-3.0 Lisansı:** Açık kaynak lisans dosyası (`LICENSE`) eklendi.

---

## [1.0.0] - 2026-08-26 (Official v1.0.0 Release)

### 🌟 Eklenenler
* Godot AI Sidebar resmi v1.0.0 sürümü GitHub üzerinden yayınlandı ve temiz ZIP paketi hazırlandı.
* Temiz kurulum ve README dokümantasyonu tamamlandı.
