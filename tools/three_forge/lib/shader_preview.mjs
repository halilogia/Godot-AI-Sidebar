// Browser-safe Three.js ShaderMaterial wrapper for *.shader.mjs previews.

function toThreeUniformValue(type, val) {
  if (Array.isArray(val)) return val.slice();
  if (val !== undefined && val !== null) return val;
  if (type === "vec2") return [0, 0];
  if (type === "vec3") return [1, 1, 1];
  if (type === "vec4") return [1, 1, 1, 1];
  return 0;
}

export function buildPreviewShader(spec) {
  const rawUniforms = spec.uniforms || {};
  const uniformDecls = [];
  const threeUniforms = { uTime: { value: 0 } };
  for (const [uName, raw] of Object.entries(rawUniforms)) {
    const s = typeof raw === "string" ? { type: raw } : raw || {};
    const type = s.type || "float";
    uniformDecls.push(`uniform ${type} ${uName};`);
    threeUniforms[uName] = { value: toThreeUniformValue(type, s.default) };
  }
  const fragBody = (spec.fragment || "")
    .replace(/\bvoid\s+fragment\s*\([^)]*\)\s*\{/, "")
    .replace(/\}\s*$/, "")
    .replace(/\bUV2\b/g, "vUv")
    .replace(/\bUV\b/g, "vUv")
    .replace(/\bTIME\b/g, "uTime")
    .replace(/\bCOLOR\b/g, "vColor")
    .replace(/\bOUTPUT_IS_SRGB\b/g, "true")
    .replace(/\bforge_to_albedo\b/g, "vec3")
    .replace(/\bALBEDO\b/g, "forgeAlbedo")
    .replace(/\bALPHA\b/g, "forgeAlpha");

  const vertexShader = `
    varying vec2 vUv;
    varying vec4 vColor;
    void main() {
      vUv = uv;
      vColor = vec4(1.0);
      gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
    }
  `;
  const fragmentShader = `
    precision highp float;
    varying vec2 vUv;
    varying vec4 vColor;
    uniform float uTime;
    ${uniformDecls.join("\n")}
    ${spec.sharedGlsl || ""}
    void main() {
      vec3 forgeAlbedo = vec3(1.0);
      float forgeAlpha = 1.0;
      ${fragBody}
      gl_FragColor = vec4(forgeAlbedo, forgeAlpha);
    }
  `;
  return { vertexShader, fragmentShader, uniforms: threeUniforms };
}
