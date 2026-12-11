// Billet 3D parts for the browser. Every part here is real geometry built in
// code (no downloaded models, no pictures), lit live by the scene's lights.
// Original Billet Audio Works work: free to ship and sell.
import * as THREE from 'three';

export const ORANGE = 0xff6b1a;
const GUNMETAL = 0x41454b;

function brushedCanvas(size, vertical) {
  const c = document.createElement('canvas');
  c.width = c.height = size;
  const g = c.getContext('2d');
  g.fillStyle = '#808080';
  g.fillRect(0, 0, size, size);
  let seed = 7;
  const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  for (let i = 0; i < size * 5; i++) {
    const v = 90 + Math.floor(rnd() * 90);
    g.strokeStyle = `rgba(${v},${v},${v},${0.10 + rnd() * 0.25})`;
    g.lineWidth = 0.5 + rnd() * 1.2;
    const p = rnd() * size, a = rnd() * size, len = size * (0.2 + rnd() * 0.8);
    g.beginPath();
    if (vertical) { g.moveTo(p, a); g.lineTo(p, a + len); } else { g.moveTo(a, p); g.lineTo(a + len, p); }
    g.stroke();
  }
  return c;
}

let _brushed = null;
export function brushedMaps() {
  if (_brushed) return _brushed;
  const t = new THREE.CanvasTexture(brushedCanvas(512, false));
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.anisotropy = 8;
  _brushed = t;
  return t;
}

export function metal(color = GUNMETAL, rough = 0.42, opts = {}) {
  const t = brushedMaps();
  return new THREE.MeshStandardMaterial(Object.assign({
    color, metalness: 1.0, roughness: rough, roughnessMap: t, bumpMap: t, bumpScale: 0.6,
  }, opts));
}

// Lit-from-inside parts (strips, needles, LEDs). Not tone-mapped, so the
// orange stays the exact brand orange instead of washing out to peach.
export function glow(color = ORANGE) {
  return new THREE.MeshBasicMaterial({ color, toneMapped: false });
}

function roundedRect(w, h, r) {
  const s = new THREE.Shape();
  const x = -w / 2, y = -h / 2;
  r = Math.min(r, w / 2, h / 2);
  s.moveTo(x + r, y);
  s.lineTo(x + w - r, y); s.quadraticCurveTo(x + w, y, x + w, y + r);
  s.lineTo(x + w, y + h - r); s.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
  s.lineTo(x + r, y + h); s.quadraticCurveTo(x, y + h, x, y + h - r);
  s.lineTo(x, y + r); s.quadraticCurveTo(x, y, x + r, y);
  return s;
}

// A machined slab: bevelled edge, recessed face, glow strip, a hex bolt in each corner.
export function panel(w, h, { strip = true, bolts = true, depth = 10, tone = GUNMETAL } = {}) {
  const g = new THREE.Group();
  const frame = new THREE.Mesh(
    new THREE.ExtrudeGeometry(roundedRect(w, h, 14), { depth, bevelEnabled: true, bevelSize: 3, bevelThickness: 3, bevelSegments: 3 }),
    metal(tone, 0.38));
  frame.position.z = -depth;
  g.add(frame);
  // Brushed gunmetal you can see: the brushing is in the colour as well as the shine.
  const grain = brushedMaps().clone();
  grain.repeat.set(Math.max(1, w / 420), Math.max(1, h / 210));
  grain.needsUpdate = true;
  const faceMat = new THREE.MeshStandardMaterial({ color: 0x70757d, map: grain, roughnessMap: grain, bumpMap: grain,
    bumpScale: 0.8, metalness: 0.85, roughness: 0.62 });
  const face = new THREE.Mesh(new THREE.ShapeGeometry(roundedRect(w - 14, h - 14, 9)), faceMat);
  face.position.z = 1.2;
  g.add(face);
  if (strip && w > 160) {
    const s = new THREE.Mesh(new THREE.BoxGeometry(Math.min(w * 0.42, 420), 3, 2), glow());
    s.position.set(0, h / 2 - 9, 3);
    g.add(s);
  }
  if (bolts && w > 120 && h > 70) {
    for (const [sx, sy] of [[-1, 1], [1, 1], [-1, -1], [1, -1]]) {
      const b = bolt(6);
      b.position.set(sx * (w / 2 - 16), sy * (h / 2 - 16), 3);
      b.rotation.z = sx * sy * 0.5;
      g.add(b);
    }
  }
  return g;
}

