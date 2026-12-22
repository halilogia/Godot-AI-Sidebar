// Lightweight node:http preview server for Three.js Forge Studio.
import { createServer } from "node:http";
import { existsSync } from "node:fs";
import { readFile, stat } from "node:fs/promises";
import path from "node:path";
import { assertInsideProject, discoverBakedOutputs, discoverSources, FORGE_ROOT, getForgeInfo, loadManifest } from "./project.mjs";

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".png": "image/png",
  ".glb": "model/gltf-binary",
  ".gdshader": "text/plain; charset=utf-8",
  ".svg": "image/svg+xml",
};

function safeJoin(rootDir, relPath) {
  const clean = decodeURIComponent(relPath.split("?")[0]).replace(/^\/+/, "");
  const resolved = path.resolve(rootDir, clean);
  const rootResolved = path.resolve(rootDir);
  if (resolved !== rootResolved && !resolved.startsWith(rootResolved + path.sep)) {
    return null;
  }
  return resolved;
}

async function serveFile(res, filePath) {
  if (!filePath || !existsSync(filePath)) {
    res.writeHead(404, { "Content-Type": "application/json" });
    res.end(JSON.stringify({ ok: false, error: "Not found" }));
    return;
  }
  const st = await stat(filePath);
  if (!st.isFile()) {
    res.writeHead(404, { "Content-Type": "application/json" });
    res.end(JSON.stringify({ ok: false, error: "Not a file" }));
    return;
  }
  const ext = path.extname(filePath).toLowerCase();
  const data = await readFile(filePath);
  res.writeHead(200, {
    "Content-Type": MIME[ext] || "application/octet-stream",
    "Cache-Control": "no-store",
  });
  res.end(data);
}

async function buildManifest(projectDir) {
  const info = await getForgeInfo();
  const { manifest, manifestPath } = await loadManifest(projectDir);
  const sources = await discoverSources(projectDir);
  const outDir = assertInsideProject(projectDir, manifest.outDir || "art/three_forge/baked", "Manifest outDir");
  const baked = await discoverBakedOutputs(projectDir, outDir);
  const toProjectUrl = (abs) =>
    `/project/${path.relative(sources.forgeDir, abs).replace(/\\/g, "/")}`;

  const recipeMap = new Map();
  for (const r of sources.recipes) {
    try {
      recipeMap.set(r.id, JSON.parse(await readFile(r.path, "utf8")));
    } catch (err) {
      console.error(`[preview] Failed reading recipe ${r.path}: ${err.message}`);
    }
  }

  return {
    ok: true,
    project: projectDir,
    projectName: path.basename(projectDir),
    forgeVersion: info.version,
    manifestPath,
    models: sources.models.map((m) => ({
      id: m.id,
      url: toProjectUrl(m.path),
      recipe: recipeMap.get(m.id) || recipeMap.get("default") || {},
    })),
    textures: sources.textures.map((t) => ({
      id: t.id,
      url: toProjectUrl(t.path),
      maps: baked
        .filter((b) => b.path.endsWith(".png") && path.basename(b.path).startsWith(`${t.id}_`))
        .map((b) => ({
          name: path.basename(b.path, ".png").slice(t.id.length + 1),
          url: b.path.startsWith(outDir)
            ? `/baked/${path.relative(outDir, b.path).replace(/\\/g, "/")}`
            : toProjectUrl(b.path),
        })),
    })),
    shaders: sources.shaders.map((s) => ({
      id: s.id,
      url: toProjectUrl(s.path),
    })),
    recipes: sources.recipes.map((r) => ({ id: r.id, url: toProjectUrl(r.path) })),
    baked: baked.map((b) => ({ rel: b.rel, bytes: b.bytes })),
  };
}

export async function startPreviewServer({ projectDir, port = 4173, host = "127.0.0.1" }) {
  const studioDir = path.join(FORGE_ROOT, "studio");
  const forgeLibDir = path.join(FORGE_ROOT, "lib");
  const threeDir = path.join(FORGE_ROOT, "node_modules", "three");
  const projectForgeDir = path.join(projectDir, "art", "three_forge");
  const { manifest } = await loadManifest(projectDir);
  const bakedDir = assertInsideProject(projectDir, manifest.outDir || "art/three_forge/baked", "Manifest outDir");

  const server = createServer(async (req, res) => {
    try {
      const reqPath = (req.url || "/").split("?")[0];
      if (reqPath === "/" || reqPath === "/index.html") {
        await serveFile(res, path.join(studioDir, "index.html"));
      } else if (reqPath === "/api/health") {
        res.writeHead(200, { "Content-Type": "application/json" });
        res.end(JSON.stringify({ ok: true, project: projectDir }));
      } else if (reqPath === "/api/manifest") {
        const body = await buildManifest(projectDir);
        res.writeHead(200, { "Content-Type": "application/json", "Cache-Control": "no-store" });
        res.end(JSON.stringify(body));
      } else if (reqPath.startsWith("/studio/")) {
        await serveFile(res, safeJoin(studioDir, reqPath.slice("/studio/".length)));
      } else if (reqPath.startsWith("/forge/")) {
        await serveFile(res, safeJoin(forgeLibDir, reqPath.slice("/forge/".length)));
      } else if (reqPath.startsWith("/three/")) {
        await serveFile(res, safeJoin(threeDir, reqPath.slice("/three/".length)));
      } else if (reqPath.startsWith("/project/")) {
        await serveFile(res, safeJoin(projectForgeDir, reqPath.slice("/project/".length)));
      } else if (reqPath.startsWith("/baked/")) {
        await serveFile(res, safeJoin(bakedDir, reqPath.slice("/baked/".length)));
      } else {
        res.writeHead(404, { "Content-Type": "application/json" });
        res.end(JSON.stringify({ ok: false, error: `Unknown route: ${reqPath}` }));
      }
    } catch (err) {
      console.error(`[preview] Request error for ${req.url}: ${err.message}`);
      res.writeHead(500, { "Content-Type": "application/json" });
      res.end(JSON.stringify({ ok: false, error: err.message }));
    }
  });

  await new Promise((resolve, reject) => {
    server.once("error", reject);
    server.listen(port, host, () => resolve());
  });
  const addr = server.address();
  const actualPort = typeof addr === "object" && addr ? addr.port : port;
  const url = `http://${host}:${actualPort}`;
  return {
    server,
    port: actualPort,
    url,
    close: () => new Promise((resolve, reject) => server.close((err) => (err ? reject(err) : resolve()))),
  };
}
