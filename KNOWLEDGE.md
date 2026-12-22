# KNOWLEDGE.md — Godot AI Sidebar

Durable, hard-won facts that cost time to learn. Index first; the full notes live
in `docs/KNOWLEDGE.md`, `docs/AI_SHARED_MEMORY.md` and `brain/knowledge.md`.
Add an entry only when it would prevent a repeat mistake.

## Godot editor API (4.7.2 and 4.8)

- Supported engines: `4.7.2-stable` and `4.8-stable` (recommended). Code must parse and
  run on both, so do not call a 4.8-only API without a guard; CI runs both.
- `EditorInterface` is a global singleton — call it directly, not through
  `get_editor_interface()`.
- Use `EditorInterface.get_editor_undo_redo()` (`EditorUndoRedoManager`), never a
  plain `UndoRedo`. Pair `add_do_method` with `add_do_reference(new_node)` or the
  undo path leaks the node.
- Validate a class with `ClassDB.class_exists()`, instantiate with
  `ClassDB.instantiate()`.
- `@tool` scripts run in the editor: guard every side effect with
  `Engine.is_editor_hint()`.
- Main screens are docks since 4.8: `get_editor_main_screen()` is deprecated and no longer
  returns the real main screen, and `ScriptEditor` is an `EditorDock`. New docks use
  `add_dock(EditorDock)`; `add_control_to_dock()` still exists but is deprecated.
- Editor scale is not 1.0 on high-DPI. Store `EditorInterface.get_editor_scale()`
  once and push every size through `AISidebarTheme.fs()` / `px()`.

## Networking / 9Router

- A normal 9Router stream ends with a `finish_reason: "stop"` chunk and then a
  bare TCP FIN — `data: [DONE]` is not guaranteed. Treat `STATUS_CONNECTION_ERROR
  (8)` after a complete buffer as success, not failure.
- On Windows, `http://localhost:PORT` can stall ~30s on IPv6 (`::1`). Normalise to
  `127.0.0.1` and send `Connection: close`.
- Streams must be cancellable; a stopped turn has to close the socket, not just
  ignore the deltas.

## Context & tokens

- Long sessions are compacted, not truncated blindly: keep the system prompt,
  the rule layer and the last successful tool results verbatim.
- Tool results are the biggest context cost. Summarise large scene dumps before
  they enter the history.

## Verification

- Every `.gd` file is checked with `godot --headless --check-only` before it is
  written into the project.
- UI changes are proven with a rendered screenshot (`tools/readme_shots.gd`
  pattern), never by inspection alone.
- Tests run headless; a test that needs a visible window is not a test.

## Known traps

- `ui/` must never mutate the scene tree directly — route through `core/`.
- Tweens outside `sidebar_motion.gd` fail `tests/test_ui_quality.gd`.
- Mojibake in older docs comes from non-UTF-8 saves; write files as UTF-8.
- `plugin.cfg` version and `README.md` badge must move together.
