// Procedural batching rig and 48 FPS clip sampler for Three.js Forge.

const TAU = Math.PI * 2;
const REST_EPSILON = 1e-6;

export function makeColorHelpers(THREE) {
  const fade = (a, b, t) =>
    new THREE.Color(a).lerp(new THREE.Color(b), Math.min(1, Math.max(0, t)));
  const gradient = (a, b) => (t) => fade(a, b, t);
  const shade = (a, b, low = -1, range = 2) => (i, pos) =>
    fade(a, b, (pos.getY(i) - low) / (range || 1));
  return { fade, gradient, shade };
}

function resolveMaterialList(THREE, options = {}) {
  if (Array.isArray(options.materials) && options.materials.length > 0) {
    return options.materials.map((m, idx) =>
      m instanceof THREE.Material
        ? m
        : new THREE.MeshStandardMaterial({
            vertexColors: true,
            name: m.name || `Mat${idx}`,
            ...m,
          })
    );
  }
  return [
    new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.74, name: "Matte" }),
    new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.3, metalness: 0.55, name: "Metal" }),
    new THREE.MeshStandardMaterial({
      vertexColors: true,
      roughness: 0.25,
      emissive: options.emissive ?? 0x113531,
      name: "Glow",
    }),
    new THREE.MeshStandardMaterial({
      vertexColors: true,
      roughness: 0.48,
      emissive: options.accentEmissive ?? 0x702306,
      name: "Accent",
    }),
  ];
}

