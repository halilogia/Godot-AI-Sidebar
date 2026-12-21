import assert from "node:assert/strict";
import fs from "node:fs";
import http from "node:http";
import net from "node:net";
import path from "node:path";
import readline from "node:readline";
import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, "..");
const PROXY_PATH = path.join(REPO_ROOT, "tools", "mcp_proxy.mjs");
const SCRATCH_DIR = "C:\\Users\\Halil Emre\\.gemini\\antigravity\\brain\\c4a2c1f6-3994-4e67-9474-daed1d5aa77c\\scratch\\mcp_selftest";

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

function httpGetJson(urlString) {
  return new Promise((resolve, reject) => {
    http.get(urlString, (res) => {
      const chunks = [];
      res.on("data", (c) => chunks.push(c));
      res.on("end", () => {
        const body = Buffer.concat(chunks).toString("utf8");
        try {
          resolve({ status: res.statusCode || 0, json: JSON.parse(body) });
        } catch (err) {
          reject(new Error(`Invalid JSON from ${urlString} (HTTP ${res.statusCode}): ${err.message}`));
        }
      });
    }).on("error", reject);
  });
}

function createRpcClient(proc) {
  let nextId = 1;
  const pending = new Map();
  const stderrLines = [];

  readline.createInterface({ input: proc.stdout }).on("line", (line) => {
    const trimmed = line.trim();
    if (!trimmed) return;
    let msg;
    try {
      msg = JSON.parse(trimmed);
    } catch (err) {
      stderrLines.push(`[test] Invalid JSON from proxy stdout: ${err.message}: ${trimmed}`);
      return;
    }
    if (msg.id !== undefined && msg.id !== null && pending.has(msg.id)) {
      const entry = pending.get(msg.id);
      pending.delete(msg.id);
      clearTimeout(entry.timer);
      entry.resolve(msg);
    }
  });

  readline.createInterface({ input: proc.stderr }).on("line", (line) => {
    if (line.trim()) stderrLines.push(line);
  });

  function request(method, params = {}, timeoutMs = 45000) {
    const id = nextId++;
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        pending.delete(id);
        reject(new Error(`RPC timeout (${timeoutMs}ms) on ${method}\nProxy stderr:\n${stderrLines.slice(-20).join("\n")}`));
      }, timeoutMs);
      pending.set(id, { resolve, reject, timer });
      proc.stdin.write(JSON.stringify({ jsonrpc: "2.0", id, method, params }) + "\n");
    });
  }

  function notify(method, params = {}) {
    proc.stdin.write(JSON.stringify({ jsonrpc: "2.0", method, params }) + "\n");
  }

  async function callTool(name, args = {}) {
    const res = await request("tools/call", { name, arguments: args });
    assert.ok(res.result, `${name} missing result: ${JSON.stringify(res)}`);
    assert.equal(res.result.isError, false, `${name} returned isError=true: ${JSON.stringify(res.result)}`);
    const text = res.result.content?.[0]?.text || "";
    return JSON.parse(text);
  }

  return { request, notify, callTool, stderrLines };
}

