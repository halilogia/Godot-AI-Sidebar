import http from "node:http";
import net from "node:net";
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import crypto from "node:crypto";
import readline from "node:readline";
import { spawn, spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { THREE_FORGE_TOOLS, handleThreeForgeTool, stopThreeForgePreview } from "./three_forge_mcp.mjs";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const DEFAULT_PROJECT_PATH = path.resolve(__dirname, "..");
const HEADLESS_SCRIPT_PATH = path.join(__dirname, "mcp_headless_server.gd");
const DEFAULT_LIVE_URL = "http://127.0.0.1:6570/mcp";
const HEADLESS_START_TIMEOUT_MS = 25000;
const REQUEST_TIMEOUT_MS = 60000;

let currentProjectPath = resolveInitialProjectPath();
let headlessState = null; // { port, token, proc, projectPath }
let headlessPromise = null;
let shuttingDown = false;

function resolveInitialProjectPath() {
  if (process.env.GODOT_PROJECT_PATH && fs.existsSync(path.join(process.env.GODOT_PROJECT_PATH, "project.godot"))) {
    return path.resolve(process.env.GODOT_PROJECT_PATH);
  }
  const cwd = process.cwd();
  if (fs.existsSync(path.join(cwd, "project.godot"))) {
    return cwd;
  }
  return DEFAULT_PROJECT_PATH;
}

function log(...args) {
  process.stderr.write(`[mcp_proxy] ${args.join(" ")}\n`);
}

function readProjectName(projectPath) {
  try {
    const godotFile = path.join(projectPath, "project.godot");
    if (!fs.existsSync(godotFile)) return null;
    const content = fs.readFileSync(godotFile, "utf8");
    const match = content.match(/^config\/name="(.+)"$/m);
    return match ? match[1] : null;
  } catch {
    return null;
  }
}

function readLiveBridgeConfig() {
  const envUrl = process.env.GODOT_MCP_URL;
  const envToken = process.env.GODOT_MCP_TOKEN;

  let port = 6570;
  let token = envToken || "";

  const appData = process.env.APPDATA || path.join(os.homedir(), "AppData", "Roaming");
  const projectName = readProjectName(currentProjectPath);
  const candidates = [];
  if (projectName) {
    candidates.push(path.join(appData, "Godot", "app_userdata", projectName, "godot_sidebar_ai", "config.json"));
  }
  candidates.push(path.join(appData, "Godot", "app_userdata", "Godot AI Sidebar", "godot_sidebar_ai", "config.json"));

  for (const cfgPath of candidates) {
    try {
      if (!fs.existsSync(cfgPath)) continue;
      const cfg = JSON.parse(fs.readFileSync(cfgPath, "utf8"));
      if (!token && typeof cfg.mcp_bridge_token === "string") {
        token = cfg.mcp_bridge_token;
      }
      if (typeof cfg.mcp_bridge_port === "number" && cfg.mcp_bridge_port > 0) {
        port = cfg.mcp_bridge_port;
      }
      break;
    } catch {
      // Ignore malformed/missing config
    }
  }

  const url = envUrl || `http://127.0.0.1:${port}/mcp`;
  return { url, token };
}

const GODOT_EXE_PATTERN = /^Godot_v(\d+(?:\.\d+){1,3})-([a-z]+)\d*_(mono_)?win.*?(_console)?\.exe$/i;

function listExes(dir, depth) {
  let entries;
  try {
    entries = fs.readdirSync(dir, { withFileTypes: true });
  } catch {
    return []; // Missing or unreadable location: nothing installed there
  }
  return entries.flatMap((entry) => {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) return depth > 0 ? listExes(full, depth - 1) : [];
    return /^Godot.*\.exe$/i.test(entry.name) ? [full] : [];
  });
}

