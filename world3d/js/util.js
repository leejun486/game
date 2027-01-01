// 공용 도구: 난수, 노이즈, 색칠한 도형 조립
import * as THREE from 'three';
import { mergeGeometries } from '../vendor/jsm/utils/BufferGeometryUtils.js';

export function makeRng(seed) {
  let s = seed >>> 0;
  return () => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = Math.imul(s ^ (s >>> 15), 1 | s);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
export const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
export const lerp = (a, b, t) => a + (b - a) * t;
export const smooth = (a, b, v) => { const t = clamp((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
export const angleLerp = (a, b, t) => a + Math.atan2(Math.sin(b - a), Math.cos(b - a)) * t;

function hash(x, y) {
  let h = Math.imul(x, 374761393) + Math.imul(y, 668265263);
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}
// 값 노이즈, 결과는 -1..1
export function noise(x, y) {
  const xi = Math.floor(x), yi = Math.floor(y), fx = x - xi, fy = y - yi;
  const u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy);
  return lerp(lerp(hash(xi, yi), hash(xi + 1, yi), u), lerp(hash(xi, yi + 1), hash(xi + 1, yi + 1), u), v) * 2 - 1;
}
export const fbm = (x, y) => noise(x, y) * 0.6 + noise(x * 2.1 + 7, y * 2.1 + 3) * 0.28 + noise(x * 4.3, y * 4.3) * 0.12;

const _o = new THREE.Object3D();
export function mat(x = 0, y = 0, z = 0, rx = 0, ry = 0, rz = 0, sx = 1, sy = sx, sz = sx) {
  _o.position.set(x, y, z); _o.rotation.set(rx, ry, rz); _o.scale.set(sx, sy, sz); _o.updateMatrix();
  return _o.matrix.clone();
}
// 도형 하나를 단색으로 칠해 병합 가능한 꼴로 만든다
export function part(geo, color, m) {
  const g = geo.index ? geo.toNonIndexed() : geo.clone();
  g.deleteAttribute('uv');
  if (m) g.applyMatrix4(m);
  const n = g.attributes.position.count, c = new THREE.Color(color), a = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) a.set([c.r, c.g, c.b], i * 3);
  g.setAttribute('color', new THREE.BufferAttribute(a, 3));
  return g;
}
export const box = (w, h, d, color, ...m) => part(new THREE.BoxGeometry(w, h, d), color, mat(...m));
export const merge = (list) => mergeGeometries(list, false);

// 꼭짓점을 흔들어 만든 각진 돌. 위를 보는 면에는 이끼 색을 입힌다
export function rockGeo(rng, color = '#77797c', moss = '#6f9440') {
  const g = new THREE.IcosahedronGeometry(1, 2);
  const p = g.attributes.position, k = rng() * 50;
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i), y = p.getY(i), z = p.getZ(i);
    const r = 1 + noise(x * 1.7 + k, z * 1.7 + y * 2.3) * 0.28;
    p.setXYZ(i, x * r, Math.min(y * r, 0.72), z * r);
  }
  g.computeVertexNormals();
  const out = part(g, color), n = out.attributes.normal, c = out.attributes.color, m = new THREE.Color(moss), b = new THREE.Color(color);
  for (let i = 0; i < n.count; i += 3) {
    const t = n.getY(i) > 0.8 ? 0.75 : 0, s = 0.85 + rng() * 0.3;
    for (let j = 0; j < 3; j++) c.setXYZ(i + j, lerp(b.r, m.r, t) * s, lerp(b.g, m.g, t) * s, lerp(b.b, m.b, t) * s);
  }
  return out;
}
