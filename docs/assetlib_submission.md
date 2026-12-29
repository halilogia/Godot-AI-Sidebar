# Godot Asset Store — Submission Checklist

This file prepares the **new Godot Asset Store** (`store.godotengine.org`) submission.
It is **internal preparation**, not a published document. Submitting requires logging
into the Asset Store web UI with your own account, so the final click belongs to you.

---

## Differences from the old Asset Library

| Area | Old Asset Library (`godotengine.org/asset-library`) | New Asset Store (`store.godotengine.org`) |
| :--- | :--- | :--- |
| Distribution | Linked to a GitHub tag archive | Uploads a self-contained ZIP per version (max 1 GB) |
| Identity | Repository host + URL | Publisher name/slug + Asset name/slug + Source code link |
| AI disclosure | Not required | **Required** AI usage disclosure field |
| Description & tags | Single plain description + category | Separate Summary, Description, Tags, Asset type, License |
| Tags rules | Free-form | Cannot repeat the asset name; no singular/plural duplicates |
| Icon / cover | Raw GitHub icon URL | Uploaded **16:9 thumbnail** required; optional featured image, screenshots, YouTube URL |
| Cover rules | Simple icon | Must reflect the real product; staged/mock conversations, text-heavy cards, and collages are rejected |
| Version fields | Single Godot version + version string | Version name, changelog, min Godot version, optional max Godot version |
| License | Dropdown matching repo | Must match listing AND full text + copyright must accompany the downloaded ZIP |
| Store URL | `godotengine.org/asset-library/asset/<id>` | `store.godotengine.org/asset/<publisher>/<asset>/` |

---

## GPL-3.0 status

> **No explicit official ruling was found.**
>
> The Asset Store guidelines, FAQ, Terms, and "Submitting to the Asset Store" docs
> do not explicitly state whether GPL-3.0-or-later editor addons are accepted or
> impose extra obligations beyond including the full license text and copyright
> notice in the downloaded ZIP.
>
> However, multiple GPLv3 Addons are already listed on the live store (for example
> `pixel-mesh-3d-builder`, `gobuild`, `default-environment-2d`,
> `poly-haven-resource-importer`, and `unified-tabs`). Do not assume this is a
> formal legal guarantee. If you want an explicit answer from the Godot team,
> send the draft email below before submitting.

### Draft email to Godot team

```text
Subject: GPL-3.0 editor addon on the Godot Asset Store

Hi Godot team,

I maintain "Godot AI Sidebar", a GDScript editor addon for Godot 4.7.2+
licensed under GPL-3.0-or-later. I am preparing to submit it to the Godot
Asset Store.

The submission guidelines require the license to match the listing and to
accompany the downloaded asset, but I could not find an explicit statement
about GPL-licensed editor addons. Are GPL-3.0-or-later editor addons accepted
on the Asset Store, and are there any additional requirements for the listing
or uploaded ZIP beyond including the full license text and copyright notice?

Thank you,
Halil Emre
https://github.com/halilogia/Godot-AI-Sidebar
```

---

## Copy-paste submission fields

**Asset Name:**

```text
Godot AI Sidebar
```

**Asset Type:**

```text
Addon
```

**Summary:**

```text
An autonomous AI game-development agent inside the Godot 4 editor dock with UndoRedo, live runtime inspection, and multi-provider support.
```

**Description:**

```text
An AI game-development agent that runs inside the Godot 4 editor dock.

Unlike a chat window that sits next to your project, it reads your open scene,
selected node, and active script automatically. It asks a clarifying question
when a request is genuinely ambiguous instead of guessing, edits scripts
surgically with a line-level diff, and validates GDScript before writing it to
disk. Every scene and node change goes through Godot's own EditorUndoRedoManager,
so Ctrl+Z behaves exactly as it does for manual edits.

It can also inspect the game while it is running: a debugger bridge exposes the
live scene tree, node values, and runtime errors to the agent, and maps stack
traces back to real project files.

Supports OpenAI-compatible backends (9Router, OpenRouter, Ollama, LM Studio) and
the official Antigravity CLI. Includes a path policy that protects project.godot,
export settings, and .git, plus three approval modes from fully manual to fully
autonomous.

Requires Godot 4.7.2 or newer (4.8 recommended). GDScript projects only. Vision
input requires an OpenAI-compatible provider; the Antigravity CLI backend does
not accept images.

This Asset Store package includes the editor addon only. Additional development
tools, demos, and optional external integrations are available in the full
GitHub repository.
```

**Tags** (no asset name, no singular/plural duplicates):

```text
ai, assistant, editor, agent, gdscript, debugging, workflow, automation, llm
```

**Version:**

```text
3.2.0
```

**Minimum Godot version:**

```text
4.7.2
```

**License:**

```text
GPLv3
```

**Link to source code:**

```text
https://github.com/halilogia/Godot-AI-Sidebar
```

**Issues / support URL:**

```text
https://github.com/halilogia/Godot-AI-Sidebar/issues
```

**AI usage disclosure:**

Fill honestly according to the Store form options (the addon is an AI coding tool and parts of the project/documentation were developed with AI assistance).

---

## 16:9 thumbnail shot list (real session only)

Do **not** reuse the staged README images. Take a real 1920x1080 (16:9) capture:

1. Open a clean Godot 4.8 test project and enable **Godot AI Sidebar**.
2. Connect a real model/API and run a short, visual prompt in English (for example: "Add a slowly rotating cube and attach a script for it").
3. Frame the 1920x1080 window so the sidebar conversation (real prompt, real tool call, real reply) and the resulting scene/script are visible together.
4. Confirm no API keys, tokens, personal paths, usernames, or private project data appear.
5. Check legibility at small thumbnail size. Do not add slogans, feature lists, or collages.
6. Upload under **Media -> Thumbnail** in the Asset Store dashboard.

---

## Build & verify the Store ZIP

Build the package strictly from a committed git ref (never the dirty working tree):

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build_store_zip.ps1 -Ref <commit-or-tag> -OutPath dist\godot-ai-sidebar-store-v3.2.0.zip
```

The script:
1. Exports only `addons/godot_sidebar_ai/`, `LICENSE`, and `docs/store_readme.md` (renamed to `README.md`) via `git archive`.
2. Removes `addons/godot_sidebar_ai/skills/godot-threejs-forge/` in the staging folder.
3. Confirms `plugin.cfg`, `LICENSE` (with copyright line), and `README.md` exist.
4. Audits the staged package (including `.tres` and `.mjs` files) and fails if mandatory references to missing files (`three_forge/`, `godot-threejs-forge`, `mcp_proxy`, `game_shot.ps1`, `docs/media/`) remain.

CI (`verify.yml`) runs the same script on Ubuntu with `-Ref HEAD` and checks that `plugin.cfg` is in the extracted ZIP. `release.yml` refuses to publish when the `v*` tag does not match `plugin.cfg`'s `version` or when the release already exists.

Before uploading:
- Confirm `addons/godot_sidebar_ai/plugin.cfg` matches the version string you enter in the Store.
- Extract the ZIP into a blank Godot 4.7.2 and 4.8 project and enable the plugin.

---

## After it is listed

Add the Store badge near the top of `README.md`:

```markdown
[![Godot Asset Store](https://img.shields.io/badge/Godot%20Asset%20Store-listed-478cbf)](https://store.godotengine.org/asset/<publisher>/<asset>/)
```