// Stable beats prerelease, then newest version (numeric: 4.10 > 4.8), standard beats mono,
// then console or GUI as asked. Same order as tools/find_godot.ps1.
function pickNewestGodot(exes, preferGui) {
  const ranked = exes.flatMap((full) => {
    const m = path.basename(full).match(GODOT_EXE_PATTERN);
    if (!m) return [];
    const v = m[1].split(".").map(Number);
    const rank = [m[2].toLowerCase() === "stable" ? 1 : 0, v[0], v[1], v[2] ?? 0, v[3] ?? 0, m[3] ? 0 : 1, Boolean(m[4]) === preferGui ? 0 : 1];
    return [{ full, rank }];
  });
  ranked.sort((a, b) => {
    const i = a.rank.findIndex((value, idx) => value !== b.rank[idx]);
    return i < 0 ? 0 : b.rank[i] - a.rank[i];
  });
  return ranked.length > 0 ? ranked[0].full : null;
}

function findGodotBin(preferGui = false) {
  for (const override of [process.env.GODOT_BIN, process.env.GODOT_EXE]) {
    if (override && fs.existsSync(override)) return override;
  }

  // Newest installed version across %LOCALAPPDATA%\Programs\Godot and WinGet
  const localAppData = process.env.LOCALAPPDATA || path.join(os.homedir(), "AppData", "Local");
  const exes = listExes(path.join(localAppData, "Programs", "Godot"), 2);
  const wingetDir = path.join(localAppData, "Microsoft", "WinGet", "Packages");
  if (fs.existsSync(wingetDir)) {
    for (const name of fs.readdirSync(wingetDir)) {
      if (name.startsWith("GodotEngine.GodotEngine")) exes.push(...listExes(path.join(wingetDir, name), 2));
    }
  }
  const installed = pickNewestGodot(exes, preferGui);
  if (installed) return installed;

  // Search PATH
  const pathDirs = (process.env.PATH || "").split(path.delimiter).filter(Boolean);
  for (const dir of pathDirs) {
    const names = preferGui ? ["godot.exe", "godot", "godot_console.exe"] : ["godot_console.exe", "godot.exe", "godot"];
    for (const name of names) {
      const full = path.join(dir, name);
      if (fs.existsSync(full)) return full;
    }
  }

  // Search Desktop
  const desktopExes = listExes(path.join(os.homedir(), "Desktop"), 0);
  return pickNewestGodot(desktopExes, preferGui) || desktopExes.sort((a, b) => b.localeCompare(a))[0] || null;
}

function getFreePort() {
  return new Promise((resolve, reject) => {
    const srv = net.createServer();
    srv.unref();
    srv.on("error", reject);
    srv.listen(0, "127.0.0.1", () => {
      const addr = srv.address();
      const port = typeof addr === "object" && addr ? addr.port : 0;
      srv.close((err) => (err ? reject(err) : resolve(port)));
    });
  });
}

function isPortOpen(host, port, timeoutMs = 250) {
  return new Promise((resolve) => {
    const socket = net.connect({ host, port });
    const done = (ok) => {
      socket.destroy();
      resolve(ok);
    };
    socket.setTimeout(timeoutMs);
    socket.once("connect", () => done(true));
    socket.once("timeout", () => done(false));
    socket.once("error", () => done(false));
  });
}

function stopHeadless() {
  if (headlessState && headlessState.proc && !headlessState.proc.killed) {
    try {
      headlessState.proc.kill();
    } catch {
      // Ignore
    }
  }
  headlessState = null;
}

