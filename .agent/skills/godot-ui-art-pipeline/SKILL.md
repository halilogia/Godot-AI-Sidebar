---
name: godot-ui-art-pipeline
description: >-
  Use whenever creating, redesigning, or polishing UI/HUD/Menus in any Godot 4 game to prevent soulless "2000s programmer art" (flat StyleBoxFlat boxes). Enforces the 7-phase industry studio pipeline: Art Bible & Display Typography, 9-Slice Beveled Textures (StyleBoxTexture), Theme Compiler, Tactile Spring Juice (TRANS_SPRING squish, lagging ghost bars, pitch-varied audio), Illustrated Art Foundry Medallions & Crests, Declarative .tscn Component Scenes, and UI Telemetry + Screenshot Verification. FORBIDS sycophancy/prompt anchoring - never repeat the user's suggestions back as validation; radical truth, critical evaluation, separate fact/inference/guess, do not overpraise.
---


# 🎨 Godot 4 Premium UI & Art Pipeline (`godot-ui-art-pipeline`)

## ⚠️ RADICAL TRUTH & ANTI-SYCOPHANCY (KURAL KOLONU)

Bu beceriyi kullanırken **Aşağıdaki yasaklara kesin uyulmalıdır**:

1. **Yaranmacılık (Sycophancy) Yasak:** Kullanıcının sunduğu her fikir, araç veya tercih otomatik olarak "doğru, harika, kesinlikle kullanmalısınız" şeklinde **onaylanamaz / pohpohlanamaz**. Her önerinin artıları ve eksileri bağımsız olarak değerlendirilmelidir.
2. **Prompt Anchoring (Çıpalama) Yasak:** Kullanıcı prompt içinde geçerli bir isim (örneğin "Figma", "Stitch", "Canva") veya bir konsept (örneğin "AI buton üret") geçirdiğinde, model o kelimelere kilitlenip onları sadece süsleyerek geri döndürmez. Sektör standardı ve gerçek stüdyo uygulamaları (Subway Surfers, Clash Royale) bu kelimelerle çelişiyor olsa bile **gerçeklik kontrolü yapılmalı ve doğru bilgi verilmelidir**.
3. **Fark/İnferans/Aykiri Ayrımı:**
   - **Gerçek (Fact):** Doğrulanabilir, kanıta dayalı bilgiler (örneğin: "Subway Surfers'ın butonları 3D render'lı").
   - **İnferans (Inference):** Mantıksal çıkarım (örneğin: "Bu nedenle bizim projemizde de 3D render kullanmalıyız").
   - **Tahmin/Guess (Aykırı):** Kanıtı olmayan spekülatif bilgiler.
4. **Aşırı Övgü (Overpraise) Yasak:** Kullanıcının kodu, fikri veya projesi için gereksiz, yapay ve abartılı övgü ifadeleri ("Harikasınız!", "Mükemmel bir iş!", "Kusursuz!") kullanılmaz. Eleştiri ve iyileştirme önerileri dengeli ve yapıcı olmalıdır.

---

Godot'ta yalnızca `StyleBoxFlat` ile düz renkli dikdörtgenler çizmek "Tesisat (Plumbing)" işidir; ortaya çıkan sonuç 2000'lerden kalma ruhsuz "programmer art" olur. Gerçek oyun hissi (Hades, Balatro, Survivor.io, Clash Royale, Brotato kalitesi) **Malzeme + Tipografi + Fiziksel Tepki (Juice) + Ses + Cila** birleşimiyle üretilir.

Her Godot arayüz görevinde aşağıdaki **5 Aşamalı Üretim Hattı (Pipeline)** zorunludur:

---

## Aşama 1: Görsel Kimlik (Art Bible) & Karakteristik Tipografi
1. **Varsayılan Font Yasağı:** Godot'un standart sistem fontuyla asla oyun arayüzü teslim edilmez.
2. **Display vs. Body Font:**
   - Başlıklar, sayaçlar ve butonlar için oyunun ruhunu yansıtan kalın bir **Display Font** (`res://assets/fonts/display.ttf`) bağlanır.
   - Optik ağırlık için `Label` ve `Button` üzerinde **4–7 px koyu kontur (`outline_size`)** ve **2–4 px dikey gölge (`shadow_offset_y`)** tanımlanır.

---

## Aşama 2: 9-Slice Dokular (`StyleBoxTexture` > `StyleBoxFlat`)
1. **Düz Kutu Yasağı:** Ana butonlar, kart çerçeveleri, ana paneller ve ilerleme çubukları düz `StyleBoxFlat` olamaz.
2. **9-Slice Varlık Üretimi (`tools/generate_ui_textures.py` veya Hazır Sprite Seti):**
   - Projede özel çizilmiş doku yoksa, PIL (2x supersampling + Lanczos downsampling) ile yüksek kontrastlı 9-slice `.png` dokular (`res://assets/ui/textures/`) sentezlenir:
     - **Üst Kenar Yansıması (Specular Rim):** İlk 2-3 pikselde yarı-saydam beyaz cam parıltısı.
     - **Gövde Gradyanı:** Üstten alta doğru derinleşen renk geçişi.
     - **3D Alt Pah (Bevel Shelf):** Normal durumda altta 3-4 piksellik koyu fiziksel kalınlık; `pressed` durumunda içe göçmüş (inset shadow) doku.
     - **Köşe Braketleri / Çentikler:** Panellerde temaya uygun köşe vurguları.

---

