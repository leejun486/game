// 지형, 돌 광장, 풀과 꽃, 나무, 연못
import * as THREE from 'three';
import { makeRng, clamp, lerp, smooth, noise, fbm, mat, part, box, merge, rockGeo } from './util.js';

export const HALF = 80;
export const POND = { x: 25, z: -20, r: 8 };
export const WATER_Y = -0.45;
export const STONES = [{ x: -38, z: -9, name: '바람 문양 표식석' }, { x: -27, z: 27, name: '뿌리 문양 표식석' }];
export const NPC_POS = { x: 8.3, z: 2.9 };
const PATHS = [
  [[-6, -1], [-20, -6], [-30, -5], [-38, -8]],
  [[-20, -6], [-26, 8], [-27, 26]],
  [[6, 2], [20, 8], [34, 6], [52, 14], [74, 12]],
  [[-1.5, -6], [-3, -22], [8, -36], [2, -52], [6, -72]],
  [[-1, 13], [4, 24], [-2, 40]],
];

function pathDist(x, z) {
  let best = 1e9;
  for (const p of PATHS) for (let i = 0; i < p.length - 1; i++) {
    const [ax, az] = p[i], [bx, bz] = p[i + 1], dx = bx - ax, dz = bz - az;
    const t = clamp(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1);
    best = Math.min(best, Math.hypot(x - ax - dx * t, z - az - dz * t));
  }
  return best;
}
// 0 = 풀밭, 1 = 흙
export function dirtAt(x, z) {
  const r = Math.hypot(x, z), n = noise(x * 0.55, z * 0.55) * 1.3 + noise(x * 1.9, z * 1.9) * 0.4;
  const plaza = smooth(7.3 + n * 1.1 - z * 0.07, 6.9 + n * 1.1 - z * 0.07, r);
  const road = smooth(2 + n * 0.5, 1.4 + n * 0.5, pathDist(x, z));
  const pond = smooth(POND.r + 1.6, POND.r + 0.6, Math.hypot(x - POND.x, z - POND.z) + n * 0.5);
  return Math.max(plaza, road, pond);
}
export function heightAt(x, z) {
  const r = Math.hypot(x, z), d = Math.hypot(x - POND.x, z - POND.z);
  let h = (fbm(x * 0.045, z * 0.045) + 0.25) * 4.2 * smooth(9, 40, r);
  h *= smooth(POND.r, POND.r + 11, d);
  h += smooth(60, 82, Math.max(Math.abs(x), Math.abs(z))) * 9;
  h += smooth(-16, -62, z) * 7 * smooth(POND.r, POND.r + 11, d);
  return lerp(h, -1.7, smooth(POND.r + 1, POND.r - 4, d));
}
export function regionAt(x, z) {
  if (Math.hypot(x, z) < 13) return '바람맞이 광장';
  if (Math.hypot(x - POND.x, z - POND.z) < 15) return '물거울 못';
  if (z > 18) return '버섯 들판';
  if (x < -16) return '솔숲 옛길';
  if (z < -26) return '멧돼지 등성이';
  return '솔바람 언덕';
}

const colliders = [], grid = new Map();
export function addCollider(x, z, r) {
  const c = { x, z, r }; colliders.push(c);
  const k = Math.floor(x / 8) + ',' + Math.floor(z / 8);
  (grid.get(k) || grid.set(k, []).get(k)).push(c);
}
// 장애물 밖으로 밀어내고 지도 가장자리와 깊은 물을 막는다
export function collide(p, rad) {
  const gx = Math.floor(p.x / 8), gz = Math.floor(p.z / 8);
  for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) for (const c of grid.get((gx + i) + ',' + (gz + j)) || []) {
    const dx = p.x - c.x, dz = p.z - c.z, d = Math.hypot(dx, dz) || 0.001, m = c.r + rad;
    if (d < m) { p.x = c.x + dx / d * m; p.z = c.z + dz / d * m; }
  }
  const dx = p.x - POND.x, dz = p.z - POND.z, d = Math.hypot(dx, dz) || 0.001, m = POND.r - 1;
  if (d < m) { p.x = POND.x + dx / d * m; p.z = POND.z + dz / d * m; }
  p.x = clamp(p.x, -66, 66); p.z = clamp(p.z, -66, 66);
}

// 셰이더가 함께 쓰는 값
export const shared = {
  uTime: { value: 0 }, uPlayer: { value: new THREE.Vector3() },
  uPScreen: { value: new THREE.Vector4(0, 0, 100, 20) },
};

