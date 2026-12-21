// Headless Node GLB baker with FileReader shim, portable helper injection, and glTF validation.
import * as THREE from "three";
import { GLTFExporter } from "three/addons/exporters/GLTFExporter.js";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { createRig, makeColorHelpers, sampleClips } from "./rig.mjs";

export function installFileReaderShim() {
  if (typeof globalThis.FileReader === "function") return;
  globalThis.FileReader = class FileReader {
    async readAsArrayBuffer(blob) {
      try {
        this.result = await blob.arrayBuffer();
        if (typeof this.onloadend === "function") this.onloadend();
      } catch (err) {
        this.error = err;
        if (typeof this.onerror === "function") this.onerror(err);
        else throw err;
      }
    }
  };
}

export function buildRigHelpers(T = THREE) {
  const { fade, gradient, shade } = makeColorHelpers(T);
  return {
    createRig: (opts) => createRig(T, opts),
    sampleClips: (joints, rest, poseFn, durations, fps = 48) =>
      sampleClips(T, joints, rest, poseFn, durations, fps),
    fade,
    gradient,
    shade,
  };
}

export function validateGlb(buffer) {
  if (!buffer || buffer.byteLength < 20) {
    throw new Error(`GLB buffer too small (${buffer?.byteLength ?? 0} bytes)`);
  }
  const view = new DataView(buffer.buffer, buffer.byteOffset, buffer.byteLength);
  const magic = view.getUint32(0, true);
  const version = view.getUint32(4, true);
  const totalLen = view.getUint32(8, true);
  if (magic !== 0x46546c67) throw new Error(`Invalid glTF magic: 0x${magic.toString(16)}`);
  if (version !== 2) throw new Error(`Unsupported glTF version: ${version}`);
  if (totalLen !== buffer.byteLength) {
    throw new Error(`GLB length mismatch: header=${totalLen}, actual=${buffer.byteLength}`);
  }
  const jsonLen = view.getUint32(12, true);
  const jsonType = view.getUint32(16, true);
  if (jsonType !== 0x4e4f534a) throw new Error(`Expected JSON chunk (0x4E4F534A), got 0x${jsonType.toString(16)}`);
  const jsonSlice = buffer.subarray(20, 20 + jsonLen);
  const meta = JSON.parse(new TextDecoder().decode(jsonSlice));
  return {
    meshes: meta.meshes?.length ?? 0,
    materials: meta.materials?.length ?? 0,
    nodes: meta.nodes?.length ?? 0,
    animations: (meta.animations || []).map((a) => ({
      name: a.name || "Clip",
      channels: a.channels?.length ?? 0,
    })),
  };
}

async function resolveRecipe(modelPath, mod, options = {}) {
  let base = mod.defaultRecipe ? structuredClone(mod.defaultRecipe) : {};
  const stem = path.basename(modelPath).replace(/\.model\.mjs$/i, "");
  const modelDir = path.dirname(modelPath);
  const candidates = [];
  if (options.recipePath) {
    candidates.push(path.resolve(options.recipePath));
  } else {
    candidates.push(path.join(modelDir, "recipes", `${stem}.json`));
    candidates.push(path.join(modelDir, "recipes", "default.json"));
  }
  for (const candidate of candidates) {
    try {
      const raw = JSON.parse(await readFile(candidate, "utf8"));
      const data = raw?.settings && typeof raw.settings === "object" ? raw.settings : raw;
      base = { ...base, ...data };
      break;
    } catch (err) {
      if (err?.code === "ENOENT" && !options.recipePath) continue;
      throw new Error(`Failed loading recipe ${candidate}: ${err.message}`);
    }
  }
  return base;
}

export async function bakeModelModule(modelPath, outDir, options = {}) {
  installFileReaderShim();
  const absPath = path.resolve(modelPath);
  const url = `${pathToFileURL(absPath).href}?t=${Date.now()}`;
  const mod = await import(url);
  const buildFn = mod.build || mod.default;
  if (typeof buildFn !== "function") {
    throw new Error(`Model module ${modelPath} must export build(THREE, recipe, rigHelpers)`);
  }
  const stem = path.basename(absPath).replace(/\.model\.mjs$/i, "");
  const recipe = await resolveRecipe(absPath, mod, options);
  if (options.fps) recipe.fps = options.fps;
  const helpers = buildRigHelpers(THREE);
  const built = await buildFn(THREE, recipe, helpers);
  if (!built?.root || !built.root.isObject3D) {
    throw new Error(`build() in ${modelPath} must return { root: THREE.Object3D, clips?: AnimationClip[] }`);
  }
  const clips = Array.isArray(built.clips) ? built.clips : [];
  const rawBuffer = await new GLTFExporter().parseAsync(built.root, {
    binary: true,
    trs: true,
    animations: clips,
  });
  const bytes = new Uint8Array(rawBuffer);
  const summary = validateGlb(bytes);
  const name = built.name || mod.name || stem;
  await mkdir(outDir, { recursive: true });
  const outPath = path.join(outDir, `${name}.glb`);
  await writeFile(outPath, bytes);
  return {
    kind: "model",
    id: name,
    path: outPath,
    bytes: bytes.byteLength,
    ...summary,
  };
}
