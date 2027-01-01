// 각진 인형 캐릭터: 주인공, 길잡이, 몬스터
import * as THREE from 'three';
import { box, merge, part, mat } from './util.js';

const M = () => new THREE.MeshLambertMaterial({ vertexColors: true });
function joint(parent, x, y, z, geos, m) {
  const g = new THREE.Group(); g.position.set(x, y, z);
  const k = new THREE.Mesh(merge(geos), m); k.castShadow = true; k.receiveShadow = true;
  g.add(k); parent.add(g); return g;
}

export function makeHuman(o) {
  const root = new THREE.Group(), body = new THREE.Group(), m = M(); root.add(body);
  const { skin = '#f3c39c', hair, top, trim, pants, boots, cape } = o;
  const torso = joint(body, 0, 0.55, 0, [
    box(0.44, 0.46, 0.28, top, 0, 0.2, 0), box(0.5, 0.16, 0.34, top, 0, -0.04, 0),
    box(0.48, 0.07, 0.32, trim, 0, 0.06, 0), box(0.1, 0.1, 0.04, '#e9c55a', 0, 0.06, 0.17), box(0.3, 0.1, 0.32, trim, 0, 0.42, 0)], m);
  const headParts = [
    box(0.52, 0.46, 0.46, skin, 0, 0.24, 0),
    box(0.58, 0.18, 0.54, hair, 0, 0.47, -0.01), box(0.58, 0.42, 0.16, hair, 0, 0.3, -0.21),
    box(0.1, 0.3, 0.38, hair, -0.27, 0.36, -0.04), box(0.1, 0.3, 0.38, hair, 0.27, 0.36, -0.04),
    box(0.16, 0.12, 0.08, hair, -0.15, 0.4, 0.24), box(0.2, 0.18, 0.08, o.streak || hair, 0.04, 0.39, 0.245), box(0.1, 0.1, 0.08, hair, 0.22, 0.38, 0.23),
    box(0.16, 0.14, 0.2, hair, -0.1, 0.6, -0.05, 0, 0.3, 0.4), box(0.14, 0.14, 0.2, hair, 0.12, 0.6, 0.04, 0, -0.2, -0.3),
    box(0.075, 0.13, 0.02, '#2a2030', -0.12, 0.22, 0.235), box(0.075, 0.13, 0.02, '#2a2030', 0.12, 0.22, 0.235),
    box(0.03, 0.04, 0.02, '#ffffff', -0.105, 0.26, 0.245), box(0.03, 0.04, 0.02, '#ffffff', 0.135, 0.26, 0.245),
    box(0.08, 0.03, 0.01, '#e58f7c', -0.2, 0.13, 0.235), box(0.08, 0.03, 0.01, '#e58f7c', 0.2, 0.13, 0.235)];
  if (o.scarf) headParts.push(box(0.46, 0.12, 0.42, o.scarf, 0, 0, 0), box(0.14, 0.34, 0.07, o.scarf, -0.16, -0.16, -0.27));
  if (o.beard) headParts.push(box(0.4, 0.26, 0.12, hair, 0, 0.02, 0.22), box(0.24, 0.16, 0.1, hair, 0, -0.14, 0.22));
  if (o.hat) headParts.push(part(new THREE.CylinderGeometry(0.12, 0.72, 0.36, 10), '#c9a25c', mat(0, 0.68, 0)), part(new THREE.CylinderGeometry(0.73, 0.73, 0.04, 10), '#a8823f', mat(0, 0.5, 0)));
  const head = joint(torso, 0, 0.47, 0, headParts, m);
  const arm = (s) => joint(torso, s * 0.29, 0.36, 0, [box(0.16, 0.28, 0.18, top, 0, -0.12, 0), box(0.17, 0.07, 0.19, trim, 0, -0.25, 0), box(0.13, 0.13, 0.14, skin, 0, -0.33, 0)], m);
  const leg = (s) => joint(body, s * 0.12, 0.45, 0, [box(0.18, 0.28, 0.2, pants, 0, -0.13, 0), box(0.2, 0.2, 0.28, boots, 0, -0.35, 0.03)], m);
  const armL = arm(-1), armR = arm(1), legL = leg(-1), legR = leg(1);
  if (o.cloak) { // 잎을 겹친 듯한 짧은 망토
    const l = [], tones = [o.cloak, '#256f40', '#3b9c58'];
    for (let row = 0; row < 3; row++) for (let i = 0; i < 10; i++) { const a = i / 10 * 6.283 + row * 0.3, r = 0.25 + row * 0.07; if (Math.cos(a) > 0.8 && row > 0) continue; l.push(box(0.19, 0.24, 0.07, tones[(i + row) % 3], Math.sin(a) * r * 1.15, 0.36 - row * 0.17, Math.cos(a) * r * 0.95, -0.35, a, (i % 2 - 0.5) * 0.15)); }
    l.push(box(0.12, 0.12, 0.08, '#d8323a', 0.05, 0.1, -0.42), box(0.1, 0.1, 0.08, '#f0c24a', -0.12, 0.2, -0.38));
    joint(torso, 0, 0, 0, l, m);
  }
  let capeG;
  if (cape) capeG = joint(torso, 0, 0.42, -0.17, [box(0.56, 0.3, 0.06, cape, 0, -0.13, 0), box(0.64, 0.34, 0.06, cape, 0, -0.42, -0.02), box(0.66, 0.06, 0.07, trim, 0, -0.6, -0.02)], m);
  if (o.bow) {
    const b = [];
    for (let i = -4; i <= 4; i++) b.push(box(0.05, 0.16, 0.06, Math.abs(i) < 2 ? '#e0b45a' : '#7a4526', 0, i * 0.13, 0.14 - i * i * 0.014, i * 0.11, 0, 0));
    b.push(box(0.012, 1.04, 0.012, '#f4efe0', 0, 0, -0.07));
    const bow = joint(armL, 0, -0.34, 0.06, b, m); bow.rotation.x = Math.PI / 2;
    joint(torso, 0.1, 0.25, -0.26, [box(0.16, 0.5, 0.14, '#6d3c28', 0, 0, 0, 0, 0, -0.35), box(0.1, 0.14, 0.1, '#e8434a', 0.1, 0.3, 0, 0, 0, -0.35)], m);
  }
  root.userData = { body, torso, head, armL, armR, legL, legR, cape: capeG, m };
  return root;
}
export function animateHuman(root, t, speed, shoot, dash) {
  const u = root.userData, w = Math.min(1, speed), s = Math.sin(t * 11) * w;
  u.legL.rotation.x = s * 0.9; u.legR.rotation.x = -s * 0.9;
  u.armL.rotation.set(-s * 0.7, 0, -0.08); u.armR.rotation.set(s * 0.7, 0, 0.08);
  u.body.position.y = Math.abs(Math.cos(t * 11)) * 0.07 * w + Math.sin(t * 2.2) * 0.012;
  u.torso.rotation.set(w * 0.12 + dash * 0.5, 0, 0); u.head.rotation.x = -w * 0.06;
  if (shoot > 0) { u.armL.rotation.x = -1.5; u.armR.rotation.x = -1.35; u.armR.rotation.z = -0.45 * shoot; u.torso.rotation.y = -0.35 * shoot; }
  if (u.cape) u.cape.rotation.x = 0.12 + w * 0.55 + Math.sin(t * 7) * 0.07 * (0.3 + w) + dash * 0.4;
}

