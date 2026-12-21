import * as THREE from "three";
import { createRig, makeColorHelpers, sampleClips } from "/forge/rig.mjs";
import { buildPreviewShader } from "/forge/shader_preview.mjs";
import { bindRecipeInspector } from "/studio/inspector.js";

const $ = (sel) => document.querySelector(sel);
const canvas = $("#canvas");
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true });
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));

const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(32, 1, 0.05, 100);
scene.add(new THREE.HemisphereLight(0xfff6eb, 0x929bc9, 1.35));
for (const [color, x, y, z, power] of [[0xffedcc, 4, 6, 6, 1.7], [0x7edbff, -3, 3, -4, 2.2], [0xffaa78, 2, 1, -4, 1.0]]) {
  const lamp = new THREE.DirectionalLight(color, power);
  lamp.position.set(x, y, z);
  scene.add(lamp);
}

const colorHelpers = makeColorHelpers(THREE);
const rigHelpers = {
  createRig: (opts) => createRig(THREE, opts),
  sampleClips: (joints, rest, poseFn, durations, fps = 48) => sampleClips(THREE, joints, rest, poseFn, durations, fps),
  ...colorHelpers,
};

const state = {
  manifest: null, mode: "model", activeId: null, recipe: {}, defaultRecipe: {},
  actor: null, shaderMesh: null, clips: [], clipIdx: 0, playing: true, time: 0,
  yaw: -0.35, pitch: 0.22, zoom: 1, turntable: false, silhouette: false, wireframe: false,
  silMat: new THREE.MeshBasicMaterial({ color: 0x0f1724 }),
};

const inspector = bindRecipeInspector(state, (id, keep) => loadModel(id, keep));

function clearStage() {
  if (state.actor) {
    scene.remove(state.actor.group);
    state.actor.mixer.stopAllAction();
    state.actor.group.traverse((o) => {
      if (!o.isMesh) return;
      o.geometry.dispose();
      const orig = o.userData.origMat || o.material;
      if (orig && orig !== state.silMat) orig.dispose();
    });
    state.actor = null;
  }
  if (state.shaderMesh) {
    scene.remove(state.shaderMesh);
    state.shaderMesh.geometry.dispose();
    state.shaderMesh.material.dispose();
    state.shaderMesh = null;
  }
  $("#tex-preview").hidden = true;
  $("#canvas").hidden = false;
}

function applyRenderFlags() {
  $("#stage").classList.toggle("silhouette", state.silhouette);
  $("#btn-silhouette").classList.toggle("active", state.silhouette);
  $("#btn-wireframe").classList.toggle("active", state.wireframe);
  $("#btn-turntable").classList.toggle("active", state.turntable);
  if (!state.actor) return;
  state.actor.group.traverse((o) => {
    if (!o.isMesh || o.userData.isPlinth) return;
    if (!o.userData.origMat) o.userData.origMat = o.material;
    o.material = state.silhouette ? state.silMat : o.userData.origMat;
    o.material.wireframe = state.wireframe;
  });
}

function updateCamera() {
  const aspect = canvas.clientWidth / Math.max(1, canvas.clientHeight);
  camera.aspect = aspect;
  camera.updateProjectionMatrix();
  const radius = Math.max(5.8, 6.2 / aspect) / state.zoom;
  const targetY = state.mode === "shader" ? 0 : 1.05;
  camera.position.set(0, targetY + Math.sin(state.pitch) * radius, Math.cos(state.pitch) * radius);
  camera.lookAt(0, targetY, 0);
  if (state.actor) state.actor.pivot.rotation.y = state.yaw;
}

function selectClip(idx) {
  state.clipIdx = idx;
  state.time = 0;
  if (state.actor && state.clips.length) {
    state.actor.mixer.stopAllAction();
    state.actor.mixer.clipAction(state.clips[idx] || state.clips[0]).play();
  }
  Array.from($("#clips").children).forEach((b, i) => b.classList.toggle("active", i === idx));
}

