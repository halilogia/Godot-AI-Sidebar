import http from "node:http";
import net from "node:net";
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import crypto from "node:crypto";
import readline from "node:readline";
import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const DEFAULT_PROJECT_PATH = path.resolve(__dirname, "..");
const PROJECT_PATH = process.env.GODOT_PROJECT_PATH || DEFAULT_PROJECT_PATH;
const DEFAULT_LIVE_URL = "http://127.0.0.1:6570/mcp";
const HEADLESS_START_TIMEOUT_MS = 25000;
const REQUEST_TIMEOUT_MS = 60000;

let headlessState = null; // { port, token, proc }
let headlessPromise = null;
let shuttingDown = false;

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
  const projectName = readProjectName(PROJECT_PATH);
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

function findGodotBin() {
  if (process.env.GODOT_BIN && fs.existsSync(process.env.GODOT_BIN)) {
    return process.env.GODOT_BIN;
  }

  // Search PATH
  const pathDirs = (process.env.PATH || "").split(path.delimiter).filter(Boolean);
  for (const dir of pathDirs) {
    for (const name of ["godot.exe", "godot_console.exe", "godot"]) {
      const full = path.join(dir, name);
      if (fs.existsSync(full)) return full;
    }
  }

  // Search WinGet Packages (preferring console binary for stdout)
  const localAppData = process.env.LOCALAPPDATA || path.join(os.homedir(), "AppData", "Local");
  const wingetDir = path.join(localAppData, "Microsoft", "WinGet", "Packages");
  if (fs.existsSync(wingetDir)) {
    try {
      const pkgDirs = fs
        .readdirSync(wingetDir, { withFileTypes: true })
        .filter((d) => d.isDirectory() && d.name.startsWith("GodotEngine.GodotEngine"));
      const exes = [];
      for (const d of pkgDirs) {
        const sub = path.join(wingetDir, d.name);
        for (const f of fs.readdirSync(sub)) {
          if (/^Godot.*\.exe$/i.test(f)) {
            exes.push(path.join(sub, f));
          }
        }
      }
      exes.sort((a, b) => {
        const aConsole = /console/i.test(path.basename(a)) ? 1 : 0;
        const bConsole = /console/i.test(path.basename(b)) ? 1 : 0;
        if (aConsole !== bConsole) return bConsole - aConsole;
        return path.basename(b).localeCompare(path.basename(a));
      });
      if (exes.length > 0) return exes[0];
    } catch {
      // Ignore
    }
  }

  // Search Desktop (prioritizing 4.7+)
  const desktopDir = path.join(os.homedir(), "Desktop");
  if (fs.existsSync(desktopDir)) {
    try {
      const files = fs.readdirSync(desktopDir).filter((f) => /^Godot.*\.exe$/i.test(f));
      const v47 = files.find((f) => f.includes("4.7"));
      if (v47) return path.join(desktopDir, v47);
      files.sort((a, b) => b.localeCompare(a));
      if (files.length > 0) return path.join(desktopDir, files[0]);
    } catch {
      // Ignore
    }
  }

  return null;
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

async function ensureHeadless() {
  if (headlessState && headlessState.proc && !headlessState.proc.killed) {
    return headlessState;
  }
  if (headlessPromise) {
    return headlessPromise;
  }

  headlessPromise = (async () => {
    const godotBin = findGodotBin();
    if (!godotBin) {
      throw new Error("Godot binary not found. Set GODOT_BIN or install Godot via WinGet/PATH.");
    }
    const port = await getFreePort();
    const token = crypto.randomBytes(24).toString("hex");
    const args = [
      "--headless",
      "--path",
      PROJECT_PATH,
      "--script",
      "res://tools/mcp_headless_server.gd",
      "--",
      "--port",
      String(port),
      "--token",
      token,
    ];

    log(`Starting headless Godot MCP server on 127.0.0.1:${port}...`);
    const proc = spawn(godotBin, args, {
      stdio: ["ignore", "pipe", "pipe"],
      windowsHide: true,
    });

    const state = { port, token, proc };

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

  try {
    // 1. Check if live Godot Editor MCP is reachable
    const live = readLiveBridgeConfig();
    const liveUrl = new URL(live.url || DEFAULT_LIVE_URL);
    const livePort = Number(liveUrl.port || 6570);
    const liveUp = await isPortOpen(liveUrl.hostname, livePort, 250);

    if (liveUp && live.token) {
      try {
        const res = await postJsonRpc(live.url, live.token, rawLine);
        if (res.status === 202) return null;
        if (res.status === 200 || res.status === 400) return res.body;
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
      return res.body;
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
  if (headlessState && headlessState.proc && !headlessState.proc.killed) {
    try {
      headlessState.proc.kill();
    } catch {
      // Ignore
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