export const KINDS = {
  mushroom: { name: '버섯돌이', hp: 46, dmg: 8, speed: 2.3, xp: 18, gold: [4, 11], r: 0.45, h: 1.3 },
  boar: { name: '돌등 멧돼지', hp: 105, dmg: 15, speed: 3.3, xp: 38, gold: [10, 22], r: 0.65, h: 1.35 },
};
export function makeMonster(kind) {
  const root = new THREE.Group(), body = new THREE.Group(), m = M(), legs = []; root.add(body);
  if (kind === 'mushroom') {
    joint(body, 0, 0, 0, [
      box(0.42, 0.45, 0.4, '#f2e2c4', 0, 0.36, 0), box(0.07, 0.13, 0.02, '#33222a', -0.1, 0.4, 0.21), box(0.07, 0.13, 0.02, '#33222a', 0.1, 0.4, 0.21), box(0.1, 0.04, 0.02, '#a34a44', 0, 0.28, 0.21),
      box(0.98, 0.18, 0.94, '#c93a35', 0, 0.64, 0), box(0.82, 0.18, 0.78, '#dd4a3d', 0, 0.8, 0), box(0.5, 0.14, 0.48, '#e85f4b', 0, 0.94, 0),
      box(0.2, 0.05, 0.2, '#fff3dc', 0.22, 0.9, 0.18), box(0.16, 0.05, 0.16, '#fff3dc', -0.26, 0.9, -0.1), box(0.16, 0.16, 0.05, '#fff3dc', -0.24, 0.7, 0.46), box(0.05, 0.14, 0.18, '#fff3dc', 0.48, 0.68, 0)], m);
    for (const s of [-1, 1]) legs.push(joint(body, s * 0.12, 0.16, 0, [box(0.15, 0.17, 0.2, '#8a5a3c', 0, -0.07, 0.02)], m));
  } else {
    joint(body, 0, 0, 0, [
      box(0.72, 0.6, 1.15, '#5f4536', 0, 0.66, -0.05), box(0.56, 0.5, 0.42, '#6d503e', 0, 0.66, 0.66), box(0.3, 0.22, 0.2, '#b57f6a', 0, 0.56, 0.94),
      box(0.07, 0.1, 0.03, '#ffcf4d', -0.18, 0.78, 0.88), box(0.07, 0.1, 0.03, '#ffcf4d', 0.18, 0.78, 0.88),
      box(0.07, 0.24, 0.08, '#f5ead2', -0.22, 0.62, 0.96, -0.3, 0, 0), box(0.07, 0.24, 0.08, '#f5ead2', 0.22, 0.62, 0.96, -0.3, 0, 0),
      box(0.14, 0.18, 0.06, '#4b3529', -0.22, 0.97, 0.58), box(0.14, 0.18, 0.06, '#4b3529', 0.22, 0.97, 0.58),
      box(0.6, 0.24, 0.42, '#85898c', 0, 1.02, 0.2, 0.1, 0.2, 0), box(0.5, 0.3, 0.4, '#777b80', 0.05, 1.04, -0.2, -0.1, -0.2, 0.1), box(0.4, 0.2, 0.3, '#8f9a78', -0.03, 0.98, -0.5, 0, 0.3, 0)], m);
    for (const x of [-1, 1]) for (const z of [0.38, -0.45]) legs.push(joint(body, x * 0.24, 0.4, z, [box(0.19, 0.4, 0.2, '#48342a', 0, -0.2, 0)], m));
  }
  // 머리 위 체력바
  const bar = new THREE.Group(), q = new THREE.PlaneGeometry(1, 0.11);
  const bg = new THREE.Mesh(q, new THREE.MeshBasicMaterial({ color: '#1b1210', fog: false }));
  const fg = new THREE.Mesh(new THREE.PlaneGeometry(0.94, 0.065).translate(0.47, 0, 0), new THREE.MeshBasicMaterial({ color: '#f0433a', fog: false }));
  fg.position.set(-0.47, 0, 0.02); bar.add(bg, fg); bar.position.y = KINDS[kind].h + 0.3; bar.visible = false; root.add(bar);
  root.userData = { body, legs, bar, fg, m };
  return root;
}