## Aşama 3: Merkezi Tema Derleyicisi (`tools/build_theme.gd` -> `res://ui/theme.tres`)
1. Dokular `StyleBoxTexture` içine `texture_margin_left/right/top/bottom = 14..18` ile kilitlenir; böylece her çözünürlükte köşeler bozulmadan esner.
2. Headless derlemede `.import` gecikmelerine takılmamak için dokular `ImageTexture.create_from_image(Image.load_from_file(...))` ve fontlar `FontFile.load_dynamic_font(...)` ile doğrudan bağlanıp `res://ui/theme.tres` olarak kaydedilir.

---

## Aşama 4: Fiziksel ve İşitsel "Juice" (Game Feel)
Arayüz statik bir resim değildir; oyuncunun dokunuşuna fiziksel tepki vermelidir:
1. **Tactile Squish & Spring (Ezilme ve Yaylanma):**
   - `pivot_offset = size * 0.5` (`resized` sinyaline bağlı).
   - `button_down`: `Vector2(0.95, 0.93)` boyutuna `0.05s` içinde `TRANS_QUAD` ile ezilir.
   - `button_up`: `Vector2.ONE` boyutuna `0.18s` içinde `TRANS_SPRING` (`EASE_OUT`) ile yaylanarak döner.
2. **Lagging Ghost Bar (Hayalet Can/İlerleme Çubuğu):**
   - Can veya Boss HP düştüğünde üstteki asıl bar anında inerken, alttaki parlak sarı/beyaz hayalet bar `0.08s` bekleyip `0.42s` içinde (`TRANS_CUBIC`, `EASE_OUT`) arkasından erir.
3. **Counter Pulse & Staggered Deal:**
   - Altın veya asker sayısı arttığında sayaç etiketi `1.25x -> 1.0x` (`TRANS_BACK`) nabız atar.
   - Kart seçim ekranında kartlar sırayla (`i * 0.05s` gecikmeyle) `0.84x -> 1.0x` (`TRANS_BACK`) büyüyerek dizilir (alfa 0 bırakılıp hayalet buton oluşturulmaz!).
4. **Organik Ses (`AudioManager` Pitch Jitter):**
   - Tıklama sesleri her basışta `randf_range(0.95, 1.06)` perde (pitch) değişimiyle çalınır; mekanik tekrar hissi kırılır.
5. **Seçici Shader Cila (Gleam Sweep):**
   - Ana aksiyon butonları (`PrimaryButton`) ve nadir/epik kartların üzerinde çapraz kayan hafif bir ışık yansıması (`GLEAM_SHADER`) çalıştırılır.

---

## Aşama 5: Varlık Dökümhanesi (Art Foundry) & İllüstrasyon Madalyonları
1. **İkon ve Görsel Hikaye Katmanı:** Sadece 9-slice çerçeve yetmez; kartın veya butonun ortasında ruhsuz bir metin yerine renkli, derinlikli bir görsel olmalıdır.
2. **Vektör Silüetten Sanat Varlığına (PIL/OpenCV Compositing):**
   - Vektör SVG silüetleri (`game-icons` / Kenney) doğrudan çiğ haliyle konulmaz.
   - Düşme gölgesi, metalik pahlı çerçeve halkası (beveled ring), radyal gradyan arka plan ve üst parıltı (specular rim) katmanları eklenerek zengin rozet/madalyon varlıklarına (`card_*.png`, `ab_*.png`) dönüştürülür.
3. **Oyun Arması ve Logo (`game_crest.png`):**
   - Ana menüde sadece düz font başlığı olmaz; üstünde yüksek kontrastlı, dış konturu temizlenmiş, parıltılı bir askeri/fantastik arma yer alır.

---

## Aşama 6: Bildirimsel Bileşen Mimarisi (`.tscn` > Prosedürel Kod)
1. **Prosedürel Kod Yasağı:** Kod içinde (`_ready()` veya fonksiyonlarda) yüzlerce satırlık `VBoxContainer.new()`, `Label.new()` zincirleriyle arayüz inşa edilmez.
2. **Atomik Sahne Bileşenleri (`res://ui/components/*.tscn`):**
   - Tekrar eden tüm UI öğeleri kendi bağımsız sahnesine ve tip korumalı kontrolcüsüne sahiptir:
     - `upgrade_card.tscn` + `upgrade_card.gd`
     - `game_logo.tscn` + `game_logo.gd`
     - `stat_badge.tscn` + `stat_badge.gd`
   - Ana ekranlar (`screens.gd`, `hud.gd`) yalnızca `.instantiate()` eder ve `.call("configure", data)` ile veri aktarır.
3. **Erişilebilirlik ve Odak (Focus & Shortcuts):**
   - Focus stili asla opak çerçeveyle içeriği ezemez; şeffaf merkezli ince parlak halka (`StyleBoxFlat`) kullanılır.
   - Klavye (1/2/3) ve gamepad kısayolları, doğrudan butonun tıklanma döngüsünü (`_pick()`) çalıştırır.

---

## Aşama 7: Telemetri ve Görsel Kalite Kapısı (Quality Gate)
1. **Telemetri Denetimi (`audit_ui_layout` & `audit_ui_touch`):**
   - Container otorite ihlali (P0/P1) = **0**.
   - Dokunmatik hedef skoru (min 48x48 px, 8px boşluk) = **100/100**.
   - Görünmez/hayalet interaktif düğme (`INTERACTIVE_ZERO_ALPHA`) = **0**.
2. **Görsel Kanıt (`capture.gd` / `capture_ui_preview`):**
   - Arayüz ekranlarının gerçek oyun içi PNG görüntüleri alınır ve gözle denetlenir.
