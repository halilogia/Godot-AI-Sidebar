// Portable stylized beacon crystal prop built with Three.js Forge rig helpers.
export const name = "starter_prop";

export const defaultRecipe = {
  scale: 1.0,
  stone: "#2b374b",
  gold: "#eab85b",
  crystal: "#5df2ff",
};

export function build(THREE, recipe, helpers) {
  const cfg = { ...defaultRecipe, ...recipe };
  const rig = helpers.createRig(THREE, { emissive: 0x0c3c4c });
  const { joint, joints, cylinder, box, gem, hoop, shade, finishMeshes, sampleClips } = rig;
  const tau = Math.PI * 2;

  const root = joint(null, "StarterProp", 0, 0, 0);
  const base = joint(root, "Pedestal", 0, 0, 0);
  const core = joint(root, "CrystalCore", 0, 1.15 * cfg.scale, 0);
  const ring = joint(core, "OrbitRing", 0, 0, 0);

  cylinder(base, [0, 0.18 * cfg.scale, 0], [0.55 * cfg.scale, 0.36 * cfg.scale, 0.55 * cfg.scale], shade("#151c28", cfg.stone, -0.2, 0.4), [0, 0, 0], 0, 8, 0.78);
  box(base, [0, 0.48 * cfg.scale, 0], [0.52 * cfg.scale, 0.28 * cfg.scale, 0.52 * cfg.scale], cfg.stone, [0, Math.PI / 4, 0], 0);
  hoop(base, [0, 0.62 * cfg.scale, 0], 0.38 * cfg.scale, 0.032 * cfg.scale, cfg.gold, [Math.PI / 2, 0, 0], [1, 1, 1], 1);

  gem(core, [0, 0, 0], [0.22 * cfg.scale, 0.42 * cfg.scale, 0.22 * cfg.scale], cfg.crystal, [0, 0, 0], 2);
  hoop(ring, [0, 0, 0], 0.48 * cfg.scale, 0.025 * cfg.scale, cfg.gold, [0.45, 0.2, 0], [1, 1, 1], 1);

  finishMeshes();
  const fps = recipe?.fps || 48;
  const clips = sampleClips(
    (clipName, t) => {
      const w = t * tau;
      if (clipName === "Spin") {
        core.position.y += Math.sin(w) * 0.08 * cfg.scale;
        core.rotation.y = w;
        ring.rotation.x = w;
      } else {
        core.position.y += Math.sin(w) * 0.05 * cfg.scale;
        ring.rotation.z = Math.sin(w) * 0.25;
      }
    },
    [["Spin", 3.0], ["Sway", 2.4]],
    fps
  );

  void joints;
  return { name, root, clips };
}
