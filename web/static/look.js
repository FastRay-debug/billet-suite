// Billet 3D look: one WebGL scene sits behind the page. Every element marked
// data-part="..." gets a real 3D part built at its exact place and size, lit
// by a shop light that follows the pointer (or the tilt of a phone).
import * as THREE from 'three';
import { RoomEnvironment } from './vendor/RoomEnvironment.js';
import * as P from './parts3d.js';

const canvas = document.getElementById('scene');
let renderer;
try {
  renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, preserveDrawingBuffer: true });
} catch (e) {
  document.body.classList.add('no3d');   // flat fallback: the page still works
}

if (renderer) {
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.0;
  const scene = new THREE.Scene();
  const pmrem = new THREE.PMREMGenerator(renderer);
  scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
  scene.environmentIntensity = 0.95;
  const camera = new THREE.OrthographicCamera(0, 1, 0, -1, -4000, 4000);
  camera.position.z = 1000;

  const shop = new THREE.PointLight(0xfff1e0, 0.16, 0, 0.0);
  shop.position.set(400, -200, 520);
  const rim = new THREE.DirectionalLight(0xff7a2a, 0.9);
  rim.position.set(-1, -0.4, 0.5);
  const key = new THREE.DirectionalLight(0xdfe8ff, 0.8);
  key.position.set(0.5, 1, 1);
  scene.add(shop, rim, key);

  const live = new Map();   // element -> {group, w, h}
  const builders = {
    panel: (w, h, el) => P.panel(w, h, { strip: el.dataset.strip !== 'off', bolts: el.dataset.bolts !== 'off' }),
    tach: (w, h, el) => { const g = P.tachometer(Math.min(w, h) * 0.46, { label: el.dataset.label || 'LOAD %' }); g.rotation.x = -0.18; return g; },
    knob: (w, h) => { const g = P.knob(Math.min(w, h) * 0.36); g.rotation.x = -0.35; return g; },
    turbo: (w, h) => { const g = P.turbo(Math.min(w, h) * 0.3); g.rotation.set(-0.45, 0.5, 0); return g; },
    led: (w, h, el) => P.led(Math.min(w, h) * 0.3, el.dataset.color === 'red' ? 0xff3322 : el.dataset.color === 'off' ? 0x3a3d42 : 0x35e06a),
    key: (w, h, el) => P.keycap(w, h, el.dataset.primary === 'yes'),
    bolt: (w, h) => P.bolt(Math.min(w, h) * 0.32),
    piston: (w, h) => P.piston(w, h),
    shifter: (w, h, el) => P.shifter(w, h, parseInt(el.dataset.positions || '3', 10)),
    wheel: (w, h) => P.wheel(Math.min(w, h) * 0.44),
  };
  const depth = { panel: 0, key: 14, led: 16, bolt: 16, tach: 40, knob: 40, turbo: 60, piston: 30, shifter: 30, wheel: 50 };

  function sync() {
    const W = window.innerWidth, H = window.innerHeight;
    if (canvas.width !== Math.floor(W * renderer.getPixelRatio()) || canvas.height !== Math.floor(H * renderer.getPixelRatio())) {
      renderer.setSize(W, H, false);
      camera.right = W; camera.bottom = -H; camera.updateProjectionMatrix();
    }
    const seen = new Set();
    document.querySelectorAll('[data-part]').forEach((el) => {
      // inside a closed <details>, or otherwise not shown: no part (Chrome still lays those out)
      if (el.closest('details:not([open]) > :not(summary)') || (el.checkVisibility && !el.checkVisibility())) return;
      const r = el.getBoundingClientRect();
      if (r.width < 4 || r.height < 4) return;
      seen.add(el);
      let rec = live.get(el);
      const w = Math.round(r.width), h = Math.round(r.height);
      const sig = (el.dataset.color || '') + '|' + (el.dataset.primary || '');
      if (!rec || rec.w !== w || rec.h !== h || rec.sig !== sig) {
        if (rec) scene.remove(rec.group);
        const kind = el.dataset.part;
        const group = (builders[kind] || builders.panel)(w, h, el);
        rec = { group, w, h, kind, sig };
        live.set(el, rec);
        scene.add(group);
        el.part3d = group;
        if (el.__partState) for (const [fn, v] of Object.entries(el.__partState)) if (group.userData[fn]) group.userData[fn](v);
      }
      rec.group.position.set(r.left + r.width / 2, -(r.top + r.height / 2), depth[rec.kind] || 0);
      rec.group.visible = r.bottom > -50 && r.top < H + 50;
    });
    for (const [el, rec] of live) if (!seen.has(el)) { scene.remove(rec.group); live.delete(el); }
  }

  let last = performance.now();
  function frame(now) {
    const dt = Math.min(0.1, (now - last) / 1000); last = now;
    sync();
    for (const rec of live.values()) if (rec.group.userData.tick) rec.group.userData.tick(dt);
    renderer.render(scene, camera);
    if (!window.__billetStill) requestAnimationFrame(frame);
  }
  window.__billetFrame = () => frame(performance.now());   // lets a test render one exact frame
  requestAnimationFrame(frame);

  let lastAim = -1e9;
  const aim = (x, y, auto) => { shop.position.set(x, -y, 520); if (!auto) lastAim = performance.now(); };
  window.addEventListener('pointermove', (e) => aim(e.clientX, e.clientY));
  // Nobody touching it: the shop light sweeps slowly on its own, so the metal is never dead.
  setInterval(() => {
    if (performance.now() - lastAim < 4000) return;
    const t = performance.now() / 1000;
    aim(window.innerWidth * (0.5 + 0.42 * Math.sin(t * 0.45)), window.innerHeight * (0.4 + 0.25 * Math.cos(t * 0.3)), true);
  }, 33);
  window.addEventListener('deviceorientation', (e) => {
    if (e.gamma == null) return;
    aim(window.innerWidth * (0.5 + e.gamma / 90), window.innerHeight * (0.4 + (e.beta - 45) / 120));
  });

}