async function ensureHeadless() {
  if (headlessState && headlessState.proc && !headlessState.proc.killed) {
    if (headlessState.projectPath === currentProjectPath) {
      return headlessState;
    }
    log(`Switching headless Godot project: ${headlessState.projectPath} -> ${currentProjectPath}`);
    stopHeadless();
  }
  if (headlessPromise) {
    return headlessPromise;
  }

  headlessPromise = (async () => {
    const godotBin = findGodotBin(false);
    if (!godotBin) {
      throw new Error("Godot binary not found. Set GODOT_BIN or install Godot via WinGet/PATH.");
    }
    const targetProject = currentProjectPath;
    const cacheFile = path.join(targetProject, ".godot", "global_script_class_cache.cfg");
    let needsImport = !fs.existsSync(cacheFile);
    if (!needsImport) {
      try {
        const cacheText = fs.readFileSync(cacheFile, "utf8");
        if (!cacheText.includes("AISidebarEditorOutput")) needsImport = true;
      } catch {
        needsImport = true;
      }
    }
    if (needsImport) {
      log(`Refreshing Godot class cache for ${targetProject}...`);
      spawnSync(godotBin, ["--headless", "--import", "--quit", "--path", targetProject], {
        stdio: "ignore",
        windowsHide: true,
        timeout: 20000,
      });
    }
    const port = await getFreePort();
    const token = crypto.randomBytes(24).toString("hex");
    const args = [
      "--headless",
      "--path",
      targetProject,
      "--script",
      HEADLESS_SCRIPT_PATH,
      "--",
      "--port",
      String(port),
      "--token",
      token,
    ];

    log(`Starting headless Godot MCP server on 127.0.0.1:${port} (${targetProject})...`);
    const proc = spawn(godotBin, args, {
      stdio: ["ignore", "pipe", "pipe"],
      windowsHide: true,
    });

    const state = { port, token, proc, projectPath: targetProject };

    await new Promise((resolve, reject) => {
      let settled = false;
      const timer = setTimeout(() => {
        if (!settled) {
          settled = true;
          try { proc.kill(); } catch {}
          reject(new Error(`Headless Godot MCP server timed out after ${HEADLESS_START_TIMEOUT_MS}ms`));
        }
      }, HEADLESS_START_TIMEOUT_MS);

      const rl = readline.createInterface({ input: proc.stdout });
      rl.on("line", (line) => {
        if (!settled && line.includes("MCP_HEADLESS_READY")) {
          settled = true;
          clearTimeout(timer);
          resolve();
        } else if (line.trim()) {
          log(`[godot] ${line}`);
        }
      });

      const errRl = readline.createInterface({ input: proc.stderr });
      errRl.on("line", (line) => {
        if (line.trim()) log(`[godot:err] ${line}`);
      });

      proc.once("error", (err) => {
        if (!settled) {
          settled = true;
          clearTimeout(timer);
          reject(err);
        }
      });

      proc.once("exit", (code, signal) => {
        if (headlessState === state) {
          headlessState = null;
        }
        if (!settled) {
          settled = true;
          clearTimeout(timer);
          reject(new Error(`Headless Godot exited prematurely (code=${code}, signal=${signal})`));
        }
      });
    });

    headlessState = state;
    return state;
  })();

  try {
    return await headlessPromise;
  } finally {
    headlessPromise = null;
  }
}

function postJsonRpc(urlString, token, rawBody) {
  return new Promise((resolve, reject) => {
    const u = new URL(urlString);
    const bodyBuf = Buffer.from(rawBody, "utf8");
    const req = http.request(
      {
        hostname: u.hostname,
        port: Number(u.port || 80),
        path: u.pathname + u.search,
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Content-Length": bodyBuf.length,
          ...(token ? { Authorization: `Bearer ${token}` } : {}),
          Connection: "close",
        },
        timeout: REQUEST_TIMEOUT_MS,
      },
      (res) => {
        const chunks = [];
        res.on("data", (c) => chunks.push(c));
        res.on("end", () => {
          resolve({
            status: res.statusCode || 0,
            body: Buffer.concat(chunks).toString("utf8"),
          });
        });
      }
    );
    req.on("timeout", () => {
      req.destroy(new Error("HTTP request timed out"));
    });
    req.on("error", reject);
    req.write(bodyBuf);
    req.end();
  });
}

const PROXY_META_TOOLS = [
  {
    name: "sidebar_set_project",
    description: "Switch the active Godot project directory used by the headless/live MCP bridge.",
    inputSchema: {
      type: "object",
      properties: {
        project_path: { type: "string", description: "Absolute path to a Godot project folder containing project.godot" },
      },
      required: ["project_path"],
    },
  },
  {
    name: "sidebar_open_editor",
    description: "Launch the Godot GUI Editor for a project (detached) so the live editor MCP bridge becomes available.",
    inputSchema: {
      type: "object",
      properties: {
        project_path: { type: "string", description: "Optional absolute path to a Godot project folder; defaults to active project." },
      },
    },
  },
  {
    name: "sidebar_bridge_status",
    description: "Report the active Godot project path, live editor (:6570) vs headless bridge status, and detected Godot binary.",
    inputSchema: {
      type: "object",
      properties: {},
    },
  },
  ...THREE_FORGE_TOOLS,
];