async function main() {
  fs.rmSync(SCRATCH_DIR, { recursive: true, force: true });
  fs.mkdirSync(SCRATCH_DIR, { recursive: true });
  fs.writeFileSync(
    path.join(SCRATCH_DIR, "project.godot"),
    "; Engine configuration file.\nconfig_version=5\n\n[application]\nconfig/name=\"MCP Selftest\"\n",
    "utf8"
  );

  const proc = spawn(process.execPath, [PROXY_PATH], {
    stdio: ["pipe", "pipe", "pipe"],
    windowsHide: true,
    env: { ...process.env, GODOT_PROJECT_PATH: REPO_ROOT },
  });

  const client = createRpcClient(proc);
  try {
    const initRes = await client.request("initialize", {
      protocolVersion: "2025-06-18",
      capabilities: {},
      clientInfo: { name: "test-three-forge-mcp", version: "1.0.0" },
    });
    assert.ok(initRes.result?.protocolVersion, `initialize failed: ${JSON.stringify(initRes)}`);
    client.notify("notifications/initialized", {});

    const listRes = await client.request("tools/list", {});
    const toolNames = new Set((listRes.result?.tools || []).map((t) => t.name));
    for (const expected of ["three_forge_init", "three_forge_bake", "three_forge_status", "three_forge_preview"]) {
      assert.ok(toolNames.has(expected), `Missing ${expected} in tools/list`);
    }
    console.log("PASS tools/list exposes all 4 three_forge_* tools");

    const invalidRes = await client.request("tools/call", {
      name: "three_forge_status",
      arguments: { project_path: path.join(SCRATCH_DIR, "missing_project") },
    });
    assert.equal(invalidRes.result?.isError, true, "Expected isError=true for missing project.godot");

    const initOut = await client.callTool("three_forge_init", { project_path: SCRATCH_DIR });
    assert.equal(initOut.ok, true, `three_forge_init failed: ${JSON.stringify(initOut)}`);
    assert.ok(fs.existsSync(path.join(SCRATCH_DIR, "art", "three_forge_import.gd")), "Missing art/three_forge_import.gd");
    assert.ok(fs.existsSync(path.join(SCRATCH_DIR, "art", "three_forge", ".gdignore")), "Missing art/three_forge/.gdignore");
    console.log("PASS three_forge_init");

    const bakeOut = await client.callTool("three_forge_bake", { project_path: SCRATCH_DIR });
    assert.equal(bakeOut.ok, true, `three_forge_bake failed: ${JSON.stringify(bakeOut)}`);
    assert.ok(Array.isArray(bakeOut.outputs) && bakeOut.outputs.length > 0, `Expected outputs from bake: ${JSON.stringify(bakeOut)}`);
    console.log(`PASS three_forge_bake (${bakeOut.outputs.length} outputs)`);

    const statusOut = await client.callTool("three_forge_status", { project_path: SCRATCH_DIR });
    assert.equal(statusOut.ok, true, `three_forge_status failed: ${JSON.stringify(statusOut)}`);
    console.log("PASS three_forge_status");

    const previewPort = await getFreePort();
    const startOut = await client.callTool("three_forge_preview", { project_path: SCRATCH_DIR, port: previewPort, action: "start" });
    assert.equal(startOut.ok, true);
    assert.equal(startOut.running, true);
    assert.equal(startOut.port, previewPort);
    assert.equal(startOut.url, `http://127.0.0.1:${previewPort}/`);

    const manifest = await httpGetJson(`http://127.0.0.1:${previewPort}/api/manifest`);
    assert.equal(manifest.status, 200, `Expected HTTP 200 from /api/manifest, got ${manifest.status}`);
    console.log(`PASS three_forge_preview start (${startOut.url})`);

    const previewStatus = await client.callTool("three_forge_preview", { project_path: SCRATCH_DIR, action: "status" });
    assert.equal(previewStatus.ok, true);
    assert.equal(previewStatus.running, true);
    assert.equal(previewStatus.port, previewPort);
    console.log("PASS three_forge_preview status");

    const stopOut = await client.callTool("three_forge_preview", { project_path: SCRATCH_DIR, action: "stop" });
    assert.equal(stopOut.ok, true);
    assert.equal(stopOut.running, false);
    console.log("PASS three_forge_preview stop");

    client.notify("notifications/cancelled", {});
    proc.stdin.end();
    const exitCode = await new Promise((resolve) => {
      const t = setTimeout(() => {
        proc.kill();
        resolve(-1);
      }, 5000);
      proc.once("exit", (code) => {
        clearTimeout(t);
        resolve(code ?? 0);
      });
    });
    assert.equal(exitCode, 0, `Proxy exited with ${exitCode}`);
    console.log("ALL THREE_FORGE MCP TESTS PASSED");
  } finally {
    if (proc.exitCode === null && !proc.killed) {
      proc.kill();
    }
  }
}

main().catch((err) => {
  console.error("FAIL:", err);
  process.exit(1);
});
