# 🧠 Project Knowledge Base (Godot AI Core)

Bu dosya, Godot motor özellikleri (desteklenen sürümler: 4.7.2 ve 4.8), GDScript 2.0 kuralları, 9Router/LLM protokolleri, eklenti mimarisi ve geliştirme esnasında öğrenilen kritik teknik bilgileri içerir.

---

## ⚙️ Godot 4.7.2 / 4.8 & Motor Özellikleri

Eklenti `4.7.2-stable` ve `4.8-stable` sürümlerini destekler (4.8 önerilir, CI ikisini de koşar). Yalnız 4.8'de olan API korumasız çağrılmaz.

1. **EditorInterface Singleton:**
   * Godot 4.3 ve sonrasında `EditorInterface` global bir singleton'dır. `EditorPlugin.get_editor_interface()` yerine doğrudan `EditorInterface.get_edited_scene_root()` veya `EditorInterface.get_selection()` çağrılabilir.
2. **EditorUndoRedoManager:**
   * Editör içindeki Undo/Redo geçmişi `EditorInterface.get_editor_undo_redo()` ile alınır (Standart `UndoRedo` değil, `EditorUndoRedoManager` kullanılır).
   * Düğüm ekleme eylemlerinde `add_do_reference(new_node)` kullanılmalıdır; aksi halde geri alma (undo) esnasında bellekten sızma veya çökme yaşanabilir.
3. **ClassDB:**
   * Bir düğüm sınıfının geçerliliği `ClassDB.class_exists(class_name)` ile kontrol edilir.
   * Örnekleme `ClassDB.instantiate(class_name)` ile yapılır.
   * 4.8'den beri `ClassDB.can_instantiate()` betik sınıflarını (`class_name`) tanımaz: hata basar ve `false` döner. Onlar için `ProjectSettings.get_global_class_list()` kullanılır.
