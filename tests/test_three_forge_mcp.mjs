import assert from "node:assert/strict";
import fs from "node:fs";
import http from "node:http";
import net from "node:net";
import path from "node:path";
import readline from "node:readline";
import { spawn, spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, "..");
const PROXY_PATH = path.join(REPO_ROOT, "tools", "mcp_proxy.mjs");
const SCRATCH_DIR = "C:\\Users\\Halil Emre\\.gemini\\antigravity\\brain\\c4a2c1f6-3994-4e67-9474-daed1d5aa77c\\scratch\\mcp_selftest";
const HANG_PID_FILE = path.join(SCRATCH_DIR, "hang.pipeline.pid");
const OUTSIDE_DIR = path.join(SCRATCH_DIR, "..", "mcp_selftest_outside");
const ESCAPED_SHADERS_DIR = path.join(SCRATCH_DIR, "..", "mcp_selftest_escaped_shaders");

function isProcessAlive(pid) {
  try {
    process.kill(pid, 0);
    return true;
  } catch (err) {
    return err.code === "EPERM";
  }
}

async function waitForProcessExit(pid, timeoutMs = 3000) {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    if (!isProcessAlive(pid)) return true;
    await new Promise((resolve) => setTimeout(resolve, 50));
  }
  return !isProcessAlive(pid);
}