export function createRig(THREE, options = {}) {
  const V = (...p) => new THREE.Vector3(...p);
  const { fade, gradient, shade } = makeColorHelpers(THREE);
  const mats = resolveMaterialList(THREE, options);
  const joints = [];
  const batches = new Map();

  function joint(parent, name, x = 0, y = 0, z = 0) {
    const node = new THREE.Group();
    node.name = name;
    node.position.set(x, y, z);
    if (parent) {
      parent.add(node);
      joints.push(node);
    }
    batches.set(node, new Map());
    return node;
  }

  function bake(node, geometry, paint = 0xffffff, matIndex = 0) {
    const map = batches.get(node);
    if (!map) throw new Error(`Unknown rig joint passed to bake(): ${node?.name ?? node}`);
    if (!geometry.attributes.normal) geometry.computeVertexNormals();
    if (!map.has(matIndex)) map.set(matIndex, { p: [], n: [], c: [], f: [] });
    const data = map.get(matIndex);
    const base = data.p.length / 3;
    const pos = geometry.attributes.position;
    const normal = geometry.attributes.normal;
    const staticColor = typeof paint === "function" ? null : new THREE.Color(paint);
    for (let i = 0; i < pos.count; i++) {
      data.p.push(pos.getX(i), pos.getY(i), pos.getZ(i));
      data.n.push(normal.getX(i), normal.getY(i), normal.getZ(i));
      const raw = staticColor || paint(i, pos);
      const c = raw instanceof THREE.Color ? raw : new THREE.Color(raw);
      data.c.push(c.r, c.g, c.b);
    }
    const idxCount = geometry.index ? geometry.index.count : pos.count;
    for (let i = 0; i < idxCount; i++) {
      data.f.push(base + (geometry.index ? geometry.index.getX(i) : i));
    }
    geometry.dispose();
  }

  function solid(node, geometry, at = [0, 0, 0], size = [1, 1, 1], paint = 0xffffff, rot = [0, 0, 0], mat = 0) {
    const s = Array.isArray(size) ? size : [size, size, size];
    geometry.scale(s[0], s[1], s[2]);
    geometry.applyMatrix4(new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(...rot, "YXZ")));
    geometry.translate(...at);
    bake(node, geometry, paint, mat);
  }

  function oval(node, pos, size = [1, 1, 1], paint = 0xffffff, rot = [0, 0, 0], mat = 0, res = 14) {
    solid(node, new THREE.SphereGeometry(1, res, Math.max(6, Math.round(res * 0.68))), pos, size, paint, rot, mat);
  }

  function box(node, pos, size = [1, 1, 1], paint = 0xffffff, rot = [0, 0, 0], mat = 0, segs = [1, 1, 1]) {
    solid(node, new THREE.BoxGeometry(1, 1, 1, ...segs), pos, size, paint, rot, mat);
  }

  function cylinder(node, pos, size = [1, 1, 1], paint = 0xffffff, rot = [0, 0, 0], mat = 0, res = 14, taper = 1) {
    if (size && !Array.isArray(size) && typeof size === "object") {
      const { top = 0.5, bottom = 0.5, height = 1 } = size;
      solid(node, new THREE.CylinderGeometry(top, bottom, height, res), pos, [1, 1, 1], paint, rot, mat);
      return;
    }
    const s = Array.isArray(size) && size.length === 2 ? [size[0], size[1], size[0]] : size;
    solid(node, new THREE.CylinderGeometry(taper, 1, 1, res), pos, s, paint, rot, mat);
  }

  function gem(node, pos, size = [1, 1, 1], paint = 0xffffff, rot = [0, 0, 0], mat = 1) {
    solid(node, new THREE.OctahedronGeometry(1), pos, size, paint, rot, mat);
  }

  function hoop(node, pos, radius = 0.5, tube = 0.04, paint = 0xffffff, rot = [Math.PI / 2, 0, 0], scale = [1, 1, 1], mat = 1) {
    solid(node, new THREE.TorusGeometry(radius, tube, 6, 24), pos, scale, paint, rot, mat);
  }

  function lock(node, keys, paint = 0xffffff, flat = 1, mat = 0, steps = 10, sides = 9) {
    if (!Array.isArray(keys) || keys.length < 2) {
      throw new Error("lock() requires at least 2 [x, y, z, radius] control points");
    }
    const curve = new THREE.CatmullRomCurve3(keys.map((k) => V(k[0], k[1], k[2])));
    const pos = [];
    const faces = [];
    let axis = V(0, 0, 1);
    if (Math.abs(curve.getTangent(0).dot(axis)) > 0.9) axis = V(0, 1, 0);
    for (let i = 0; i <= steps; i++) {
      const t = i / steps;
      const p = curve.getPoint(t);
      const along = curve.getTangent(t);
      const across = V().crossVectors(along, axis).normalize();
      axis = V().crossVectors(across, along).normalize();
      const k = t * (keys.length - 1);
      const a = Math.min(keys.length - 2, Math.floor(k));
      const r = Math.max(0.0008, THREE.MathUtils.lerp(keys[a][3] ?? 0.05, keys[a + 1][3] ?? 0.05, k - a));
      for (let j = 0; j < sides; j++) {
        const angle = (TAU * j) / sides;
        pos.push(...p.clone().addScaledVector(across, r * Math.cos(angle)).addScaledVector(axis, flat * r * Math.sin(angle)).toArray());
        if (i > 0) {
          const l = (i - 1) * sides + j;
          const m = (i - 1) * sides + ((j + 1) % sides);
          faces.push(l, l + sides, m, m, l + sides, m + sides);
        }
      }
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute("position", new THREE.Float32BufferAttribute(pos, 3));
    g.setIndex(faces);
    g.computeVertexNormals();
    const painter = typeof paint === "function" ? (i) => paint(Math.floor(i / sides) / steps, (i % sides) / sides) : paint;
    bake(node, g, painter, mat);
  }

  function ribbon(node, keys, paint = 0xffffff, mat = 0, steps = 16, defaultWidth = 0.14) {
    if (!Array.isArray(keys) || keys.length < 2) {
      throw new Error("ribbon() requires at least 2 control points");
    }
    const curve = new THREE.CatmullRomCurve3(keys.map((k) => V(k[0], k[1], k[2])));
    const pos = [];
    const faces = [];
    let axis = V(0, 0, 1);
    if (Math.abs(curve.getTangent(0).dot(axis)) > 0.9) axis = V(0, 1, 0);
    for (let i = 0; i <= steps; i++) {
      const t = i / steps;
      const p = curve.getPoint(t);
      const along = curve.getTangent(t);
      const across = V().crossVectors(along, axis).normalize();
      axis = V().crossVectors(across, along).normalize();
      const k = t * (keys.length - 1);
      const a = Math.min(keys.length - 2, Math.floor(k));
      const w = Math.max(0.001, THREE.MathUtils.lerp(keys[a][3] ?? defaultWidth, keys[a + 1][3] ?? defaultWidth, k - a));
      pos.push(...p.clone().addScaledVector(across, -w).toArray());
      pos.push(...p.clone().addScaledVector(across, w).toArray());
      if (i > 0) {
        const b = (i - 1) * 2;
        faces.push(b, b + 2, b + 1, b + 1, b + 2, b + 3);
        faces.push(b, b + 1, b + 2, b + 1, b + 3, b + 2);
      }
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute("position", new THREE.Float32BufferAttribute(pos, 3));
    g.setIndex(faces);
    g.computeVertexNormals();
    const painter = typeof paint === "function" ? (i) => paint(Math.floor(i / 2) / steps, i % 2) : paint;
    bake(node, g, painter, mat);
  }

  function finishMeshes() {
    const meshes = [];
    for (const [node, parts] of batches) {
      for (const [matIndex, d] of parts) {
        const g = new THREE.BufferGeometry();
        g.setAttribute("position", new THREE.Float32BufferAttribute(d.p, 3));
        g.setAttribute("normal", new THREE.Float32BufferAttribute(d.n, 3));
        g.setAttribute("color", new THREE.Float32BufferAttribute(d.c, 3));
        g.setIndex(d.f);
        const material = mats[matIndex] ?? mats[0];
        const mesh = new THREE.Mesh(g, material);
        mesh.name = `${node.name}_${material.name}`;
        mesh.castShadow = mesh.receiveShadow = true;
        node.add(mesh);
        meshes.push(mesh);
      }
    }
    return meshes;
  }

  const sampleClips = (poseFn, durations, fps = 48) => {
    const rest = joints.map((n) => n.position.clone());
    return sampleClipsFromRig(THREE, joints, rest, poseFn, durations, fps);
  };

  return {
    joint, joints, oval, box, cylinder, gem, hoop, lock, ribbon,
    gradient, fade, shade, solid, bake, finishMeshes, sampleClips, mats,
  };
}

export function sampleClips(THREE, joints, rest, poseFn, durations, fps = 48) {
  return sampleClipsFromRig(THREE, joints, rest, poseFn, durations, fps);
}

function sampleClipsFromRig(THREE, joints, rest, poseFn, durations, fps = 48) {
  const entries = Array.isArray(durations) ? durations : Object.entries(durations);
  const clips = [];
  const resetJoints = () => {
    joints.forEach((o, i) => {
      o.position.copy(rest[i]);
      o.rotation.set(0, 0, 0);
      o.scale.setScalar(1);
    });
  };
  for (const [name, seconds] of entries) {
    const count = Math.max(1, Math.ceil(seconds * fps));
    const channels = joints.map(() => ({ position: [], quaternion: [], scale: [] }));
    const times = [];
    for (let i = 0; i <= count; i++) {
      times.push((i * seconds) / count);
      resetJoints();
      poseFn(name, i / count, { rest });
      joints.forEach((o, j) => {
        channels[j].position.push(...o.position.toArray());
        channels[j].quaternion.push(...o.quaternion.toArray());
        channels[j].scale.push(...o.scale.toArray());
      });
    }
    const tracks = [];
    joints.forEach((o, j) => {
      for (const [key, values] of Object.entries(channels[j])) {
        const stride = key === "quaternion" ? 4 : 3;
        const restValue = key === "position" ? rest[j].toArray() : key === "scale" ? [1, 1, 1] : [0, 0, 0, 1];
        if (values.every((x, idx) => Math.abs(x - restValue[idx % stride]) < REST_EPSILON)) continue;
        const Track = key === "quaternion" ? THREE.QuaternionKeyframeTrack : THREE.VectorKeyframeTrack;
        tracks.push(new Track(`${o.name}.${key}`, times, values).optimize());
      }
    });
    clips.push(new THREE.AnimationClip(name, seconds, tracks));
  }
  const keyed = new Set(clips.flatMap((c) => c.tracks.map((tr) => tr.name)));
  for (const clip of clips) {
    const active = new Set(clip.tracks.map((tr) => tr.name));
    joints.forEach((o, i) => {
      const defaults = { position: rest[i].toArray(), quaternion: [0, 0, 0, 1], scale: [1, 1, 1] };
      for (const [key, values] of Object.entries(defaults)) {
        const trackName = `${o.name}.${key}`;
        if (!keyed.has(trackName) || active.has(trackName)) continue;
        const Track = key === "quaternion" ? THREE.QuaternionKeyframeTrack : THREE.VectorKeyframeTrack;
        clip.tracks.push(new Track(trackName, [0, clip.duration], [...values, ...values]));
      }
    });
  }
  resetJoints();
  if (entries.length > 0) poseFn(entries[0][0], 0, { rest });
  return clips;
}
