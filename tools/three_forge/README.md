# Three.js Forge

Universal procedural Three.js asset pipeline for Godot 4 (`GLB`, `PNG`, `.gdshader`, `_motion.json`, and interactive Studio preview).

## Setup

```powershell
cd "tools/three_forge"
npm install
```

`.gdignore` keeps Godot from importing `node_modules/` and `.mjs` generator scripts inside `tools/three_forge/`.

## CLI Commands

```powershell
node tools/three_forge/cli.mjs init <project_dir> [--force] [--json]
node tools/three_forge/cli.mjs bake <project_or_target> [--only <id>] [--recipe <path>] [--out <dir>] [--fps 48] [--json]
node tools/three_forge/cli.mjs watch <project_or_target> [--out <dir>] [--debounce 250]
node tools/three_forge/cli.mjs preview <project_or_target> [--port 4173]
node tools/three_forge/cli.mjs status <project_dir> [--json]
```

## Project Layout

`init` scaffolds `<project_dir>/art/three_forge/` (with `.gdignore`, starter generators, `recipes/default.json`, `three_forge.json`) and `<project_dir>/art/three_forge_import.gd`:

- `*.model.mjs`: Exports `build(THREE, recipe, helpers)` returning `{ name, root, clips }`. Uses `helpers.createRig(THREE)` (`joint`, `oval`, `box`, `cylinder`, `gem`, `hoop`, `lock`, `ribbon`, `gradient`, `fade`, `shade`, `finishMeshes`, `sampleClips`) so project files need zero relative imports into `tools/three_forge/`.
- `*.tex.mjs`: Exports `bakeTextures(helpers)` returning `{ albedo, normal, roughness, ao }` RGBA buffers encoded to PNG via `node:zlib`.
- `*.shader.mjs`: Exports `{ name, shaderType, renderMode, uniforms, sharedGlsl, vertex?, fragment }` compiled to `<project_dir>/shaders/<name>.gdshader` with `OUTPUT_IS_SRGB` conversion.
- `*.motion.mjs`: Exports `bakeMotion(THREE, helpers)` writing `<out>/<name>_motion.json`.
- `art/three_forge.json` (or `art/three_forge/three_forge.json`): Optional manifest with `pipelines: [{ id, script, cwd }]` for custom project bake scripts.

## Godot Import

Attach `res://art/three_forge_import.gd` as the scene post-import script on baked `.glb` files:
- Enables `vertex_color_use_as_albedo = true` and `vertex_color_is_srgb = false` for linear glTF `COLOR_0`.
- Auto-loops `Idle`, `Run`, `Walk`, `Sway`, and `Spin` clips.

## Three.js Forge Studio

`preview` serves **Three.js Forge Studio** (`/api/manifest`, `/three/*`, `/project/*`) with orbit turntable, top-down game camera preset, unlit silhouette toggle, wireframe toggle, 48 FPS clip scrubber, and live recipe sliders.
