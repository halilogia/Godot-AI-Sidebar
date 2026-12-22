import fs from "node:fs";
import path from "node:path";
import readline from "node:readline";
import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";
import { assertInsideProject, killProcessTree } from "./three_forge/lib/project.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const CLI_PATH = path.resolve(__dirname, "three_forge", "cli.mjs");
const DEFAULT_PREVIEW_PORT = 4173;
const CLI_TIMEOUT_MS = 120000;
const PREVIEW_START_TIMEOUT_MS = 8000;
const PROJECT_PROP = { project_path: { type: "string", description: "Optional Godot project directory; defaults to active project." } };

let previewState = null; // { proc, port, url, projectPath }

export const THREE_FORGE_TOOLS = [
  {
    name: "three_forge_init",
    description: "Initialize Three.js Forge starters, recipes, and import script inside a Godot project.",
    inputSchema: { type: "object", properties: { ...PROJECT_PROP } },
    annotations: { destructiveHint: true },
  },
  {
    name: "three_forge_bake",
    description: "Bake Three.js Forge procedural models (.glb), textures (.png), shaders (.gdshader), and pipelines.",
    inputSchema: {
      type: "object",
      properties: {
        ...PROJECT_PROP,
        target: { type: "string", description: "Optional specific file or directory target to bake." },
        only: { type: "string", description: "Optional asset or pipeline ID filter." },
        recipe: { type: "string", description: "Optional recipe JSON path." },
        fps: { type: "number", description: "Animation sampling FPS (default 48)." },
        run_godot_import: { type: "boolean", description: "Run headless Godot --import after baking." },
        allow_pipelines: { type: "boolean", default: false, description: "Allow running custom manifest pipelines[].script (default false)." },
      },
    },
    annotations: { destructiveHint: true },
  },
  {
    name: "three_forge_status",
    description: "Report Three.js Forge readiness, discovered sources, pipelines, and baked outputs for a Godot project.",
    inputSchema: { type: "object", properties: { ...PROJECT_PROP } },
    annotations: { readOnlyHint: true },
  },
  {
    name: "three_forge_preview",
    description: "Start, check status of, or stop the Three.js Forge Studio live browser preview server.",
    inputSchema: {
      type: "object",
      properties: {
        ...PROJECT_PROP,
        port: { type: "number", description: "Preview HTTP port (default 4173)." },
        action: { type: "string", enum: ["start", "stop", "status"], description: "Preview server action (default start)." },
      },
    },
  },
];

function resolveProjectPath(args, ctx, requireProjectGodot = true) {
  const raw = typeof args?.project_path === "string" ? args.project_path.trim() : "";
  if (raw) {
    const resolved = path.resolve(raw);
    if (!fs.existsSync(path.join(resolved, "project.godot"))) {
      return { error: `Invalid Godot project (project.godot not found): ${resolved}` };
    }
    return { projectPath: resolved };
  }
  const fallback = ctx.currentProjectPath ? path.resolve(ctx.currentProjectPath) : "";
  if (requireProjectGodot && (!fallback || !fs.existsSync(path.join(fallback, "project.godot")))) {
    return { error: `Active Godot project (project.godot) not found: ${fallback || "(none)"}` };
  }
  return { projectPath: fallback };
}

function runCommand(bin, cmdArgs, timeoutMs) {
  return new Promise((resolve, reject) => {
    const child = spawn(bin, cmdArgs, {
      stdio: ["ignore", "pipe", "pipe"],
      windowsHide: true,
      detached: process.platform !== "win32",
    });
    const out = [];
    const err = [];
    let settled = false;
    const timer = setTimeout(() => {
      if (settled) return;
      settled = true;
      killProcessTree(child);
      reject(new Error(`Command timed out after ${timeoutMs}ms: ${bin} ${cmdArgs.join(" ")}`));
    }, timeoutMs);
    child.stdout.on("data", (c) => out.push(c));
    child.stderr.on("data", (c) => err.push(c));
    child.once("error", (e) => { if (!settled) { settled = true; clearTimeout(timer); reject(e); } });
    child.once("close", (code) => {
      if (settled) return;
      settled = true;
      clearTimeout(timer);
      resolve({ code: code ?? -1, stdout: Buffer.concat(out).toString("utf8").trim(), stderr: Buffer.concat(err).toString("utf8").trim() });
    });
  });
}

