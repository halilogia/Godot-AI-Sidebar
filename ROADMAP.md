# 🗺️ Godot AI Core Roadmap

Bu yol haritası, Godot AI Core'un **AI-native oyun geliştirme ortamı** vizyonu doğrultusundaki geliştirme aşamalarını ve hedeflerini içerir.

> **Numaralandırma:** Buradaki "Faz N" **ürün** aşamalarıdır. Kod sağlığı işleri (refactor, sıkı tip kontrolü, i18n altyapısı) ayrı yürür ve [`docs/REFACTOR_PLAN.md`](docs/REFACTOR_PLAN.md) içinde **"Refactor Faz N"** olarak anılır. İki numara birbirine karıştırılmaz.

---

## 📍 Faz 1: Çekirdek Mimari, Güvenlik ve Temiz Temel (Tamamlandı ✅)

- [x] Clean Architecture ve katı SRP (1 Dosya = 1 İş) refaktörü.
- [x] Merkezi `EditorMutationService` ile %100 Undo/Redo (Ctrl+Z) sahne mutasyonu.
- [x] `AISidebarPathPolicy` ile Path traversal ve korumalı dosya kalkanı.
- [x] `AISidebarAIProvider` sağlayıcı soyutlaması (9Router, OpenRouter, Ollama uyumu).
- [x] UI katmanından `HTTPRequest` ve ağ mantığının tamamen sökülmesi.
- [x] `EditorStateSnapshot` ile dinamik editör zeminleme (grounding context).
- [x] Ajan durum makinesi (State Machine) ve Stagnation (sonsuz döngü) koruması.
- [x] Godot 4.7 headless test altyapısı (45 test paketi / 192 assertion).
- [x] GNU GPL-3.0 lisansı ve Türkçe/İngilizce çift dil desteği.

---

## 📍 Faz 2: Cerrahi Kod Düzenleme, Diff & Güvenli Onay (Tamamlandı ✅)

- [x] `replace_file_content` ile 400 satırlık scriptlerde satır satır cerrahi değişiklik.
- [x] Satır bazlı Diff (`+` yeşil, `-` kırmızı) ve `ChangeSet` domain modeli.
- [x] Atomik GDScript syntax doğrulaması (diske bozuk kod yazılmasını engelleme).
- [x] Tek yüzeyli inline `ApprovalCard` onay/red kartları ve çift onay engeli.
- [x] Atomik Rollback (Undo) mekanizması.

---

## 📍 Faz 3: Canlı LLM SSE Streaming, @Mention & UX 2.0 (Tamamlandı ✅)

- [x] Gerçek zamanlı LLM SSE akışı ve canlı sohbet baloncuğu güncellemesi.
- [x] `@mention` ile proje dosyalarını ve sahne ağacı düğümlerini otomatik tamamlama.
- [x] `AISidebarContextCompactor` ile eski araç çıktılarını 1-2 satırlık özetlere dönüştürme (%70 token tasarrufu).
- [x] Chat panellerinde fareyle metin seçimi ve `Ctrl+C` kısayolu desteği.
- [x] **Enter = Send & Shift+Enter = Newline:** Doğal sohbet etkileşimi, çok satırlı girdi desteği ve @mention popup klavye koruması.
- [x] **Queued Messages (FIFO Sıralı Mesaj Kuyruğu):** AI çalışırken yeni görev gönderebilme, `Queued Messages (X)` UI paneli, tek tek iptal ve sıralı otomatik yürütme.
- [x] **Gelişmiş Chat Export 2.0 (`ChatExporter`):** İnsan ve AI dostu zengin Markdown & JSON hiyerarşisi, tool argümanları, diff ve telemetri ayrıştırma.
- [x] **Agent Clarification / Soru Sorma:** Kritik belirsizliklerde duraklayıp soru sorma (`ask_user`), `ClarificationCard` hızlı seçenekler (`[2D] [3D]`), serbest metin girişi ve kesintisiz devam etme.
- [x] **Chat Management & Geçmiş Kalıcılığı:** `+ New Chat`, `user://sidebar_ai_chats/` JSON persistence, `📚 History` arama & filtreleme paneli, güvenli sohbet değiştirme, yeniden adlandırma ve silme.