export function bolt(r = 7) {
  const g = new THREE.Group();
  const steel = new THREE.MeshStandardMaterial({ color: 0xc9ccd1, metalness: 1, roughness: 0.28 });
  const washer = new THREE.Mesh(new THREE.CylinderGeometry(r * 1.35, r * 1.35, 1.5, 24), steel);
  washer.rotation.x = Math.PI / 2;
  const head = new THREE.Mesh(new THREE.CylinderGeometry(r * 0.92, r, r * 0.7, 6), steel);
  head.rotation.x = Math.PI / 2; head.position.z = r * 0.4;
  const dimple = new THREE.Mesh(new THREE.CylinderGeometry(r * 0.38, r * 0.38, 0.6, 16),
    new THREE.MeshStandardMaterial({ color: 0x55585d, metalness: 1, roughness: 0.5 }));
  dimple.rotation.x = Math.PI / 2; dimple.position.z = r * 0.76;
  g.add(washer, head, dimple);
  return g;
}

export function led(r = 7, color = 0x35e06a) {
  const g = new THREE.Group();
  const bezel = new THREE.Mesh(new THREE.TorusGeometry(r * 1.15, r * 0.3, 12, 28),
    new THREE.MeshStandardMaterial({ color: 0x8d9198, metalness: 1, roughness: 0.3 }));
  const dome = new THREE.Mesh(new THREE.SphereGeometry(r, 24, 16, 0, Math.PI * 2, 0, Math.PI / 2),
    new THREE.MeshBasicMaterial({ color, toneMapped: false }));
  dome.rotation.x = Math.PI / 2;
  const glint = new THREE.Mesh(new THREE.SphereGeometry(r * 0.28, 12, 8), new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.55, toneMapped: false }));
  glint.position.set(-r * 0.3, r * 0.3, r * 0.72);
  g.add(bezel, dome, glint);
  g.userData.setColor = (c) => dome.material.color.setHex(c);
  return g;
}

function faceTexture(size, max, redFrom, label) {
  const c = document.createElement('canvas');
  c.width = c.height = size;
  const g = c.getContext('2d'), R = size / 2;
  const grad = g.createRadialGradient(R, R, R * 0.1, R, R, R);
  grad.addColorStop(0, '#191b1e'); grad.addColorStop(1, '#0a0b0c');
  g.fillStyle = grad; g.beginPath(); g.arc(R, R, R, 0, Math.PI * 2); g.fill();
  g.textAlign = 'center'; g.textBaseline = 'middle';
  const a0 = Math.PI * 0.75, sweep = Math.PI * 1.5;
  for (let i = 0; i <= 10; i++) {
    const a = a0 + sweep * (i / 10), v = Math.round(max * i / 10);
    g.fillStyle = v >= redFrom ? '#ff6b1a' : '#e8e9ea';
    g.font = `700 ${size * 0.085}px "Arial Narrow", Arial, sans-serif`;
    g.fillText(String(v), R + Math.cos(a) * R * 0.62, R + Math.sin(a) * R * 0.62);
  }
  g.fillStyle = '#ff6b1a';
  g.font = `800 ${size * 0.075}px "Arial Narrow", Arial, sans-serif`;
  g.fillText('BILLET', R, R * 0.66);
  g.fillStyle = '#9a9da2';
  g.font = `600 ${size * 0.058}px Arial, sans-serif`;
  g.fillText(label, R, R * 1.30);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 8;
  return t;
}

