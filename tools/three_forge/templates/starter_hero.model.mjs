// Portable stylized sentinel hero built with Three.js Forge rig helpers.
export const name = "starter_hero";

export const defaultRecipe = {
  body: 1.0,
  head: 1.0,
  crest: 1.0,
  cloak: "#283d68",
  trim: "#f4b95a",
  core: "#47ffe0",
  dark: "#161b2e",
};

export function build(THREE, recipe, helpers) {
  const cfg = { ...defaultRecipe, ...recipe };
  const rig = helpers.createRig(THREE, { emissive: 0x0f3b3a });
  const { joint, joints, oval, gem, hoop, lock, ribbon, gradient, shade, finishMeshes, sampleClips } = rig;
  const { PI, sin, cos } = Math;
  const tau = PI * 2;

  const root = joint(null, "StarterHero", 0, 0, 0);
  const torso = joint(root, "Chest", 0, 0.85, 0);
  const head = joint(torso, "Head", 0, 0.62, 0.05);
  const arms = [];
  const legs = [];

  oval(torso, [0, 0.05, 0], [0.34 * cfg.body, 0.44, 0.28 * cfg.body], shade(cfg.dark, cfg.cloak, -0.4, 0.8), [0, 0, 0], 0, 22);
  hoop(torso, [0, 0.24, 0.02], 0.34 * cfg.body, 0.045, cfg.trim, [1.4, 0, 0], [1, 1.05, 1], 1);
  gem(torso, [0, 0.14, 0.31 * cfg.body], [0.09, 0.14, 0.05], cfg.core, [0, 0, 0], 2);

  ribbon(
    torso,
    [
      [0, 0.35, -0.18, 0.22],
      [0, 0.02, -0.34, 0.31],
      [0, -0.45, -0.46, 0.38],
      [0, -0.78, -0.54, 0.26],
    ],
    (t) => helpers.fade(cfg.cloak, cfg.dark, t),
    0,
    14
  );

  oval(head, [0, 0.08, 0], [0.3 * cfg.head, 0.29 * cfg.head, 0.28 * cfg.head], cfg.dark, [0, 0, 0], 0, 22);
  hoop(head, [0, 0.2, 0], 0.28 * cfg.head, 0.028, cfg.trim, [1.45, 0, 0], [1, 1, 1], 1);
  lock(
    head,
    [
      [0, 0.28, 0.08, 0.03],
      [0, 0.46 * cfg.crest, 0.02, 0.08],
      [0, 0.68 * cfg.crest, -0.14, 0.01],
    ],
    gradient(cfg.trim, cfg.core),
    0.7,
    2,
    12,
    8
  );

  for (const s of [-1, 1]) {
    oval(head, [s * 0.11 * cfg.head, 0.08, 0.23 * cfg.head], [0.055, 0.065, 0.03], cfg.core, [0, s * 0.25, 0], 2, 12);
    const arm = joint(torso, `Arm${s < 0 ? "L" : "R"}`, s * 0.42 * cfg.body, 0.26, 0);
    arms.push({ arm, s });
    lock(
      arm,
      [
        [0, 0, 0, 0.09],
        [s * 0.06, -0.25, 0.04, 0.08],
        [s * 0.04, -0.48, 0.1, 0.06],
      ],
      gradient(cfg.cloak, cfg.dark),
      0.95,
      0,
      10,
      10
    );
    hoop(arm, [s * 0.04, -0.42, 0.09], 0.075, 0.018, cfg.trim, [PI / 2, 0, 0], [1, 1, 1], 1);

    const leg = joint(torso, `Leg${s < 0 ? "L" : "R"}`, s * 0.18 * cfg.body, -0.34, 0);
    legs.push({ leg, s });
    lock(
      leg,
      [
        [0, 0, 0, 0.1],
        [0, -0.26, 0, 0.085],
        [0, -0.48, 0.04, 0.06],
      ],
      gradient(cfg.cloak, cfg.dark),
      1,
      0,
      10,
      10
    );
    oval(leg, [0, -0.48, 0.07], [0.09, 0.07, 0.13], cfg.dark, [0, 0, 0], 0, 12);
  }

  finishMeshes();
  const rest = joints.map((n) => n.position.clone());
  const fps = recipe?.fps || 48;

  const clips = sampleClips(
    (clipName, t) => {
      const w = t * tau;
      const run = clipName === "Run" ? 1 : 0;
      const strike = clipName === "Strike" ? 1 : 0;
      const breath = clipName === "Idle" ? sin(w) : 0;
      torso.position.y += 0.025 * breath + 0.06 * run * (1 - cos(w * 2));
      torso.rotation.x = 0.18 * run + 0.35 * strike * sin(PI * t);
      head.rotation.y = 0.08 * breath - 0.25 * strike * sin(PI * t);
      for (const { arm, s } of arms) {
        arm.rotation.x = -s * 0.65 * run * sin(w) - (s > 0 ? 1.4 * strike * sin(PI * t) : 0.15 * breath);
        arm.rotation.z = s * (0.12 + 0.05 * breath);
      }
      for (const { leg, s } of legs) {
        leg.rotation.x = s * 0.72 * run * sin(w);
        leg.position.y += 0.09 * run * Math.max(0, -s * cos(w));
      }
    },
    [["Idle", 2.0], ["Run", 0.65], ["Strike", 0.55]],
    fps
  );

  return { name, root, clips };
}