function grassMaterial() {
  const m = new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide });
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, { uTime: shared.uTime, uPlayer: shared.uPlayer });
    s.vertexShader = 'uniform float uTime; uniform vec3 uPlayer;\n' + s.vertexShader.replace('#include <project_vertex>', `
      vec4 wpos = instanceMatrix * vec4(transformed, 1.0);
      vec3 root = instanceMatrix[3].xyz;
      float bend = max(position.y, 0.0);
      float gust = sin(uTime * 0.7 + root.x * 0.12 + root.z * 0.08) * 0.5 + 0.5;
      wpos.x += bend * (sin(uTime * 2.2 + root.x * 0.7 + root.z * 0.5) * 0.08 + gust * 0.16);
      wpos.z += bend * cos(uTime * 1.7 + root.z * 0.6) * 0.06;
      vec2 away = root.xz - uPlayer.xz; float ad = length(away);
      float push = smoothstep(1.1, 0.2, ad) * bend;
      wpos.xz += away / max(ad, 0.01) * push * 0.7; wpos.y -= push * 0.35;
      vec4 mvPosition = modelViewMatrix * wpos;
      gl_Position = projectionMatrix * mvPosition;`);
    // 잎의 앞뒤 면이 같은 밝기를 갖게 해서 풀밭이 얼룩지지 않게 한다
    s.fragmentShader = s.fragmentShader.replace('#include <normal_fragment_begin>', '#include <normal_fragment_begin>\n normal = normalize(vNormal);');
  };
  return m;
}
// 플레이어를 가리는 나무와 바위는 점무늬로 비쳐 보이게 한다
const GRAIN = `
  float h31(vec3 p){ p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yzx + 33.33); return fract((p.x + p.y) * p.z); }
  float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h31(vec3(i, 1.0)), h31(vec3(i + vec2(1, 0), 1.0)), f.x), mix(h31(vec3(i + vec2(0, 1), 1.0)), h31(vec3(i + vec2(1, 1), 1.0)), f.x), f.y); }
`;
const WPOS = `#include <begin_vertex>
  #ifdef USE_INSTANCING
    vWp = (modelMatrix * instanceMatrix * vec4(transformed, 1.0)).xyz;
  #else
    vWp = (modelMatrix * vec4(transformed, 1.0)).xyz;
  #endif`;
export function propMaterial({ floor = false, ...opt } = {}) {
  const m = new THREE.MeshLambertMaterial({ vertexColors: true, ...opt });
  if (floor) {
    m.onBeforeCompile = (s) => {
      s.vertexShader = 'varying vec3 vWp;\n' + s.vertexShader.replace('#include <begin_vertex>', WPOS);
      s.fragmentShader = 'varying vec3 vWp;' + GRAIN + s.fragmentShader.replace('#include <color_fragment>', `#include <color_fragment>
        vec3 q = floor(vWp * 15.0 + 0.01);
        diffuseColor.rgb *= 0.84 + 0.2 * h31(q) + 0.16 * vn(q.xz * 0.16);
        float cr = abs(vn(q.xz * 0.11 + 9.0) - 0.5); if (cr < 0.013) diffuseColor.rgb *= 0.72;
        float ms = vn(q.xz * 0.09 + 40.0) * 0.7 + h31(q + 7.0) * 0.3; if (ms > 0.77) diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.1, 0.26, 0.07), 0.8);`);
    };
    m.customProgramCacheKey = () => 'floor';
    return m;
  }
  m.onBeforeCompile = (s) => {
    s.uniforms.uPScreen = shared.uPScreen;
    s.vertexShader = 'varying vec3 vWp;\n' + s.vertexShader.replace('#include <begin_vertex>', WPOS);
    s.fragmentShader = 'varying vec3 vWp; uniform vec4 uPScreen;' + GRAIN + s.fragmentShader.replace('#include <color_fragment>', `#include <color_fragment>
      diffuseColor.rgb *= 0.8 + 0.34 * h31(floor(vWp * 13.0 + 0.01));`).replace('#include <clipping_planes_fragment>', `
      if (vViewPosition.z < uPScreen.w - 1.2) {
        float pd = length(gl_FragCoord.xy - uPScreen.xy) / uPScreen.z;
        vec2 q = mod(floor(gl_FragCoord.xy), 4.0);
        float th = mod(q.x * 5.0 + q.y * 7.0 + q.x * q.y * 3.0, 16.0) / 16.0;
        if (pd < 1.0 && th < 0.85 * smoothstep(1.0, 0.55, pd)) discard;
      }
      if (vViewPosition.z < 7.0) { vec2 q = mod(floor(gl_FragCoord.xy), 4.0); if (mod(q.x * 5.0 + q.y * 7.0 + q.x * q.y * 3.0, 16.0) / 16.0 < smoothstep(7.0, 3.5, vViewPosition.z)) discard; }`);
  };
  return m;
}

