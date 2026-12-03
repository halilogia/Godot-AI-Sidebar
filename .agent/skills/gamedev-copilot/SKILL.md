---
name: gamedev-copilot
description: Use whenever developing, prototyping, modeling, or coding games in Godot or Blender (e.g. "oyun yap", "Godot oyunu", "Blender modelle", "The Hammer", "mekanik kodla", "oyun geliştir"). Enforces using Godot AI Sidebar and Blender Copilot as the core engine tools, and commands Claude Code to enhance/extend these two plugins whenever game requirements arise.
---

# 🎮 Gamedev Copilot (Godot & Blender Oyun Geliştirme Protokolü)

Bu beceri, **Halil Emre** ile Godot Engine ve Blender kullanarak oyun geliştirirken işletilen temel geliştirme standartlarını belirler.

---

## 1. Çekirdek Kural: İki Eklenti Standartı

Tüm oyun geliştirme süreçleri iki yerel eklentimiz üzerinden yürütülür:
1. **Godot AI Sidebar:** (`Desktop/GitHub/extensions/Godot AI Sidebar`)
   - Sahne hiyerarşisi, node ağacı yönetimi, GDScript kod üretimi ve sinyal bağlama bu eklenti üzerinden koordine edilir.
2. **Blender Copilot:** (`Desktop/GitHub/extensions/Blender Copilot`)
   - 3D modeller, prop'lar, materyaller, animasyonlar ve `.glb` dışa aktarma işlemleri bu eklenti üzerinden koordine edilir.

---

## 2. İki Yönlü Genişleme İlkesi (Self-Improving Tools)

Oyun geliştirirken yeni bir mekanik, asset dönüşümü veya Godot/Blender köprü ihtiyacı doğduğunda:
- **Asla geçici harici yamalar yazılmaz.**
- Görev **Claude Code**'a atanır ve Claude Code **doğrudan Godot AI Sidebar veya Blender Copilot kod tabanını geliştirir**.
- Yeni yetenekler önce bu iki eklentiye eklenir, ardından oyun projesinde kullanılır. Böylece her yeni oyun geliştirildiğinde araçlarımız daha güçlü hale gelir.

---

## 3. Çalışma Alanı Standartı

- Oyun projeleri daima `C:\Users\Halil Emre\Desktop\GitHub\games` altında konumlandırılır.
- Diğer projeler kategorisine göre `apps\`, `tools\` veya `extensions\` altına açılır. Kesinlikle `Public` veya `Private` adında klasör açılmaz.
- Godot 4.x standart proje yapısı (`project.godot`, `scenes/`, `scripts/`, `assets/`, `tests/`) korunur.
