---
name: pixel-asset-generation
description: Parametrik ve motor-öncelikli piksel varlık üretimi (Engine-First Parametric Pixel Asset Generation). Claude Code, Codex, Antigravity ve OpenCode genelinde ham piksel matrisi yazımını yasaklar; matematiksel çizim fonksiyonları, dikey simetri, yerel CPU rasterizasyonu ve sıfır kalite kaybı ile %90+ token tasarrufu sağlar. Kullanım tetikleyicileri: 'pixel art üret', 'sprite çiz', 'sandık ikonu yap', 'kart çerçevesi üret', 'pixel asset üret', 'loot sprite', 'ikon çiz', 'generate pixel art', 'pixel-asset-generation', 'prosedürel piksel'.
---

# 🎨 Parametrik Piksel Varlık Üretimi (Pixel Asset Generation)

Bu beceri; Antigravity, Claude Code, Codex ve OpenCode dahil tüm CLI ajanlarında **oyun spriteları, kullanıcı arayüzü (UI) çerçeveleri, sandıklar, kristaller, yetenek ikonları ve piksel varlıkları** üretilirken uygulanacak zorunlu parametrik standardı belirler.

---

## 🚫 1. Sıfır Ham Matris İlkesi (Zero Raw-Grid Invariant)

* **Kesin Yasak:** LLM sohbet bağlamında (context) satır satır piksel koordinatı `p(x, y, '#hex')` basmak veya 32×32'lik devasa karakter dizisi matrisleri (`"....ggg... \n ..ggGGg..."`) yazmak **KESİNLİKLE YASAKTIR**.
* **Gerekçe:** 32×32 bir sprite 1.024 pikseldir. Bu pikselleri model context'inde metin olarak dökmek ve her pikselin rengini düşünce zincirinde (thinking) tartışmak:
  * Sprite başına **5.000 – 15.000 token** tüketir,
  * Oturum saatlik kotasını 10-15 dakikada tüketip rate-limit patlamasına yol açar,
  * Çıktıyı asimetrik ve hataya açık hale getirir.

---

## ⚡ 2. Parametrik ve Motor-Öncelikli Yaklaşım (Engine-First Decoupling)

Piksel çizimini model yapmaz; **model yerel çizim motoruna (pxl.js / Canvas DSL) fırça fonksiyonu yazar**.

```
┌─────────────────────────────────────────────────────────────┐
│ 1. LLM (Ajan)                                               │
│    Sadece 15-30 satırlık matematiksel algoritma üretir:     │
│    `drawBox`, `fillDiamond`, simetri döngüsü, renk paleti.  │
│    (Tüketim: ~300 - 500 token, Süre: 5-10 saniye)           │
└──────────────────────────────┬──────────────────────────────┘
                               │
                               ▼
┌─────────────────────────────────────────────────────────────┐
│ 2. YEREL ÇALIŞMA ZAMANI (CPU / TypeScript / Node.js)         │
│    Kodu yerel makinede koşturur (`npm run build`).          │
│    1.024 pikseli mikrosaniyede hesaplar, PNG'yi basar.      │
│    (Sıfır token maliyeti, sıfır kalite kaybı, %100 keskin)   │
└─────────────────────────────────────────────────────────────┘
```

---

## 📐 3. Zorunlu Parametrik Çizim Reçeteleri

Sprite üretirken aşağıdaki geometrik yardımcı fonksiyonları (`helpers`) tanımla ve kullan:

### A. Geometrik Primitifler ve Sınırlar
```typescript
// İçi dolu dikdörtgen
function drawBox(px: (x: number, y: number, col: string) => void, x: number, y: number, w: number, h: number, col: string) {
  for (let dy = 0; dy < h; dy++) {
    for (let dx = 0; dx < w; dx++) {
      px(x + dx, y + dy, col);
    }
  }
}

// Çerçeve (kenarlık)
function strokeBox(px: (x: number, y: number, col: string) => void, x: number, y: number, w: number, h: number, col: string, thick = 1) {
  for (let t = 0; t < thick; t++) {
    for (let dx = 0; dx < w; dx++) {
      px(x + dx, y + t, col);
      px(x + dx, y + h - 1 - t, col);
    }
    for (let dy = 0; dy < h; dy++) {
      px(x + t, y + dy, col);
      px(x + w - 1 - t, y + dy, col);
    }
  }
}

// Eşkenar Dörtgen / Kristal / Mücevher
function fillDiamond(px: (x: number, y: number, col: string) => void, cx: number, cy: number, r: number, col: string) {
  for (let dy = -r; dy <= r; dy++) {
    const span = r - Math.abs(dy);
    for (let dx = -span; dx <= span; dx++) {
      px(cx + dx, cy + dy, col);
    }
  }
}
```

