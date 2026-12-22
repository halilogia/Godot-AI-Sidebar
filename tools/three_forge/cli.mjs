#!/usr/bin/env node
// Three.js Forge CLI: init, bake, watch, preview, status.
import { existsSync, watch } from "node:fs";
import { copyFile, mkdir, writeFile } from "node:fs/promises";
import path from "node:path";
import { runBake } from "./lib/pipeline.mjs";
import { startPreviewServer } from "./lib/preview_server.mjs";
import {
  assertInsideProject,
  discoverBakedOutputs,
  discoverSources,
  FORGE_ROOT,
  getForgeInfo,
  loadManifest,
  resolveProjectAndTarget,
} from "./lib/project.mjs";

function parseArgs(argv) {
  const positionals = [];
  const flags = {};
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (!a.startsWith("--")) {
      positionals.push(a);
      continue;
    }
    const key = a.slice(2);
    const next = argv[i + 1];
    if (key === "force" || key === "json" || key === "allow-pipelines") {
      flags[key] = true;
    } else if (next !== undefined && !next.startsWith("--")) {
      flags[key] = next;
      i++;
    } else {
      flags[key] = true;
    }
  }
  return { command: positionals[0] || "help", target: positionals[1], flags };
}

async function cmdInit(targetDir, flags) {
  const projectDir = path.resolve(targetDir || ".");
  const forgeDir = path.join(projectDir, "art", "three_forge");
  const templatesDir = path.join(FORGE_ROOT, "templates");
  await mkdir(path.join(forgeDir, "recipes"), { recursive: true });

  const mappings = [
    ["starter_hero.model.mjs", path.join(forgeDir, "starter_hero.model.mjs")],
    ["starter_prop.model.mjs", path.join(forgeDir, "starter_prop.model.mjs")],
    ["starter_vfx.shader.mjs", path.join(forgeDir, "starter_vfx.shader.mjs")],
    ["starter_ground.tex.mjs", path.join(forgeDir, "starter_ground.tex.mjs")],
    ["default.recipe.json", path.join(forgeDir, "recipes", "default.json")],
    ["three_forge.json", path.join(forgeDir, "three_forge.json")],
    ["three_forge_import.gd", path.join(projectDir, "art", "three_forge_import.gd")],
  ];

  const created = [];
  const skipped = [];
  const gdignorePath = path.join(forgeDir, ".gdignore");
  if (!existsSync(gdignorePath) || flags.force) {
    await writeFile(gdignorePath, "# Ignore procedural Three.js source scripts in Godot.\n", "utf8");
    created.push(gdignorePath);
  } else {
    skipped.push(gdignorePath);
  }

  for (const [srcName, dstPath] of mappings) {
    if (existsSync(dstPath) && !flags.force) {
      skipped.push(dstPath);
      continue;
    }
    await copyFile(path.join(templatesDir, srcName), dstPath);
    created.push(dstPath);
  }

  const out = { ok: true, project: projectDir, created, skipped };
  if (flags.json) {
    process.stdout.write(JSON.stringify(out, null, 2) + "\n");
  } else {
    console.log(`Initialized Three.js Forge in ${forgeDir} (created=${created.length}, skipped=${skipped.length})`);
  }
}

async function cmdBake(target, flags) {
  const { projectDir, targetFile } = await resolveProjectAndTarget(target || ".");
  const log = flags.json ? (msg) => process.stderr.write(msg + "\n") : (msg) => console.log(msg);
  const res = await runBake(projectDir, {
    only: flags.only,
    recipe: flags.recipe,
    out: flags.out,
    fps: flags.fps ? Number(flags.fps) : undefined,
    targetFile,
    allowPipelines: flags["allow-pipelines"] === true,
    log,
  });
  const payload = { ok: res.ok, project: res.project, outputs: res.outputs, skipped: res.skipped, errors: res.errors };
  if (flags.json) {
    process.stdout.write(JSON.stringify(payload, null, 2) + "\n");
  } else {
    console.log(`Bake ${res.ok ? "succeeded" : "failed"}: ${res.outputs.length} output(s), ${res.errors.length} error(s).`);
  }
  if (!res.ok) process.exitCode = 1;
}

