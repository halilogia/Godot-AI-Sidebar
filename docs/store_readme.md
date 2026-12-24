# Godot AI Sidebar

An AI game-development agent embedded directly in the Godot 4 editor dock.

- **Version:** 3.2.0
- **Godot:** 4.7.2 or newer (4.8 recommended)
- **Language:** GDScript projects
- **License:** GPL-3.0-or-later (see `LICENSE`)
- **Full repository & releases:** https://github.com/halilogia/Godot-AI-Sidebar
- **Issues & support:** https://github.com/halilogia/Godot-AI-Sidebar/issues

## What it does

- Reads your open scene tree, selected node, and active script automatically.
- Asks a clarifying question when a request is ambiguous instead of guessing.
- Edits scripts with a line-level diff and validates GDScript before writing to disk.
- Applies scene and node changes through Godot's `EditorUndoRedoManager`, so Ctrl+Z works normally.
- Connects to a running game via a debugger bridge to inspect the live scene tree, node values, and runtime errors.
- Protects sensitive project files (`project.godot`, export settings, `.git`) with a built-in path policy and three approval modes.

## Supported providers

- **OpenAI-compatible backends:** 9Router, OpenRouter, Ollama, LM Studio, or any compatible endpoint.
- **Antigravity CLI:** Official `agy` CLI (must be on `PATH` and signed in; text-only, no vision input).

## Installation

1. Copy `addons/godot_sidebar_ai/` into your Godot project's `addons/` folder.
2. Open **Project -> Project Settings -> Plugins**.
3. Enable **Godot AI Sidebar**.
4. Open the sidebar dock and configure your provider and model in Settings.

## Full repository

This Asset Store package contains only the editor addon (`addons/godot_sidebar_ai/`), `LICENSE`, and this README. Additional development tools, demos, benchmarks, and optional external integrations live in the GitHub repository:

https://github.com/halilogia/Godot-AI-Sidebar

## License

Copyright (C) 2026 Halil Emre (halilogia). Licensed under the GNU General Public License v3.0 or later. See `LICENSE` for the full text.
