// Bake pipeline orchestration for models, textures, shaders, motions, and custom scripts.
import * as THREE from "three";
import { spawn } from "node:child_process";
import { mkdir, writeFile } from "node:fs/promises";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { bakeModelModule, buildRigHelpers } from "./glb_baker.mjs";
import { bakeShaderModule } from "./shader_baker.mjs";
import { bakeTextureModule } from "./texture_baker.mjs";
import { discoverSources, loadManifest } from "./project.mjs";

async function bakeMotionModule(modPath, outDir, fps = 48) {
  const url = `${pathToFileURL(path.resolve(modPath)).href}?t=${Date.now()}`;
  const mod = await import(url);
  const fn = mod.bakeMotion || mod.default;
  if (typeof fn !== "function") {
    throw new Error(`Motion module ${modPath} must export bakeMotion(THREE, helpers)`);
  }
  const stem = path.basename(modPath).replace(/\.motion\.mjs$/i, "");
  const name = mod.name || stem;
  const payload = await fn(THREE, { ...buildRigHelpers(THREE), fps });
  await mkdir(outDir, { recursive: true });
  const outPath = path.join(outDir, `${name}_motion.json`);
  const text = JSON.stringify(payload, null, 0) + "\n";
  await writeFile(outPath, text, "utf8");
  return { kind: "motion", id: name, path: outPath, bytes: Buffer.byteLength(text, "utf8") };
}

function runCustomPipeline(pipe, projectDir, log) {
  return new Promise((resolve, reject) => {
    const scriptPath = path.isAbsolute(pipe.script) ? pipe.script : path.resolve(projectDir, pipe.script);
    const cwd = pipe.cwd
      ? path.isAbsolute(pipe.cwd)
        ? pipe.cwd
        : path.resolve(projectDir, pipe.cwd)
      : path.dirname(scriptPath);
    log(`[pipeline:${pipe.id}] node ${scriptPath}`);
    const child = spawn(process.execPath, [scriptPath], { cwd, stdio: ["ignore", "pipe", "pipe"] });
    let stdout = "";
    let stderr = "";
    child.stdout.on("data", (d) => { stdout += d.toString(); });
    child.stderr.on("data", (d) => { stderr += d.toString(); });
    child.on("error", (err) => reject(new Error(`Pipeline ${pipe.id} spawn failed: ${err.message}`)));
    child.on("close", (code) => {
      if (stdout.trim()) log(`[pipeline:${pipe.id}] ${stdout.trim()}`);
      if (stderr.trim()) log(`[pipeline:${pipe.id}:err] ${stderr.trim()}`);
      if (code !== 0) {
        reject(new Error(`Pipeline ${pipe.id} exited with code ${code}: ${stderr.trim() || stdout.trim()}`));
        return;
      }
      resolve({ kind: "pipeline", id: pipe.id, script: scriptPath, code });
    });
  });
}

function matchesFilter(id, filePath, only, targetFile) {
  if (targetFile && path.resolve(filePath) !== path.resolve(targetFile)) return false;
  if (only && id !== only) return false;
  return true;
}

export async function runBake(projectDir, opts = {}) {
  const { manifest } = await loadManifest(projectDir);
  const sources = await discoverSources(projectDir);
  const outDir = opts.out ? path.resolve(opts.out) : path.resolve(projectDir, manifest.outDir || "art/three_forge/baked");
  const shadersDir = path.resolve(projectDir, manifest.shadersDir || "shaders");
  const fps = Number(opts.fps) || manifest.fps || 48;
  const log = opts.log || ((msg) => console.error(msg));

  const outputs = [];
  const errors = [];

  for (const m of sources.models) {
    if (!matchesFilter(m.id, m.path, opts.only, opts.targetFile)) continue;
    try {
      const res = await bakeModelModule(m.path, outDir, { recipePath: opts.recipe, fps });
      outputs.push(res);
      log(`[model] ${m.id} -> ${res.path} (${res.bytes} bytes, ${res.meshes} meshes, ${res.animations.length} clips)`);
    } catch (err) {
      errors.push({ kind: "model", id: m.id, message: err.message });
      log(`[error:model] ${m.id}: ${err.message}`);
    }
  }

  for (const t of sources.textures) {
    if (!matchesFilter(t.id, t.path, opts.only, opts.targetFile)) continue;
    try {
      const resList = await bakeTextureModule(t.path, outDir, opts);
      for (const res of resList) {
        outputs.push(res);
        log(`[tex] ${t.id}_${res.map} -> ${res.path} (${res.width}x${res.height})`);
      }
    } catch (err) {
      errors.push({ kind: "texture", id: t.id, message: err.message });
      log(`[error:tex] ${t.id}: ${err.message}`);
    }
  }

  for (const s of sources.shaders) {
    if (!matchesFilter(s.id, s.path, opts.only, opts.targetFile)) continue;
    try {
      const res = await bakeShaderModule(s.path, shadersDir);
      outputs.push(res);
      log(`[shader] ${s.id} -> ${res.path} (${res.bytes} bytes)`);
    } catch (err) {
      errors.push({ kind: "shader", id: s.id, message: err.message });
      log(`[error:shader] ${s.id}: ${err.message}`);
    }
  }

  for (const mo of sources.motions) {
    if (!matchesFilter(mo.id, mo.path, opts.only, opts.targetFile)) continue;
    try {
      const res = await bakeMotionModule(mo.path, outDir, fps);
      outputs.push(res);
      log(`[motion] ${mo.id} -> ${res.path} (${res.bytes} bytes)`);
    } catch (err) {
      errors.push({ kind: "motion", id: mo.id, message: err.message });
      log(`[error:motion] ${mo.id}: ${err.message}`);
    }
  }

  if (!opts.targetFile) {
    for (const pipe of manifest.pipelines || []) {
      if (opts.only && pipe.id !== opts.only) continue;
      try {
        const res = await runCustomPipeline(pipe, projectDir, log);
        outputs.push(res);
      } catch (err) {
        errors.push({ kind: "pipeline", id: pipe.id, message: err.message });
        log(`[error:pipeline] ${pipe.id}: ${err.message}`);
      }
    }
  }

  return { ok: errors.length === 0, project: projectDir, outDir, shadersDir, outputs, errors };
}
