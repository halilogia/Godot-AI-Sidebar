---
name: procedural-3d-pipeline
description: Use when designing, generating, or refining 3D models and game assets procedurally in Blender or Godot without manual sculpting (e.g. "3d modelle", "prosedürel modelleme", "greybox to game ready", "blender tarifi", "5 aşamalı modelleme", "voxel asset", "game ready asset", "prosedürel prop", "blender godot pipeline"). Implements the 5-stage recipe from grey boxes to game-ready asset via Blender Copilot and Godot engine export.
---

# 🚚 5 Aşamalı Prosedürel 3D Modelleme Becerisi (Greybox to Game-Ready)

Bu beceri, manuel modelleme veya heykel (sculpting) yapmadan; **parametrik bir kod/reçete (recipe)** üzerinden gri kutulardan (greybox) Godot için hazır (game-ready) 3D oyun varlıkları üretme standartlarını belirler. Kaynak ilhamı: *Alexandr (`sanyaproduction`) — "From grey boxes to a game-ready truck in 5 steps"*.

---

## 1. 5 Aşamalı Prosedürel Modelleme Hattı

```mermaid
flowchart LR
    A["Aşama 1<br/>Blockout / Greybox"] --> B["Aşama 2<br/>Bevel & Form"]
    B --> C["Aşama 3<br/>Boolean & Greeble"]
    C --> D["Aşama 4<br/>Renk & Materyal"]
    D --> E["Aşama 5<br/>LOD & Godot glTF"]
```

### Aşama 1: Temel Kütle ve Hacim (Blockout / Greybox Volumes)
- **Hedef:** Modelin siluetini, temel ölçülerini ve oranlarını belirlemek.
- **İşlem:** İlkel geometriler (Box, Cylinder, Hull) veya voksel hacimlerle şasi, kabin, tekerlek boşlukları ve ana akslar yerleştirilir.
- **Kural:** Erken detay eklenmez. Yalnızca ölçek doğruluğu ve siluet okunabilirliği test edilir.

### Aşama 2: Birincil ve İkincil Eğimler (Beveling & Structural Curvature)
- **Hedef:** Keskin kutu hissini yok edip yapısal, endüstriyel form oluşturmak.
- **İşlem:** Tahribatsız (non-destructive) Bevel Modifiers ve Chamfer açıları uygulanır. Aerodinamik kavisler veya zırh eğimleri parametrik olarak verilir.
- **Kural:** Mesh topolojisi `Subdivision Surface` veya `Weighted Normal` ile temiz tutulur.

### Aşama 3: Boolean Kesiciler ve Yüzey Detayları (Boolean Cutters & Greebles)
- **Hedef:** Mekanik mikro detaylar, kapı çizgileri ve panel hatları eklemek.
- **İşlem:** Parametrik Boolean kesiciler ile cam yuvaları, çamurluklar, ızgara çıtaları, far yuvaları, havalandırma kanalları ve cıvata dizileri açılır.
- **Kural:** Kesiciler tek kullanımlık değil, farklı araç ve prop'larda yeniden kullanılabilir profil koleksiyonu olarak tanımlanır.

### Aşama 4: Renk Kimliği ve Prosedürel Materyaller (Color ID & Shading)
- **Hedef:** UV açma zahmetine girmeden yüksek kaliteli renklendirme.
- **İşlem:** Vertex Color veya Color ID slotları atanır:
  - Gövde boyası (Base coat)
  - Kauçuk / Lastik (Mat, koyu)
  - Cam / Far (Yarı saydam veya parlak pürüzsüz)
  - Metal / Şasi (Aşınma ve metalik değerleri)
- **Kural:** Dokular doğrudan oyun motoru PBR standartlarına (Albedo, Roughness, Metallic) uygun kalır.

### Aşama 5: Optimizasyon, Çarpışma ve Motora Aktarım (Game-Ready & Godot Sync)
- **Hedef:** Modelin tek tıkla veya scriptle Godot'ya aktarılması.
- **İşlem:**
  - Tahribatsız Decimate ve Triangulate uygulanır (poligon bütçesine göre).
  - Basitleştirilmiş çarpışma gövdesi eklenir (`-col` veya `-convcol` son ekiyle).
  - Standart `.glb` (glTF 2.0) olarak doğrudan Godot projesinin `res://assets/` dizinine aktarılır.
- **Kural:** Godot'da model import ayarlarında vertex color ve gölgelendirme doğrulanır.

---

## 2. Araç Entegrasyonu (`Blender Copilot` & `Godot AI Sidebar`)

- **Reçete Düzenleme:** Parametreler Python / Blender Geometry Nodes scripti olarak tutulur.
- **Otomasyon:** Birkaç satır parametre değiştirildiğinde Blender modeli otomatik yeniden inşa eder, Godot taze `.glb` dosyasını anında sahneye çeker.