### B. Dikey Simetri Kuralı (Mirroring)
Karakterler, kalkanlar, kılıçlar, sandıklar ve kristaller dikey eksende simetriktir.
* **Kural:** Asla sprite'ın iki yarısını birden elle yazma. 
* Ya `pxl` içindeki `mx: true` özelliğini kullan,
* Ya da x koordinatını simetrik yansıtan döngü yaz:
```typescript
function drawSymmetric(w: number, h: number, plotHalf: (x: number, y: number) => string | null) {
  const mid = Math.floor(w / 2);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x <= mid; x++) {
      const col = plotHalf(x, y);
      if (col) {
        setPixel(x, y, col);
        setPixel(w - 1 - x, y, col); // Karşı tarafa otomatik ayna
      }
    }
  }
}
```

### C. Seviye ve Nadirlik Paletleri (Rarity Color Ramping)
Aynı sprite'ın farklı nadirlik (common, rare, epic, legendary) sürümlerini yeniden çizme; tek bir fonksiyonu palet parametresiyle çağır:
```typescript
const RARITY_PALETTES = {
  common:    { base: "#3a3d40", mid: "#5a5e63", light: "#8a8f96", hi: "#c4cbd4" },
  rare:      { base: "#1e3a5f", mid: "#2962ff", light: "#64b5f6", hi: "#e3f2fd" },
  epic:      { base: "#3e1b5b", mid: "#8e24aa", light: "#ba68c8", hi: "#f3e5f5" },
  legendary: { base: "#5d4037", mid: "#ff8f00", light: "#ffd54f", hi: "#fff8e1" }
};
```

---

## 🧠 4. Düşünme Bütçesi Disiplini (Reasoning Overhead Control)

* Piksel sanatı matematiksel koordinat ve renk geçişidir; felsefi veya spekülatif bir mantık ispatı değildir.
* **Yasak:** Düşünce zincirinde (thinking / scratchpad) 50.000 token boyunca estetik kaygıları, renk harmonisini ve piksel koordinatlarını satır satır tartışmak.
* **Doğru Uygulama:** 
  1. Hedef ebadı ve renk rampını belirle (1-2 cümle).
  2. Geometrik adımları kur (taban, gölge, parıltı, kenarlık).
  3. Doğrudan parametrik TypeScript/JavaScript kodunu yaz.

---

## 🔄 5. Standart İş Akışı

1. **Hedef Dosyayı Tespit Et:** Projedeki varlık motoru dosyasını bul (örn: `art/arena.px.ts` veya `tools/generators/`).
2. **Cerrahi Olarak Genişlet:** Dosyayı baştan sona silip yazma. En alta yeni parametrik fonksiyonu ekle (`registerLootSprites(p)`).
3. **Yerel Derleme ve Test:**
   ```bash
   npm run build  # veya node bin/pxl.js build
   ```
4. **Görsel Doğrulama:**
   Üretilen görseli projenin `screenshots/` klasörüne kaydet veya ASCII/preview çıktısıyla doğrula. Görmeden görevi tamamlandı sayma.
5. **✨ Made by Halil Emre Senkronizasyonu:**
   Üretim bittiğinde merkezi galeri manifestosunu güncelle:
   ```bash
   node "C:\Users\Halil Emre\Desktop\GitHub\tools\pixel-studio\gallery\sync.mjs"
   ```
   Tüm üretilen varlıklar otomatik olarak `Made by Halil Emre` imzasıyla merkezi galeride (`pixel-studio\gallery`) anında listelenir.
