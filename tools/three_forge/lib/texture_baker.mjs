// Procedural texture helpers and PNG map baker for *.tex.mjs modules.
import { mkdir, writeFile } from "node:fs/promises";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { encodePng } from "./png.mjs";

export const clamp = (v, lo = 0, hi = 1) => (v < lo ? lo : v > hi ? hi : v);
export const lerp = (a, b, t) => a + (b - a) * t;
export const smoothstep = (e0, e1, x) => {
  const t = clamp((x - e0) / (e1 - e0 || 1), 0, 1);
  return t * t * (3 - 2 * t);
};

export function hexToRgb(hex) {
  if (Array.isArray(hex)) return hex;
  const clean = String(hex).replace(/^#/, "");
  const num = parseInt(clean.length === 3 ? clean.replace(/(.)/g, "$1$1") : clean, 16);
  return [(num >> 16) & 255, (num >> 8) & 255, num & 255];
}

export function mixColor(a, b, t) {
  const ca = hexToRgb(a);
  const cb = hexToRgb(b);
  const k = clamp(t, 0, 1);
  return [Math.round(lerp(ca[0], cb[0], k)), Math.round(lerp(ca[1], cb[1], k)), Math.round(lerp(ca[2], cb[2], k))];
}

export function hash2(ix, iy, seed = 1337) {
  let h = (Math.imul(ix, 374761393) + Math.imul(iy, 668265263) + Math.imul(seed, 1442695041)) | 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967295;
}

function wrapCoord(i, period) {
  return period > 0 ? ((i % period) + period) % period : i;
}

export function valueNoise(x, y, seed = 1337, period = 0) {
  const xi = Math.floor(x);
  const yi = Math.floor(y);
  const xf = x - xi;
  const yf = y - yi;
  const u = xf * xf * (3 - 2 * xf);
  const v = yf * yf * (3 - 2 * yf);
  const x0 = wrapCoord(xi, period);
  const x1 = wrapCoord(xi + 1, period);
  const y0 = wrapCoord(yi, period);
  const y1 = wrapCoord(yi + 1, period);
  const a = lerp(hash2(x0, y0, seed), hash2(x1, y0, seed), u);
  const b = lerp(hash2(x0, y1, seed), hash2(x1, y1, seed), u);
  return lerp(a, b, v);
}

export function fbm(x, y, { octaves = 4, lacunarity = 2, gain = 0.5, seed = 1337, period = 0 } = {}) {
  let sum = 0;
  let amp = 0.5;
  let freq = 1;
  let norm = 0;
  for (let i = 0; i < octaves; i++) {
    sum += amp * valueNoise(x * freq, y * freq, seed + i * 97, period > 0 ? Math.round(period * freq) : 0);
    norm += amp;
    amp *= gain;
    freq *= lacunarity;
  }
  return norm > 0 ? sum / norm : 0;
}

export function voronoi(x, y, { seed = 42, period = 0 } = {}) {
  const xi = Math.floor(x);
  const yi = Math.floor(y);
  let f1 = 999;
  let f2 = 999;
  for (let dy = -1; dy <= 1; dy++) {
    for (let dx = -1; dx <= 1; dx++) {
      const cx = wrapCoord(xi + dx, period);
      const cy = wrapCoord(yi + dy, period);
      const px = xi + dx + hash2(cx, cy, seed);
      const py = yi + dy + hash2(cx, cy, seed + 7919);
      const d = Math.hypot(px - x, py - y);
      if (d < f1) {
        f2 = f1;
        f1 = d;
      } else if (d < f2) {
        f2 = d;
      }
    }
  }
  return { f1, f2, edge: f2 - f1 };
}

function sampleGrid(grid, x, y, w, h, tileable) {
  const sx = tileable ? ((x % w) + w) % w : clamp(x, 0, w - 1);
  const sy = tileable ? ((y % h) + h) % h : clamp(y, 0, h - 1);
  return grid[sy * w + sx];
}

export function normalFromHeight(heightMap, width, height, strength = 2.0, tileable = true) {
  const rgba = new Uint8Array(width * height * 4);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const l = sampleGrid(heightMap, x - 1, y, width, height, tileable);
      const r = sampleGrid(heightMap, x + 1, y, width, height, tileable);
      const u = sampleGrid(heightMap, x, y - 1, width, height, tileable);
      const d = sampleGrid(heightMap, x, y + 1, width, height, tileable);
      const nx = (l - r) * strength;
      const ny = (u - d) * strength;
      const nz = 1.0;
      const invLen = 1 / Math.hypot(nx, ny, nz);
      const idx = (y * width + x) * 4;
      rgba[idx] = Math.round((nx * invLen * 0.5 + 0.5) * 255);
      rgba[idx + 1] = Math.round((ny * invLen * 0.5 + 0.5) * 255);
      rgba[idx + 2] = Math.round((nz * invLen * 0.5 + 0.5) * 255);
      rgba[idx + 3] = 255;
    }
  }
  return rgba;
}

export function aoFromHeight(heightMap, width, height, radius = 3, strength = 1.1, tileable = true) {
  const rgba = new Uint8Array(width * height * 4);
  const dirs = [[-1, 0], [1, 0], [0, -1], [0, 1], [-1, -1], [1, -1], [-1, 1], [1, 1]];
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const center = heightMap[y * width + x];
      let occ = 0;
      for (const [dx, dy] of dirs) {
        const s = sampleGrid(heightMap, x + dx * radius, y + dy * radius, width, height, tileable);
        occ += Math.max(0, s - center);
      }
      const v = Math.round(clamp(1 - (occ / dirs.length) * strength * 2.5, 0.15, 1) * 255);
      const idx = (y * width + x) * 4;
      rgba[idx] = rgba[idx + 1] = rgba[idx + 2] = v;
      rgba[idx + 3] = 255;
    }
  }
  return rgba;
}

