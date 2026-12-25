# AGENTS.md — Godot AI Sidebar

Working agreement for any AI agent (Claude, Codex, OpenCode, Antigravity,
Gemini) that touches this repository. Read `CLAUDE.md` for the long form and
`SKILLS.md` for code standards; this file is the short, non-negotiable set.

## What this project is

A Godot 4.7.2+ (4.8 recommended) editor plugin
(`addons/godot_sidebar_ai`, v3.2.0, GPL-3.0) that puts
an autonomous AI game-development agent in a left dock. It reads the scene tree
and selection, writes scenes and GDScript through `EditorUndoRedoManager`, runs
the game, and inspects it while running.

## Layout

```text
addons/godot_sidebar_ai/
  plugin.gd / plugin.cfg     entry point, dock registration
  core/                      engine logic — agent, tools, network, mutations,
                             providers, verification, security, state
  ui/                        presentation only — dock, components, dialogs,
                             theme, presenters, controllers
  skills/ commands/          agent-facing skill markdown and slash commands
tests/                       headless GDScript tests + diagnostics
tools/ scripts/              build, screenshot and verification helpers
docs/ brain/ screenshots/    long-form docs, plans, captured evidence
```

## Non-negotiables

1. **`ui/` renders, `core/` decides.** No network, file or scene mutation from a
   `ui/` script. UI reaches logic through controllers/presenters.
2. **Every editor mutation goes through `EditorUndoRedoManager`.** A change the
   user cannot undo is a bug, not a shortcut.
3. **Validate scripts before they hit disk.** Write, `--check-only`, then attach.
4. **One responsibility per file, ~200 lines ceiling.** New section → new file.
5. **No empty `catch`/`except`.** Log with context or re-raise.
6. **No hardcoded visual values.** Colours, sizes, spacing and motion come from
   `ui/theme/sidebar_theme.gd` and `ui/theme/sidebar_motion.gd` (see `DESIGN.md`).
7. **Surgical edits.** Replace the block, not the file; never delete existing
   comments or architecture notes.
8. **Additive git only.** No `reset --hard`, `push --force`, `clean -fd`.
9. **No single-game files here.** `tools/` holds helpers that work for any game.
   Scripts for one game (sounds, icons, screenshots, playtests) live in that
   game's own `tools/` folder with a `.gdignore`. `test_tools_scope.gd` checks this.

## Definition of done

- `pwsh ./typecheck.ps1` clean (headless parse/type check, no warnings).
- `pwsh ./verify.ps1` green, or the failing test named with its root cause.
- New behaviour has a test under `tests/`; new UI has a screenshot under
  `screenshots/`.
- `TASKS.md` and `CHANGELOG.md` updated in the same change.
- Docs under 200 lines and free of duplicated prose.

## Reporting

State facts, not intentions: commands run, files touched, test output, residual
risk. No apologies, no promises of later fixes, no unverified claims.

## Hafıza
- Oturum başında .agents/memory/MEMORY.md indeksini oku.