function bladeQuad(out, x, z, ang, w, h, lean, c0, c1) {
  const cx = Math.cos(ang) * w / 2, cz = Math.sin(ang) * w / 2, lx = -Math.sin(ang) * lean, lz = Math.cos(ang) * lean;
  const a = [x - cx, 0, z - cz], b = [x + cx, 0, z + cz];
  const c = [x + cx * 0.6 + lx, h, z + cz * 0.6 + lz], d = [x - cx * 0.6 + lx, h, z - cz * 0.6 + lz];
  for (const [v, col] of [[a, c0], [b, c0], [c, c1], [a, c0], [c, c1], [d, c1]]) { out.pos.push(...v); out.col.push(...col); out.nor.push(0, 1, 0); }
}
function toGeo(o) {
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(o.pos, 3));
  g.setAttribute('normal', new THREE.Float32BufferAttribute(o.nor, 3));
  g.setAttribute('color', new THREE.Float32BufferAttribute(o.col, 3));
  return g;
}
function grassGeo(rng) {
  const o = { pos: [], col: [], nor: [] };
  for (let i = 0; i < 12; i++) bladeQuad(o, (rng() - 0.5) * 0.56, (rng() - 0.5) * 0.56, rng() * 3.14, 0.045, 0.13 + rng() * 0.22, (rng() - 0.5) * 0.16, [0.5, 0.6, 0.5], [1.15, 1.15, 1]);
  return toGeo(o);
}
function flowerGeo(rng) {
  const o = { pos: [], col: [], nor: [] }, heads = [];
  const bud = new THREE.CylinderGeometry(0.5, 0.5, 1, 3, 1, true);
  for (let i = 0; i < 7; i++) {
    const x = (rng() - 0.5) * 0.58, z = (rng() - 0.5) * 0.58, h = 0.15 + rng() * 0.22;
    bladeQuad(o, x, z, rng() * 3.14, 0.045, h, 0, [0.3, 0.55, 0.3], [0.45, 0.75, 0.4]);
    for (let k = 0; k < 2; k++) heads.push(part(bud, k ? '#ffffff' : '#d2d2d2', mat(x + (rng() - 0.5) * 0.03, h + 0.03 + k * 0.1, z, 0, rng() * 6, 0, 0.078 - k * 0.018, 0.095, 0.078 - k * 0.018)));
  }
  const g = merge([toGeo(o), ...heads]), n = g.attributes.normal;
  for (let i = 0; i < n.count; i++) n.setXYZ(i, n.getX(i) * 0.35, 0.9, n.getZ(i) * 0.35);
  return g;
}