// Tachometer: machined bezel, raised 3D ticks, glowing redline blocks, a needle that moves.
export function tachometer(r = 110, { max = 100, redFrom = 80, label = 'LOAD %' } = {}) {
  const g = new THREE.Group();
  const bezel = new THREE.Mesh(new THREE.TorusGeometry(r, r * 0.1, 20, 72), metal(0x5a5f66, 0.3));
  const ring = new THREE.Mesh(new THREE.TorusGeometry(r * 0.885, r * 0.016, 10, 72), glow(ORANGE));
  ring.position.z = 2;
  const face = new THREE.Mesh(new THREE.CircleGeometry(r * 0.92, 64),
    new THREE.MeshStandardMaterial({ map: faceTexture(512, max, redFrom, label), roughness: 0.8, metalness: 0.0, color: 0xbbbbbb }));
  face.position.z = -r * 0.05;
  g.add(bezel, ring, face);
  const a0 = Math.PI * 1.25, sweep = -Math.PI * 1.5;
  const tickMat = new THREE.MeshStandardMaterial({ color: 0xe9eaec, metalness: 0.6, roughness: 0.35 });
  for (let i = 0; i <= 50; i++) {
    const major = i % 5 === 0, v = max * i / 50, a = a0 + sweep * (i / 50);
    const len = major ? r * 0.12 : r * 0.06;
    const tick = new THREE.Mesh(new THREE.BoxGeometry(len, major ? r * 0.022 : r * 0.012, r * 0.03), v >= redFrom ? glow(ORANGE) : tickMat);
    const rr = r * 0.84 - len / 2;
    tick.position.set(Math.cos(a) * rr, Math.sin(a) * rr, 0);
    tick.rotation.z = a;
    g.add(tick);
  }
  const needle = new THREE.Group();
  const blade = new THREE.Mesh(new THREE.BoxGeometry(r * 0.78, r * 0.03, r * 0.025), glow(0xff3d0a));
  blade.position.x = r * 0.27;
  const tail = new THREE.Mesh(new THREE.BoxGeometry(r * 0.2, r * 0.055, r * 0.025), metal(0x2b2d30, 0.5));
  tail.position.x = -r * 0.14;
  needle.add(blade, tail);
  needle.position.z = r * 0.06;
  const hub = new THREE.Mesh(new THREE.CylinderGeometry(r * 0.1, r * 0.12, r * 0.09, 32), metal(0x6b7078, 0.25));
  hub.rotation.x = Math.PI / 2; hub.position.z = r * 0.07;
  g.add(needle, hub);
  const glass = new THREE.Mesh(new THREE.CircleGeometry(r * 0.92, 48),
    new THREE.MeshPhysicalMaterial({ color: 0xffffff, transparent: true, opacity: 0.07, roughness: 0.05, metalness: 0, clearcoat: 1 }));
  glass.position.z = r * 0.11;
  g.add(glass);
  let shown = 0, target = 0;
  g.userData.set = (v) => { target = Math.max(0, Math.min(max, v)); };
  g.userData.tick = (dt) => {
    shown += (target - shown) * Math.min(1, dt * 5);
    needle.rotation.z = a0 + sweep * (shown / max);
  };
  g.userData.tick(1);
  return g;
}

