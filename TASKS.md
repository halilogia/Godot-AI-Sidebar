# TASKS.md — Godot AI Sidebar

Canonical, short-lived task list. Detailed plans live in `brain/plans/`, shipped
history in `CHANGELOG.md`, direction in `ROADMAP.md`. Keep this file under 100
lines and delete finished items once they are in the changelog.

## Now — v3.1.x hardening

- [ ] Re-run `pwsh ./typecheck.ps1` and `pwsh ./verify.ps1` on a clean checkout;
      publish the exact pass/fail counts in the release note.
- [ ] Docs pass: bring `ARCHITECTURE.md`, `ROADMAP.md`, `CHANGELOG.md` back under
      the 200-line ceiling by moving detail into `docs/`.
- [ ] `DESIGN.md` drift check: diff the palette in `sidebar_theme.gd` against the
      frontmatter tokens; fix whichever side is stale.
- [ ] Asset Library submission: finish `docs/assetlib_submission.md` checklist
      (icon set, licence header, version bump).

## Next — v3.2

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

## Done — v3.1

- [x] Editor dock UI with streaming chat, markdown rendering, theme parity.
- [x] Surgical script editing with headless syntax/type validation.
- [x] `ask_user` clarification engine as a first-class agent state.
- [x] Live-game scene hierarchy reading through the runtime bridge.
- [x] Full undo/redo integration for every editor mutation.
- [x] 9Router multi-model support with SSE streaming and abort recovery.