// 잎 뭉치: 어두운 속심 위에 작은 뾰족 잎을 촘촘히 꽂는다
function leafClump(list, rng, x, y, z, rx, ry, rz, n, dark, light, size) {
  const core = part(new THREE.IcosahedronGeometry(0.86, 1), dark, mat(x, y, z, 0, 0, 0, rx, ry, rz));
  list.push(core);
  const cone = new THREE.ConeGeometry(0.5, 1, 4, 1, true), q = new THREE.Quaternion(), up = new THREE.Vector3(0, 1, 0);
  const d = new THREE.Vector3(), m = new THREE.Matrix4(), cd = new THREE.Color(dark), cl = new THREE.Color(light), c = new THREE.Color();
  for (let i = 0; i < n; i++) {
    const v = 1 - 2 * (i + 0.5) / n, a = i * 2.39996 + rng() * 0.5, h = Math.sqrt(1 - v * v);
    d.set(Math.cos(a) * h, v, Math.sin(a) * h);
    const px = x + d.x * rx * 0.88, py = y + d.y * ry * 0.88, pz = z + d.z * rz * 0.88;
    const dir = d.clone().multiplyScalar(0.9).add(new THREE.Vector3((rng() - 0.5) * 0.7, 0.25, (rng() - 0.5) * 0.7)).normalize();
    q.setFromUnitVectors(up, dir);
    const s = size * (0.8 + rng() * 0.5);
    m.compose(new THREE.Vector3(px, py, pz), q, new THREE.Vector3(s, s * 1.25, s));
    c.copy(cd).lerp(cl, clamp(v * 0.5 + 0.5 + (rng() - 0.5) * 0.35, 0, 1));
    const g = part(cone, c, m), nr = g.attributes.normal;
    for (let k = 0; k < nr.count; k++) nr.setXYZ(k, d.x * 0.8 + nr.getX(k) * 0.3, d.y * 0.8 + 0.25 + nr.getY(k) * 0.3, d.z * 0.8 + nr.getZ(k) * 0.3);
    list.push(g);
  }
}
function limb(list, pts, r0, r1, color) {
  for (let i = 0; i < pts.length - 1; i++) {
    const a = new THREE.Vector3(...pts[i]), b = new THREE.Vector3(...pts[i + 1]), d = b.clone().sub(a), len = d.length();
    const t0 = i / (pts.length - 1), t1 = (i + 1) / (pts.length - 1);
    const q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.normalize());
    const m = new THREE.Matrix4().compose(a.add(b).multiplyScalar(0.5), q, new THREE.Vector3(1, 1, 1));
    list.push(part(new THREE.CylinderGeometry(lerp(r0, r1, t1), lerp(r0, r1, t0), len * 1.1, 6), color, m));
  }
}
function bonsaiGeo(rng) {
  const l = [], s = rng() < 0.5 ? 1 : -1;
  limb(l, [[0, -0.3, 0], [0.15 * s, 1, 0], [-0.25 * s, 2.1, 0.1], [0.1 * s, 3.3, 0]], 0.3, 0.14, '#8a4a32');
  limb(l, [[-0.2 * s, 1.9, 0], [-1.3 * s, 2.7, 0.2]], 0.14, 0.08, '#7c4230');
  limb(l, [[0, 2.5, 0], [1.2 * s, 3, -0.2]], 0.13, 0.08, '#7c4230');
  for (const [x, y, z, r, n] of [[0, 3.75, 0, 1.35, 130], [-1.5 * s, 2.95, 0.2, 1, 90], [1.45 * s, 3.2, -0.2, 1, 90], [0.3 * s, 3.2, 0.9, 0.85, 70], [-0.3 * s, 3.3, -0.9, 0.85, 70]])
    leafClump(l, rng, x, y, z, r, r * 0.45, r, Math.round(n * 1.9), '#0d3a38', '#2f8a68', 0.21);
  return merge(l);
}
function firGeo(rng) {
  const l = [];
  limb(l, [[0, -0.3, 0], [0, 1.2, 0]], 0.22, 0.18, '#5d3b2a');
  for (let i = 0; i < 5; i++) { const t = i / 4; leafClump(l, rng, 0, 0.95 + i * 0.72, 0, lerp(1.35, 0.32, t), 0.62, lerp(1.35, 0.32, t), Math.round(lerp(190, 45, t)), '#0d3b42', '#2f7f74', 0.23); }
  return merge(l);
}
function roundGeo(rng, dark, light) {
  const l = [];
  limb(l, [[0, -0.3, 0], [0.1, 1.2, 0], [0, 2.4, 0.1]], 0.28, 0.16, '#6a4431');
  for (const [x, y, z, r, n] of [[0, 3.5, 0, 1.45, 150], [-1, 2.8, 0.3, 1, 90], [1, 2.9, 0.1, 1.05, 90], [0.1, 2.8, 1, 0.9, 70], [0, 3, -0.95, 0.95, 70]])
    leafClump(l, rng, x, y, z, r, r * 0.85, r, Math.round(n * 1.6), dark, light, 0.26);
  return merge(l);
}

function groundTexture() {
  const N = 1024, cv = document.createElement('canvas'); cv.width = cv.height = N;
  const ctx = cv.getContext('2d'), img = ctx.createImageData(N, N), d = img.data, rng = makeRng(5);
  for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
    const x = (i / N - 0.5) * 2 * HALF, z = (j / N - 0.5) * 2 * HALF, k = (j * N + i) * 4;
    const dirt = dirtAt(x, z), n = noise(x * 0.16, z * 0.16) * 0.5 + 0.5, v = 0.9 + rng() * 0.2;
    let r = lerp(74, 128, n), g = lerp(122, 156, n), b = lerp(44, 50, n);
    if (dirt > 0.45) { const p = rng(); r = 146; g = 120; b = 98; if (p < 0.15) { r = 126; g = 102; b = 82; } }
    d[k] = r * v; d[k + 1] = g * v; d[k + 2] = b * v; d[k + 3] = 255;
  }
  ctx.putImageData(img, 0, 0);
  return cv;
}