---

## 📍 Faz 4: Gerçek 9Router Protokol Uyumu & Canlı Teşhis (Tamamlandı ✅)

- [x] 9Router / Gemini 3.7 Flash `finish_reason: "stop"` + soket kapanışını (`Status: 8`) kayıpsız karşılama.
- [x] Windows `localhost` $\rightarrow$ `127.0.0.1` 30 saniyelik gecikme önleme mekanizması.
- [x] `tests/integration/test_real_9router_live.gd` ile canlı TTFT, chunk ve model doğrulaması.
- [x] Gizli API anahtarı yönetimi (`.env` ve ortam değişkeni güvenliği).

---

## 📍 Faz 5: Çalışma Zamanı Denetimi & Hata Ayıklama (Runtime Debugging & Healing) (Kısmen Tamamlandı 🔄)

- [x] `RuntimeObservation` ve `SourceMapper` ile çalışma zamanı stack trace haritalama.
- [x] Modelin runtime hatalarını otomatik düzeltmesi için `Self-Healing` döngüsü.
- [x] **Yerleşik Godot Debugger Köprüsü (EditorDebuggerPlugin + EngineDebugger):** `inspect_runtime_tree` ve `inspect_runtime_node` ile canlı hiyerarşi (Remote Scene Tree) ve güvenli özellik sorgulama (POC).
- [ ] Oyun çalışırken canlı ClassDB ve Node ağacı görsel sorgulama dock'u.
- [ ] Çalışma zamanı deterministik kare ilerletme (`runtime_freeze`, `runtime_step`).
- [x] Oyun esnasında girdi simülasyonu: `send_input` (tuş, input action, düğüm ya da orana tıklama).

---

## 📍 Faz 6: Görsel Yapay Zeka & Multimodal Viewport (Vision) (Kod Tamamlandı / Manuel GUI Doğrulaması Bekliyor 🔄)

- [x] `VisionInput` ve multimodal Base64 OpenAI parça formatı.
- [x] Editör Viewport ve 2D/3D sahne ekran görüntüsü alma aracı (`take_viewport_screenshot`).
- [x] Pano (Clipboard) Görseli Desteği (`Ctrl+V`): Panodaki görüntüyü (`PrtScr` / `Win+Shift+S`) algılama, önizleme çipi, seans kalıcılığı ve hata anında ek koruma (P2 UX Fix).
- [x] Ajan döngüsünde görsel gözlemi modele otomatik `image_url` multimodal parçası olarak iletme (OpenAI-uyumlu sağlayıcılar için doğrulanmış).
- [ ] UI hizalama ve seviye tasarımı (Level Design) geri bildirimlerini görsel analiz etme.

---

## 📍 Faz 7: Genişletilmiş Motor Araçları & CLI Agent Desteği (Gelecek 🔮)

- [ ] **TileMap & Seviye Araçları:** Otomatik 2D/3D tilemap döşeme ve zindan üretimi.
- [ ] **AnimationPlayer Araçları:** Kodla animasyon anahtarları ve blend tree kurulumu.
- [ ] **Shader Composer:** Canlı `.gdshader` üretimi, hata denetimi ve görsel materyal oluşturma.
- [ ] **Headless CI/CD Agent:** CLI üzerinden otonom oyun testi ve kod refaktörü.
- [x] **Editör köprüsü + MCP:** v3.0'a taşındı (aşağıda).

---

## 📍 v3.x: Dış Ajan Platformu (v3.0.0 yayınlandı ✅, 2026-09-27)

Hedef: Claude Code gibi dış ajanlar (orkestratör) Godot editörünü eklentinin güvenli araç katmanı üzerinden kullanır; eklenti Godot'un "elleri ve gözleri" olur, terminal / web / git dış ajanda kalır. Sıra: önce köprü, sonra iş akışı (skills), en son gerçek ihtiyaç çıkarsa kendi orkestratörümüz (Companion).

### Çalışma modları

