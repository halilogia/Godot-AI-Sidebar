// Procedural stylized ground texture set (albedo, normal, roughness, ao).
export const name = "starter_ground";
export const size = 256;

export function bakeTextures(h) {
  const { width, height, fbm, voronoi, normalFromHeight, roughnessFromHeight, aoFromHeight, albedoFromHeight } = h;
  const hMap = new Float32Array(width * height);
  const scale = 6;

  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const u = (x / width) * scale;
      const v = (y / height) * scale;
      const cell = voronoi(u, v, { seed: 21, period: scale });
      const grain = fbm(u * 2, v * 2, { octaves: 4, seed: 77, period: scale * 2 });
      const crack = Math.min(1, cell.edge * 3.4);
      hMap[y * width + x] = Math.max(0, Math.min(1, crack * 0.62 + grain * 0.38));
    }
  }

  return {
    albedo: albedoFromHeight(hMap, width, height, [
      [0.0, "#182436"],
      [0.35, "#2b425c"],
      [0.7, "#4b6f8c"],
      [1.0, "#8eb4cc"],
    ]),
    normal: normalFromHeight(hMap, width, height, 2.4, true),
    roughness: roughnessFromHeight(hMap, width, height, 0.42, 0.88, true),
    ao: aoFromHeight(hMap, width, height, 3, 1.0, true),
  };
}
