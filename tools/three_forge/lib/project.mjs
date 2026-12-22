// Project discovery, manifest loading, and output scanning for Three.js Forge.
import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { readdir, readFile, stat } from "node:fs/promises";
import path from "node:path";

export const FORGE_ROOT = path.resolve(import.meta.dirname, "..");

export function isInsideProject(projectDir, targetPath) {
  const root = path.resolve(projectDir);
  const resolved = path.resolve(targetPath);
  const rel =
    process.platform === "win32"
      ? path.relative(root.toLowerCase(), resolved.toLowerCase())
      : path.relative(root, resolved);
  if (rel === "") return true;
  if (path.isAbsolute(rel)) return false;
  return rel !== ".." && !rel.startsWith(`..${path.sep}`);
}

export function assertInsideProject(projectDir, targetPath, label = "path") {
  if (typeof targetPath !== "string" || !targetPath.trim()) {
    throw new Error(`${label} must be a non-empty path inside project directory`);
  }
  const resolved = path.resolve(projectDir, targetPath);
  if (!isInsideProject(projectDir, resolved)) {
    throw new Error(`${label} must be inside project directory (${path.resolve(projectDir)}): ${resolved}`);
  }
  return resolved;
}

export function killProcessTree(child, log) {
  if (!child) return;
  const logLine = typeof log === "function" ? log : () => {};
  if (child.pid) {
    if (process.platform === "win32") {
      const res = spawnSync("taskkill", ["/PID", String(child.pid), "/T", "/F"], {
        stdio: "ignore",
        windowsHide: true,
      });
      if (!res.error && res.status === 0) return;
      if (res.error) logLine(`[process] taskkill failed for pid ${child.pid}: ${res.error.message}`);
    } else {
      try {
        process.kill(-child.pid, "SIGKILL");
        return;
      } catch (err) {
        logLine(`[process] process-group kill failed for pid ${child.pid}: ${err.message}`);
      }
    }
  }
  try {
    child.kill("SIGKILL");
  } catch (err) {
    logLine(`[process] kill failed${child.pid ? ` for pid ${child.pid}` : ""}: ${err.message}`);
  }
}

export async function getForgeInfo() {
  const pkgPath = path.join(FORGE_ROOT, "package.json");
  const pkg = JSON.parse(await readFile(pkgPath, "utf8"));
  const threePkgPath = path.join(FORGE_ROOT, "node_modules", "three", "package.json");
  let threeReady = false;
  let threeVersion = null;
  if (existsSync(threePkgPath)) {
    const threePkg = JSON.parse(await readFile(threePkgPath, "utf8"));
    threeReady = true;
    threeVersion = threePkg.version || null;
  }
  return {
    version: pkg.version || "0.1.0",
    threeReady,
    threeVersion,
    threePath: path.join(FORGE_ROOT, "node_modules", "three"),
  };
}

export async function resolveProjectAndTarget(input = ".") {
  const abs = path.resolve(input);
  let targetFile = null;
  let probe = abs;
  if (existsSync(abs)) {
    const st = await stat(abs);
    if (st.isFile()) {
      targetFile = abs;
      probe = path.dirname(abs);
    }
  }
  let dir = probe;
  for (let i = 0; i < 6; i++) {
    if (existsSync(path.join(dir, "project.godot"))) {
      return { projectDir: dir, targetFile };
    }
    const base = path.basename(dir);
    const parent = path.dirname(dir);
    if (base === "three_forge" && path.basename(parent) === "art") {
      return { projectDir: path.dirname(parent), targetFile };
    }
    if (parent === dir) break;
    dir = parent;
  }
  return { projectDir: probe, targetFile };
}

export async function loadManifest(projectDir) {
  const candidates = [
    path.join(projectDir, "art", "three_forge.json"),
    path.join(projectDir, "art", "three_forge", "three_forge.json"),
  ];
  const found = [];
  const merged = { version: 1, outDir: "art/baked", shadersDir: "shaders", fps: 48, pipelines: [] };
  const seenIds = new Set();

  for (const p of candidates) {
    if (!existsSync(p)) continue;
    const raw = JSON.parse(await readFile(p, "utf8"));
    found.push(p);
    if (raw.outDir && found.length === 1) merged.outDir = raw.outDir;
    if (raw.shadersDir && found.length === 1) merged.shadersDir = raw.shadersDir;
    if (raw.fps && found.length === 1) merged.fps = raw.fps;
    if (raw.timeoutMs && found.length === 1) merged.timeoutMs = raw.timeoutMs;
    if (Array.isArray(raw.pipelines)) {
      for (const pipe of raw.pipelines) {
        if (!pipe?.id || seenIds.has(pipe.id)) continue;
        seenIds.add(pipe.id);
        merged.pipelines.push(pipe);
      }
    }
  }
  return { manifestPath: found[0] || null, manifestPaths: found, manifest: merged };
}

async function walkFiles(dir, skipDirs = new Set(["node_modules", "baked", ".git"])) {
  if (!existsSync(dir)) return [];
  const entries = await readdir(dir, { withFileTypes: true });
  const files = [];
  for (const entry of entries) {
    if (entry.isDirectory()) {
      if (skipDirs.has(entry.name)) continue;
      files.push(...(await walkFiles(path.join(dir, entry.name), skipDirs)));
    } else if (entry.isFile()) {
      files.push(path.join(dir, entry.name));
    }
  }
  return files;
}

export async function discoverSources(projectDir) {
  const forgeDir = path.join(projectDir, "art", "three_forge");
  const all = await walkFiles(forgeDir);
  const models = [];
  const textures = [];
  const shaders = [];
  const motions = [];
  const recipes = [];

  for (const f of all) {
    const base = path.basename(f);
    if (/\.model\.mjs$/i.test(base)) models.push({ id: base.replace(/\.model\.mjs$/i, ""), path: f });
    else if (/\.tex\.mjs$/i.test(base)) textures.push({ id: base.replace(/\.tex\.mjs$/i, ""), path: f });
    else if (/\.shader\.mjs$/i.test(base)) shaders.push({ id: base.replace(/\.shader\.mjs$/i, ""), path: f });
    else if (/\.motion\.mjs$/i.test(base)) motions.push({ id: base.replace(/\.motion\.mjs$/i, ""), path: f });
    else if (/\.json$/i.test(base) && f.includes(`${path.sep}recipes${path.sep}`)) {
      recipes.push({ id: base.replace(/\.json$/i, ""), path: f });
    }
  }
  return { forgeDir, models, textures, shaders, motions, recipes };
}

export async function discoverBakedOutputs(projectDir, outDir) {
  const baked = [];
  for (const f of await walkFiles(outDir, new Set(["node_modules", ".git"]))) {
    if (/\.(glb|png)$/i.test(f) || /_motion\.json$/i.test(f)) {
      const st = await stat(f);
      baked.push({ path: f, rel: path.relative(projectDir, f).replace(/\\/g, "/"), bytes: st.size });
    }
  }
  const shadersDir = path.join(projectDir, "shaders");
  for (const f of await walkFiles(shadersDir, new Set(["node_modules", ".git"]))) {
    if (/\.gdshader$/i.test(f)) {
      const st = await stat(f);
      baked.push({ path: f, rel: path.relative(projectDir, f).replace(/\\/g, "/"), bytes: st.size });
    }
  }
  return baked;
}