| Mod | Kim yönetir | Ne için | Durum |
|---|---|---|---|
| **1. Sidebar tek başına** | Eklentinin kendi ajanı (`AgentRunner`) | Editörden çıkmadan küçük / orta Godot işleri | Var (v2.x) |
| **2. Dış ajan (External Agent)** | Claude Code, Cursor, Codex, Antigravity… (MCP istemcisi) | Büyük projeler: araştırma, terminal, git, dosya yazımı dış ajanda; Godot'a özgü işler köprü üzerinden eklentide | **Yakın vadeli ana hedef** (v3.0 köprü var) |
| **3. Companion** | Kendi yerel orkestratörümüz (ayrı süreç) | Dış bir AI IDE kullanmak istemeyenler için bağımsız otonom geliştirme ortamı | **Ertelendi**; yalnız mod 2 gerçek kullanımda yetersiz kalırsa |

### Sorumluluk sınırı

* **Godot AI Sidebar (eklenti) = Godot uzmanı / editör çalışma zamanı:** sahne ağacı, düğüm mutasyonları ve `EditorUndoRedo`, sahne kaydı, oyunu çalıştırma / durdurma, runtime ağacı ve hataları, ekran görüntüleri, editör hataları, Godot'a özgü doğrulama, izin / yol politikaları.
* **Dış ajan (mod 2) veya Companion (mod 3) = geliştirme ortamı / orkestrasyon:** terminal, git, dosya sistemi, web ve dokümantasyon araştırması, GitHub, paket / bağımlılık işlemleri, asset indirme, uzun görev kuyruğu, proje hafızası, görev grafiği / milestone yönetimi, checkpoint / devam, LLM sağlayıcı yönetimi, MCP istemci koordinasyonu.
* **Kural:** Genel bilgisayar yetenekleri (terminal, tarayıcı, genel indirme, paket yöneticisi) eklentiye eklenmez; eklentiye yalnızca Godot'a özgü yetenekler girer. Örnekler: "Godot 4.7'de 20.000 province nasıl render edilir?" → dış ajan / Companion araştırır. "MapRoot altına ProvinceRenderer ekle" → eklenti (Undo/Redo ile). "Testleri çalıştır, git diff'e bak" → dış ajan / Companion. "Oyunu çalıştır, runtime ağacını ve ekranı incele" → eklenti.

### Companion (ertelendi — tasarım notu)

Ayrı bir yerel süreç; eklentiye aynı köprü üzerinden (bugünkü MCP uç noktası ya da onun arkasındaki basit Godot köprü protokolü) bağlanır, kendisi MCP istemcisi olur. Kapsamı yukarıdaki "geliştirme ortamı / orkestrasyon" listesidir. Başlatma koşulu: mod 2 ile gerçek bir projede (v3.2 benchmark) ölçülmüş eksikler (ör. oturumlar arası görev durumu kayboluyor, yüzlerce görevlik plan yönetilemiyor, otomatik milestone devamı gerekiyor). Tahminle değil, ölçülmüş ihtiyaçla yazılır; eklentinin köprüsü değişmeden kalır.

### Motor sürümü politikası

2026-12-22'de kullanıcı kararıyla Godot **4.8-stable**'a geçildi (önceki taban 4.7.2). Aynı gün 4.7.2 desteği geri eklendi: en düşük sürüm **4.7.2-stable**, önerilen **4.8-stable**, CI ikisini de koşar. Sürüm aralığı burada dondurulur; sonraki sürümler (4.9+) ancak somut bir ihtiyaç için izlenir. Fork bugünkü bir hedef değildir; ürün motorda değişiklik gerektirdiği gün değerlendirilir. Eklentiyi ilgilendiren, resmî kaynakla doğrulanmış 4.8 değişiklikleri (ayrıntı: `docs/KNOWLEDGE.md`):
* **Editör API'si:** ana ekranlar artık dock; `get_editor_main_screen()` kullanımdan kalktı ve gerçek ana ekranı döndürmez, `ScriptEditor` artık `EditorDock`'tan türer. Eklenti, kullanımdan kalkan `add_control_to_dock()` yerine `EditorDock` + `add_dock()` kullanır. 4.8'de `verify.ps1` yeşil (970 doğrulama), gerçek editör duman testi 22/22.
* **GDScript ve `ClassDB`:** betik kendi iç sınıfından türeyemez, `self.free()` hata verir, `onready_with_cast` uyarısı eklendi, `ClassDB.can_instantiate()` betik sınıflarını tanımaz.
* **Oyun görünümü ve yeni API'ler:** yeni projelerde oyun varsayılan olarak editöre gömülü açılır, `Alt + Enter` yerleşik tam ekran kısayoludur; `Trail3D`, bulanık arama API'si ve `Control` ses tema öğeleri eklendi.