// Knob: knurled grip, bright cap, glowing pointer. Turn it by dragging.
export function knob(r = 34) {
  const g = new THREE.Group();
  const base = new THREE.Mesh(new THREE.TorusGeometry(r * 1.12, r * 0.07, 12, 48), glow(ORANGE));
  const body = new THREE.Group();
  const grip = new THREE.Mesh(new THREE.CylinderGeometry(r * 0.92, r, r * 0.7, 40, 1), metal(0x4a4e55, 0.35));
  grip.rotation.x = Math.PI / 2; grip.position.z = r * 0.35;
  body.add(grip);
  const ridgeMat = metal(0x2e3136, 0.5);
  for (let i = 0; i < 28; i++) {
    const a = (i / 28) * Math.PI * 2;
    const ridge = new THREE.Mesh(new THREE.BoxGeometry(r * 0.07, r * 0.12, r * 0.62), ridgeMat);
    ridge.position.set(Math.cos(a) * r * 0.97, Math.sin(a) * r * 0.97, r * 0.35);
    ridge.rotation.z = a;
    body.add(ridge);
  }
  const cap = new THREE.Mesh(new THREE.CylinderGeometry(r * 0.78, r * 0.86, r * 0.12, 40),
    new THREE.MeshStandardMaterial({ color: 0x4a4e55, map: brushedMaps(), metalness: 0.7, roughness: 0.6 }));
  cap.rotation.x = Math.PI / 2; cap.position.z = r * 0.74;
  const pointer = new THREE.Mesh(new THREE.BoxGeometry(r * 0.1, r * 0.42, r * 0.05), glow(ORANGE));
  pointer.position.set(0, r * 0.5, r * 0.81);
  body.add(cap, pointer);
  g.add(base, body);
  g.userData.setValue = (v) => { body.rotation.z = (0.5 - v) * Math.PI * 1.5; };
  g.userData.setValue(0.68);
  return g;
}

// Turbo: compressor housing, twelve swept blades on a hub, intake lip. The wheel spins with load.
export function turbo(r = 46) {
  const g = new THREE.Group();
  const alloy = metal(0x8b9099, 0.3);
  const housing = new THREE.Mesh(new THREE.TorusGeometry(r * 0.86, r * 0.3, 20, 56), alloy);
  const outlet = new THREE.Mesh(new THREE.CylinderGeometry(r * 0.3, r * 0.34, r * 0.9, 24), alloy);
  outlet.position.set(r * 1.0, r * 0.72, 0); outlet.rotation.z = -0.35;
  const flange = new THREE.Mesh(new THREE.TorusGeometry(r * 0.32, r * 0.06, 10, 24), metal(0x5d6168, 0.35));
  flange.position.set(r * 1.17, r * 1.14, 0); flange.rotation.set(Math.PI / 2, 0, -0.35, 'ZXY');
  const back = new THREE.Mesh(new THREE.CircleGeometry(r * 0.8, 40), new THREE.MeshStandardMaterial({ color: 0x0c0d0e, roughness: 0.9 }));
  back.position.z = -r * 0.12;
  const lip = new THREE.Mesh(new THREE.TorusGeometry(r * 0.6, r * 0.05, 12, 48), glow(ORANGE));
  lip.position.z = r * 0.24;
  g.add(housing, outlet, flange, back, lip);
  const wheel = new THREE.Group();
  const bladeMat = new THREE.MeshStandardMaterial({ color: 0xd4d7db, metalness: 1, roughness: 0.2, side: THREE.DoubleSide });
  const shape = new THREE.Shape();
  shape.moveTo(r * 0.12, -r * 0.02);
  shape.quadraticCurveTo(r * 0.36, r * 0.14, r * 0.56, r * 0.04);
  shape.lineTo(r * 0.56, -r * 0.03);
  shape.quadraticCurveTo(r * 0.34, r * 0.04, r * 0.12, -r * 0.07);
  const bladeGeo = new THREE.ExtrudeGeometry(shape, { depth: r * 0.2, bevelEnabled: false });
  for (let i = 0; i < 12; i++) {
    const b = new THREE.Mesh(bladeGeo, bladeMat);
    b.rotation.z = (i / 12) * Math.PI * 2;
    b.rotation.x = 0.35;
    const holder = new THREE.Group();
    holder.rotation.z = (i / 12) * Math.PI * 2;
    b.rotation.z = 0;
    holder.add(b);
    wheel.add(holder);
  }
  const hub = new THREE.Mesh(new THREE.ConeGeometry(r * 0.17, r * 0.34, 6), metal(0xb7babf, 0.2));
  hub.rotation.x = Math.PI / 2; hub.position.z = r * 0.2;
  wheel.add(hub);
  g.add(wheel);
  let speed = 0.6, target = 0.6;
  g.userData.setLoad = (pct) => { target = 0.4 + (pct / 100) * 14; };
  g.userData.tick = (dt) => { speed += (target - speed) * Math.min(1, dt * 2); wheel.rotation.z -= speed * dt; };
  return g;
}

