---
name: foliage-3d-pipeline
description: "Harvested workflow: Fable 5.2 Built a Workflow That Turns Photos Into AAA-Quality Foliage for Unity. Full Guid (Blender, Unity, Meshy AI, Nano Banana Pro, Hermes Agent)."
---

# Fable 5.2 Built a Workflow That Turns Photos Into AAA-Quality Foliage for Unity. Full Guid

> `safe-skill harvest` tarafından otomatik olarak yapılandırıldı ve S0/S1 güvenlik kapısından geçirildi.

| Özellik | Değer |
| :--- | :--- |
| **Kaynak Türü** | `x_post` |
| **Kaynak URL** | https://x.com/Stefan_3D_AI/status/2124152437493969090 |
| **Yazar** | @Stefan_3D_AI |
| **Tarih** | Sat Nov 21 14:46:20 +0000 2026 |
| **Tespit Edilen Yığın** | Blender, Unity, Meshy AI, Nano Banana Pro, Hermes Agent, Fable, Claude, Fable 5.2 via Hermes Agent, Meshy AI (Smart Low Poly, 2.5T), Unity 6 URP |

---

## 1. İş Akışı Diyagramı

```mermaid
flowchart LR
    A["1. Girdi & Referans Hazırlığı"]
    B["2. Üretim (Blender + Unity)"]
    C["3. Optimizasyon & LOD / Kalite Kontrol"]
    D["4. Hedef Motora Aktarım"]
    A --> B
    B --> C
    C --> D
```

---

## 2. Öne Çıkanlar ve Teknik Kısıtlar

- 18 plant models. A grass blade is 18 triangles and bends in the wind
- Three LODs: a tulip is 500, 250 and 100 triangles
- Normal and transmission maps, wind masks, a shared atlas
- An ordinary daffodil photo became a usable 3D plant on the first pass

---

## 3. Kaynak İçerik Özeti

```text
Fable 5.2 Built a Workflow That Turns Photos Into AAA-Quality Foliage for Unity. Full Guide and Costs

The idea: one photo in, game-ready plants in any art style out, painted onto Unity terrain with a brush.
Stack: Fable 5.2 via Hermes Agent, Nano Banana Pro, Meshy AI (Smart Low Poly, 2.5T), Blender, Unity 6 URP

Highlights:
• 18 plant models. A grass blade is 18 triangles and bends in the wind
• Three LODs: a tulip is 500, 250 and 100 triangles
• Normal and transmission maps, wind masks, a shared atlas
• An ordinary daffodil photo became a usable 3D plant on the first pass

Cost: $4 of images at 1K, ~8 hours of Fable 5.2 on Extra High (Claude Max)

Full guide: https://www.reddit.com/r/TopologyAI/comments/1y1xp6n/i_built_a_workflow_that_turns_photos_into/
```

## 4. Yerel Ekosistem Uyarlaması (Blender Copilot & Godot 4)

- **3D Modelleme & Topoloji:** Kaynak akıştaki Blender adımları yerel `procedural-3d-pipeline` ve **Blender Copilot** üzerinden parametrik olarak uygulanır.
- **Doku & Haritalar:** Paylaşılan doku atlası (Albedo, Normal, Transmission/Subsurface) ve rüzgar ağırlık maskesi (vertex color `R` kanalı) `.glb` içine gömülür.
- **Godot 4 Aktarımı:** Unity URP adımları yerine Godot 4 `MultiMeshInstance3D` + `StandardMaterial3D` (Subsurface Scattering / Alpha Scissor) veya rüzgar vertex shader'ı (`.gdshader`) kullanılır; LOD'lar Godot 4 otomatik/manuel LOD gruplarına bağlanır.

---

## 5. Kaynak Bağlantılar

- https://www.reddit.com/r/TopologyAI/comments/1y1xp6n/i_built_a_workflow_that_turns_photos_into/