- [x] **v3.0 köprü MVP:** Editör içinde MCP Streamable HTTP uç noktası (`core/bridge/`), yalnız `127.0.0.1`, Bearer token, tarayıcı kökenli istek reddi, `/mcp on|off` komutu ve hazır `claude mcp add` komutu. Okuma, `validate_script`, `sync_project`, oyunu çalıştırma / durdurma, runtime hataları ve ağacı, ekran görüntüleri (21 araç). Her çağrı `ToolManager` + PermissionPolicy + PathPolicy'den geçer.
- [x] **v3.0 Claude Code bağlantı uyumluluğu:** Claude Code 2.1.226'nın kendi MCP istemcisi köprüye bağlandı (`claude mcp list` → ✔ Connected); `initialize` (2025-11-25) → `notifications/initialized` → `tools/list` akışı proxy kaydıyla doğrulandı (bkz. `docs/KNOWLEDGE.md`).
- [x] **v3.0 Claude Code uçtan uca kullanım (2026-09-26):** GUI'li editörde, boş bir oyun projesinde Claude Code modeli araçları kendisi çağırdı: `get_scene_tree` → `play_game` → `get_runtime_errors` → `take_runtime_screenshot` (görüntü modele ulaştı) → `stop_game`; dış ajanın kendi `Write` aracıyla yaz → `sync_project` → `validate_script` → çalıştır döngüsü de çalıştı (bkz. `docs/KNOWLEDGE.md`).
- [x] **v3.0.1 dış ajan mutasyon çekirdeği (kod; Ctrl+Z / WRITER_BUSY E2E final doğrulamada):** `add_node`, `set_node_property`, `instantiate_scene`, `attach_script_to_node`, `save_scene` dış ajana açık (izin: `/mcp on`; sidebar'ın MANUAL / AUTO / FULL_AUTO modu dış ajana geçmez), köprüye özgü `expected_scene_path` koruması, tek aktif yazıcı (`WRITER_BUSY`, dış ajan için 60 sn kira), Undo/Redo. Kod tamam; kapanış koşulu gerçek Claude Code E2E: `add_node → set_node_property → save_scene → play_game → take_runtime_screenshot`, Ctrl+Z ve `WRITER_BUSY`.
- [x] ~~**v3.0.2 etkileşimli onay**~~ **(kaldırıldı, 2026-09-26):** `/mcp write off | ask | auto` ve dock onay kartı yazıldı, benchmark sonrası kaldırıldı. Benchmark'ta ajan sahne araçlarını hiç kullanmadı (dosya-öncelikli akış); mod yalnız Ctrl+Z ile geri alınabilen küçük düzenlemeleri denetliyordu ve Claude Code'un kendi onayıyla çift onay yaratıyordu. İzin `/mcp on`; onay dış ajanın izin sisteminde.
- [x] **Dosya-öncelikli dış ajan politikası (kod; açık `.tscn` yeniden yükleme senaryosu final doğrulamada):** "Üretim dosya-öncelikli, editör etkileşimi araç-öncelikli" kuralı `initialize` talimatında ve sahne araçlarının açıklamalarında; `sync_project(changed_files)` editörde açık olan yazılmış `.tscn`'i sidebar'ın `refresh_open_scenes()` mekanizmasıyla diskten yeniden yükler. Kural `AGENTS.md` §3.5'te.
- [x] ~~**v3.1 Claude Code skill paketi**~~ **(kaldırıldı, 2026-09-26):** `integrations/claude-code/skills/` altında yedi skill ve proje hafızası şablonları yazıldı, sonra kaldırıldı: skill'ler dış istemciye (Claude Code / MCP) bağlı değil, eklentinin kendi özelliği olmalı. İçerik git geçmişinde (`bc29ef4`); yerleşik skill olarak yeniden kullanılabilir.
- [x] **v3.1 Sidebar skill sistemi ve proje kuralları (kod; editörde duman testi final doğrulamada):** Araştırma sonucu iki açık standart benimsendi, kendi biçimimiz yok. **Agent Skills** (agentskills.io, `SKILL.md`, aşamalı yükleme): yerleşik + kullanıcı (`~/.agents/skills`) + proje (`.agents/skills`, `.claude/skills`; kullanıcı açana kadar kapalı) skill'leri, Skills paneli (aç / kapa, yeni, içe aktar, sil), `activate_skill` aracı, `/skill ad istek`, sıkıştırmadan muaf skill içeriği, 5 yerleşik Godot skill'i. **AGENTS.md** (agents.md): oyun projesinin kökündeki tek dosya her turda okunur; beş belgelik proje hafızası standardı fazla mühendislik olduğu için bırakıldı. MCP'ye skill konmadı (MCP prompts ancak ihtiyaç ölçülürse).
- [x] **v3.2 benchmark altyapısı:** `benchmarks/grand-strategy-slice/` (tek istem, kanıt türüyle kabul kriterleri, koşu başına kayıt alanları, boş proje kuran script). İlk koşu 2026-09-26: 12 kriterin 10'u oyun içi kanıtla geçti, 2'si oyuna girdi gönderilemediği için elle; tek kullanıcı müdahalesi debugger oturumu hatasıydı (düzeltildi).
- [x] **v3.0.0 yayını (2026-09-27):** sürüm, CHANGELOG, `v3.0.0` etiketi ve GitHub release (yalnız eklenti klasörünü içeren zip). Aynı gün `validate_project` (bütün projeyi gerçek bağlamda derler, dosya / satır / mesaj) eklendi.
- [x] **v3.1.0 yayını (2026-10-01):** sürüm, CHANGELOG, `v3.1.0` etiketi ve GitHub release (yalnız eklenti klasörünü içeren zip). İçinde: Ayarlar → Blender (isteğe bağlı), `godot-animation` / `godot-shaders` / `godot-tilemap-levels` / `godot-blender-assets` skill'leri, `set_runtime_property` düzeltmesi, 3.0.1 düzeltmeleri.
- [x] **v3.2.0 yayını (2026-12-21):** sürüm, CHANGELOG, `v3.2.0` etiketi ve GitHub release (yalnız `addons/godot_sidebar_ai/` içeren zip). İçinde: Three.js Forge çevrimdışı 3B varlık hattı (`tools/three_forge/`, `three_forge_*` MCP araçları, `godot-threejs-forge` skill'i), `run_headless_tests` aracı, `godot-2d-pixel-lighting` skill'i (13 yerleşik skill), oynanış test sürücüsü, UI önce/sonra araçları, MCP 2026-07-28 uyumu, yol/MCP/test koşucu sertleştirmesi.
- [ ] **v3 final stabilizasyon / doğrulama fazı:** v3.0.1–v3.2 hafif kontrollerle yazıldı (2026-09-26 stratejisi); ağır doğrulama burada topluca yapılır: tam `verify.ps1` + CI + regresyon, mutasyon testleri, GUI duman testi, Claude Code MCP E2E (okuma, mutasyon, `ask` onayı, Ctrl+Z, `WRITER_BUSY`, bağlantı kopması / zaman aşımı ve gerçek Claude Code araç çağrısı zaman aşımının ölçülmesi), dosya-öncelikli `.tscn` yazımında açık sahne yeniden yükleme / bayat editör senaryosu, runtime hataları, ekran görüntüleri, sidebar sistem istemi ile köprü talimatının uyum denetimi (`AGENTS.md` §3.5 "Tek metodoloji"), benchmark koşusu ve bulunan hataların düzeltmesi. Sidebar tarafındaki `WRITER_BUSY` mesajı artık modele "tekrar deneme" diyor (`e0f0d6a`); gerçek editörde yeniden sınanacak. **Durum (2026-09-30):** tam `verify.ps1` yeşil (840 doğrulama, 124 paket), gerçek editörde `tools/editor_smoke.ps1` 22/22 (görüntüler `ui_snapshots\editor_smoke\`), Blender köprüsü ve Claude Code + köprü demoları (`demos/fps-3d-claude-mcp`) koştu. Kalan: gerçek editörde `WRITER_BUSY` + Ctrl+Z ve köprü bağlantı kopması / zaman aşımı ölçümü.
- [x] **v3.2 benchmark koşusu:** Claude Code + köprüye tek istemle küçük bir grand strateji dikey kesiti (province haritası, 3 ülke, seçim, zaman akışı, basit ekonomi / savaş); eksikler ölçülür.
- [ ] **Sonra (ihtiyaç ölçülünce):** diğer MCP istemcileri (Cursor, Codex, Antigravity: köprü standart Streamable HTTP + Bearer başlığı konuşur; istemci başına bağlantı ayarı ancak o istemciyle denenince belgelenir), Companion yalnız benchmark / gerçek kullanımda ölçülmüş eksik varsa; proje belleğinde repo içindeki beş belgenin ötesi (yapılandırılmış olay / episodic kayıtları → arama → gerekirse vektör indeksi → çok sonra hiyerarşik bellek yöneticisi) yalnız benchmark'ın bellek sorularında ölçülmüş ihtiyaç varsa ve bu sırayla; sidebar'a ayrı skill motoru gerekirse (şimdilik kurallar sistem istemiyle uyumlu tutulur); alt ajanlar (Faz 10) en son.

---

## 📍 Faz 8: AI-Native UI Telemetri, Statik Derleyici & Merkezi Tasarım Sistemi (Tamamlandı ✅)

- [x] **AI-Native UI Layout Telemetri Motoru (`inspect_ui_layout`):** `@edited_scene` ve `@sidebar` semantik hedefleri, efektif görünürlük filtreleri, kümülatif konteyner taşma kontrolü (`UI_CONTAINER_OVERFLOW`) ve tema özellik analizi.
- [x] **Headless Statik Tip & Sözdizimi Derleyicisi (`typecheck.ps1` & `tools/typecheck.gd`):** Godot'yu açmadan 1.5 saniyede 129 script ve 4 sahneyi denetleme; VS Code `Ctrl+Shift+B` derleme entegrasyonu.
- [x] **Merkezi `AISidebarTheme` Tasarım Sistemi:** Modern Dark Slate & Midnight Dark token mimarisi, dinamik aksan butonları, ghost butonlar, odak bordürleri ve minimalist durum göstergeleri.
- [x] **55 Test Paketi / 331 Assertion:** Headless test runner ile %100 yeşil birim ve entegrasyon test güvencesi.

---

## 📍 Faz 9: Sidebar UX 3.0 (Tamamlandı ✅, 2026-09-25)

- [x] **Markdown:** Asistan cevaplarında ve plan kartında başlık, kalın, italik, kod, liste, alıntı; kod blokları tek kutu + eş genişlikli yazı tipi; metin BBCode enjekte edemez.
- [x] **Bekleme göstergesi:** İlk model yanıtına kadar akışta dönen ikon, bilinen aşama ve süre; uzun bekleyişte iptal ipucu.
- [x] **İkon sistemi:** Emoji yerine tek renkli Lucide SVG ikonları (`AISidebarStatusIcon`, boyanabilir SVG'ler).
- [x] **Durum doğruluğu:** Stop sonrası Paused rozeti kalıcı; thinking kartı cevabın üstünde ve kesilmeden; runtime kartı kısa hata satırı gösterir.
- [x] **README vitrini:** Gerçek arayüz bileşenlerinden üretilen ekran görüntüleri (`tools/readme_shots.gd`).

---

## 📍 Faz 9b: Arayüz Tasarım Sistemi 2.0 (Tamamlandı ✅, 2026-09-27)

Tailwind'in Godot karşılığı: belirteçler → Godot `Theme` → adlı tip varyasyonları. Ayrıntı: `ARCHITECTURE.md` (tema), `CLAUDE.md` (geliştirici kuralı), `docs/KNOWLEDGE.md` (Godot tuzakları).

- [x] **Belirteçler ve tema üreticisi:** `AISidebarTheme` (renk, boşluk, köşe, yazı ve ikon boyu) ve `AISidebarThemeBuilder` (adlı varyasyonlar: kartlar tona göre, başlık / gövde / ipucu, düğme türleri, girişler, balonlar, listeler); iki yoğunluk (dock COMPACT, pencereler FORM).
- [x] **Bütün arayüz temada:** dock iskeleti, balonlar, bütün kartlar, geçmiş paneli, Ayarlar / Skills / Yardım / fark pencereleri; tek tek stil ya da yazı boyu yok (istisna: veriden renklenen haplar).
- [x] **Editör ölçeği:** yazı, boşluk, ikon `ui_scale` ile (yüksek DPI).
- [x] **Açık / koyu editör teması:** iki palet, editör teması değişince panel yeniden boyanır.
- [x] **Klavye ve kontrast (temel):** eylem düğmeleri odak alır, görünür odak halkası; `FOCUS_NONE` yalnız gerekçeyle; iki palette WCAG AA kontrast testi.
- [x] **Hareket:** yeni kart ve Ayarlar sayfası kısa saydamlık geçişi (Ayarlar → Genel'den kapatılabilir).
- [x] **Premium onay kartı**, Ayarlar yeniden tasarımı, Yardım penceresi.
- [x] **Görsel doğrulama altyapısı:** `tools/ui_shots.gd` (Ayarlar, Yardım, dock senaryoları; iki dil, geniş / dar, ölçek, açık tema; taşma denetimi), `tools/ui_snapshot.ps1` + `tools/ui_compare.gd` (sürüm arşivi ve yan yana karşılaştırma raporu), `take_editor_screenshot(region=sidebar)` ile gerçek editör görüntüsü (MCP).
- [x] **Kalite testi:** `tests/test_ui_quality.gd` (sabit değer, tema dışı renk, sahnede geçersiz kılma, varyasyon tanımı, iki palet, kontrast, gerekçesiz `FOCUS_NONE`).
- [x] **Editör duman testi:** `tools/editor_smoke.ps1` gerçek editörde paneli, temayı, Ayarlar'ı ve Yardım'ı denetler, gerçek görüntüleri kaydeder; kişisel config ve `project.godot` geri yüklenir.
- [x] **Hata bildirme:** Yardım, Ayarlar → Genel ve `/bug`; yerel zip (ortam, maskeli ayarlar, sohbet kaydı, log, panel görüntüsü), hiçbir şey kendiliğinden gönderilmez.
- [x] **Bağlam bütçesi:** yalnız sağlayıcının bildirdiği token sayılarıyla gösterge ve koruma (%80'de sıkıştırma, %95'te uyarı).
- [x] **CI:** Linux'ta gizli klasör hatası düzeltildi (387cbf7'den beri kırmızıydı); başarısızlık satırları oturum açmadan okunabilen açıklama olarak basılır.
- [ ] **Sonra:** gerçek editörde köprü ile uçtan uca görsel doğrulama; açılır kartlarda yükseklik animasyonu ve durum geçişleri; piksel karşılaştırmayı teste çevirmek yalnız ihtiyaç ölçülürse (şimdilik rapor).

---

## 📍 Faz 10: Alt Ajanlar (Subagents) (Planlandı 🗓️)

Ana ajan, bir alt görevi kendi bağlamı, adım bütçesi ve kısıtlı araç seti olan bir alt ajana devreder; alt ajan ana ajana yalnızca kısa bir özet döner.

**Önkoşul:** Refactor Faz 2 — `AgentRunner` birden çok kez, birbirinden bağımsız oluşturulabilmeli (telemetri, bekleyen onay durumu ve yanıt işleme ayrılmış olmalı). Durum: kodda karşılandı (`AgentTelemetry`, `PendingInteraction`, `AgentHost`, `RunnerIndependenceTests`); `main`'e birleştirildi (PR #3); canlı 9Router doğrulaması yerelde bekliyor. Runtime sahipliği runner başına: Stop yalnızca o runner'ın başlattığı oyunu durdurur (`docs/REFACTOR_PLAN.md` bulgu #14). Runtime izleme durumu (tek oyun) hâlâ ortaktır.

- [ ] **`delegate_task` aracı:** Ana ajan alt görevi, hedef ve araç setiyle başlatır; sonuç tool result olarak döner (ham çıktı ana bağlama girmez).
- [ ] **Salt okuma ile başlangıç:** İlk sürümde alt ajanlar yalnızca okuma / arama / inceleme araçları kullanır. Sahne ve dosya yazımı ana ajanda kalır (Undo/Redo tek sıradan geçer; eşzamanlı yazıcı yok).
- [ ] **Uzman profiller:** Sahne inceleyici, proje araştırmacısı, test çalıştırıcı, kod inceleyici (her biri ayrı talimat + araç seti).
- [ ] **Bütçe ve güvenlik:** Alt ajan başına adım ve token sınırı, iptal (Stop tüm ağacı durdurur), PathPolicy ve PermissionPolicy aynen geçerli.
- [ ] **Arayüz:** Alt ajan çalışması ana akışta iç içe, katlanabilir bir activity grubu olarak görünür; transcript ve export'ta ayrı bölüm olarak yer alır (Chat Export invariantı, AGENTS.md §7).
- [ ] **Paralel araştırma (sonraki adım):** Birden çok salt okuma alt ajanı aynı anda.

---

## 📍 Faz 11: Çift Başlı Mimari - Antigravity Eklentisi (Faz 1-2 Tamamlandı ✅, 2026-10-30)

Unity Technologies'in Antigravity için resmi eklenti yayınlamasının ardından Godot AI Sidebar iki başlı çalışır: **baş 1** editördeki `ChatDock`, **baş 2** Antigravity'deki ajan; ikisi aynı 6570 portundaki MCP köprüsünü ve aynı skill'leri kullanır.

- [x] **Antigravity eklentisi:** `~/.gemini/config/plugins/godot-ai-sidebar/` (`plugin.json` "Godot Engine" v1.0.0, `mcp_config.json` → `http://127.0.0.1:6570/mcp`, `rules/AGENTS.md`, `README.md`).
- [x] **Skill aktarımı:** sidebar'ın yerleşik skill'leri (v3.2'de 13) eklentiye kopyalanır (`tools/sync_antigravity_plugin.ps1`).
- [x] **Yeni skill'ler (eklentiye özgü):** `godot-navigation-ai`, `godot-2d-physics`, `godot-3d-physics`, `godot-ui` (yönlendirici), `godot-ui-theme`, `godot-2d-pixel-perfect`, `godot-audio-buses`; her biri `SKILL.md` + `references/recipes.md`. Eklentide toplam 18 skill.
- [ ] **Faz 3 - sıfır yapılandırma:** köprü açılınca port + token'ı `~/.gemini/godot-bridge.json`'a yazmak; `mcp_config.json` şimdilik `GODOT_SIDEBAR_TOKEN` ortam değişkenini okur.
- [ ] **Kalan 32'lik matris:** `godot-sprite-frames`, `godot-texture-atlas`, `godot-nine-patch`, `godot-world-environment`, `godot-compositor-effects`, `godot-fonts-typography`, `godot-web-export`, `godot-localization`, `godot-multiplayer` ve diğerleri (rapordaki sıra).
- [ ] **Yeni skill'leri sidebar'ın kendi `skills/` klasörüne almak:** önce `test_skills` / `test_skill_tool_names` kapılarından geçirilmeli.