// Raised metal key for buttons; lights up orange when it is the main action.
export function keycap(w, h, primary = false) {
  const g = new THREE.Group();
  const body = new THREE.Mesh(
    new THREE.ExtrudeGeometry(roundedRect(w, h, 8), { depth: 5, bevelEnabled: true, bevelSize: 2, bevelThickness: 2, bevelSegments: 2 }),
    primary ? new THREE.MeshStandardMaterial({ color: 0xe0530e, emissive: 0xb23c06, emissiveIntensity: 0.5, metalness: 0.35, roughness: 0.4 }) : metal(0x565b63, 0.34));
  g.add(body);
  return g;
}

// Piston: a bore with a piston that travels as work gets done. value 0..1.
export function piston(w, h) {
  const g = new THREE.Group();
  const r = h * 0.34, len = w - 8;
  const bore = new THREE.Mesh(new THREE.CylinderGeometry(r * 1.12, r * 1.12, len, 28, 1, true),
    new THREE.MeshStandardMaterial({ color: 0x4a4e55, metalness: 0.9, roughness: 0.5, side: THREE.BackSide }));
  bore.rotation.z = Math.PI / 2;
  const capGeo = new THREE.TorusGeometry(r * 1.12, r * 0.16, 10, 28);
  const steel = metal(0x7b8089, 0.3);
  for (const sx of [-1, 1]) {
    const cap = new THREE.Mesh(capGeo, steel);
    cap.rotation.y = Math.PI / 2; cap.position.x = sx * len / 2;
    g.add(cap);
  }
  const fill = new THREE.Mesh(new THREE.BoxGeometry(1, r * 0.5, 1), glow());
  fill.position.z = -r * 0.6;
  const head = new THREE.Group();
  const crown = new THREE.Mesh(new THREE.CylinderGeometry(r, r, r * 1.5, 28), metal(0xb9bdc3, 0.26));
  crown.rotation.z = Math.PI / 2;
  head.add(crown);
  for (const dx of [-0.45, -0.15, 0.15]) {
    const ringMesh = new THREE.Mesh(new THREE.TorusGeometry(r * 1.01, r * 0.05, 8, 28), metal(0x34373c, 0.5));
    ringMesh.rotation.y = Math.PI / 2; ringMesh.position.x = r * dx;
    head.add(ringMesh);
  }
  const rod = new THREE.Mesh(new THREE.CylinderGeometry(r * 0.24, r * 0.24, r * 1.3, 14), metal(0x8c9097, 0.3));
  rod.rotation.z = Math.PI / 2; rod.position.x = -r * 1.35;   // short wrist-pin stub: never leaves the bore
  head.add(rod);
  g.add(bore, fill, head);
  let shown = 0, target = 0;
  const place = () => {
    const x0 = -len / 2 + r, x1 = len / 2 - r, x = x0 + (x1 - x0) * shown;
    head.position.x = x;
    const fl = Math.max(0.001, x - x0);
    fill.scale.x = fl; fill.position.x = x0 + fl / 2 - r * 0.2;
  };
  g.userData.set = (v) => { target = Math.max(0, Math.min(1, v)); };
  g.userData.tick = (dt) => { shown += (target - shown) * Math.min(1, dt * 6); place(); };
  g.rotation.x = -0.25;
  place();
  return g;
}