function jsonRpcToolOk(id, payloadObj) {
  return JSON.stringify({
    jsonrpc: "2.0",
    id,
    result: {
      content: [{ type: "text", text: JSON.stringify(payloadObj, null, 2) }],
      isError: false,
    },
  });
}

function jsonRpcToolErr(id, message) {
  return JSON.stringify({
    jsonrpc: "2.0",
    id,
    result: {
      content: [{ type: "text", text: message }],
      isError: true,
    },
  });
}

async function handleProxyMetaTool(reqId, toolName, args) {
  if (toolName === "sidebar_set_project") {
    const target = typeof args?.project_path === "string" ? path.resolve(args.project_path) : "";
    if (!target || !fs.existsSync(path.join(target, "project.godot"))) {
      return jsonRpcToolErr(reqId, `Invalid Godot project (project.godot not found): ${target}`);
    }
    const prev = currentProjectPath;
    currentProjectPath = target;
    if (prev !== currentProjectPath) {
      stopHeadless();
    }
    return jsonRpcToolOk(reqId, {
      ok: true,
      previous_project: prev,
      active_project: currentProjectPath,
      project_name: readProjectName(currentProjectPath),
    });
  }

  if (toolName === "sidebar_open_editor") {
    const target = typeof args?.project_path === "string" && args.project_path.trim()
      ? path.resolve(args.project_path)
      : currentProjectPath;
    if (!fs.existsSync(path.join(target, "project.godot"))) {
      return jsonRpcToolErr(reqId, `Invalid Godot project (project.godot not found): ${target}`);
    }
    const guiBin = findGodotBin(true);
    if (!guiBin) {
      return jsonRpcToolErr(reqId, "Godot binary not found. Set GODOT_BIN or install Godot via WinGet/PATH.");
    }
    currentProjectPath = target;
    const child = spawn(guiBin, ["--editor", "--path", target], {
      detached: true,
      stdio: "ignore",
    });
    child.unref();
    return jsonRpcToolOk(reqId, {
      ok: true,
      launched_editor: true,
      pid: child.pid || null,
      godot_bin: guiBin,
      project_path: target,
    });
  }

  if (toolName === "sidebar_bridge_status") {
    const live = readLiveBridgeConfig();
    const liveUrl = new URL(live.url || DEFAULT_LIVE_URL);
    const livePort = Number(liveUrl.port || 6570);
    const liveUp = await isPortOpen(liveUrl.hostname, livePort, 250);
    return jsonRpcToolOk(reqId, {
      active_project: currentProjectPath,
      project_name: readProjectName(currentProjectPath),
      live_editor_reachable: liveUp,
      live_url: live.url,
      has_live_token: Boolean(live.token),
      headless_running: Boolean(headlessState && headlessState.proc && !headlessState.proc.killed),
      headless_port: headlessState ? headlessState.port : null,
      headless_project: headlessState ? headlessState.projectPath : null,
      godot_console_bin: findGodotBin(false),
      godot_gui_bin: findGodotBin(true),
    });
  }

  const threeForgeReply = await handleThreeForgeTool(reqId, toolName, args, {
    currentProjectPath,
    findGodotBin,
    jsonRpcToolOk,
    jsonRpcToolErr,
    log,
    isPortOpen,
    getFreePort,
  });
  if (threeForgeReply !== null) {
    return threeForgeReply;
  }

  return null;
}

function appendMetaToolsIfList(method, rawBody) {
  if (method !== "tools/list" || !rawBody) return rawBody;
  try {
    const parsed = JSON.parse(rawBody);
    if (parsed && parsed.result && Array.isArray(parsed.result.tools)) {
      const existing = new Set(parsed.result.tools.map((t) => t && t.name));
      for (const mt of PROXY_META_TOOLS) {
        if (!existing.has(mt.name)) {
          parsed.result.tools.push(mt);
        }
      }
      return JSON.stringify(parsed);
    }
  } catch {
    // Ignore parse error and return rawBody
  }
  return rawBody;
}