function forceKillPid(pid) {
  if (!Number.isInteger(pid) || pid <= 0 || !isProcessAlive(pid)) return;
  if (process.platform === "win32") {
    spawnSync("taskkill", ["/PID", String(pid), "/T", "/F"], { stdio: "ignore", windowsHide: true });
    return;
  }
  try {
    process.kill(pid, "SIGKILL");
  } catch {
    // Process already exited.
  }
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
    env: { ...process.env, GODOT_PROJECT_PATH: REPO_ROOT, THREE_FORGE_TEST_PID_FILE: HANG_PID_FILE },
  });

  const client = createRpcClient(proc);
  const hangPids = [];
  try {
    const initRes = await client.request("initialize", {
      protocolVersion: "2025-06-18",
      capabilities: {},
      clientInfo: { name: "test-three-forge-mcp", version: "1.0.0" },
    });
    assert.ok(initRes.result?.protocolVersion, `initialize failed: ${JSON.stringify(initRes)}`);
    client.notify("notifications/initialized", {});

    const listRes = await client.request("tools/list", {});
    const toolsByName = new Map((listRes.result?.tools || []).map((t) => [t.name, t]));
    const toolNames = new Set(toolsByName.keys());
    for (const expected of ["three_forge_init", "three_forge_bake", "three_forge_status", "three_forge_preview"]) {
      assert.ok(toolNames.has(expected), `Missing ${expected} in tools/list`);
    }
    assert.equal(toolsByName.get("three_forge_init")?.annotations?.destructiveHint, true, "init missing destructiveHint");
    assert.equal(toolsByName.get("three_forge_bake")?.annotations?.destructiveHint, true, "bake missing destructiveHint");
    assert.equal(toolsByName.get("three_forge_status")?.annotations?.readOnlyHint, true, "status missing readOnlyHint");
    assert.equal(toolsByName.get("three_forge_bake")?.inputSchema?.properties?.allow_pipelines?.default, false, "bake allow_pipelines must default false");
    console.log("PASS tools/list exposes all 4 three_forge_* tools with annotations");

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

    const manifestPath = path.join(SCRATCH_DIR, "art", "three_forge", "three_forge.json");
    const originalManifest = JSON.parse(fs.readFileSync(manifestPath, "utf8"));
    const writeManifest = (value) => fs.writeFileSync(manifestPath, JSON.stringify(value, null, 2), "utf8");

    fs.rmSync(OUTSIDE_DIR, { recursive: true, force: true });
    fs.rmSync(ESCAPED_SHADERS_DIR, { recursive: true, force: true });

    const markerPath = path.join(SCRATCH_DIR, "pipeline_marker.txt");
    fs.rmSync(markerPath, { force: true });
    const markerScript = path.join(SCRATCH_DIR, "art", "three_forge", "marker.pipeline.mjs");
    fs.writeFileSync(
      markerScript,
      `import fs from "node:fs";\nfs.writeFileSync(${JSON.stringify(markerPath)}, "ran", "utf8");\n`,
      "utf8"
    );
    writeManifest({ ...originalManifest, pipelines: [{ id: "marker", script: "art/three_forge/marker.pipeline.mjs" }] });
    const skippedOut = await client.callTool("three_forge_bake", { project_path: SCRATCH_DIR, only: "marker" });
    assert.equal(skippedOut.ok, true, `bake with skipped pipeline failed: ${JSON.stringify(skippedOut)}`);
    assert.equal(fs.existsSync(markerPath), false, "Custom pipeline ran without allow_pipelines");
    const skippedEntry = skippedOut.outputs.find((o) => o.kind === "pipeline" && o.id === "marker");
    assert.ok(
      skippedEntry && skippedEntry.skipped === true && skippedEntry.status === "skipped",
      `Expected skipped pipeline report, got: ${JSON.stringify(skippedOut)}`
    );
    assert.ok(
      Array.isArray(skippedOut.skipped) && skippedOut.skipped.some((o) => o.id === "marker"),
      `Expected top-level skipped list, got: ${JSON.stringify(skippedOut)}`
    );
    console.log("PASS three_forge_bake skips custom pipelines by default");

    const enabledOut = await client.callTool("three_forge_bake", {
      project_path: SCRATCH_DIR,
      only: "marker",
      allow_pipelines: true,
    });
    assert.equal(enabledOut.ok, true, `bake with allow_pipelines failed: ${JSON.stringify(enabledOut)}`);
    assert.equal(fs.existsSync(markerPath), true, "Custom pipeline did not run with allow_pipelines=true");
    const enabledEntry = enabledOut.outputs.find((o) => o.kind === "pipeline" && o.id === "marker");
    assert.ok(enabledEntry && !enabledEntry.skipped && enabledEntry.code === 0, `Unexpected pipeline result: ${JSON.stringify(enabledOut)}`);
    console.log("PASS three_forge_bake runs custom pipeline with allow_pipelines=true");

    fs.mkdirSync(OUTSIDE_DIR, { recursive: true });
    const outsideScript = path.join(OUTSIDE_DIR, "outside_pipeline.mjs");
    const outsideMarker = path.join(OUTSIDE_DIR, "outside_marker.txt");
    fs.writeFileSync(
      outsideScript,
      `import fs from "node:fs";\nfs.writeFileSync(${JSON.stringify(outsideMarker)}, "ran", "utf8");\n`,
      "utf8"
    );
    fs.rmSync(outsideMarker, { force: true });
    writeManifest({ ...originalManifest, pipelines: [{ id: "outside", script: outsideScript }] });
    const outsidePipeRes = await client.request("tools/call", {
      name: "three_forge_bake",
      arguments: { project_path: SCRATCH_DIR, only: "outside", allow_pipelines: true },
    });
    assert.equal(outsidePipeRes.result?.isError, true, "Outside pipeline script must fail");
    assert.match(outsidePipeRes.result?.content?.[0]?.text || "", /inside project/i, "Outside pipeline error must mention project boundary");
    assert.equal(fs.existsSync(outsideMarker), false, "Outside pipeline script executed");
    console.log("PASS outside custom pipeline script rejected without running");

    const outsideTargetRes = await client.request("tools/call", {
      name: "three_forge_bake",
      arguments: { project_path: SCRATCH_DIR, target: path.join(OUTSIDE_DIR, "target_dir") },
    });
    assert.equal(outsideTargetRes.result?.isError, true, "Outside target must fail");
    assert.match(outsideTargetRes.result?.content?.[0]?.text || "", /inside project/i, "Outside target error must mention project boundary");

    const outsideRecipeRes = await client.request("tools/call", {
      name: "three_forge_bake",
      arguments: { project_path: SCRATCH_DIR, target: SCRATCH_DIR, recipe: path.join(OUTSIDE_DIR, "recipe.json") },
    });
    assert.equal(outsideRecipeRes.result?.isError, true, "Outside recipe must fail");
    assert.match(outsideRecipeRes.result?.content?.[0]?.text || "", /inside project/i, "Outside recipe error must mention project boundary");
    console.log("PASS outside target and recipe rejected");

    const escapeShader = path.join(SCRATCH_DIR, "art", "three_forge", "escape.shader.mjs");
    fs.writeFileSync(
      escapeShader,
      'export default { name: "escape", shaderType: "spatial", fragment: "ALBEDO = vec3(1.0);" };\n',
      "utf8"
    );
    writeManifest({
      ...originalManifest,
      outDir: "art/baked",
      shadersDir: "../mcp_selftest_escaped_shaders",
      pipelines: [],
    });
    const escapeRes = await client.request("tools/call", {
      name: "three_forge_bake",
      arguments: { project_path: SCRATCH_DIR, only: "escape" },
    });
    assert.equal(escapeRes.result?.isError, true, "Manifest shadersDir traversal must fail");
    assert.match(escapeRes.result?.content?.[0]?.text || "", /shadersDir|inside project/i, "shadersDir escape error must mention boundary");
    assert.equal(
      fs.existsSync(path.join(ESCAPED_SHADERS_DIR, "escape.gdshader")),
      false,
      "Shader was written outside project directory"
    );
    console.log("PASS manifest shadersDir outside project rejected");

    const hangPidFile = HANG_PID_FILE;
    const hangChildPidFile = `${hangPidFile}.child`;
    fs.rmSync(hangPidFile, { force: true });
    fs.rmSync(hangChildPidFile, { force: true });
    const hangTarget = path.join(SCRATCH_DIR, "art", "three_forge", "hang.pipeline.mjs");
    fs.copyFileSync(path.join(__dirname, "fixtures", "three_forge_hang_pipeline.mjs"), hangTarget);
    writeManifest({
      ...originalManifest,
      pipelines: [{ id: "hang", script: "art/three_forge/hang.pipeline.mjs", timeoutMs: 1200 }],
    });
    const hangRes = await client.request("tools/call", {
      name: "three_forge_bake",
      arguments: { project_path: SCRATCH_DIR, only: "hang", allow_pipelines: true },
    });
    assert.equal(hangRes.result?.isError, true, "Hanging pipeline must time out with an error");
    assert.match(hangRes.result?.content?.[0]?.text || "", /timed out/i, "Hanging pipeline error must mention timeout");
    assert.ok(fs.existsSync(hangPidFile), "Hang fixture did not write its PID");
    assert.ok(fs.existsSync(hangChildPidFile), "Hang fixture did not write its child PID");
    const hangPid = Number(fs.readFileSync(hangPidFile, "utf8").trim());
    const hangChildPid = Number(fs.readFileSync(hangChildPidFile, "utf8").trim());
    hangPids.push(hangPid, hangChildPid);
    assert.ok(Number.isInteger(hangPid) && hangPid > 0, `Invalid pipeline pid: ${hangPid}`);
    assert.ok(Number.isInteger(hangChildPid) && hangChildPid > 0, `Invalid pipeline child pid: ${hangChildPid}`);
    assert.equal(await waitForProcessExit(hangPid), true, `Pipeline process ${hangPid} still alive after timeout`);
    assert.equal(await waitForProcessExit(hangChildPid), true, `Pipeline child process ${hangChildPid} still alive after timeout`);
    console.log("PASS hanging pipeline timed out and process tree terminated");

    writeManifest(originalManifest);
    fs.rmSync(OUTSIDE_DIR, { recursive: true, force: true });
    fs.rmSync(ESCAPED_SHADERS_DIR, { recursive: true, force: true });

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
    for (const pid of hangPids) forceKillPid(pid);
    fs.rmSync(OUTSIDE_DIR, { recursive: true, force: true });
    fs.rmSync(ESCAPED_SHADERS_DIR, { recursive: true, force: true });
  }
}

main().catch((err) => {
  console.error("FAIL:", err);
  process.exit(1);
});
