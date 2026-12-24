---
trigger: always_on
description: Ekran kaydı ve ekran görüntüsü araçlarını oyun projesinin dışında, Godot AI Sidebar içinde tut.
---

# Ekran Kayıt ve Görüntü Alma Sınırı

- Oyun projelerinin içine (`tools/capture.gd`, `tools/devlog_clip.gd`, `screenshots/` vb.) ekran görüntüsü veya video kayıt kodu ekleme.
- Ekran görüntüsü için önce MCP `screenshot` aracını, video kaydı için eklenti içindeki `addons/godot_sidebar_ai/core/capture/game_clip.ps1` betiğini kullan.
- Oyun projesi içinde yalnızca oyunun kendi çalışma kodu, sahneleri, varlıkları ve testleri yer almalıdır.
