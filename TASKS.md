# TASKS.md - Godot AI Sidebar

Canonical, short-lived task list. Detailed plans live in `brain/plans/`, shipped
history in `CHANGELOG.md`, direction in `ROADMAP.md`. Keep this file under 100
lines and delete finished items once they are in the changelog.

## Now - v3.2.0 release

- [x] Harden release and Store ZIP checks: release reuses `verify.yml` and rejects tag/version mismatches and existing releases; CI builds/verifies the Store ZIP on Linux with portable paths and `.tres`/`.mjs` audit; tools scope test fails on git errors and reports missing game folders as skipped.
- [x] Support Godot 4.7.2 and 4.8 side by side: CI matrix, runtime engine version in the system prompt, `config/features` 4.7, docs.
- [x] Harden Three.js Forge MCP bake: gate custom pipelines behind `allow_pipelines`, enforce project-contained paths, add pipeline timeout/output cap/process-tree kill and MCP annotations.
- [x] Cover the runtime bridge in typecheck with an active class_name instance.
- [x] Add Three.js Forge offline 3D asset pipeline (`tools/three_forge/`, `three_forge_*` MCP tools, `godot-threejs-forge` skill).
- [x] Harden path policy (case-insensitive, `.gitignore`, `user://godot_sidebar_ai`), MCP bridge timeouts/client cap/Content-Length, and multi-summary test output parsing.
- [x] Re-run `pwsh ./typecheck.ps1` and `pwsh ./verify.ps1` on a clean checkout
      of the release tree (after the first-open import step): 309/309 GDScripts + 4/4
      scenes, warnings 3557 in 75 files (37 fewer than baseline), 129 suites /
      969 assertions, `node tests/test_three_forge_mcp.mjs` 7/7 PASS — exact
      numbers are also in the GitHub release note.
- [x] Docs pass: `ARCHITECTURE.md`, `ROADMAP.md`, `CHANGELOG.md` back under the
      200-line ceiling; moved detail to `docs/ARCHITECTURE_*.md` and
      `docs/CHANGELOG_ARCHIVE*.md`; README/README.tr document the clean-clone
      import step.
- [x] Refresh Asset Library metadata (version 3.2.0, icon URL, file counts) in
      `docs/assetlib_submission.md`.
- [x] `DESIGN.md` drift check (2026-12-21): dark/light palette, typography,
      spacing, radii and motion values match `sidebar_theme.gd` /
      `sidebar_motion.gd`; no drift found.

## Pending - external

- [ ] Asset Library submission: resolve GPL eligibility and submit the web form
      (tracked in `docs/assetlib_submission.md`).

## Next - v3.3

- [ ] Live-scene inspection: pass multiple viewports and the selected 3D camera
      to the agent instead of only the edited scene root.
- [ ] Shader assistant: validate `ShaderMaterial` / `.gdshader` edits headlessly
      before applying them, mirroring the existing GDScript validation path.
- [ ] Context compaction: surface the compaction event in the UI so a trimmed
      conversation is never silent.
- [ ] Telemetry card: expose per-turn token and latency figures from the network
      layer without a second request.

## Backlog

- [ ] Godot 4.3+ `AnimationMixer` node support in scene tools.
- [ ] NavMesh and `TileMapLayer` generation rules for the autonomous builder.
- [ ] Local audio/effect preview library for the agent's asset suggestions.
- [ ] Session replay: export a run as a compact JSON trace for bug reports.

## Done - v3.1

- [x] Editor dock UI with streaming chat, markdown rendering, theme parity.
- [x] Surgical script editing with headless syntax/type validation.
- [x] `ask_user` clarification engine as a first-class agent state.
- [x] Live-game scene hierarchy reading through the runtime bridge.
- [x] Full undo/redo integration for every editor mutation.
- [x] 9Router multi-model support with SSE streaming and abort recovery.
