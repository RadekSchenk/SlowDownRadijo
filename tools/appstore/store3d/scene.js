// The devices of the store cards in 3D: an iPhone, an iPad, an Android phone
// and a MacBook, built from plain shapes and lit by a soft studio.
import * as THREE from "three";
import { RoomEnvironment } from "three/addons/environments/RoomEnvironment.js";

const rounded = (w, h, r) => {
  const s = new THREE.Shape(), x = -w / 2, y = -h / 2;
  s.moveTo(x + r, y); s.lineTo(x + w - r, y); s.absarc(x + w - r, y + r, r, -Math.PI / 2, 0);
  s.lineTo(x + w, y + h - r); s.absarc(x + w - r, y + h - r, r, 0, Math.PI / 2);
  s.lineTo(x + r, y + h); s.absarc(x + r, y + h - r, r, Math.PI / 2, Math.PI);
  s.lineTo(x, y + r); s.absarc(x + r, y + r, r, Math.PI, Math.PI * 1.5);
  return s;
};
const flat = (w, h, r, material, z) => {
  const g = new THREE.ShapeGeometry(rounded(w, h, r), 48);
  const p = g.attributes.position, uv = g.attributes.uv;
  for (let i = 0; i < p.count; i++) uv.setXY(i, p.getX(i) / w + 0.5, p.getY(i) / h + 0.5);
  const m = new THREE.Mesh(g, material); m.position.z = z; return m;
};
const slab = (w, h, r, depth, bevel, material) => {
  const g = new THREE.ExtrudeGeometry(rounded(w - 2 * bevel, h - 2 * bevel, r - bevel), {
    depth: depth - 2 * bevel, bevelThickness: bevel, bevelSize: bevel, bevelSegments: 10, curveSegments: 48 });
  g.translate(0, 0, -(depth - 2 * bevel) / 2);
  return new THREE.Mesh(g, material);
};
const metal = (color, roughness = 0.28) => new THREE.MeshStandardMaterial({ color, metalness: 1, roughness });
const black = new THREE.MeshBasicMaterial({ color: 0x050408 });
const picture = (texture) => new THREE.MeshBasicMaterial({ map: texture, toneMapped: false });

// `shape`: iphone, android, ipad. The screen is 1 wide.
export function handheld(texture, shape) {
  const h = texture.image.height / texture.image.width, g = new THREE.Group();
  const s = {
    iphone: { rim: 0.022, edge: 0.036, r: 0.148, depth: 0.115, color: 0xb9b2c6 },
    android: { rim: 0.018, edge: 0.034, r: 0.098, depth: 0.115, color: 0x8f8aa0 },
    ipad: { rim: 0.008, edge: 0.034, r: 0.036, depth: 0.045, color: 0xb9b2c6 },
  }[shape];
  const out = s.rim + s.edge, z = s.depth / 2;
  const body = metal(s.color);
  g.add(slab(1 + 2 * out, h + 2 * out, s.r + out, s.depth, 0.018 * (shape === "ipad" ? 0.6 : 1), body));
  g.add(flat(1 + 2 * s.edge, h + 2 * s.edge, s.r + s.edge, black, z + 0.0006));
  g.add(flat(1, h, s.r, picture(texture), z + 0.0014));
  if (shape === "iphone") g.add(Object.assign(flat(0.285, 0.083, 0.0415, black, z + 0.0022), {}));
  if (shape === "iphone") g.children.at(-1).position.y = h / 2 - 0.074;
  if (shape === "android") { const c = flat(0.052, 0.052, 0.026, black, z + 0.0022); c.position.y = h / 2 - 0.055; g.add(c); }
  const button = (x, y, len) => { const b = slab(0.03, len, 0.012, 0.045, 0.006, body); b.position.set(x, y, 0); g.add(b); };
  const side = 0.5 + out;
  if (shape === "iphone") { button(-side, h * 0.27, 0.075); button(-side, h * 0.185, 0.14); button(-side, h * 0.1, 0.14); button(side, h * 0.16, 0.22); }
  if (shape === "android") { button(side, h * 0.2, 0.11); button(side, h * 0.08, 0.24); }
  return g;
}

