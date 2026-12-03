---
name: spritekiln
description: "Discovered workflow: SpriteKiln (Blender, Godot 4, Unity, Shader/GLSL, MCP, Python)."
---

# SpriteKiln

| Özellik | Değer |
| :--- | :--- |
| **Kaynak** | https://github.com/LucasJRamos/spritekiln |
| **Yazar** | LucasJRamos |
| **Teknoloji Yığını** | Blender, Godot 4, Unity, Shader/GLSL, MCP, Python |

## Öne Çıkan Adımlar & Kısıtlar

- **Consistent by construction.** One camera, one light and one palette for every asset, in every
- **Cheap to change.** "Make the hat bigger" or "slow down the windup" is a one-line edit, not a redraw of
- **Game-ready.** Per-frame durations, events (`hit`, `step_l`, `windup`) on the right frame, sockets
- **Made for AIs.** One set of instructions for every assistant, an MCP server whose tools return images,
- **Pure Python, any OS.** numpy, Pillow and PyYAML; no GPU, no Blender. Tested on Windows, macOS and
- **Traits that stay:** tie what must not be lost ("the amber lens") to its parts with `review.keep`, and
- **Motion on one sheet:** `spritekiln arcs` draws a clip's frames as ghosts with the paths of hands, feet
- **Closer to the splash:** `ref compare` says where the sprite's colour departs from the art.
- **Lighter on your AI:** `pose --changes` shows only the directions an edit changed; Claude Code agents read
- **Sharper forms:** extruded and revolved profiles, tubes, shells and cuts give blades, plates, brims and
- **Materials that read:** finishes (metal, soft, matte, glossy) with highlights, creases and edge lights,
- **Your style, applied:** the renderer applies the project's outline, shading (soft, flat, toon), inner

## Kaynak Dokümantasyonu

```text
<p align="center">
  <img src="showcase/huntress/from_this_to_this.png" alt="A splash art of a gunslinger next to her pixel-art sprite in 8 directions" width="100%">
</p>

# SpriteKiln

**English** | [Português (BR)](README.pt-BR.md) | [한국어](README.ko.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md)

**Animated pixel-art sprites from procedural 3D models, made to be driven by coding AIs.**

A character is a small YAML file: a skeleton, 3D shapes, materials and animations. SpriteKiln renders
it into pixel art in 8 directions (top-down 3/4) or in profile (side view), with exact frame timing,
gameplay events, attachment points, a normal map for dynamic light and an emissive layer, ready for Godot,
Unity, MonoGame or any engine that reads Aseprite sheets.

You do not have to write the YAML. Your coding assistant (Claude Code, Codex, Gemini, Copilot, Cursor) does,
from a description or a splash art: it edits the spec, renders, **looks at the images** and fixes what it
sees. You direct.

<p align="center">
  <img src="showcase/thor/turnaround.gif" alt="Thor, a storm god with a hammer, idling in 8 directions" height="220">
  <img src="showcase/ranger/turnaround.gif" alt="A ranger with mechanical arms and a war crossbow, idling in 8 directions" height="220">
  <img src="showcase/rin-7/run.gif" alt="RIN-7, a cyberpunk duelist, running in both side-view profiles" height="220">
  <br>
  <sub>Thor (top-down, 100 px tall) · the Ranger (top-down, 64 px) · RIN-7 (side view, 48 px): made from splash arts by Claude Code with SpriteKiln. <a href="#showcase">More below</a>.</sub>
</p>

## Why
- **Consistent by construction.** One camera, one light and one palette for every asset, in every
  direction and frame. No drift between the north-east walk and the south-west attack.
- **Cheap to change.** "Make the hat bigger" or "slow down the windup" is a one-line edit, not a redraw of
  300 frames.
- **Game-ready.** Per-frame durations, events (`hit`, `step_l`, `windup`) on the right frame, sockets
  (muzzles, hands, impact points), the pivot on the ground for y-sorting, normal and emissive maps.
- **Made for AIs.** One set of instructions for every assistant, an MCP server whose tools return images,
  a JSON Schema for the spec, errors with `file:line:column`, and an art-direction review in numbers for
  assistants that cannot see.
- **Pure Python, any OS.** numpy, Pillow and PyYAML; no GPU, no Blender. Tested on Windows, macOS and
  Linux.

## Install

Python 3.10 or newer. Install the `spritekiln` command with [pipx](https://pipx.pypa.io), which keeps it
isolated and on your PATH:

**Windows** (PowerShell; no Python yet? `winget install Python.Python.3.13`, then open a new terminal)

```powershell
py -m pip install --user pipx
py -m pipx ensurepath
py -m pipx install "spritekiln[mcp]"
```

**macOS** (Terminal, with [Homebrew](https://brew.sh))

```bash
brew install pipx
pipx ensurepath
pipx install "spritekiln[mcp]"
```

**Linux** (Debian/Ubuntu shown; Fedora: `sudo dnf install pipx`, Arch: `sudo pacman -S python-pipx`)

```bash
sudo apt install pipx
pipx ensurepath
pipx install "spritekiln[mcp]"
```

Then open a new terminal and check with `spritekiln --version`. `[mcp]` adds the tools for AI assistants;
`pipx install spritekiln` is enough for the command line alone. For renders about 6× faster, install
`"spritekiln[mcp,fast]"` instead (a compiled renderer; Intel Macs keep the plain one). uv, a virtual
environment, upgrading and troubleshooting: [Install SpriteKiln](docs/tutorials/install.md).

### Upgrade

| You have | Run |
|---|---|
| 0.2 or later | `spritekiln update` in a game folder (it upgrades the way you installed and refreshes that folder's AI instructions), then `spritekiln update --files` in your other game folders |
| 0.1.0 | `pipx upgrade spritekiln` (or `uv tool upgrade spritekiln`), then `spritekiln update --files` in each game folder |
| any, to add the fast renderer | `pipx install --force "spritekiln[mcp,fast]"` (or `uv tool install --force "spritekiln[mcp,fast]"`) |

In a virtual environment on Windows, run `python -m spritekiln update`. Assets rendered again with a new
version can look different (0.3 changed the shading): the [changelog](CHANGELOG.md) says what changed.

## Quick start

The commands are the same on every system.

### 1. Set up your folder (once)

Open a terminal in your game's folder, or in an empty folder if you only want sprites, and tell SpriteKiln
which engine the sprites are for and which AI 
```