async function cmdStatus(targetDir, flags) {
  const { projectDir } = await resolveProjectAndTarget(targetDir || ".");
  const info = await getForgeInfo();
  const { manifestPath, manifest } = await loadManifest(projectDir);
  const sources = await discoverSources(projectDir);
  const outDir = assertInsideProject(projectDir, manifest.outDir || "art/three_forge/baked", "Manifest outDir");
  const baked = await discoverBakedOutputs(projectDir, outDir);

  const payload = {
    ok: true,
    project: projectDir,
    forgeVersion: info.version,
    threeReady: info.threeReady,
    threeVersion: info.threeVersion,
    manifestPath,
    pipelines: (manifest.pipelines || []).map((p) => ({ id: p.id, script: p.script })),
    sources: {
      models: sources.models.map((m) => m.id),
      textures: sources.textures.map((t) => t.id),
      shaders: sources.shaders.map((s) => s.id),
      motions: sources.motions.map((m) => m.id),
      recipes: sources.recipes.map((r) => r.id),
    },
    bakedCount: baked.length,
    baked,
  };
  if (flags.json) {
    process.stdout.write(JSON.stringify(payload, null, 2) + "\n");
  } else {
    console.log(`Three.js Forge v${info.version} (three ${info.threeVersion || "missing"})`);
    console.log(`Project: ${projectDir}`);
    console.log(`Sources: ${sources.models.length} models, ${sources.textures.length} textures, ${sources.shaders.length} shaders`);
    console.log(`Baked outputs: ${baked.length}`);
  }
}

async function cmdWatch(target, flags) {
  const { projectDir } = await resolveProjectAndTarget(target || ".");
  const forgeDir = path.join(projectDir, "art", "three_forge");
  if (!existsSync(forgeDir)) {
    throw new Error(`Forge directory not found: ${forgeDir}. Run 'init' first.`);
  }
  const debounceMs = Number(flags.debounce) || 250;
  let timer = null;
  let pendingTarget = null;
  console.log(`Watching ${forgeDir} (debounce ${debounceMs}ms)...`);

  const watcher = watch(forgeDir, { recursive: true }, (_event, filename) => {
    if (!filename) return;
    const norm = filename.replace(/\\/g, "/");
    if (norm.startsWith("baked/") || !/\.(mjs|js|json)$/i.test(norm)) return;
    const stem = path.basename(filename).replace(/\.(model|tex|shader|motion)\.mjs$/i, "");
    pendingTarget = /\.(model|tex|shader|motion)\.mjs$/i.test(filename) ? stem : null;
    if (timer) clearTimeout(timer);
    timer = setTimeout(async () => {
      try {
        console.log(`[watch] Change detected in ${norm}, baking...`);
        await runBake(projectDir, { only: pendingTarget || undefined, out: flags.out });
      } catch (err) {
        console.error(`[watch] Bake error: ${err.message}`);
      }
    }, debounceMs);
  });

  process.on("SIGINT", () => {
    watcher.close();
    process.exit(0);
  });
}

async function cmdPreview(target, flags) {
  const { projectDir } = await resolveProjectAndTarget(target || ".");
  const port = Number(flags.port) || 4173;
  const srv = await startPreviewServer({ projectDir, port });
  console.log(`Three.js Forge Studio running at ${srv.url} (project: ${projectDir})`);
  const shutdown = async () => {
    await srv.close();
    process.exit(0);
  };
  process.on("SIGINT", shutdown);
  process.on("SIGTERM", shutdown);
}

function printHelp() {
  console.log(`Three.js Forge CLI
Usage:
  cli.mjs init <project_dir> [--force] [--json]
  cli.mjs bake <project_or_target> [--only <id>] [--recipe <path>] [--out <dir>] [--fps 48] [--allow-pipelines] [--json]
  cli.mjs watch <project_or_target> [--out <dir>] [--debounce 250]
  cli.mjs preview <project_or_target> [--port 4173]
  cli.mjs status <project_dir> [--json]`);
}

const { command, target, flags } = parseArgs(process.argv.slice(2));
try {
  if (command === "init") await cmdInit(target, flags);
  else if (command === "bake") await cmdBake(target, flags);
  else if (command === "watch") await cmdWatch(target, flags);
  else if (command === "preview") await cmdPreview(target, flags);
  else if (command === "status") await cmdStatus(target, flags);
  else printHelp();
} catch (err) {
  if (flags.json) {
    process.stdout.write(JSON.stringify({ ok: false, error: err.message }) + "\n");
  } else {
    console.error(`Error: ${err.message}`);
  }
  process.exit(1);
}
