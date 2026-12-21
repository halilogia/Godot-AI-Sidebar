// Stylized pulsing rune VFX shader compiled to Godot 4 .gdshader and Three.js preview.
export const name = "starter_vfx";
export const shaderType = "spatial";
export const renderMode = ["unshaded", "blend_mix", "cull_disabled", "depth_draw_never", "fog_disabled"];

export const uniforms = {
  seconds: { type: "float", default: 0.0 },
  tint: { type: "vec4", default: [0.28, 0.92, 1.0, 1.0], hint: "source_color" },
};

export const sharedGlsl = `
float forge_ring(float d, float r, float w) {
  return 1.0 - smoothstep(0.0, w, abs(d - r));
}
`;

export const fragment = `
void fragment() {
  vec2 p = UV * 2.0 - 1.0;
  float d = length(p);
  float a = atan(p.y, p.x + 0.0001);
  float pulse = 0.03 * sin(a * 6.0 - seconds * 4.0);
  float ring = forge_ring(d + pulse, 0.62, 0.06) + 0.55 * forge_ring(d, 0.34, 0.04);
  float core = 1.0 - smoothstep(0.0, 0.45, d);
  float alpha = clamp((ring + core * 0.5) * (1.0 - smoothstep(0.75, 1.0, d)), 0.0, 1.0) * tint.a;
  if (alpha < 0.01) { discard; }
  vec3 col = mix(tint.rgb, vec3(1.0, 0.98, 0.9), clamp(ring * 0.65, 0.0, 1.0));
  ALBEDO = OUTPUT_IS_SRGB ? col : pow(col, vec3(2.2));
  ALPHA = alpha;
}
`;