function buildPlaza(scene, rng) {
  const l = [], st = [], cols = ['#8d9ba0', '#7f8e94', '#9aa6a7', '#86949b', '#9ca7a5'];
  const wedge = (r0, r1, a0, a1, h, color, tilt) => {
    const s = new THREE.Shape(), n = Math.max(2, Math.ceil((a1 - a0) * r1 / 0.8));
    for (let i = 0; i <= n; i++) { const a = lerp(a0, a1, i / n); s[i ? 'lineTo' : 'moveTo'](Math.cos(a) * r1, Math.sin(a) * r1); }
    for (let i = n; i >= 0; i--) { const a = lerp(a0, a1, i / n); s.lineTo(Math.cos(a) * r0, Math.sin(a) * r0); }
    const g = new THREE.ExtrudeGeometry(s, { depth: h, bevelEnabled: false });
    l.push(part(g, color, mat(0, -0.08, 0, -Math.PI / 2 + tilt, 0, 0)));
  };
  const rings = [[0.05, 0.85, 4], [0.89, 1.8, 7], [1.84, 2.9, 11], [2.94, 4, 15], [4.05, 5.1, 20], [5.2, 5.7, 30]];
  rings.forEach(([r0, r1, n], ri) => {
    let a = rng();
    const end = a + Math.PI * 2, step = Math.PI * 2 / n;
    while (a < end - 0.01) {
      let b = a + step * (0.75 + rng() * 0.5); if (end - b < step * 0.5) b = end;
      const gap = 0.022 / r1;
      if (ri === 5 || rng() > 0.1) wedge(r0, r1, a + gap, b - gap, (ri === 5 ? 0.24 : 0.13) + rng() * 0.05, new THREE.Color(cols[Math.floor(rng() * 5)]).multiplyScalar(ri === 5 ? 0.78 : 0.95), (rng() - 0.5) * 0.004);
      a = b;
    }
  });
  // 광장 뒤쪽을 감싸는 무너진 돌담
  for (let a = -2.7; a < -0.62; a += 0.118) {
    if (Math.abs(a + 1.78) < 0.13) continue;
    const r = 10.2 + rng() * 0.2, x = Math.cos(a) * r, z = Math.sin(a) * r, rows = rng() < 0.25 ? 1 : 2;
    for (let i = 0; i < rows; i++) l.push(box(1.15 + rng() * 0.15, 0.42, 0.55 + rng() * 0.15, cols[Math.floor(rng() * 4)], x, heightAt(x, z) + 0.16 + i * 0.4, z, 0, -a + Math.PI / 2 + (rng() - 0.5) * 0.12, (rng() - 0.5) * 0.06));
    addCollider(x, z, 0.65);
  }
  // 가운데 선돌과 기울어진 석판
  const menhir = rockGeo(rng, '#c3c8ba', '#b4bf98'); menhir.applyMatrix4(mat(1.3, 1.1, -3.1, 0, 0.4, 0.04, 0.62, 1.55, 0.42)); st.push(menhir); addCollider(1.3, -3.1, 0.62);
  st.push(box(0.55, 2.1, 0.16, '#8796a6', -5.1, 0.75, -1.1, -0.1, 0.35, 0.5)); addCollider(-5.1, -1.1, 0.4);
  // 오른쪽의 주저앉은 기와지붕: 들보 위에 낡은 널을 층층이 얹는다
  const roof = new THREE.Matrix4().multiplyMatrices(mat(11.4, 1.5, -0.6, 0, -0.25, 0), mat(0, 0, 0, 0.12, 0, 0.5));
  const plank = (w, h, d, c, ...m) => { const g = box(w, h, d, c, ...m); g.applyMatrix4(roof); st.push(g); };
  for (let i = 0; i < 15; i++) {
    const z = -2.5 + i * 0.36, len = 5 + rng() * 1.6, c = ['#33455a', '#43586e', '#2b3b50', '#566c82'][Math.floor(rng() * 4)];
    plank(len, 0.13, 0.27, c, -0.2 - (len - 5) * 0.5, (i % 2) * 0.07, z, 0, (rng() - 0.5) * 0.06, (rng() - 0.5) * 0.04);
    for (let k = 0; k < 6; k++) plank(0.72, 0.09, 0.33, i % 2 ? '#3e5269' : '#2c3d52', 2.1 - k * 0.72, 0.16 + (k % 2) * 0.03, z, 0, 0, 0.09);
  }
  plank(6.6, 0.24, 0.24, '#5b4638', -0.3, -0.2, -1.9); plank(6.2, 0.24, 0.24, '#5b4638', -0.1, -0.2, 1.9); plank(0.4, 0.36, 6, '#2f3f52', 2.5, 0.28, 0);
  for (const [x, z, h, t] of [[12.9, -2.7, 2.9, 0.08], [13.1, 2.1, 2.5, -0.1], [10.2, -3.6, 1.3, 0.3], [9.7, -4.4, 2.6, -0.22]]) { st.push(box(0.3, h, 0.3, '#6a4634', x, h / 2, z, 0, 0.35, t)); addCollider(x, z, 0.35); }
  for (const [x, z, r] of [[11, -1.6, 1.2], [11.2, 0.4, 1.3], [12.8, -0.4, 1.6]]) addCollider(x, z, r);
  for (const [x, z] of [[-2.9, -7.6], [1.1, -7.9], [-9.2, -2.4]]) { st.push(part(new THREE.CylinderGeometry(0.5, 0.26, 0.28, 8), '#34363d', mat(x, 0.95, z))); st.push(box(0.12, 0.9, 0.12, '#34363d', x, 0.45, z)); addCollider(x, z, 0.4); }
  const sm = new THREE.Mesh(merge(st), propMaterial()); sm.castShadow = sm.receiveShadow = true; scene.add(sm);
  const m = new THREE.Mesh(merge(l), propMaterial({ floor: true })); m.castShadow = m.receiveShadow = true; scene.add(m);
}

