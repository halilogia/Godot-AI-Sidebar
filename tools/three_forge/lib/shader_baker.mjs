// Shader compiler for *.shader.mjs -> Godot 4 .gdshader + Three.js preview wrapper.
import { mkdir, writeFile } from "node:fs/promises";
import path from "node:path";
import { pathToFileURL } from "node:url";
export { buildPreviewShader } from "./shader_preview.mjs";

function formatDefault(type, val) {
  if (val === undefined || val === null) return "";
  if (Array.isArray(val)) return ` = ${type}(${val.map((n) => Number(n).toFixed(4)).join(", ")})`;
  if (typeof val === "boolean") return ` = ${val ? "true" : "false"}`;
  if (typeof val === "number") return ` = ${type === "int" ? Math.round(val) : Number(val).toFixed(4)}`;
  return ` = ${val}`;
}

function formatUniformsGd(uniforms = {}) {
  const lines = [];
  for (const [uName, raw] of Object.entries(uniforms)) {
    const spec = typeof raw === "string" ? { type: raw } : raw || {};
    const type = spec.type || "float";
    const hint = spec.hint ? `: ${spec.hint}` : "";
    const def = formatDefault(type, spec.default);
    lines.push(`uniform ${type} ${uName}${hint}${def};`);
  }
  return lines.join("\n");
}

function ensureFragmentFunction(body, shaderType, linearAlbedo) {
  const trimmed = (body || "").trim();
  const hasFn = /\bvoid\s+fragment\s*\(/.test(trimmed);
  let code = hasFn ? trimmed : `void fragment() {\n${trimmed}\n}`;
  if (shaderType === "spatial" && !linearAlbedo && !code.includes("OUTPUT_IS_SRGB")) {
    const lastBrace = code.lastIndexOf("}");
    if (lastBrace !== -1) {
      const conv = "\n  if (!OUTPUT_IS_SRGB) { ALBEDO = pow(max(ALBEDO, vec3(0.0)), vec3(2.2)); }\n";
      code = code.slice(0, lastBrace) + conv + code.slice(lastBrace);
    }
  }
  return code;
}

function ensureVertexFunction(body) {
  const trimmed = (body || "").trim();
  if (!trimmed) return "";
  return /\bvoid\s+vertex\s*\(/.test(trimmed) ? trimmed : `void vertex() {\n${trimmed}\n}`;
}

export function compileGdShader(spec, sourceLabel = "three_forge") {
  const shaderType = spec.shaderType || "spatial";
  const modes = Array.isArray(spec.renderMode)
    ? spec.renderMode.join(", ")
    : typeof spec.renderMode === "string"
      ? spec.renderMode
      : "";
  const parts = [
    `// Generated from ${sourceLabel} by Three.js Forge.`,
    `shader_type ${shaderType};`,
  ];
  if (modes) parts.push(`render_mode ${modes};`);
  const uniformBlock = formatUniformsGd(spec.uniforms);
  if (uniformBlock) parts.push(uniformBlock);
  if (shaderType === "spatial") {
    parts.push("vec3 forge_to_albedo(vec3 c) { return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(2.2)); }");
  }
  if (spec.sharedGlsl) parts.push(spec.sharedGlsl.trim());
  const vert = ensureVertexFunction(spec.vertex);
  if (vert) parts.push(vert);
  parts.push(ensureFragmentFunction(spec.fragment, shaderType, spec.linearAlbedo === true));
  return parts.join("\n\n") + "\n";
}

export async function bakeShaderModule(modPath, shadersDir) {
  const url = `${pathToFileURL(path.resolve(modPath)).href}?t=${Date.now()}`;
  const mod = await import(url);
  const spec = mod.default && typeof mod.default === "object" ? mod.default : mod;
  const stem = path.basename(modPath).replace(/\.shader\.mjs$/i, "");
  const name = spec.name || stem;
  if (!spec.fragment) {
    throw new Error(`Shader module ${modPath} must export a fragment string`);
  }
  const gdshader = compileGdShader({ ...spec, name }, path.basename(modPath));
  await mkdir(shadersDir, { recursive: true });
  const outPath = path.join(shadersDir, `${name}.gdshader`);
  await writeFile(outPath, gdshader, "utf8");
  return {
    kind: "shader",
    id: name,
    shaderType: spec.shaderType || "spatial",
    path: outPath,
    bytes: Buffer.byteLength(gdshader, "utf8"),
  };
}