async function forwardMessage(rawLine) {
  let msg;
  try {
    msg = JSON.parse(rawLine);
  } catch {
    return JSON.stringify({
      jsonrpc: "2.0",
      id: null,
      error: { code: -32700, message: "Parse error" },
    });
  }

  const isNotification = msg && typeof msg === "object" && !Object.prototype.hasOwnProperty.call(msg, "id");
  const reqId = msg && typeof msg === "object" && Object.prototype.hasOwnProperty.call(msg, "id") ? msg.id : null;
  const method = msg && typeof msg === "object" ? msg.method : "";

  try {
    if (method === "tools/call" && msg.params && typeof msg.params.name === "string") {
      const metaReply = await handleProxyMetaTool(reqId, msg.params.name, msg.params.arguments || {});
      if (metaReply !== null) {
        return metaReply;
      }
    }

    // 1. Check if live Godot Editor MCP is reachable
    const live = readLiveBridgeConfig();
    const liveUrl = new URL(live.url || DEFAULT_LIVE_URL);
    const livePort = Number(liveUrl.port || 6570);
    const liveUp = await isPortOpen(liveUrl.hostname, livePort, 250);

    if (liveUp && live.token) {
      try {
        const res = await postJsonRpc(live.url, live.token, rawLine);
        if (res.status === 202) return null;
        if (res.status === 200 || res.status === 400) return appendMetaToolsIfList(method, res.body);
        if (res.status !== 401) {
          throw new Error(`Live editor MCP returned HTTP ${res.status}: ${res.body}`);
        }
        // If 401, fall through or report error if live editor is running with different token
        return JSON.stringify({
          jsonrpc: "2.0",
          id: reqId,
          error: { code: -32001, message: "Live Godot Editor MCP rejected bearer token (401)" },
        });
      } catch (err) {
        if (err && err.code !== "ECONNREFUSED") {
          throw err;
        }
      }
    }

    // 2. Fallback to headless Godot MCP server
    const hl = await ensureHeadless();
    const hlUrl = `http://127.0.0.1:${hl.port}/mcp`;
    const res = await postJsonRpc(hlUrl, hl.token, rawLine);
    if (res.status === 202 || isNotification) return null;
    if (res.status >= 200 && res.status < 500 && res.body) {
      return appendMetaToolsIfList(method, res.body);
    }
    throw new Error(`Headless MCP returned HTTP ${res.status}: ${res.body}`);
  } catch (err) {
    if (isNotification) return null;
    return JSON.stringify({
      jsonrpc: "2.0",
      id: reqId,
      error: {
        code: -32603,
        message: err instanceof Error ? err.message : String(err),
      },
    });
  }
}

function cleanup() {
  if (shuttingDown) return;
  shuttingDown = true;
  stopThreeForgePreview(log);
  if (headlessState && headlessState.proc && !headlessState.proc.killed) {
    try {
      headlessState.proc.kill();
    } catch (err) {
      log(`Failed to kill headless Godot process: ${err instanceof Error ? err.message : String(err)}`);
    }
  }
}

process.on("SIGINT", () => {
  cleanup();
  process.exit(0);
});
process.on("SIGTERM", () => {
  cleanup();
  process.exit(0);
});
process.on("exit", cleanup);

const rl = readline.createInterface({
  input: process.stdin,
  crlfDelay: Infinity,
});

const pending = new Set();

rl.on("line", (line) => {
  const trimmed = line.trim();
  if (!trimmed) return;
  const p = forwardMessage(trimmed)
    .then((reply) => {
      if (reply !== null && reply !== undefined && reply !== "") {
        process.stdout.write(reply + "\n");
      }
    })
    .finally(() => {
      pending.delete(p);
    });
  pending.add(p);
});

rl.on("close", async () => {
  await Promise.allSettled([...pending]);
  cleanup();
  process.exit(0);
});
