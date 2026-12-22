# Godot AI Sidebar

<p align="center">
  <img src="docs/icon.png" width="128" alt="Godot AI Sidebar" />
</p>

**An AI game-development agent that lives inside the Godot 4 editor.**

It is not a chat window that happens to sit next to your project. It reads your
scene tree and selection, asks before guessing, edits scripts surgically, records
every change in Godot's own undo history, and can inspect the game *while it is
running*.

[![Version](https://img.shields.io/badge/version-3.2.0-478cbf)](#)
[![Godot](https://img.shields.io/badge/Godot-4.7.2%2B%20(4.8%20recommended)-478cbf)](#)
[![License](https://img.shields.io/badge/license-GPL--3.0-blue)](LICENSE)
[![Tests](https://img.shields.io/badge/tests-headless%20typecheck%20%2B%20unit-brightgreen)](#testing)

**English** · [Türkçe](README.tr.md)

<p align="center">
  <img src="docs/media/hero_en.png" width="460" alt="The sidebar in Godot: the agent asked which kind of hexagon map was meant, then created the scene, wrote and validated the script, ran the game and reported back">
</p>
<p align="center"><sub>Screenshots are rendered from the plugin's real UI components by <code>tools/readme_shots.gd</code>. The conversation in them is scripted, not a recorded model session.</sub></p>

---

## What it does

### Ask, and it asks back

Most coding assistants do exactly what you literally said. Ask for a "hexagon"
and you get one `MeshInstance3D`. Ask this one and it recognises that "hexagon"
could mean three very different things, and stops to find out.

<p align="center">
  <img src="docs/media/clarification_en.png" width="460" alt="A clarification card offering three options: single hexagon object, playable hex grid, procedural map generator">
</p>

```text
You:  "Create a hexagon map system"

Godot AI:  Before I build this, which did you mean?
           [ Single hexagon object ]
           [ Playable hex grid / map ]
           [ Procedural map generator ]

You:  [ Playable hex grid / map ]

Godot AI:  → writes the scene (.tscn)
           → writes the grid script (GDScript)
           → validates the script before it touches disk
           → attaches it and runs verification
           → reports back with a structured result
```

It deliberately does **not** ask about trivialities (colour, size, naming). It
only interrupts when the answer would change the architecture. This is a
first-class agent state (`WAITING_FOR_CLARIFICATION`), not a prompt trick.

> Implemented as the `ask_user` tool plus the `ClarificationCard` UI.
> Covered by `tests/test_agent_clarification.gd`.

### It understands where you are

Whatever scene is open, whatever node you have selected, whatever script is in
the editor — that context is collected and given to the model automatically.
You do not have to paste your scene tree into the chat.

### It edits scripts surgically

For a one-line change in a 400-line script, it does not rewrite the file. It
replaces the specific block, shows you a line-level diff, and validates the
GDScript *before* anything is written to disk. So a broken edit is caught while
it is still a proposal.

> Tools: `replace_file_content` (surgical), `read_script`, `validate_script`.

### It plans before big changes

When a request is system-sized ("build an inventory system", "create a hex map
system"), the agent first proposes a plan: the goal, the files it will touch,
the steps and how it will verify the result. Until you press **Apply Plan**,
every tool that could modify your project is blocked in code, not just
discouraged in the prompt. Small edits ("set speed to 300") skip this and run
directly.

<p align="center">
  <img src="docs/media/plan_en.png" width="460" alt="An implementation plan card with goal, affected files, steps, verification, and Apply Plan / Cancel buttons">
</p>

Once approved, a task checklist follows the plan step by step as tools
complete, so you can see which step is running and where it stopped.

> Implemented by `PlanningPolicy` (the gate), `PlanCard` and `TaskChecklist`.

### You can undo everything

Every scene and node mutation — added nodes, deleted nodes, property changes,
signal connections, attached scripts, reparenting, renames — goes through
Godot's own `EditorUndoRedoManager`. **Ctrl+Z works exactly as it does for
edits you made by hand.** There is no separate "AI undo" that leaves your scene
in a state the editor cannot reason about.

<p align="center">
  <img src="docs/media/approval_en.png" width="460" alt="An approved surgical edit with View Diff, the applied change with a +5 -2 line count and Undo, and a pending delete waiting for approval">
</p>

### It can look at the running game

This is the part that is genuinely hard to find elsewhere. The plugin registers
an `EditorDebuggerPlugin` and an autoload bridge, so the agent can query the
**live** scene tree of the game that is currently executing — not the saved
scene, the running one.

```text
You:  "The player isn't moving."

Godot AI:  → inspect_runtime_tree   (what actually exists at runtime?)
           → inspect_runtime_node   (what are the player's real values?)
           → get_runtime_errors     (what did the engine complain about?)
           → maps the stack trace back to the source file
           → proposes a fix
```

<p align="center">
  <img src="docs/media/runtime_en.png" width="460" alt="The agent inspects the live scene tree and the player node, finds a runtime error at player.gd line 14 and explains the cause">
</p>

Runtime stack traces are mapped back to real project files by a source mapper,
which is what lets the self-healing loop fix the *right* script.

> Tools: `inspect_runtime_tree`, `inspect_runtime_node`, `get_runtime_errors`,
> `play_game`, `stop_game`, `restart_game`, `take_runtime_screenshot`.

The agent can also **drive and measure** the running game, not just look at it:

- **`send_input`** plays a whole input sequence in one call (`steps`), holds
  several actions together, clicks nodes and drags; every result lists the script
  errors the game raised during the action.
- **`wait_for_runtime`** waits inside the game until a node property meets a
  condition (`==`, `>=`, `contains`, `exists` …); with a zero timeout it is an
  instant assertion.
- **`get_runtime_performance`** samples FPS, frame time and node / orphan growth
  (a growing node count means a leak); **`trace_runtime_signals`** records which
  signals fired and when. **`audit_runtime_ui`** measures on-screen text:
  off-screen or overflowing text, overlapping labels and low contrast against
  the pixels behind it. **`diagnose_physics`** finds why a trigger or hit box does
  nothing: layer / mask mismatches, disabled shapes, monitoring off. **`set_runtime_property`** injects a value into the running
  game (score 99, health 0) to test win / game-over states without playing for minutes.
- **`get_output`** reads Godot's Output (terminal) log: what the editor printed
  (autoload, import, plugin errors) and the game's `print()` lines. Secrets are
  masked.
- A script error no longer freezes the agent's game in the debugger, and errors
  are read from the game itself (the log file is locked while it runs).

### It respects your permissions

Not every operation should happen silently. A path policy blocks traversal
outside the project and protects sensitive files (`project.godot`,
`export_presets.cfg`, `.git/**`, and the plugin's own source). Write and delete
operations can require explicit approval through an inline card, with three
modes: **MANUAL**, **AUTO**, **FULL_AUTO**.

### New in v3

- **Goal mode (`/goal`)** — give an objective; the agent works round by round
  until it is met with evidence, then reports.
- **Skills and rules** — ready-made Godot recipes (`SKILL.md`, `/skill`) and
  standing instructions from `AGENTS.md` (`/learn` adds one).
- **`validate_project`** — compiles every script in the real project context and
  lists each error with file, line and message.
- **Several providers side by side** — 9Router, OpenRouter, OpenCode Zen, Ollama,
  LM Studio … are kept as profiles shared by every project (stored once in your
  editor's user folder); switch from the model bar. Thinking models get a
  per-profile *reasoning effort* setting.
- **Writes that survive mistakes** — only a syntax error blocks a write; code that
  parses but does not compile yet is written and reported, and a batch is applied
  file by file, so one bad file no longer discards the rest. The task is not
  reported done while a written file still fails to compile.
- **`file_info`, `find_files`, `search_code`** — exact-path check, name / path
  pattern search and content search, three separate lookups.
- **`send_input`** — presses keys, triggers input actions and clicks nodes in the
  running game.
- **Report a bug (`/bug`)** — builds a local zip with environment, masked
  settings, chat log and a panel screenshot; nothing is sent automatically.
- **Context meter** — how full the model's context is, from the provider's own
  token counts; older steps are summarized past 80%.
- **Redesigned interface** that follows the editor's light / dark theme and scale.

### New in v3.2

- **Three.js Forge (`tools/three_forge/`)** — an offline procedural 3D asset
  pipeline: `*.model.mjs` / `*.tex.mjs` / `*.shader.mjs` generators bake into
  48 FPS animated `.glb` models with linear vertex colours, PNG textures,
  `OUTPUT_IS_SRGB`-safe `.gdshader` files, `_motion.json` and an interactive
  Studio preview. Four MCP tools (`three_forge_init`, `three_forge_bake`,
  `three_forge_status`, `three_forge_preview`) drive it through
  `tools/mcp_proxy.mjs`, and the built-in `godot-threejs-forge` skill documents
  the workflow. See [tools/three_forge/README.md](tools/three_forge/README.md).
- **`run_headless_tests`** — discovers (`discover`, read-only) a project's test
  scripts and runs validated `res://` `.gd` tests headlessly (`run`, asks for
  approval) with timeouts, parsed pass/fail counts and error lines.
- **Two more built-in skills** — `godot-2d-pixel-lighting` (low-resolution HDR
  2D lighting, normal-mapped sprites, day/night cycle) and
  `godot-threejs-forge`; 13 built-in skills in total.
- **Playtest and UI evidence tools** — `tools/game_playtest.ps1` drives any
  Godot 4 project with real input and writes a PASS/FAIL report;
  `tools/ui_before_after.ps1` renders before/after comparison images;
  `tools/ui_audit.ps1` runs the layout and contrast audit headlessly.
- **Hardening** — case-insensitive path policy (blocks `.git/**` and
  `user://godot_sidebar_ai`, keeps `.gitignore` readable), MCP bridge idle
  timeouts, client cap and `Content-Length` validation, and multi-summary test
  output parsing.

### And the practical stuff

- **Live token streaming** over SSE, so the answer appears as it is written.
- **`@mention`** autocompletion to pull a specific file or scene node into context.
- **Queued messages** — keep typing while the agent is working; tasks run in order.
- **Persistent chat history** in `user://sidebar_ai_chats/`, with search, rename
  and delete. API keys are never written to a session file.
- **`/` slash commands** — `/analyze`, `/debug`, `/fix`, `/inspect`, `/review`,
  `/run`, `/test`, `/clear`, `/help`, `/goal`, `/skill`, `/learn`, `/mcp`, `/bug`.
- **Undo/redo-safe multi-step plans** with loop protection, so a stuck agent
  stops instead of burning your tokens.
- **Turkish / English UI**, switchable at runtime.

---

## Quick Start

**1. Get the plugin**

Download the latest release archive from
[**Releases**](https://github.com/halilogia/Godot-AI-Sidebar/releases), or
clone this repository.

**2. Put it in your project**

The archive contains an `addons/` folder. Copy it so your project looks like:

```text
your_godot_project/
└── addons/
    └── godot_sidebar_ai/
        ├── plugin.cfg
        ├── plugin.gd
        └── ...
```

**3. Enable it**

In Godot: **Project → Project Settings → Plugins** → tick **Godot AI Sidebar**.

**4. Choose where the AI comes from**

Open the sidebar's settings and pick a provider. This is the one step people get
stuck on, so it is covered in detail in the next section.

**5. Try it**

Open any scene, then type:

```text
Analyse this project and tell me what it does.
```

> **Not sure which provider to pick?** If you already run
> [9Router](https://github.com/) locally, the defaults work out of the box. If
> you have an OpenAI-compatible API key, use that. If you want a sanctioned
> Antigravity session with no API key at all, use the AGY CLI provider.

---

## User guide

The full, step-by-step guide covers the panel, every slash command, `@` mentions, goal mode,
rules, skills, the MCP bridge and settings: **[docs/USER_GUIDE.en.md](docs/USER_GUIDE.en.md)**
(Türkçe: [docs/USER_GUIDE.md](docs/USER_GUIDE.md)). Inside the editor, the **Help** (?) button
in the panel header shows the same essentials, with the command list generated from the plugin.

## Skills, Blender and external agents

The plugin ships **13 Godot 4 skills**: feature development, scene authoring,
debugging, runtime verification, refactoring, headless CI, visual polish (with a
look recipe for each of 11 game genres), animation, shaders, tile levels,
Blender assets, 2D pixel lighting and Three.js Forge. They live in
`addons/godot_sidebar_ai/skills/` and are loaded by the sidebar's own agent
through `/skill`, `@skill:name` or automatic selection. The same `SKILL.md`
files follow the Agent Skills standard, and `tools/sync_antigravity_plugin.ps1`
copies them into the Antigravity plugin folder
(`~/.gemini/config/plugins/godot-ai-sidebar/`, outside this repository), which
connects to `http://127.0.0.1:6570/mcp`. For Claude Code, use the MCP bridge
below; `addons/godot_sidebar_ai/commands/godot-connect.md` holds the connection
template.

**Real 3D models, from the sidebar itself:** Settings > Blender takes the address and token of Blender Copilot's MCP bridge; then the sidebar's own agent makes props, characters and animation in Blender (`blender_tools`, `blender_call`, skill `godot-blender-assets`) and the `.glb` files land in `res://assets/blender/`. It is off by default. For offline procedural 3D assets that need no Blender, use the built-in Three.js Forge pipeline (`tools/three_forge/`, MCP tools `three_forge_*`, skill `godot-threejs-forge`).

**Real 3D models from Claude Code:** pair it with [Blender Copilot](https://github.com/halilogia/Blender-Copilot)'s MCP bridge (`claude plugin marketplace add halilogia/Blender-Copilot && claude plugin install blender-copilot@blender-copilot`). Claude then models low-poly props in Blender through allow-listed tools (no Python), exports `.glb`, and drops them into your Godot game; the `godot-visual-polish` skill points to that pipeline.

## Use it from Claude Code (MCP)

External agents such as **Claude Code** can drive the open Godot editor through the
plugin's tool layer (Model Context Protocol). The agent keeps its own terminal, git and
web research; the plugin gives it Godot's eyes and hands: scene tree and node
inspection, script validation, re-scanning files it wrote (`sync_project`), running and
stopping the game, runtime errors and live scene tree, editor/runtime screenshots.

**What the bridge exposes (43 tools):** 37 read-only / game / runtime tools (project and
scene reading, `validate_project`, `play_game` / `stop_game`, `send_input` (keys, actions,
clicks, drags), `wait_for_runtime`, runtime tree and node inspection, screenshots,
`get_output` (editor and game log), `get_runtime_performance`, `trace_runtime_signals`,
UI layout / touch audits, UI preview and theme scaffolding, and the measuring tools
**`audit_runtime_ui`** (off-screen, overflowing, overlapping and low-contrast text),
**`diagnose_physics`** (collision layer / mask mismatches, disabled shapes, dead
triggers) and **`set_runtime_property`** (inject a value into the running game to test
win / game-over states)), 5 undoable scene mutations (`add_node`, `set_node_property`,
`instantiate_scene`, `attach_script_to_node`, `save_scene`) and `sync_project`. Every
tool carries MCP `annotations` (`readOnlyHint` etc.), so clients can skip approval
prompts for tools that only observe. The Node proxy `tools/mcp_proxy.mjs` additionally
exposes the four `three_forge_*` tools.

**Protocol:** the bridge speaks the MCP **2026-07-28** specification (stateless requests,
`server/discover`, `Mcp-Method` / `Mcp-Name` / `MCP-Protocol-Version` header checks,
`resultType`, cacheable `tools/list`, `structuredContent`) and still answers the older
`initialize` handshake (2025-03-26 to 2025-11-25), so current and older clients both work.

1. Open **Settings → External Agent (MCP)** and press **Turn on** (or type `/mcp on`). The
   bridge starts on `127.0.0.1`; **Copy Claude Code connect command** copies the command.
2. In a terminal, in your **game project's** folder, paste it. It looks like:

   ```bash
   claude mcp add --transport http godot http://127.0.0.1:6570/mcp --header "Authorization: Bearer <token>"
   ```

3. Start `claude` there and ask it to work on the game, e.g. *"Use the godot tools: read
   the scene tree, write the player script, call sync_project, run the game and check
   runtime errors and a screenshot."*

The bridge only listens on this machine, requires the secret token, rejects browser
requests and goes through the same permission and path policies as the in-editor agent.
The agent writes files itself and then calls `sync_project`; small changes in the open
scene (with Ctrl+Z undo) are also available. Turn it off in the same page or with `/mcp off`.

## Providers

The plugin talks to two families of backend. This is the most common source of
setup confusion, so here is the honest breakdown:

| | **OpenAI-compatible** | **Antigravity CLI** |
| :--- | :--- | :--- |
| **How it works** | HTTP + SSE | Spawns the `agy` CLI as a persistent subprocess |
| **Setup** | Base URL + API key | `agy` on your `PATH`, logged in |
| **Works with** | 9Router, OpenRouter, Ollama, LM Studio, any OpenAI-shaped endpoint | Official Google Antigravity CLI |
| **Streaming** | Yes | Yes |
| **Tool calling** | Yes (native) | Yes (JSON-in-text protocol) |
| **Vision / images** | Yes, for vision-capable models | **No** |
| **Best for** | Most users; local models; image analysis | Users who want an Antigravity session without managing a key |

### Vision support is model-dependent

`supports_vision()` decides whether image input is allowed. It respects an
explicit `vision_capable` override in your config; otherwise it infers from the
model id. Models whose capability it does not recognise are **allowed through**
rather than blocked — if your backend cannot actually handle the image, the
error will come from the server, which is a better authority than a guess.

### The defaults

Out of the box the config points at 9Router:

```json
{
  "provider_type": "openai_compatible",
  "base_url": "http://localhost:20128/v1",
  "selected_model": "a"
}
```

> [!NOTE]
> Settings and API keys are stored outside the repository, in
> `user://godot_sidebar_ai/config.json` (per project/editor user data); provider
> profiles shared across projects live in `%APPDATA%\Godot\godot_ai_sidebar\providers.json`.
> Keys never go into git or chat exports.

---

## Safety

The agent can edit your project, so it is built to be interruptible and
reversible.

**Protected paths** — the path policy refuses to touch these, regardless of what
the model asks for:

```text
res://project.godot          engine settings
res://export_presets.cfg     export settings
res://.git/**                version control
res://addons/godot_sidebar_ai/**   the plugin's own source
```

Path traversal (`../`) is stripped using an array-stack normaliser rather than
string matching.

**Approval modes** — you choose how much autonomy to grant:

| Mode | Behaviour |
| :--- | :--- |
| `MANUAL` | Writes and deletes require your approval each time |
| `AUTO` | Safe edits proceed; destructive operations still ask |
| `FULL_AUTO` | The agent runs unattended |

**Verification before writing** — GDScript is compiled and validated before it
reaches disk, so a syntax error is caught while it is still a proposal you can
reject.

---

## Runtime Intelligence

Most tools operate on your *saved* project. This one can also observe the game
that is actually running, through a debugger bridge:

```text
Editor process                    Game process
──────────────                    ────────────
EditorDebuggerPlugin   ⇄  runtime_bridge (autoload)
        ↓                          ↓
runtime_debugger  ←────  live scene tree, node values, errors
        ↓
source_mapper  →  maps stack traces to real files
        ↓
agent_context  →  the model sees what is actually broken
```

This is what makes "why isn't the player moving?" a question the agent can
actually answer, instead of one it has to guess at.

---

## Architecture

The project follows Clean Architecture with strict single-responsibility
per file. The dependency direction always points inward, and the UI layer never
touches the network directly.

```mermaid
graph TD
    subgraph UI ["Presentation (ui/)"]
        ChatDock["chat_dock.gd"]
        Components["MessageBubble / ApprovalCard / ClarificationCard"]
        Theme["sidebar_theme.gd"]
    end

    subgraph Application ["Application (core/agent, core/chat)"]
        AgentRunner["agent_runner.gd"]
        AgentContext["agent_context.gd"]
        Compactor["context_compactor.gd"]
        ChatManager["chat_manager.gd"]
    end

    subgraph Domain ["Domain (core/tools, mutations, security)"]
        ToolManager["tool_manager.gd"]
        Mutations["editor_mutation_service.gd"]
        Pipeline["verification_pipeline.gd"]
        PathPolicy["path_policy.gd"]
    end

    subgraph Runtime ["Runtime (core/runtime)"]
        Debugger["debugger_plugin.gd"]
        Bridge["runtime_bridge.gd"]
        Mapper["source_mapper.gd"]
    end

    subgraph Infra ["Infrastructure (core/network, providers)"]
        Provider["ai_provider.gd"]
        OpenAI["openai_compatible_provider.gd"]
        AGY["agy_cli_provider.gd"]
        Network["network_manager.gd"]
    end

    ChatDock --> AgentRunner
    ChatDock --> Components
    ChatDock -.-> Theme
    AgentRunner --> AgentContext
    AgentRunner --> ToolManager
    AgentRunner --> Provider
    AgentContext --> Compactor
    AgentContext --> ChatManager
    ToolManager --> Mutations
    ToolManager --> Pipeline
    ToolManager --> PathPolicy
    OpenAI --|> Provider
    AGY --|> Provider
    OpenAI --> Network
    Debugger --> Bridge
    Bridge --> Mapper
    Mapper --> AgentContext
```

The full breakdown — every layer, every class, and the complete file tree — is in
[**ARCHITECTURE.md**](ARCHITECTURE.md).

### Notable design decisions

- **Headless preload rule.** Godot's CLI does not populate the global
  `class_name` registry, so scripts reference each other with
  `const X = preload("res://...")`. This makes the whole codebase runnable under
  `godot --headless`, which is what makes the test suite possible.
- **Context compaction.** In long multi-step tasks, tool outputs older than two
  steps are condensed into one-line summaries, while the two most recent tools
  keep their full payload. This keeps token usage flat without losing the data
  the agent is actively working on.
- **Resilient SSE.** Some backends end a stream by sending
  `finish_reason: "stop"` and closing the socket without a `data: [DONE]`
  sentinel. That socket close surfaces as `STATUS_CONNECTION_ERROR (8)`, which
  is treated as a successful completion rather than a failure, so no content is
  lost.

---

## Tech Stack

- **Engine & Language:** Godot 4.7.2+, 4.8 recommended (`Forward Plus`), GDScript (strict headless `preload()` pattern)
- **Editor & Runtime APIs:** `EditorPlugin`, `EditorUndoRedoManager`, `EditorDebuggerPlugin`, `EditorInterface`, `HTTPClient` (SSE streaming)
- **LLM & Agent Protocols:** OpenAI-compatible Chat Completions (SSE + native tool calling), Antigravity CLI (`agy`), local HTTP MCP bridge (`2026-07-28` + `2025-03-26`–`2025-11-25`)
- **Testing & Verification:** Headless GDScript static typecheck (`typecheck.ps1`) and unit/integration runner (`verify.ps1`, `tests/test_runner.gd`)

## Project Structure

```text
Godot-AI-Sidebar/
├── addons/godot_sidebar_ai/
│   ├── plugin.cfg          # Godot plugin manifest (v3.2.0)
│   ├── plugin.gd           # EditorPlugin entrypoint & dock/debugger registration
│   ├── core/               # Agent runner, context, tools, mutations, runtime bridge, MCP, providers
│   ├── ui/                 # Chat dock, approval/clarification/plan cards, theme
│   ├── commands/           # Built-in slash command definitions
│   ├── skills/             # Built-in Godot 4 workflow skills (SKILL.md)
│   ├── rules/              # Standing instruction templates
│   ├── i18n/               # English & Turkish UI translations
│   └── assets/             # Icons and UI assets
├── docs/                   # User guides (EN/TR), development workflow, and rendered screenshots
├── tests/                  # Headless unit and live integration test suites
├── tools/                  # MCP proxy, Three.js Forge (three_forge/), capture/audit and helper scripts
├── typecheck.ps1           # Static GDScript compile & scene-load validator
├── verify.ps1              # One-command typecheck + full headless test suite
└── project.godot           # Godot project configuration (4.7.2+)
```

---

## Testing

The plugin has a headless test suite and a static compile validator. Both run
without opening the editor.

> [!NOTE]
> On a fresh clone, run Godot once so it builds the project's class cache
> (`class_name` registry): `godot --headless --editor --quit --path .`. CI runs
> the same import step before verifying; without it headless typecheck cannot
> resolve `class_name` references yet.

```bash
# 0. One command: typecheck + full test suite (add -Live for the 9Router test)
powershell -ExecutionPolicy Bypass -File .\verify.ps1

# 1. Static compile & scene-load check (addons/ + tests/)
powershell -ExecutionPolicy Bypass -File .\typecheck.ps1

# 2. Full test suite
godot --headless --path . -s "res://tests/test_runner.gd"

# 3. Live provider integration test (requires 9Router on 127.0.0.1:20128)
godot --headless --path . -s "res://tests/integration/test_real_9router_live.gd"
```

> [!IMPORTANT]
> The suite is designed to pass on a **clean checkout**, with no
> `config.json` present. Tests must not depend on your local provider settings —
> a test that only passes on the author's machine is worse than no test.

The live integration test is the only thing that proves real network behaviour;
the in-memory provider tests prove internal logic only.

---

## Roadmap

Currently shipped (v3.2.0): core architecture, undo/redo mutations, surgical
editing, streaming SSE, `@mention`, chat persistence, clarification, UI
telemetry, runtime inspection and input, the MCP bridge for external agents
(2026-07-28 protocol), skills and rules (13 built-in skills including
`godot-2d-pixel-lighting` and `godot-threejs-forge`), the Three.js Forge offline
3D asset pipeline, `run_headless_tests`, goal mode, `validate_project`, bug
reports, the context meter, playtest / UI evidence tools, and the optional
Blender bridge (Settings > Blender) for 3D models.

Next: the remaining real-editor checks of v3 (`WRITER_BUSY`, connection loss),
then sub-agents.

See [**ROADMAP.md**](ROADMAP.md) for the full phase-by-phase breakdown, and
[**CHANGELOG.md**](CHANGELOG.md) for what changed in each version.

---

## Known limitations

Stated plainly, because you will find them anyway:

- **AGY CLI first-run latency.** Starting an `agy` session can block the editor
  briefly while the subprocess initialises its stdio pipes. A pre-warm pass
  mitigates this, but the write to the subprocess still happens on the main
  thread. This is under active investigation.
- **No vision via AGY CLI.** The `agy` stream-json interface does not accept
  image data. Use an OpenAI-compatible provider for image analysis.
- **Godot 4.7.2+ (4.8 recommended).** CI verifies `4.7.2-stable` and
  `4.8-stable`; older versions are not tested or supported.
- **GDScript projects only.** C# scripting is not supported.

---

## Contributing

Issues and pull requests are welcome. For questions and setup help, please use
[**Discussions**](https://github.com/halilogia/Godot-AI-Sidebar/discussions)
rather than the issue tracker.

Before opening a PR, please make sure both of these pass:

```bash
powershell -ExecutionPolicy Bypass -File .\typecheck.ps1
godot --headless --path . -s "res://tests/test_runner.gd"
```

The screenshots in `docs/media/` are generated from the real UI components. If
you change the UI, regenerate them (English and Turkish):

```bash
godot --path . -s res://tools/readme_shots.gd -- docs/media en
godot --path . -s res://tools/readme_shots.gd -- docs/media tr
# On a headless Linux server, prefix with: xvfb-run -a  (and add --rendering-driver opengl3)
```

The full development workflow (verification steps, warning ratchet, test isolation, live test, CI) is in [**docs/DEVELOPMENT.md**](docs/DEVELOPMENT.md).

If you are an AI agent working on this repository, activate
[**.agent/skills/godot-sidebar-workflow/SKILL.md**](.agent/skills/godot-sidebar-workflow/SKILL.md) first — it contains the architecture rules and the
project's evidence standards.

---

## License

**GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE).

Copyright (C) 2026 Halil Emre.

- [DESIGN.md](DESIGN.md) — Görsel tasarım sistemi ve bileşen spesifikasyonu