// Gated shifter: a slotted plate and a lever with a ball. set(i) throws it to gear i.
export function shifter(w, h, positions = 3) {
  const g = new THREE.Group();
  const plate = new THREE.Mesh(
    new THREE.ExtrudeGeometry(roundedRect(w, h * 0.5, 8), { depth: 4, bevelEnabled: true, bevelSize: 2, bevelThickness: 2, bevelSegments: 2 }),
    metal(0x565b63, 0.32));
  plate.position.y = -h * 0.2;
  const slot = new THREE.Mesh(new THREE.BoxGeometry(w * 0.82, h * 0.09, 3), new THREE.MeshStandardMaterial({ color: 0x050505, roughness: 0.9 }));
  slot.position.set(0, -h * 0.2, 6);
  g.add(plate, slot);
  const span = w * 0.72, xs = [];
  for (let i = 0; i < positions; i++) {
    const x = positions === 1 ? 0 : -span / 2 + span * (i / (positions - 1));
    xs.push(x);
    const notch = new THREE.Mesh(new THREE.BoxGeometry(h * 0.09, h * 0.2, 3), new THREE.MeshStandardMaterial({ color: 0x050505, roughness: 0.9 }));
    notch.position.set(x, -h * 0.2, 6);
    g.add(notch);
  }
  const lever = new THREE.Group();
  const shaft = new THREE.Mesh(new THREE.CylinderGeometry(h * 0.035, h * 0.05, h * 0.6, 14), metal(0xc3c6cb, 0.22));
  shaft.position.y = h * 0.1;
  const ball = new THREE.Mesh(new THREE.SphereGeometry(h * 0.16, 24, 18),
    new THREE.MeshStandardMaterial({ color: 0xd9500f, metalness: 0.3, roughness: 0.35 }));
  ball.position.y = h * 0.42;
  const boot = new THREE.Mesh(new THREE.ConeGeometry(h * 0.13, h * 0.16, 16), new THREE.MeshStandardMaterial({ color: 0x15161a, roughness: 0.85 }));
  boot.position.y = -h * 0.14;
  lever.add(shaft, ball, boot);
  lever.position.z = 10;
  g.add(lever);
  let x = xs[0], target = xs[0];
  g.userData.set = (i) => { target = xs[Math.max(0, Math.min(positions - 1, i))]; };
  g.userData.tick = (dt) => {
    const d = target - x; x += d * Math.min(1, dt * 10);
    lever.position.x = x; lever.rotation.z = -d * 0.012;
  };
  g.userData.tick(1);
  return g;
}

// Five-spoke billet wheel with a tyre. Spins while something is working.
export function wheel(r = 40) {
  const g = new THREE.Group();
  const tyre = new THREE.Mesh(new THREE.TorusGeometry(r * 0.86, r * 0.2, 16, 48), new THREE.MeshStandardMaterial({ color: 0x0d0e10, roughness: 0.9 }));
  const rim = new THREE.Mesh(new THREE.TorusGeometry(r * 0.66, r * 0.06, 12, 48), metal(0xc9ccd1, 0.2));
  const spin = new THREE.Group();
  const spokeMat = metal(0xaeb2b8, 0.25);
  for (let i = 0; i < 5; i++) {
    const s = new THREE.Mesh(new THREE.BoxGeometry(r * 0.62, r * 0.13, r * 0.09), spokeMat);
    const a = (i / 5) * Math.PI * 2;
    s.position.set(Math.cos(a) * r * 0.34, Math.sin(a) * r * 0.34, 0); s.rotation.z = a;
    spin.add(s);
  }
  const hubMesh = new THREE.Mesh(new THREE.CylinderGeometry(r * 0.16, r * 0.18, r * 0.14, 20), glow());
  hubMesh.rotation.x = Math.PI / 2; hubMesh.position.z = r * 0.05;
  spin.add(hubMesh, rim);
  g.add(tyre, spin);
  let speed = 0, target = 0;
  g.userData.setBusy = (b) => { target = b ? 9 : 0; };
  g.userData.tick = (dt) => { speed += (target - speed) * Math.min(1, dt * 2.5); spin.rotation.z -= speed * dt; };
  g.rotation.set(-0.3, 0.45, 0);
  return g;
}