async function loadModel(id, keepRecipe = false) {
  const item = state.manifest.models.find((m) => m.id === id);
  if (!item) return;
  clearStage();
  state.mode = "model";
  state.activeId = id;
  $("#asset-title").textContent = id;
  const mod = await import(`${item.url}?t=${Date.now()}`);
  const buildFn = mod.build || mod.default;
  state.defaultRecipe = structuredClone(mod.defaultRecipe || item.recipe || {});
  if (!keepRecipe) {
    let saved = {};
    try {
      saved = JSON.parse(localStorage.getItem(`forge.${id}`)) || {};
    } catch (err) {
      console.warn(`Invalid stored recipe for ${id}: ${err.message}`);
    }
    state.recipe = { ...state.defaultRecipe, ...item.recipe, ...saved };
    inspector.render();
  }
  const built = await buildFn(THREE, state.recipe, rigHelpers);
  const group = new THREE.Group();
  const pivot = new THREE.Group();
  group.add(pivot);
  pivot.add(built.root);
  const bounds = new THREE.Box3().setFromObject(built.root);
  if (Number.isFinite(bounds.min.y)) built.root.position.y -= bounds.min.y;
  const plinth = new THREE.Mesh(
    new THREE.CylinderGeometry(1.45, 1.38, 0.1, 64),
    new THREE.MeshStandardMaterial({ color: 0x162940, metalness: 0.5, roughness: 0.55 })
  );
  plinth.position.y = -0.05;
  plinth.userData.isPlinth = true;
  group.add(plinth);
  scene.add(group);
  state.clips = built.clips || [];
  state.actor = { group, pivot, mixer: new THREE.AnimationMixer(built.root) };
  $("#clips").replaceChildren();
  state.clips.forEach((c, i) => {
    const b = document.createElement("button");
    b.textContent = c.name || `Clip ${i}`;
    b.onclick = () => selectClip(i);
    $("#clips").append(b);
  });
  selectClip(Math.min(state.clipIdx, Math.max(0, state.clips.length - 1)));
  applyRenderFlags();
  updateCamera();
}

async function loadTexture(id) {
  const item = state.manifest.textures.find((t) => t.id === id);
  if (!item) return;
  clearStage();
  state.mode = "texture";
  state.activeId = id;
  $("#asset-title").textContent = `${id} (Textures)`;
  $("#canvas").hidden = true;
  const box = $("#tex-preview");
  box.hidden = false;
  box.replaceChildren();
  $("#clips").replaceChildren();
  inspector.render();
  if (!item.maps.length) {
    box.innerHTML = "<small>No baked PNGs found yet. Run <code>bake</code> first.</small>";
    return;
  }
  for (const m of item.maps) {
    const card = document.createElement("div");
    card.className = "tex-card";
    card.innerHTML = `<img src="${m.url}?t=${Date.now()}" alt="${m.name}"><span>${m.name}</span>`;
    box.append(card);
  }
}

async function loadShader(id) {
  const item = state.manifest.shaders.find((s) => s.id === id);
  if (!item) return;
  clearStage();
  state.mode = "shader";
  state.activeId = id;
  $("#asset-title").textContent = `${id} (Shader)`;
  $("#clips").replaceChildren();
  inspector.render();
  const mod = await import(`${item.url}?t=${Date.now()}`);
  const spec = mod.default && typeof mod.default === "object" ? mod.default : mod;
  const preview = buildPreviewShader(spec);
  const mat = new THREE.ShaderMaterial({ ...preview, transparent: true, side: THREE.DoubleSide });
  state.shaderMesh = new THREE.Mesh(new THREE.PlaneGeometry(2.8, 2.8), mat);
  scene.add(state.shaderMesh);
  updateCamera();
}

function populateNav(manifest) {
  const makeBtn = (parent, item, onClick) => {
    const b = document.createElement("button");
    b.innerHTML = `<i></i><span>${item.id}</span>`;
    b.onclick = () => {
      document.querySelectorAll("aside nav button").forEach((x) => x.classList.remove("active"));
      b.classList.add("active");
      onClick(item.id);
    };
    $(parent).append(b);
  };
  manifest.models.forEach((m) => makeBtn("#nav-models", m, (id) => loadModel(id)));
  manifest.textures.forEach((t) => makeBtn("#nav-textures", t, (id) => loadTexture(id)));
  manifest.shaders.forEach((s) => makeBtn("#nav-shaders", s, (id) => loadShader(id)));
}