export function roughnessFromHeight(heightMap, width, height, minR = 0.35, maxR = 0.9, invert = false) {
  const rgba = new Uint8Array(width * height * 4);
  for (let i = 0; i < width * height; i++) {
    const t = invert ? 1 - heightMap[i] : heightMap[i];
    const v = Math.round(clamp(lerp(minR, maxR, t), 0, 1) * 255);
    const idx = i * 4;
    rgba[idx] = rgba[idx + 1] = rgba[idx + 2] = v;
    rgba[idx + 3] = 255;
  }
  return rgba;
}

export function albedoFromHeight(heightMap, width, height, stops, detailFn = null) {
  const sorted = [...stops].sort((a, b) => a[0] - b[0]);
  const rgba = new Uint8Array(width * height * 4);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const i = y * width + x;
      const h = clamp(heightMap[i], 0, 1);
      let rgb = hexToRgb(sorted[sorted.length - 1][1]);
      for (let s = 0; s < sorted.length - 1; s++) {
        const [t0, c0] = sorted[s];
        const [t1, c1] = sorted[s + 1];
        if (h >= t0 && h <= t1) {
          rgb = mixColor(c0, c1, (h - t0) / (t1 - t0 || 1));
          break;
        }
      }
      if (detailFn) rgb = detailFn(x, y, h, rgb) || rgb;
      const idx = i * 4;
      rgba[idx] = clamp(Math.round(rgb[0]), 0, 255);
      rgba[idx + 1] = clamp(Math.round(rgb[1]), 0, 255);
      rgba[idx + 2] = clamp(Math.round(rgb[2]), 0, 255);
      rgba[idx + 3] = 255;
    }
  }
  return rgba;
}

export function pathMask(width, height, points, radius = 0.08, softness = 0.04) {
  const mask = new Float32Array(width * height);
  for (let y = 0; y < height; y++) {
    const py = y / height;
    for (let x = 0; x < width; x++) {
      const px = x / width;
      let minDist = 999;
      for (let i = 0; i < points.length - 1; i++) {
        const [ax, ay] = points[i];
        const [bx, by] = points[i + 1];
        const dx = bx - ax;
        const dy = by - ay;
        const len2 = dx * dx + dy * dy || 1;
        const t = clamp(((px - ax) * dx + (py - ay) * dy) / len2, 0, 1);
        minDist = Math.min(minDist, Math.hypot(px - (ax + t * dx), py - (ay + t * dy)));
      }
      mask[y * width + x] = 1 - smoothstep(radius, radius + softness, minDist);
    }
  }
  return mask;
}

export function heightToRgba(heightMap, width, height) {
  const rgba = new Uint8Array(width * height * 4);
  for (let i = 0; i < width * height; i++) {
    const v = Math.round(clamp(heightMap[i], 0, 1) * 255);
    const idx = i * 4;
    rgba[idx] = rgba[idx + 1] = rgba[idx + 2] = v;
    rgba[idx + 3] = 255;
  }
  return rgba;
}

export function createCanvas(width, height) {
  const data = new Uint8Array(width * height * 4);
  return {
    width,
    height,
    data,
    setPixel(x, y, r, g, b, a = 255) {
      if (x < 0 || y < 0 || x >= width || y >= height) return;
      const idx = (y * width + x) * 4;
      data[idx] = r;
      data[idx + 1] = g;
      data[idx + 2] = b;
      data[idx + 3] = a;
    },
  };
}

export function buildTextureHelpers(width = 512, height = 512) {
  return {
    width, height, clamp, lerp, smoothstep, hexToRgb, mixColor, hash2, valueNoise, fbm, voronoi,
    normalFromHeight, aoFromHeight, roughnessFromHeight, albedoFromHeight, pathMask, heightToRgba, createCanvas,
  };
}

export async function bakeTextureModule(modPath, outDir, options = {}) {
  const url = `${pathToFileURL(path.resolve(modPath)).href}?t=${Date.now()}`;
  const mod = await import(url);
  const fn = mod.bakeTextures || mod.default;
  if (typeof fn !== "function") {
    throw new Error(`Texture module ${modPath} must export bakeTextures(helpers)`);
  }
  const stem = path.basename(modPath).replace(/\.tex\.mjs$/i, "");
  const name = mod.name || stem;
  const width = options.width || mod.size || 512;
  const height = options.height || mod.size || 512;
  const result = await fn(buildTextureHelpers(width, height));
  const rawMaps = result?.maps && typeof result.maps === "object" ? result.maps : result;
  if (!rawMaps || typeof rawMaps !== "object") {
    throw new Error(`bakeTextures() in ${modPath} returned invalid map dictionary`);
  }
  await mkdir(outDir, { recursive: true });
  const outputs = [];
  for (const [mapName, entry] of Object.entries(rawMaps)) {
    if (!entry) continue;
    const rgba = entry instanceof Uint8Array || Buffer.isBuffer(entry) ? entry : entry.data;
    const mw = entry.width || width;
    const mh = entry.height || height;
    if (!rgba) continue;
    const png = encodePng(mw, mh, rgba);
    const outPath = path.join(outDir, `${name}_${mapName}.png`);
    await writeFile(outPath, png);
    outputs.push({ kind: "texture", id: name, map: mapName, path: outPath, width: mw, height: mh, bytes: png.byteLength });
  }
  return outputs;
}