async function runForgeCli(cliArgs, log) {
  if (!fs.existsSync(CLI_PATH)) throw new Error(`Three.js Forge CLI not found at ${CLI_PATH}`);
  const res = await runCommand(process.execPath, [CLI_PATH, ...cliArgs], CLI_TIMEOUT_MS);
  if (res.stderr) log(`[three_forge] ${res.stderr}`);
  let parsed = null;
  if (res.stdout) {
    try {
      parsed = JSON.parse(res.stdout);
    } catch (parseErr) {
      log(`[three_forge] Non-JSON CLI output: ${parseErr.message}`);
    }
  }
  if (res.code !== 0 || (parsed && parsed.ok === false)) {
    throw new Error(res.stdout || res.stderr || `three_forge ${cliArgs[0]} exited with code ${res.code}`);
  }
  return parsed && typeof parsed === "object" ? parsed : { ok: true, output: res.stdout };
}

export function stopThreeForgePreview(log = (msg) => process.stderr.write(`[mcp_proxy] ${msg}\n`)) {
  if (!previewState) return false;
  const { proc } = previewState;
  previewState = null;
  if (proc && proc.exitCode === null && !proc.killed) {
    try {
      proc.kill();
      return true;
    } catch (err) {
      log(`[three_forge_preview] Failed to stop preview process: ${err.message}`);
    }
  }
  return false;
}

const isPreviewRunning = () => Boolean(previewState?.proc && previewState.proc.exitCode === null && !previewState.proc.killed);

async function handlePreview(reqId, args, ctx) {
  const action = typeof args?.action === "string" && args.action.trim() ? args.action.trim() : "start";
  const resolved = resolveProjectPath(args, ctx, action === "start");
  if (resolved.error) return ctx.jsonRpcToolErr(reqId, resolved.error);

  if (action === "status") {
    const running = isPreviewRunning();
    return ctx.jsonRpcToolOk(reqId, { ok: true, running, url: running ? previewState.url : null, port: running ? previewState.port : null, project_path: running ? previewState.projectPath : resolved.projectPath });
  }
  if (action === "stop") {
    const prevProject = previewState ? previewState.projectPath : resolved.projectPath;
    stopThreeForgePreview(ctx.log);
    return ctx.jsonRpcToolOk(reqId, { ok: true, running: false, url: null, port: null, project_path: prevProject });
  }
  if (action !== "start") return ctx.jsonRpcToolErr(reqId, `Unsupported preview action: ${action}`);
  if (!fs.existsSync(CLI_PATH)) return ctx.jsonRpcToolErr(reqId, `Three.js Forge CLI not found at ${CLI_PATH}`);

  const reqPort = typeof args?.port === "number" && Number.isFinite(args.port) ? Math.trunc(args.port) : null;
  if (isPreviewRunning() && previewState.projectPath === resolved.projectPath && (reqPort === null || previewState.port === reqPort)) {
    return ctx.jsonRpcToolOk(reqId, { ok: true, running: true, url: previewState.url, port: previewState.port, project_path: previewState.projectPath });
  }
  if (isPreviewRunning()) stopThreeForgePreview(ctx.log);

  const port = reqPort === 0 ? await ctx.getFreePort() : reqPort ?? DEFAULT_PREVIEW_PORT;
  if (await ctx.isPortOpen("127.0.0.1", port, 150)) return ctx.jsonRpcToolErr(reqId, `Preview port ${port} is already in use`);

  const proc = spawn(process.execPath, [CLI_PATH, "preview", resolved.projectPath, "--port", String(port)], { stdio: ["ignore", "pipe", "pipe"], windowsHide: true });
  const url = `http://127.0.0.1:${port}/`;
  const state = { proc, port, url, projectPath: resolved.projectPath };
  previewState = state;

  let startupError = null;
  readline.createInterface({ input: proc.stdout }).on("line", (l) => { if (l.trim()) ctx.log(`[three_forge_preview] ${l}`); });
  readline.createInterface({ input: proc.stderr }).on("line", (l) => { if (l.trim()) ctx.log(`[three_forge_preview:err] ${l}`); });
  proc.once("error", (err) => { startupError = err; if (previewState === state) previewState = null; });
  proc.once("exit", (code, signal) => {
    if (!startupError && code !== 0 && code !== null) startupError = new Error(`Preview server exited (code=${code}, signal=${signal})`);
    if (previewState === state) previewState = null;
  });

  const deadline = Date.now() + PREVIEW_START_TIMEOUT_MS;
  while (Date.now() < deadline) {
    if (startupError) return ctx.jsonRpcToolErr(reqId, `Failed to start preview server: ${startupError.message}`);
    if (proc.exitCode !== null) return ctx.jsonRpcToolErr(reqId, `Preview server exited prematurely with code ${proc.exitCode}`);
    if (await ctx.isPortOpen("127.0.0.1", port, 150)) return ctx.jsonRpcToolOk(reqId, { ok: true, running: true, url, port, project_path: resolved.projectPath });
    await new Promise((r) => setTimeout(r, 100));
  }
  stopThreeForgePreview(ctx.log);
  return ctx.jsonRpcToolErr(reqId, `Timed out waiting for preview server on ${url}`);
}