// Drive any part: call(el, 'set', 42). The value is remembered on the element,
// so it survives the part being rebuilt (resize, switching views).
export function call(el, fn, value) {
  if (typeof el === 'string') el = document.getElementById(el);
  if (!el) return;
  (el.__partState = el.__partState || {})[fn] = value;
  if (el.part3d && el.part3d.userData[fn]) el.part3d.userData[fn](value);
}
export function setGauge(id, value) {
  call(id, 'set', value); call(id, 'setLoad', value);
  const out = document.getElementById(id + '-val');
  if (out) out.textContent = Math.round(value);
}
window.setGauge = setGauge;

// Knobs turn by dragging up and down (or with the arrow keys). The value lives on the
// element (data-value, 0..1), so the page reads it whether or not 3D is running.
document.querySelectorAll('[data-part="knob"]').forEach((el) => {
  let v = parseFloat(el.dataset.value || '0.5'), y0 = null;
  el.tabIndex = 0; el.setAttribute('role', 'slider'); el.setAttribute('aria-valuemin', '0'); el.setAttribute('aria-valuemax', '100');
  const show = () => {
    el.dataset.value = v.toFixed(3); el.setAttribute('aria-valuenow', String(Math.round(v * 100)));
    call(el, 'setValue', v);
    const o = document.getElementById(el.dataset.out); if (o) o.textContent = Math.round(v * 100) + '%';
  };
  el.addEventListener('pointerdown', (e) => { y0 = e.clientY; el.setPointerCapture(e.pointerId); });
  el.addEventListener('pointermove', (e) => { if (y0 == null) return; v = Math.max(0, Math.min(1, v + (y0 - e.clientY) / 160)); y0 = e.clientY; show(); });
  el.addEventListener('pointerup', () => { y0 = null; });
  el.addEventListener('keydown', (e) => {
    const d = { ArrowUp: 0.05, ArrowRight: 0.05, ArrowDown: -0.05, ArrowLeft: -0.05 }[e.key];
    if (d) { e.preventDefault(); v = Math.max(0, Math.min(1, v + d)); show(); }
  });
  show();
});
