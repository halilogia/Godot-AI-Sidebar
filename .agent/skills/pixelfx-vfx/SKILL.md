---
name: pixelfx-vfx
description: Kod tabanlı piksel VFX üretimi (patlama, büyü, isabet, çevre efektleri) pixelfx hattıyla; efekt yazma, doğrulama, oyun motoruna hazır sprite sheet export ve kare-kare ekran kaydı. Bu beceri YALNIZCA hareketli efekt içindir; statik sprite/tile/sahne için pxl-pixel-art kullan.
---

> Tetikleyiciler: "piksel vfx", "patlama efekti", "büyü efekti", "hareketli efekt", "pixelfx", "sprite sheet vfx"


# pixelfx VFX — hareketli piksel efekt hattı

Statik sanat ile VFX farklı işler:

| iş | araç |
|---|---|
| sprite, karakter, item, tile, tileset, sahne | `pxl-pixel-art` skill'i (pxl DSL) |
| patlama, büyü, isabet, kalkan, zehir, çağrı, çevre VFX | **bu beceri (pixelfx)** |

pixelfx'te efekt bir resim değil, `create(o)` döndüren bir JS dosyasıdır. Her karede
`update(dt)` + `draw(painter)` çalışır; çizim iki buffer'a gider: renk + additive ışık.

## Konumlar (mutlak, cwd'den bağımsız)

- Merkezi Çatı Hub: `C:\Users\Halil Emre\Desktop\GitHub\tools\pixel-studio`
- Bizim repo: `C:\Users\Halil Emre\Desktop\GitHub\tools\pixel-studio\pixelfx-custom`
- Çekirdek (upstream, 244 efekt, MIT): `C:\Users\Halil Emre\Desktop\GitHub\tools\pixel-studio\pixelfx`
  - `src/core/` — Painter, Particles, Lights, Rng, math/color/ease
  - `src/fx/<kategori>/<ad>.js` — hazır efektler, teknik referans
  - `docs/AUTHORING.md` — sözleşme ve kalite barajı
- pxl (statik sanat): `C:\Users\Halil Emre\Desktop\GitHub\tools\pixel-studio\pxl\bin\pxl.js`
- 100% Senkron Galeri Hub: `C:\Users\Halil Emre\Desktop\GitHub\tools\pixel-studio\gallery`

`pixelfx-custom` çekirdeği `../../../../pixelfx/src/core/index.js` üzerinden import eder.

## İş akışı

```bash
cd "C:\Users\Halil Emre\Desktop\GitHub\tools\pixel-studio\pixelfx-custom"

# 1. iskelet (upstream şablonundan)
node ../pixelfx/tools/new.mjs <kategori>/<ad>
#    dosyayı src/fx/<kategori>/<ad>.js altına taşı, import yolunu
#    ../../../../pixelfx/src/core/index.js yap

# 2. bak (3 tur minimum)
node tools/render.mjs <kategori>/<ad> --max 8 --zoom 6

# 3. doğrula — 0 fail + 0 uyarı olmadan bitmiş sayılmaz
node tools/check.mjs <kategori>/<ad>

# 4. motora hazır çıktı
node tools/sheets.mjs <kategori>/<ad>
#    -> sheets/<kategori>/<ad>.png + .json + index.json

# 5. kayıt (isteğe bağlı, kanıt videosu)
node demo/record.mjs --slug <ad>
#    -> %USERPROFILE%\Captures\<yyyy-mm-dd>\<ad>\take-01.mp4 + .gif + poster.png
```

## Kalite barajı

`check.mjs` şunları ölçer, hepsi geçmeli:

- tuvalin 24 px dışına taşan piksel yok (`size` / `origin` ayarla)
- one-shot efekt `t = duration` anında boşalmış
- loop efektte dikiş yok (`t = 0` ve `t = duration` aynı kare)
- `Math.random()` yok — yalnızca seed'li `Rng`
- kare başına 2 ms bütçesi aşılmıyor

Ek görsel baraj (gözle, 6x zoom):

- efekt koyu **ve** açık zeminde okunuyor (gövde rengi `C[0]` ise siyahta kaybolur — `C[1]`/`C[2]` kullan)
- silüet tek tip değil: boy, kalınlık, kavis bitki başına değişiyor
- beyaz "hero" kare var (temas/patlama anı)
- son kare kirli iz bırakıyor (one-shot ise), loop ise ilk kareye bağlanıyor

## Sık yapılan hatalar

1. **Partikülü y=0'ın altında doğurmak** — `ground` y=0'dır; pozitif y'de doğan partikül zeminden düşer, `px drawn outside canvas` uyarısı verir. `-R.range(0, 6)` gibi negatif y kullan.
2. **Koyu gövde + koyu zemin** — piksel sanatta kontrast paletten gelir, alpha'dan değil.
3. **Tek `pull` değeri ile kafes** — tüm dallar aynı eğriyi kullanırsa düz bir kubbe çıkar. `curl`/`lean`/`sway` değerlerini bitki başına rastgelele.
4. **`--frames`** diye bir bayrak yok; kare seçmek için `--max` / `--zoom`.
5. **`npm run check -- --flag`** — npm'de bayraklar `--` sonrasına yazılır; doğrudan `node tools/check.mjs` çağırmak daha güvenli.

## Çıktı sözleşmesi

`sheets/<id>.json` Aseprite formatındadır:

```json
"pixelfx": { "id": "nature/thorn-snare", "fps": 30, "loop": false,
             "frames": 70, "frameSize": [208,168], "pivot": [104,132], "columns": 8 }
```

- `pivot` = ayakların bastığı nokta; karakterin origin'i ile hizala.
- `loop: true` olanlar Loop, olmayanlar Once + son karede dur.
- Işık katmanı renk sheet'ine **gömülüdür**; ayrı additive PNG üretilmez.
- Dağıtımda `../pixelfx/sheets/LICENSE.txt` + `NOTICE.txt` bulunsun.

## Kayıt kuralı

Ekran kaydı, gif, poster **asla** masaüstüne veya repo köküne yazılmaz.
Tek yer: `%USERPROFILE%\Captures\<yyyy-mm-dd>\<slug>\`. Temizlik: `captures clean`
(7 gün / 2 GB, Geri Dönüşüm Kutusu'na taşır). Repoda kalıcı kanıt: `records/` (git dışı).

## Hazır efektlerden faydalanma

`../pixelfx/src/fx/` altındaki 244 efekt MIT lisanslıdır: teknik ve palet ödünç alınabilir.
Bir dosyadan anlamlı miktarda kod alırsan **lisans başlığını koru** ve kaynak dosyayı belirt.
Adaptasyon yaptığın dosyaların başlığında `adapted from Sprite Fusion` gibi notlar görürsün — onları silme.