function instanced(scene, geo, material, mats, colors, shadow) {
  const m = new THREE.InstancedMesh(geo, material, mats.length);
  mats.forEach((x, i) => { m.setMatrixAt(i, x); if (colors) m.setColorAt(i, colors[i]); });
  m.castShadow = shadow; m.receiveShadow = true; scene.add(m);
  return m;
}

export function buildWorld(scene, quality) {
  const rng = makeRng(20260);
  const canvas = groundTexture(), tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace; tex.magFilter = THREE.NearestFilter; tex.anisotropy = 4;
  const g = new THREE.PlaneGeometry(HALF * 2, HALF * 2, 160, 160).rotateX(-Math.PI / 2), p = g.attributes.position;
  for (let i = 0; i < p.count; i++) p.setY(i, heightAt(p.getX(i), p.getZ(i)));
  g.computeVertexNormals();
  const gmat = new THREE.MeshLambertMaterial({ map: tex });
  gmat.onBeforeCompile = (s) => {
    s.vertexShader = 'varying vec3 vWp;\n' + s.vertexShader.replace('#include <begin_vertex>', WPOS);
    s.fragmentShader = 'varying vec3 vWp;' + GRAIN + s.fragmentShader.replace('#include <map_fragment>', `#include <map_fragment>
      vec3 q = vec3(floor(vWp.xz * 17.0), 3.0); float h = h31(q), big = h31(vec3(floor(vWp.xz * 8.0), 5.0));
      if (diffuseColor.r > diffuseColor.g) {
        diffuseColor.rgb *= 0.8 + 0.3 * h + 0.18 * vn(vWp.xz * 1.3);
        if (h > 0.9) diffuseColor.rgb = vec3(0.5, 0.43, 0.34); if (big > 0.965) diffuseColor.rgb = vec3(0.42, 0.38, 0.32) * (0.8 + 0.3 * h);
      } else diffuseColor.rgb *= 0.8 + 0.35 * h;`);
  };
  const ground = new THREE.Mesh(g, gmat); ground.receiveShadow = true; scene.add(ground);
  buildPlaza(scene, rng);

  // 표식석
  const glyphs = STONES.map((s, i) => {
    const y = heightAt(s.x, s.z), r = makeRng(90 + i), sg = rockGeo(r, '#8f949b', '#7c9a5a');
    sg.applyMatrix4(mat(s.x, y + 1.1, s.z, 0, 0.2, 0, 0.85, 1.7, 0.45));
    const m = new THREE.Mesh(sg, propMaterial()); m.castShadow = m.receiveShadow = true; scene.add(m); addCollider(s.x, s.z, 0.8);
    const mm = new THREE.MeshBasicMaterial({ color: new THREE.Color(0.35, 0.75, 0.8), fog: false });
    const bars = i ? [[0, 0, 0.08, 0.9], [-0.2, -0.25, 0.08, 0.4], [0.2, -0.25, 0.08, 0.4], [0, 0.1, 0.5, 0.08]] : [[0, 0.3, 0.55, 0.08], [0.1, 0.1, 0.4, 0.08], [-0.05, -0.1, 0.55, 0.08], [0.24, 0.2, 0.08, 0.28]];
    const gl = new THREE.Mesh(merge(bars.map(([x, yy, w, h]) => box(w, h, 0.06, '#fff', x, yy, 0))), mm);
    gl.position.set(s.x + 0.05, y + 1.45, s.z + 0.55); gl.rotation.y = 0.1; scene.add(gl);
    return gl;
  });

  // 나무
  const free = (x, z, gap) => dirtAt(x, z) < 0.2 && Math.hypot(x, z) > 11.5 && !colliders.some((c) => Math.hypot(c.x - x, c.z - z) < gap) && Math.hypot(x - POND.x, z - POND.z) > POND.r + 2.5 && Math.hypot(x - NPC_POS.x, z - NPC_POS.z) > 4;
  const kinds = [bonsaiGeo(rng), bonsaiGeo(rng), firGeo(rng), roundGeo(rng, '#1c4f30', '#5d9c48'), roundGeo(rng, '#6d1020', '#d8323a')];
  const treeMats = kinds.map(() => []), propMat = propMaterial();
  const tree = (k, x, z, s) => { treeMats[k].push(mat(x, heightAt(x, z), z, 0, rng() * 6.28, 0, s)); addCollider(x, z, 0.38 * s); };
  tree(0, -8.2, -9.8, 0.95); tree(1, 3.9, -10.2, 0.88); tree(2, -11.3, -8.6, 0.72); tree(2, 6.6, -12.6, 0.72); tree(4, 5.6, -19, 1.05); tree(3, 9.6, -22, 1.5); tree(3, 13, -17, 1.25);
  tree(0, -6.2, 8.2, 0.74); tree(1, -7.9, 7.4, 0.7); tree(2, -3.4, 9, 0.5); tree(0, -14, 3, 1);
  const edge = [[0.3, 9.3, 1], [-0.9, 8.5, 0.5], [5, 8.9, 0.5], [9.2, 7.6, 0.9], [10.4, 6.8, 1.1], [7.6, -6.3, 0.3], [-7.5, -21, 2.6], [-5, -23, 3.2], [-10.5, -24, 2.8], [-1, -29, 3], [14, -29, 3.2], [-20, -19, 2.4]];
  { const g = rockGeo(rng, '#8b9190'); instanced(scene, g, propMat, edge.map(([x, z, r]) => mat(x, heightAt(x, z) + r * 0.1, z, 0, rng() * 6, 0, r * 1.25, r * (r > 2 ? 1.5 : 0.75), r)), null, true); edge.forEach(([x, z, r]) => addCollider(x, z, r)); }
  for (let i = 0; i < 900 && colliders.length < 340; i++) {
    const x = (rng() - 0.5) * 148, z = (rng() - 0.5) * 148, r = Math.max(Math.abs(x), Math.abs(z));
    const forest = fbm(x * 0.05 + 40, z * 0.05) + smooth(50, 70, r) * 0.9 + (x < -14 ? 0.15 : 0);
    if (forest < 0.12 && rng() > 0.06) continue;
    if (!free(x, z, 3.1)) continue;
    const t = rng(), k = x < -14 ? (t < 0.35 ? 0 : t < 0.6 ? 1 : t < 0.93 ? 2 : 3) : (t < 0.2 ? 0 : t < 0.3 ? 1 : t < 0.55 ? 2 : t < 0.93 ? 3 : 4);
    tree(k, x, z, 0.8 + rng() * 0.6);
  }
  kinds.forEach((k, i) => { if (treeMats[i].length) instanced(scene, k, propMat, treeMats[i], null, true); });

  // 바위
  for (let v = 0; v < 3; v++) {
    const ms = [];
    for (let i = 0; i < 34; i++) {
      const x = (rng() - 0.5) * 140, z = (rng() - 0.5) * 140, s = 0.3 + rng() * rng() * 1.5;
      if (!free(x, z, s + 1)) continue;
      ms.push(mat(x, heightAt(x, z) + s * 0.15, z, 0, rng() * 6, 0, s * 1.2, s * 0.8, s)); if (s > 0.45) addCollider(x, z, s * 1.02);
    }
    instanced(scene, rockGeo(rng), propMat, ms, null, true);
  }

  // 풀과 꽃: 칸별로 나눠 담아 화면 밖은 그리지 않는다
  const cells = new Map(), step = quality === 'low' ? 0.58 : 0.37, c = new THREE.Color();
  for (let x = -76; x < 76; x += step) for (let z = -76; z < 76; z += step) {
    const px = x + (rng() - 0.5) * step, pz = z + (rng() - 0.5) * step, rr = Math.hypot(px, pz);
    if (rr < 5.9 || dirtAt(px, pz) > 0.4) continue;
    const far = Math.max(Math.abs(px), Math.abs(pz)) > 58; if (far && rng() < 0.5) continue;
    const n1 = fbm(px * 0.11, pz * 0.11), n2 = fbm(px * 0.16 + 60, pz * 0.16), near = smooth(30, 9, rr);
    const t = rng();
    let type = 0;
    if (n1 > 0.1 - near * 0.42 && t < (0.34 + 0.26 * smooth(0.05, 0.4, n1)) * (0.45 + 0.55 * smooth(36, 12, rr))) { type = 1; c.setHSL(0.1 + rng() * 0.028, 0.8, 0.42 + rng() * 0.12); }
    if (n2 > 0.47 - near * 0.1 && t < 0.36 * (0.4 + 0.6 * smooth(36, 12, rr))) { type = 1; rng() < 0.72 ? c.setHSL(0.76 + rng() * 0.05, 0.6, 0.5) : c.setHSL(0.6, 0.8, 0.6); }
    if (!type && t > 0.994) { type = 1; c.setHSL(0, 0, 0.95); }
    if (!type) { const k = clamp(noise(px * 0.16, pz * 0.16) * 0.5 + 0.5 + (rng() - 0.5) * 0.3, 0, 1); c.setHSL(lerp(0.34, 0.195, k), lerp(0.5, 0.56, k), lerp(0.27, 0.42, k)); }
    const key = Math.floor(px / 19) + ',' + Math.floor(pz / 19) + ',' + type;
    const cell = cells.get(key) || cells.set(key, { type, m: [], c: [] }).get(key), s = 0.85 + rng() * 0.6;
    cell.m.push(mat(px, heightAt(px, pz) - 0.03, pz, 0, rng() * 6.28, 0, s * (step / 0.4), s * (type ? 1 : 0.95), s * (step / 0.4))); cell.c.push(c.clone());
  }
  const gm = grassMaterial(), geos = [grassGeo(rng), flowerGeo(rng)];
  const meadow = [];
  for (const [key, cell] of cells) {
    for (let i = cell.m.length - 1; i > 0; i--) { const j = Math.floor(rng() * (i + 1)); [cell.m[i], cell.m[j]] = [cell.m[j], cell.m[i]]; [cell.c[i], cell.c[j]] = [cell.c[j], cell.c[i]]; }
    const mesh = instanced(scene, geos[cell.type], gm, cell.m, cell.c, false); mesh.computeBoundingSphere();
    const [gx, gz] = key.split(',').map(Number); meadow.push({ mesh, full: cell.m.length, x: (gx + 0.5) * 19, z: (gz + 0.5) * 19 });
  }

  // 연못
  const wm = new THREE.MeshLambertMaterial({ color: '#2f86a8', transparent: true, opacity: 0.86 });
  wm.onBeforeCompile = (s) => {
    s.uniforms.uTime = shared.uTime;
    s.vertexShader = 'varying vec2 vW;\n' + s.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\n vW = position.xz;');
    s.fragmentShader = 'uniform float uTime; varying vec2 vW;\n' + s.fragmentShader.replace('#include <color_fragment>', `#include <color_fragment>
      vec2 q = floor(vW * 7.0) / 7.0;
      float w = sin(q.x * 2.3 + uTime * 0.9 + sin(q.y * 1.7 + uTime * 0.5) * 1.6) * sin(q.y * 3.1 - uTime * 0.7 + q.x);
      diffuseColor.rgb += vec3(0.25, 0.4, 0.42) * smoothstep(0.72, 0.9, w);
      float e = length(vW) / ${(POND.r + 0.6).toFixed(1)};
      diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.45, 0.78, 0.72), smoothstep(0.7, 1.0, e) * 0.5);`);
  };
  const water = new THREE.Mesh(new THREE.CircleGeometry(POND.r + 2, 40).rotateX(-Math.PI / 2), wm); water.position.set(POND.x, WATER_Y, POND.z); water.receiveShadow = true; scene.add(water);

  // 등불: 밤에 밝아진다
  const lampMat = new THREE.MeshBasicMaterial({ color: '#ffd98a' }), lamps = [], posts = [], heads = [];
  for (const [x, z] of [[-9.6, 1.2], [13.5, 4.2], [-22, -8.5], [-28.5, 12], [22, 5.3]]) {
    const y = heightAt(x, z);
    posts.push(box(0.14, 2.6, 0.14, '#4a3327', x, y + 1.3, z), box(0.7, 0.1, 0.1, '#4a3327', x + 0.3, y + 2.55, z), box(0.42, 0.08, 0.42, '#2e2a2c', x + 0.55, y + 2.42, z));
    heads.push(box(0.3, 0.38, 0.3, '#fff', x + 0.55, y + 2.18, z)); addCollider(x, z, 0.2);
  }
  const fires = [[-2.9, -7.6], [1.1, -7.9], [-9.2, -2.4]].map(([x, z]) => new THREE.Vector3(x, 1.15, z));
  const pm = new THREE.Mesh(merge(posts), propMat); pm.castShadow = true; scene.add(pm, new THREE.Mesh(merge(heads), lampMat));
  for (const [x, y, z] of [[-2.9, 2, -7.6], [1.1, 2, -7.9], [-9, 2.3, 1.3], [14, 2.3, 4.3]]) { const l = new THREE.PointLight('#ffb35c', 0, 15, 1.6); l.position.set(x, y, z); scene.add(l); lamps.push(l); }
  // 멀리 있는 풀은 성기게 그려 부담을 줄인다
  const thin = (x, z) => { for (const k of meadow) { const d = Math.hypot(k.x - x, k.z - z); k.mesh.count = Math.ceil(k.full * (d < 30 ? 1 : d < 48 ? 0.6 : 0.38)); } };
  return { thin, canvas, glyphs, lampMat, lamps, fires };
}