4. **4.7 → 4.8 farkları** (kaynak: [resmî geçiş rehberi](https://docs.godotengine.org/en/4.8/tutorials/migrating/upgrading_to_godot_4.8.html); *ölçüldü* yazanlar 4.8-stable headless'ta denendi, 2026-12-22):
   * Ana ekranlar artık dock: `EditorInterface.get_editor_main_screen()` kullanımdan kalktı ve gerçek ana ekranı döndürmez. `ScriptEditor`, `PanelContainer` yerine `EditorDock`'tan türer (ölçüldü).
   * `add_control_to_dock()` / `remove_control_from_docks()` duruyor ama kullanımdan kalkmış (4.7'de de öyleydi); yerine `EditorDock` + `add_dock()` / `remove_dock()`.
   * Betik kendi iç sınıfından türeyemez ve `self.free()` ayrıştırma hatasıdır (ölçüldü).
   * Yeni uyarı `onready_with_cast` ve yorum yerine yazılan `"""metin"""` için `standalone_expression`; ikisinin varsayılanı 1 (ölçüldü). Uyarı cırcırının sayısını değiştirebilir.
   * Yeni projelerde varsayılanlar değişti: odak stratejisi *Balloon*, odak dışı pencerede gamepad yok sayılır, çok yansımalı ortam örtmesi (multi-bounce occlusion) açık, oyun editöre gömülü açılır. Yerleşik `Alt + Enter` tam ekran kısayolu var.

---

## 🌐 9Router & SSE Ağ Protokolü Bilgi Tabanı

1. **9Router SSE Akış Yapısı:**
   * Gerçek 9Router + Gemini 3.7 Flash akışında 3 ana chunk gelir:
     1. `{"delta": {"role": "assistant"}}`
     2. `{"delta": {"content": "..."}}`
     3. `{"delta": {}, "finish_reason": "stop"}, "usage": {...}`
   * 9Router her zaman metinsel `data: [DONE]` satırı göndermez; `finish_reason: "stop"` chunk'ının ardından doğrudan TCP FIN ile soketi kapatır.
2. **Windows TCP Soket Kapanışı (`Status: 8` / `ResponseAborted`):**
   * Godot `HTTPClient`, sunucu soketi kapattığında `STATUS_CONNECTION_ERROR (8)` üretir.
   * Bu durum fatal hata değildir: Tamponda geçerli içerik veya `finish_reason` varsa `NetworkManager` tarafından başarıyla kurtarılmalı (`_finalize_success`) ve kullanıcıya eksiksiz teslim edilmelidir.
   * 9Router sunucu tarafında bu doğal soket kapanışını `DISCONNECT: ResponseAborted` olarak loglar; bu bir veri kaybı veya istemci hatası değildir (9Router Issue #3488).
3. **Windows Localhost DNS Çözümleme Gecikmesi:**
   * Windows üzerinde `http://localhost:20128` çağrıları IPv6 (`::1`) öncelikli DNS denemesi yüzünden 30 saniye gecikebilir.
   * Bu sebeple URL'ler `http://127.0.0.1:20128` formatına normalize edilmeli ve `Connection: close` başlığı eklenmelidir.

---

## 🗜️ Context Window Compaction & Token Ekonomisi

1. **Tarihsel Araç Sıkıştırması:**
   * `AISidebarContextCompactor`, çok adımlı ajan görevlerinde 2 adımdan eski araç çıktılarını (ör. 50 dosyalık dizin listesi, sahne ağacı dökümü) 1-2 satırlık yapılandırılmış özetlere dönüştürür.
   * Aktif son 2 aracın (`keep_recent_tools: 2`) tam JSON çıktısı korunur; böylece modelin o an üzerinde çalıştığı kod ve dosya verisi asla kaybolmaz.
2. **Cerrahi Kod Düzenleme (`replace_file_content`):**
   * 400 satırlık scriptlerde tüm dosyayı baştan yazmak yerine sadece hedef satır aralığını değiştiren cerrahi araç kullanılır; bu da token tüketimini ve hata payını minimize eder.

---

## 🛡️ Güvenlik ve Yol Kuralları (Path Policy)

* **Normalizasyon:** Tüm yollar `res://` veya `user://` önekine normalize edilir. Backslash'lar (`\`) forward slash'a (`/`) çevrilir.
* **Traversal Koruması:** `../` dizin atlama parçaları array stack yöntemiyle temizlenir.
* **Korumalı Yollar:**
  * `res://project.godot` (Motor ayarları)
  * `res://export_presets.cfg` (Dışa aktarım ayarları)
  * `res://.git/**` (Git sürüm kontrol dosyaları)
  * `res://addons/godot_sidebar_ai/**` (Eklentinin kendi kaynak kodları)
  * Yapay zekanın bu dosyaları ezmesi veya silmesi `AISidebarPathPolicy` tarafından engellenir.

---

## 🧪 Headless CLI Test Çalıştırma Kuralı

* Godot editörü kapalıyken `godot --headless -s test_runner.gd` çalıştırıldığında, editörün global `class_name` dizini bellekte olmayabilir.
* Bu sebeple bağımsız çalışan scriptler ve test sınıfları birbirini **`const MyClass = preload("res://path/to/script.gd")`** şeklinde bağlamalıdır.
* Bu yaklaşım hem CLI ortamında hem de editör ortamında %100 deterministik ve hatasız çalışmayı garanti eder.

---

## GDScript Derleme ve Önbellek Davranışı (4.7.2, 26.09)

* `GDScript.reload()` hem parser hatasında hem de eksik `preload` / `extends "yol"` çözümlemesinde `ERR_PARSE_ERROR` (43) döner; dönüş koduyla ikisi ayırt edilemez. Parser hatası (ör. `Expected parameter name`) varsa preload çözümlemesine hiç geçilmez.
* `preload` ve `extends "res://…"` betiği `GDScriptCache` üzerinden **diskten** okur. Bellek içi bir `GDScript`'i `take_over_path()` ile o yola kaydetmek yetmez ("Could not find script"). Henüz yazılmamış bir dosyaya bağımlı betiği gerçekten derlemek için bağımlılık diske (proje dışı `user://` aynası) yazılmalıdır (`VerificationPipeline` batch aynası).
* **GDScript uyarıları headless'ta (Refactor Faz 4.A.2 araştırması):**
  * Ayar adları `debug/gdscript/warnings/<ad>` (0 = kapalı, 1 = uyarı, 2 = hata). 4.x'teki `exclude_addons` 4.7'de yoktur; yerine `debug/gdscript/warnings/directory_rules` sözlüğü gelir, varsayılan `{ "res://addons": 0 }` (addons hariç). Karar değeri 0 = hariç, 1 = dahil; 2 geçersizdir (`decision >= DECISION_MAX` hatası).
  * Seviye 1'de (uyarı) headless `reload()` **hiçbir şey basmaz** ve OK döner; uyarılar yalnızca editörün betik panelinde görünür.
  * Seviye 2'de uyarılar `SCRIPT ERROR: Parse Error: … (Warning treated as error.)` olarak satır numarasıyla basılır ve `reload()` `ERR_PARSE_ERROR` döner. Bir dosyadaki tüm uyarılar raporlanır (ilk hatada durmaz).
  * `ProjectSettings.set_setting` ile değiştirilen uyarı seviyeleri parser'a **bir kare sonra** yansır (`update_project_settings`); `_init` içinde aynı karede derlenen betik eski ayarı görür. `_initialize` + `await process_frame` gerekir.
  * Ölçüm yöntemi (`tools/warning_report.gd`): alt süreçte önce tüm betikler varsayılan ayarla yüklenir, sonra her tür tek başına seviye 2'ye çekilip betikler yerinde `reload(true)` edilir; bağımlılıklar önbellekten geldiği için hata zincirlenmez (sonuç derleme sırasından bağımsız ve deterministik, doğrulandı). Çalışan betik kendini `reload()` edemez.
  * LSP (`--lsp-port`, `publishDiagnostics`) yolu denenmedi; yukarıdaki yöntem yeterli olduğu için gerek kalmadı.
* Aynı betik içindeki `Callable(Script, "static_func")` ve iki betik arasında döngüsel `preload` (`verification_pipeline.gd` ↔ `tscn_validator.gd`) headless'ta sorunsuz çalışır.

## Yerelleştirme (i18n) — Godot 4.7.2 çeviri alanları (26.09)

* Eklentinin metinleri `AISidebarI18n` + `addons/godot_sidebar_ai/i18n/<dil>.json` üzerinden gelir (i18next düz JSON; `_one` / `_other`; seçili dil → EN → anahtar).
* Godot 4.7'de `TranslationDomain` vardır: `TranslationServer.get_or_add_domain("ad")` ile ana alandan yalıtılmış bir alan açılır (oyun projesinin çevirileriyle karışmaz; probe ile doğrulandı), `set_locale_override("en")` alanın dilini editör / işletim sistemi dilinden (`TranslationServer.get_locale()`, ör. `tr_TR`) bağımsız yapar, `translate_plural` mevcuttur. Gerekirse `AISidebarI18n.translate` tek giriş noktası olduğu için geçiş oradan yapılır.
* Headless testlerde dil config'ten okunur (`config.json` git-ignored); dil bağımsız test için beklenen metin `AISidebarI18n.get_text` / `translate` ile üretilir, sabit İngilizce metin yazılmaz.

## Claude Code MCP istemci davranışı (ölçüm, 26.09)

Claude Code 2.1.226, eklentinin MCP köprüsüne (Streamable HTTP, `POST /mcp`) bağlanırken araya konan kayıt proxy'si ile görülen akış:

1. `POST initialize` — `protocolVersion: "2025-11-25"`, `capabilities: {roots, elicitation}`, `clientInfo.name: "claude-code"`; ilk istekte `MCP-Protocol-Version` başlığı yok, `Accept: application/json, text/event-stream`. Köprü aynı sürümü yansıtır → bağlantı kurulur.
2. `POST notifications/initialized` (id yok) → köprü 202.
3. `GET /mcp` (`Accept: text/event-stream`, sunucudan olay akışı açma denemesi) → köprü 405; Claude Code bunu sorun etmez.
4. `POST tools/list` — sonraki isteklerde `MCP-Protocol-Version: 2025-11-25` başlığı.

Sonuç: `claude mcp list` → `✔ Connected`. Bu sürüm "stateless" yeni el sıkışmasını değil `initialize` akışını kullanıyor. Claude Code güncellemelerinde istemci davranışı değişebilir; aynı proxy yöntemiyle yeniden ölçülür (kayıt proxy'si: köprünün önüne dinleyip isteği / yanıtı loglayan birkaç satırlık yerel HTTP iletici; token loglanmaz). `claude mcp list` Anthropic API girişine ihtiyaç duymaz, yalnız MCP bağlantısını sınar; araç çağrısı ise model oturumu gerektirir.

`claude mcp add --scope local` kaydı `~/.claude.json` içinde o klasöre bağlanır; proje kapsamlı `.mcp.json` sunucuları ilk kullanımda onay ister (`⏸ Pending approval`).

### Uçtan uca kullanım (E2E, 26.09)

Ortam: Godot 4.7.2 GUI editör, boş bir oyun projesi (eklenti klasörü repoya junction), Claude Code 2.1.226 kullanıcı terminalinde, köprü `/mcp on` ile açık.

* **Okuma / runtime zinciri:** Model araçları kendisi çağırdı. Boş projede `get_scene_tree` → `NO_ACTIVE_SCENE`, `play_game` → `NO_MAIN_SCENE` döndü; model bu kodlardan nedeni doğru çıkardı. Sahne yazılıp ana sahne yapılınca `sync_project` → `play_game` → `get_runtime_errors` (`VERIFIED_CLEAN`) → `take_runtime_screenshot` (960x540) → `stop_game` geçti. Ekran görüntüsü MCP `image` içeriği olarak modele ulaştı; model sahnedeki küpü doğru tarif etti.
* **Dış ajan yazma döngüsü:** Claude Code dosyayı kendi `Write` aracıyla yazdı → `sync_project` (~99 ms) → `validate_script` geçti. Eklentinin yazma araçları kullanılmadı.
* **`project.godot` doğrudan düzenleme:** Ana sahneyi ayarlayan bir köprü aracı yok; model `run/main_scene` satırını editör açıkken dosyaya kendisi yazdı ve `sync_project` sonrası `play_game` bu değeri kullandı. Editörün sonraki bir proje ayarı kaydında bu satırı bellekteki eski değerle ezip ezmeyeceği **doğrulanmadı**.
* **Model araç sayısı:** Model "19 araç" diye özetledi; köprü `tools/list` doğrudan sorulduğunda 21 aracın hepsini döndürüyor. Sayım modelin özetinden; köprü hatası değil.
* `stop_game` oyun çalışmıyorken de `STOPPED` döner (idempotent); son durum doğrudur.

### Tuzak: `claude` kimlik doğrulaması ve ortam değişkenleri

* Kullanıcı ortamında `ANTHROPIC_BASE_URL` başka bir sağlayıcıya ayarlıysa (ör. eski bir deneme) terminaldeki `claude` model isteğini oraya gönderir; belirti "Please run /login" + alakasız bir HTTP hata sayfası (ör. CloudFront 403). MCP bağlantısı (`claude mcp list`) bundan etkilenmez, çünkü o model çağırmaz. Çözüm: o oturumda `Remove-Item Env:ANTHROPIC_BASE_URL` (ya da değişkeni kalıcı olarak silmek).
* Claude masaüstü uygulamasının Code oturumundan alt süreç olarak `claude -p` çalıştırmak başarısız olabilir (daha önce "API key is invalid" ya da yanıtsız bekleme). `ANTHROPIC_BASE_URL` ve oturuma ait `CLAUDECODE` / `CLAUDE_CODE_*` değişkenleri temizlenince (kullanıcı terminalde `/login` yaptıktan sonra) `claude -p` çalıştı. Hangi değişkenin tek başına sebep olduğu ayrıştırılmadı.

## Tema varyasyonları ve arayüz görüntüleri (Godot 4.7.2, 27.09)

- **Varyasyonun eksik öğesi başka temalardan temel tipten aranmaz.** Bir `Theme`'de `set_type_variation("AISidebarRichBody", "RichTextLabel")` tanımlayıp yalnız bazı öğeleri verirseniz, varyasyonda olmayan öğe (ör. `bold_font`) varsayılan / editör temasındaki `RichTextLabel` girdisinden bulunmaz; `ThemeDB` yedek yazı tipine düşer. Belirti: kalın metin düz görünür. Çözüm: varyasyonun tanımlamadığı öğeleri temel tipten kaynak temadan açıkça kopyalamak (`AISidebarThemeBuilder._complete_variations`; editörde kaynak `EditorInterface.get_editor_theme()`). Ölçüm: aynı `RichTextLabel` varyasyonsuzken `FontVariation` (kalın), varyasyonluyken `FontFile` (düz) döndürüyordu.
- **Editör dışı çizim varsayılan temayı kullanır.** `tools/ui_shots.gd` gibi `-s` betikleri editör teması olmadan çizer: onay kutusu kutucuğu ve pencere kapatma ikonu Godot'nun koyu varsayılan temasından gelir, açık palette görünmeyebilir. Editörde editörün kendi teması doğru ikonları verir. Kesin söz için gerçek editör görüntüsü: `take_editor_screenshot(region="sidebar")`.
- **Fare imleci görüntüleri kararsız yapar.** Çekim penceresinin üstünde duran imleç bir denetimi "üzerine gelindi" çizdirir; `ui_shots.gd` `root.gui_disable_input = true` ile çeker.
- **Animasyon görüntüleri kararsız yapar.** Saydamlık geçişi sürerken alınan görüntü her çalıştırmada farklıdır; görüntü araçları `ui_animations` kapalı çeker (aynı kodun iki arşivi 123/123 aynı çıkar).
- **`Theme.has_font` ve editör ölçeği:** yazı boyları sabit piksel değil `AISidebarTheme.fs()` ile editör ölçeğiyle çarpılır; `EditorInterface.get_editor_scale()` `plugin.gd`'de okunur. SVG ikonlar ölçekle yeniden rasterleştirilir (import önbelleğine bağlı değil).

## Durma kodları (27.09)

- Ajanın durma nedeni makine kodudur (`AISidebarAgentStatus`); karar metin eşleştirmesiyle verilmez. Önceden `is_terminal_failure` metinde "limit" / "tekrarlad", `is_task_limit_error` "maksimum ajan ad" arıyordu: metin çevrilince ya da değişince devam kararı sessizce bozulurdu (örn. İngilizce "rate limit" gibi kurtarılabilir bir sağlayıcı hatası "limit" içerdiği için terminal sayılıyordu).
- Görev kaydında `stop_code` yoksa (koddan önceki oturumlar) yalnız o durumda eski metin tahmini kullanılır.
- Çekirdek durum metinleri i18n'dedir; Türkçe metinler önceki sabitlerle birebir aynı tutuldu (`tests/test_provider_response.gd` iz sabitlemesi değişmedi).
- Kalan tek metin eşleştirmesi sağlayıcı katmanında: boş yanıt yeniden denemesi hata iletisinde `PROVIDER_EMPTY_RESPONSE` kodunu (ya da eski "boş yanıt" metnini) arar.

## Ayar dosyası güvenliği (27.09)

- `config.json` kişiseldir ve git dışıdır; kaybolursa önceden bütün ayarlar sessizce varsayılana dönüyordu (26.09'da yaşandı). Şimdi: güvenli yazma (`.tmp` → yerine koyma), her kayıttan önce son sağlam dosyanın `config.json.bak` kopyası, eksik / bozuk dosyada yedekten geri yükleme (`last_recovery`, panel bir kez bildirir; bozuk dosya `config.json.corrupt`), `config_version` + `migrate()`.
- Sıfırlamak için `config.json` ve `config.json.bak` birlikte silinir (yalnız ana dosyayı silmek yedekten geri getirir).
- Test çalıştırıcı bu dört dosyanın hepsini (`config.json`, `.bak`, `.corrupt`, `.tmp`) git dışı `.test_config_backup/` klasörüne alır ve sonunda bayt bayt geri koyar; yalnız ana dosyayı kenara almak yetmez (testler yedekten kişisel ayarı geri yüklerdi).

## Linux'ta gizli klasörler ve CI (27.09)

* **Tuzak:** `DirAccess.get_files_at` / `get_directories_at` gizli girdileri atlar. Linux / macOS'ta nokta ile başlayan her ad gizlidir (`.agents`, `.claude`); Windows'ta gizlilik bir dosya özniteliğidir, bu yüzden aynı kod Windows'ta çalışır. Bir klasörü silen kod `DirAccess.open(dir)` + `include_hidden = true` kullanmalı; yoksa klasör boşalmaz ve silinmez. CI 387cbf7'den eade283'e kadar bu yüzden kırmızıydı (`tests/test_skills.gd` T5 temizliği `.agents`'ı silemiyordu); Windows'ta yerel `verify.ps1` yeşildi.
* **CI günlüğü:** GitHub iş günlükleri oturum açmadan okunamaz, açıklamalar (annotation) okunur. `verify.yml` başarısızlıkta hata satırlarını `::error::` açıklaması olarak basar: `GET /repos/halilogia/Godot-AI-Sidebar/check-runs/<iş id>/annotations`.

## İkon Sistemi (Lucide) ve Emoji Yasağı

* UI'da emoji kullanılmaz; ikonlar `addons/godot_sidebar_ai/assets/icons/` altındaki Lucide SVG'leridir (ISC, `LICENSE` aynı klasörde). Yeni ikon: `lucide-static` paketinden aynı adla kopyalanır.
* `AISidebarIconHelper.get_tinted_icon(name, color, size)` SVG'yi okuyup stroke/fill renklerini (ve `currentColor`'ı) verilen renge boyar, `Image.load_svg_from_string` ile render eder ve önbelleğe alır. Import sistemine bağlı değildir (headless testlerde de çalışır).
* Durum glifleri (`✓ ✕ ▶ ! ☐ – •`) veri modelinde (activity, checklist, transcript, export) aynen kalır. Görünümde `AISidebarStatusIcon` bunları ikona çevirir; tanınmayan glif metin olarak görünür.
* `tests/test_icon_system.gd` T5, `ui/` ve `core/commands/` kaynaklarında emoji bulursa kırmızıya döner. Eski veri için girdi takma adları (❌, ✅, ⚠️) kaynakta `\u` kaçış dizisiyle yazılır.
* Kapsam dışı (bilinçli): `ChatExporter` Markdown çıktısı ve LLM'e giden prompt/araç metinleri. Kullanıcı arayüzü değil, belge/model girdisidirler.

---

## HTTPClient Döngü Tuzakları (canlı test, 25.09)

* `HTTPClient.get_status()` ile elle yazılan döngülerde **her** terminal durum ele alınmalı: `STATUS_CANT_RESOLVE`, `STATUS_CANT_CONNECT`, `STATUS_TLS_HANDSHAKE_ERROR`, `STATUS_CONNECTION_ERROR`, `STATUS_DISCONNECTED`. `CANT_CONNECT` (4) varsayılan dala düşerse sunucu kapalıyken döngü sonsuza kadar bekler.
* İstek gönderildikten sonra durum `STATUS_CONNECTED`'a dönerse yanıt bitmiştir (keep-alive); bu da döngüden çıkış koşuludur.
* Her döngüye zaman aşımı konur; ağ testleri başarıyı ancak HTTP 200 + boş olmayan içerikle kanıtlar ve açık bir başarı satırı yazar (`LIVE TEST PASSED`). `verify.ps1 -Live` hem çıkış kodunu hem bu satırı arar.
* Canlı test 9Router olmadan doğrulanabilir: `127.0.0.1:20128` üzerinde küçük bir sahte sunucu (chunked SSE + JSON, ayrıca HTTP 500) ile başarı ve başarısızlık yolları denenir.