$("#btn-topdown").onclick = () => { state.yaw = 0; state.pitch = 1.04; state.zoom = 0.92; updateCamera(); };
$("#btn-reset-cam").onclick = () => { state.yaw = -0.35; state.pitch = 0.22; state.zoom = 1; updateCamera(); };
$("#btn-turntable").onclick = () => { state.turntable = !state.turntable; applyRenderFlags(); };
$("#btn-silhouette").onclick = () => { state.silhouette = !state.silhouette; applyRenderFlags(); };
$("#btn-wireframe").onclick = () => { state.wireframe = !state.wireframe; applyRenderFlags(); };
$("#btn-play").onclick = () => { state.playing = !state.playing; $("#btn-play").textContent = state.playing ? "Pause" : "Play"; };
$("#timeline").oninput = (e) => {
  if (state.playing) $("#btn-play").click();
  const clip = state.clips[state.clipIdx];
  if (clip) state.time = clip.duration * Math.min(0.9999, Number(e.target.value) / 1000);
};
canvas.onpointerdown = (e) => canvas.setPointerCapture(e.pointerId);
canvas.onpointermove = (e) => {
  if (!canvas.hasPointerCapture(e.pointerId)) return;
  state.yaw += e.movementX * 0.01;
  state.pitch = THREE.MathUtils.clamp(state.pitch + e.movementY * 0.008, -0.25, 1.35);
  updateCamera();
};
canvas.onwheel = (e) => {
  e.preventDefault();
  state.zoom = THREE.MathUtils.clamp(state.zoom * Math.exp(-e.deltaY * 0.001), 0.45, 3.0);
  updateCamera();
};
window.addEventListener("keydown", (e) => {
  if (e.target.tagName === "INPUT" || e.repeat) return;
  if (e.code === "Space") { e.preventDefault(); $("#btn-play").click(); }
  if ((e.code === "Comma" || e.code === "Period") && state.clips[state.clipIdx]) {
    if (state.playing) $("#btn-play").click();
    const clip = state.clips[state.clipIdx];
    const steps = Math.max(1, Math.ceil(clip.duration * 48));
    const f = Math.round((state.time / clip.duration) * steps);
    const next = THREE.MathUtils.clamp(f + (e.code === "Comma" ? -1 : 1), 0, steps);
    state.time = Math.min(clip.duration - 1e-5, (clip.duration * next) / steps);
  }
});

new ResizeObserver(() => {
  renderer.setSize(canvas.clientWidth, canvas.clientHeight, false);
  updateCamera();
}).observe(canvas);

const res = await fetch("/api/manifest");
state.manifest = await res.json();
$("#project-label").textContent = `${state.manifest.projectName} · v${state.manifest.forgeVersion}`;
populateNav(state.manifest);
const firstBtn = document.querySelector("aside nav button");
if (firstBtn) firstBtn.click();
else $("#asset-title").textContent = "No Forge assets found";

const clock = new THREE.Clock();
renderer.setAnimationLoop(() => {
  const dt = clock.getDelta();
  if (state.turntable && state.actor) {
    state.yaw += dt * 0.65;
    state.actor.pivot.rotation.y = state.yaw;
  }
  const clip = state.clips[state.clipIdx];
  if (state.actor && clip) {
    const dur = clip.duration || 1;
    if (state.playing) state.time = (state.time + dt) % dur;
    state.actor.mixer.setTime(state.time);
    $("#timeline").value = String((state.time / dur) * 1000);
    $("#time-readout").textContent = `${state.time.toFixed(2)} / ${dur.toFixed(2)} s (f${Math.round(state.time * 48)})`;
  }
  if (state.shaderMesh) {
    const u = state.shaderMesh.material.uniforms;
    if (u.uTime) u.uTime.value += dt;
    if (u.seconds) u.seconds.value += dt;
  }
  renderer.render(scene, camera);
});
