---
name: pixelfx-godot
description: "Discovered workflow: PixelFX for Godot (Godot 4, pixelfx, Shader/GLSL, Python)."
---

# PixelFX for Godot

| Özellik | Değer |
| :--- | :--- |
| **Kaynak** | https://github.com/norvancc/pixelfx-godot |
| **Yazar** | norvancc |
| **Teknoloji Yığını** | Godot 4, pixelfx, Shader/GLSL, Python |

## Öne Çıkan Adımlar & Kısıtlar

- Typed `.tres` presets, validated parameters and per-instance overrides.
- `PixelFXPlayer2D`: play, pause, restart, seek for analytic effects, speed, looping, fade, completion and cancellation.
- Front/back layers from one simulation; native Node2D positioning, rotation, scale and mirroring.
- Optional bounded LRU cache, incremental prewarming and a bounded player pool.
- Editor preview with automatically discovered effects, Inspector controls, timeline and explicit preset saving.
- Standalone demo, projectile integration example, extension template, tests and packaging tools.
- For the five released effects, download `pixelfx-addon-0.2.0.zip` from [Releases](https://github.com/norvancc/pixelfx-godot/releases). For all 244 source algorithms (52 fully accepted), clone this repository at `main` and use its `addons/pixelfx` directory.
- Copy `addons/pixelfx` into your project's `addons` directory.
- Optionally enable **PixelFX** under **Project → Project Settings → Plugins** for the preview panel. Runtime works with the plugin disabled.
- Add a `PixelFXPlayer2D` node and assign `addons/pixelfx/presets/fireball.tres` to **Effect**.
- [Effect authoring (English)](docs/AUTHORING.md)
- [All 244 effects and presets](addons/pixelfx/docs/CATALOG.md)

## Kaynak Dokümantasyonu

```text
# PixelFX for Godot

**[Open the effect library →](https://norvancc.github.io/pixelfx-godot/#effects)** — preview and download all 244 animated effects. [Wiki & installation](https://github.com/norvancc/pixelfx-godot/wiki)

[![Browse all 244 effects](docs/site/assets/portal-forest.webp)](https://norvancc.github.io/pixelfx-godot/)

The main branch provides **244/244 algorithms and 245 presets**; full acceptance remains **52/244**. Direct numeric kernels and lazy dependency loading have reduced several second-long frame costs to tens of milliseconds. The eight focused B2 effects now measure about 29–30 effect updates per second in a visible M4 Pro window with frame caching disabled; other catalog entries still exceed the CPU budget. The local regression covers 6,500 native pixel cases and 979 editor assertions. Pixel and sampled lifecycle checks are separate from real-time readiness; see the [acceptance review](docs/plans/native-acceptance-review.zh-CN.md) and [native migration notes](addons/pixelfx/FULL_MIGRATION.md).


[![CI](https://github.com/norvancc/pixelfx-godot/actions/workflows/ci.yml/badge.svg)](https://github.com/norvancc/pixelfx-godot/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/norvancc/pixelfx-godot?include_prereleases)](https://github.com/norvancc/pixelfx-godot/releases)

**An unofficial Godot port of [patch-gg/pixelfx](https://github.com/patch-gg/pixelfx): procedural pixel effects rendered natively in GDScript.**

[中文说明](README.zh-CN.md) · [Quick start](#quick-start) · [API](addons/pixelfx/docs/API.md) · [Add an effect](docs/AUTHORING.md) · [Roadmap](ROADMAP.md)

![Native Godot B2 simulation effects](docs/images/b2-simulations-effects.png)

[Watch the 13-effect native simulation preview](https://github.com/user-attachments/assets/6d2cb744-abb6-4832-ac10-51044966b747)

Based on upstream **PixelFX 0.3.0**, pinned at [`a841596`](https://github.com/patch-gg/pixelfx/tree/a84159688af3ca37a4be05a0d422b94451b2e24e). Original work by Patch and Hugo Duprez; see [attribution](NOTICE.md) and [source hashes](addons/pixelfx/provenance.json). This project is independently maintained and is not an official upstream release.

[Animated effect library — all 244 GIFs](https://norvancc.github.io/pixelfx-godot/#effects) · [Wiki](https://github.com/norvancc/pixelfx-godot/wiki) · [Getting started](https://github.com/norvancc/pixelfx-godot/wiki/Getting-Started)

## Status

**The fully accepted subset includes 52 native effects; the latest published release, 0.2.0, contains five.** The pinned upstream catalog contains 244 effects; the new 192 ports await full acceptance. Arcane Fireball is a palette preset and does not count as another algorithm.

The first B2 slice added 20 native ports: seven fire effects, ten projectiles/muzzle effects and three water effects. The fully accepted catalog contains **52/244** effects (192 awaiting full acceptance). That first slice has five stateful ports and fifteen analytic loops. See the [B2 acceptance record](addons/pixelfx/validation/b2.json) and run `demos/pixelfx/b2_gallery.tscn`. A second B2 slice adds eight analytic ice/water effects. This slice adds thirteen isolated simulations; B2 is 41/49 complete, with 8 effects still pending. See the [simulation review](docs/plans/b2-simulations-review.zh-CN.md) and [acceptance record](addons/pixelfx/validation/b2-simulations.json). See the [ice/water review](docs/plans/b2-elements-review.zh-CN.md) and [acceptance record](addons/pixelfx/validation/b2-elements.json). These source additions have not been released as a new version.

B1 adds six probe effects with upstream RGBA comparisons, native visual evidence and lifecycle tests. See the [migration ledger](docs/migration-status.json) and [B1 acceptance record](addons/pixelfx/validation/b1.json).

| Source batch | Algorithms | Lifecycle | Demo scene |
| --- | ---: | --- | --- |
| B0 / release 0.2.0 | 5 | 5 analytic loops | `demos/pixelfx/gallery.tscn` |
| B1 / unreleased | 6 | 2 analytic loops, 4 stateful one-shots | `demos/pixelfx/b1_gallery.tscn` |
| B2 first slice / unreleased | 20 | 15 analytic loops, 5 stateful one-shots | `demos/pixelfx/b2_gallery.tscn` |
| B2 ice/water / unreleased | 8 | 8 analytic loops | `demos/pixelfx/b2_elements_gallery.tscn` |
| B2 simulations / unreleased | 13 | 13 stateful one-shots | `demos/pixelfx/b2_simulations_gallery.tscn` |

The fully accepted subset c
```