export async function handleThreeForgeTool(reqId, toolName, args, ctx) {
  if (!toolName.startsWith("three_forge_")) return null;
  if (toolName === "three_forge_preview") return handlePreview(reqId, args, ctx);

  const resolved = resolveProjectPath(args, ctx, true);
  if (resolved.error) return ctx.jsonRpcToolErr(reqId, resolved.error);
  const projectPath = resolved.projectPath;

  try {
    if (toolName === "three_forge_init") return ctx.jsonRpcToolOk(reqId, await runForgeCli(["init", projectPath, "--json"], ctx.log));
    if (toolName === "three_forge_status") return ctx.jsonRpcToolOk(reqId, await runForgeCli(["status", projectPath, "--json"], ctx.log));
    if (toolName === "three_forge_bake") {
      const rawTarget = typeof args?.target === "string" ? args.target.trim() : "";
      const bakeTarget = rawTarget ? assertInsideProject(projectPath, rawTarget, "target") : projectPath;
      const cliArgs = ["bake", bakeTarget, "--json"];
      if (args?.allow_pipelines === true) cliArgs.push("--allow-pipelines");
      if (typeof args?.only === "string" && args.only.trim()) cliArgs.push("--only", args.only.trim());
      if (typeof args?.recipe === "string" && args.recipe.trim()) {
        cliArgs.push("--recipe", assertInsideProject(projectPath, args.recipe.trim(), "recipe"));
      }
      if (typeof args?.fps === "number" && Number.isFinite(args.fps)) cliArgs.push("--fps", String(args.fps));
      const payload = { ...(await runForgeCli(cliArgs, ctx.log)) };
      if (args?.run_godot_import === true) {
        const godotBin = ctx.findGodotBin(false);
        if (!godotBin) return ctx.jsonRpcToolErr(reqId, "Bake succeeded, but Godot console binary was not found for --import.");
        const imp = await runCommand(godotBin, ["--headless", "--path", projectPath, "--import", "--quit"], CLI_TIMEOUT_MS);
        payload.godot_import = { ok: imp.code === 0, exit_code: imp.code, bin: godotBin, stderr: imp.stderr || null };
        if (imp.code !== 0) return ctx.jsonRpcToolErr(reqId, JSON.stringify(payload, null, 2));
      }
      return ctx.jsonRpcToolOk(reqId, payload);
    }
  } catch (err) {
    return ctx.jsonRpcToolErr(reqId, err instanceof Error ? err.message : String(err));
  }
  return null;
}
