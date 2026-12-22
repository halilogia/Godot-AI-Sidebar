---
name: godot-threejs-forge
description: Author procedural 3D models, stylized heroes/props, 48 FPS animations, layered procedural textures, and shared GLSL shaders offline using Three.js Forge, and bake them into native Godot assets (.glb, .png, .gdshader, _motion.json). Use for procedural stylized 3D assets, Three.js Studio previews, or when three_forge_* MCP tools are available.
---

# Three.js Forge for Godot

**Three.js Forge** runs offline in Node.js and a local browser Studio to bake deterministic, Kora-grade procedural 3D assets into native Godot files.
**Hard rule:** NEVER run Three.js at runtime inside Godot. Always bake to `.glb`, `.png`, `.gdshader`, and `_motion.json`.

## Decision Matrix

| Need | Tool | Output |
| --- | --- | --- |
| Procedural 3D models, stylized heroes/props, 48 FPS clips, layered procedural textures, shared GLSL shaders | **Three.js Forge** | `.glb`, `.png`, `.gdshader`, `_motion.json` |
| Organic sculpting, complex topology, UV-painted or CAD/photoreal kitbash meshes (`blender_call`) | **Blender** (`godot-blender-assets`) | `res://assets/blender/*.glb` |
| Collision proxies, runtime dynamic trails/ribbons, UI-bound meshes, quick placeholders | **GDScript / Godot Primitives** | `BoxMesh`, `CylinderMesh`, `ImmediateMesh` |

## Sidebar MCP Tools

When Godot AI Sidebar's MCP proxy is connected, prefer these tools over raw shell commands:

- `three_forge_init` (`{ project_path? }`): Scaffolds `<project>/art/three_forge/` (with `.gdignore`, starter sources, default recipe) and `<project>/art/three_forge_import.gd`.
- `three_forge_bake` (`{ project_path?, target?, only?, recipe?, fps?, run_godot_import? }`): Bakes models, textures, shaders, motion JSON, and custom `three_forge.json` pipelines; optionally triggers headless Godot `--import`.
- `three_forge_status` (`{ project_path? }`): Reports Forge version, `three` readiness, discovered sources, manifest pipelines, and existing baked outputs.
- `three_forge_preview` (`{ project_path?, port?, action?: "start" | "stop" | "status" }`): Starts, inspects, or stops the local Three.js Forge Studio server.

## CLI Commands (Headless & Fallback)

Base command:

```powershell
node "C:/Users/Halil Emre/Desktop/GitHub/extensions/Godot AI Sidebar/tools/three_forge/cli.mjs" <subcommand>
```

Exact subcommands and flags:
- `init <project_dir> [--force] [--json]`
- `bake <project_or_target> [--only <id>] [--recipe <path>] [--out <dir>] [--fps 48] [--json]`
- `watch <project_or_target> [--out <dir>] [--debounce 250]`
- `preview <project_or_target> [--port 4173]`
- `status <project_dir> [--json]`

## Authoring Conventions

Place project-specific sources under `<project>/art/three_forge/` (kept ignored by Godot via `.gdignore`):

- `*.model.mjs`: Export `build(THREE, recipe, helpers)` returning `{ root, clips }`. Use the injected `helpers` (`createRig`, `joint`, `oval`, `box`, `cylinder`, `gem`, `hoop`, `lock`, `ribbon`, `gradient`, `fade`, `shade`, `finishMeshes`, `sampleClips`) so models stay 100% portable with zero relative imports to `Godot AI Sidebar`.
- `*.tex.mjs`: Export `bakeTextures(helpers)` to generate layered procedural maps (`<out>/<name>_<map>.png`, e.g., albedo, normal, roughness, AO).
- `*.shader.mjs`: Export `{ name, shaderType, renderMode, uniforms, sharedGlsl, vertex?, fragment }`; compiled to `<project>/shaders/<name>.gdshader` with proper `OUTPUT_IS_SRGB` conversion and browser preview support.
- `*.motion.mjs`: Export normalized curve/motion data baked to `<out>/<name>_motion.json`.
- **Manifest (`art/three_forge.json` or `art/three_forge/three_forge.json`)**: Optional `pipelines: [{ id, script, cwd }]` for custom project bake scripts.
- **Godot import (`art/three_forge_import.gd`)**: `@tool extends EditorScenePostImport` sets `vertex_color_use_as_albedo = true` and `vertex_color_is_srgb = false` for linear glTF `COLOR_0` vertex colors, and enables looping on `Idle`/`Run`/`Walk`/`Sway`/`Spin`.
- **48 FPS animation clips**: Sample with `sampleClips(...)` at `48` FPS, call `.optimize()`, and prune tracks whose values stay within epsilon of the rest pose.

## Kora Visual Quality Rules

1. **Clear unlit silhouette**: Proportions, secondary limbs/tails/crests, and value contrast must read clearly even with lighting disabled.
2. **Multi-material vertex-color batching**: Batch static geometry per moving joint and per material slot (`finishMeshes()`) using linear vertex-color gradients rather than many tiny nodes.
3. **Rest pose checks**: Always restore all joints to their rest transforms after sampling clips so the exported GLB binds cleanly.
4. **Top-down camera verification in Studio**: Open `preview` (`http://127.0.0.1:4173`) and check the **top-down game-camera preset**, **unlit silhouette toggle**, wireframe overlay, animation scrubber, and live recipe sliders before accepting an asset.

## Clean Game-Folder Rule

Reusable Three.js Forge scripts, bakers, `node_modules`, and Studio UI stay strictly inside `C:/Users/Halil Emre/Desktop/GitHub/extensions/Godot AI Sidebar/tools/three_forge/`. Only project-specific `.mjs`/`.json` sources live under `<project>/art/three_forge/` (with `.gdignore`), and only baked `.glb`, `.png`, `.gdshader`, `_motion.json`, and `three_forge_import.gd` are imported by Godot.