function keyboard() {
  const c = document.createElement("canvas"); c.width = 2048; c.height = 860; const x = c.getContext("2d");
  x.fillStyle = "#17141f"; x.beginPath(); x.roundRect(0, 0, 2048, 860, 26); x.fill();
  const rows = [Array(14).fill(1), [...Array(13).fill(1), 1.5], [1.5, ...Array(13).fill(1)], [1.8, ...Array(11).fill(1), 1.8], [2.35, ...Array(10).fill(1), 2.35], [1, 1, 1, 1.25, 5.4, 1.25, 1, 1, 1, 1]];
  rows.forEach((row, i) => {
    const gap = 12, sum = row.reduce((a, b) => a + b), unit = (2048 - 28 - gap * (row.length - 1)) / sum;
    let left = 14; const top = 14 + i * 140, height = 128;
    row.forEach((k) => { x.fillStyle = "#070609"; x.beginPath(); x.roundRect(left, top, k * unit, height, 16); x.fill(); x.strokeStyle = "#2c2738"; x.lineWidth = 2; x.stroke(); left += k * unit + gap; });
  });
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 16; return t;
}

// The hinge is at the origin, the lid stands up from it, the screen is 1.6 × 1.
export function macbook(texture, open = 100) {
  const g = new THREE.Group(), aluminium = metal(0xa7a0b4, 0.36), sh = texture.image.height / texture.image.width * 1.6;
  const w = 1.6 + 0.09, lidH = sh + 0.12;
  const lid = new THREE.Group();
  const shell = slab(w, lidH, 0.05, 0.022, 0.006, aluminium); shell.position.y = lidH / 2; lid.add(shell);
  const glass = flat(w - 0.012, lidH - 0.012, 0.045, black, 0.0116); glass.position.y = lidH / 2; lid.add(glass);
  const screen = flat(1.6, sh, 0.016, picture(texture), 0.0124); screen.position.y = lidH / 2 + 0.014; lid.add(screen);
  lid.rotation.x = -THREE.MathUtils.degToRad(open - 90); lid.position.y = 0.012; g.add(lid);
  const depth = 1.17, base = new THREE.Group();
  const deck = slab(w, depth, 0.05, 0.042, 0.012, aluminium); base.add(deck);
  const keys = flat(1.44, 0.605, 0.018, new THREE.MeshStandardMaterial({ map: keyboard(), roughness: 0.8 }), 0.0215); keys.position.y = depth / 2 - 0.44; base.add(keys);
  const pad = flat(0.62, 0.38, 0.02, metal(0x8f889c, 0.45), 0.0215); pad.position.y = -depth / 2 + 0.23; base.add(pad);
  const notch = flat(0.26, 0.02, 0.009, metal(0x4a4557, 0.5), 0.0216); notch.position.y = -depth / 2 + 0.006; base.add(notch);
  base.rotation.x = -Math.PI / 2; base.position.set(0, -0.021, depth / 2 + 0.006); g.add(base);
  return g;
}

export const load = (url) => new Promise((done, fail) => new THREE.TextureLoader().load(url, (t) => {
  t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 16; done(t); }, undefined, fail));

// Draws `object` on a transparent canvas; `view`: field of view, distance, look at.
export function draw(canvas, object, { fov = 20, z = 8, x = 0, y = 0, cameraY = 0, light = 1 } = {}) {
  const width = canvas.width, height = canvas.height;
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, preserveDrawingBuffer: true });
  renderer.setPixelRatio(1);
  // Twice the size, scaled down by the page: smooth edges and sharp text.
  renderer.setSize(width, height, false);
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  const scene = new THREE.Scene();
  scene.environment = new THREE.PMREMGenerator(renderer).fromScene(new RoomEnvironment(), 0.03).texture;
  scene.environmentIntensity = 0.55 * light;
  const key = new THREE.DirectionalLight(0xfff1e6, 1.6); key.position.set(3, 5, 6); scene.add(key);
  const red = new THREE.DirectionalLight(0xff4a6a, 3.2); red.position.set(-6, 1, 2); scene.add(red);
  const violet = new THREE.DirectionalLight(0x8a5cff, 3.2); violet.position.set(6, -2, 1); scene.add(violet);
  scene.add(object);
  const camera = new THREE.PerspectiveCamera(fov, width / height, 0.1, 100);
  camera.position.set(x, y + cameraY, z); camera.lookAt(x, y, 0);
  renderer.render(scene, camera);
}
export { THREE };
