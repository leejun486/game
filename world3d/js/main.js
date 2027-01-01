// 솔바람 언덕: 게임 진행, 전투, 화면 표시
import * as THREE from 'three';
import { buildWorld, heightAt, regionAt, collide, shared, STONES, NPC_POS, POND, HALF } from './world.js';
import { makeHuman, animateHuman, makeMonster, KINDS } from './actors.js';
import { Post } from './post.js';
import { clamp, lerp, smooth, angleLerp, box, merge } from './util.js';

const $ = (id) => document.getElementById(id);
const touch = matchMedia('(pointer: coarse)').matches;
const quality = new URLSearchParams(location.search).get('q') || (touch ? 'low' : 'high');
if (touch) document.body.classList.add('touch');
document.body.classList.add('intro');

const renderer = new THREE.WebGLRenderer({ canvas: $('view'), antialias: false, powerPreference: 'high-performance' });
renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(30, 1, 1, 170);
scene.fog = new THREE.Fog('#a9cdb4', 24, 100); scene.background = new THREE.Color('#a9cdb4');
const hemi = new THREE.HemisphereLight('#cfe8ff', '#7d8a4a', 1.5), sun = new THREE.DirectionalLight('#ffe2ad', 3.4);
sun.castShadow = true; sun.shadow.mapSize.setScalar(quality === 'low' ? 1024 : 2048); sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.05;
Object.assign(sun.shadow.camera, { left: -30, right: 30, top: 30, bottom: -30, near: 1, far: 130 });
scene.add(hemi, sun, sun.target);

const world = buildWorld(scene, quality), post = new Post(renderer, quality);
const heroLook = { hair: '#2b2c4c', streak: '#e9edf5', scarf: '#c8323a', top: '#2f8a50', trim: '#e6d6a4', pants: '#5b4636', boots: '#74452c', cape: '#2a7d48', cloak: '#2f8a4c', bow: true };
const hero = makeHuman(heroLook); hero.scale.setScalar(1.12); scene.add(hero);
const npc = makeHuman({ hair: '#dcd7cc', top: '#7a5a8a', trim: '#e0c78c', pants: '#4b4250', boots: '#4a3327', beard: true, hat: true });
npc.position.set(NPC_POS.x, heightAt(NPC_POS.x, NPC_POS.z), NPC_POS.z); npc.rotation.y = -1.9; scene.add(npc);

// 초상화는 주인공 얼굴을 한 번 찍어서 쓴다
{
  const s = new THREE.Scene(), h = makeHuman(heroLook), c = new THREE.PerspectiveCamera(24, 1, 0.1, 10);
  s.add(h, new THREE.HemisphereLight('#fff', '#a98', 2.6)); const d = new THREE.DirectionalLight('#fff2d8', 2); d.position.set(1, 2, 3); s.add(d);
  c.position.set(0.5, 1.35, 2.5); c.lookAt(0, 1.22, 0); renderer.setSize(128, 128, false); renderer.setClearColor(0, 0); renderer.render(s, c); $('face').src = $('view').toDataURL();
}

function resize() {
  const w = innerWidth, h = innerHeight; document.documentElement.style.setProperty('--z', w > 820 && h > 520 ? clamp(Math.min(w / 1700, h / 720), 0.78, 1.6) : 1);
  const pr = Math.min(devicePixelRatio, quality === 'low' ? 1.25 : 1.5);
  renderer.setPixelRatio(pr); renderer.setSize(w, h, false); camera.aspect = w / h; camera.fov = w < h ? 44 : 30; camera.updateProjectionMatrix(); post.resize(w, h, pr);
}
addEventListener('resize', resize); resize();

// ── 상태와 저장 ──────────────────────────────
const SAVE = 'solbaram-save-1';
const P = { lv: 1, xp: 0, gold: 0, hp: 120, mp: 60, step: 0, count: 0, read: [], x: 1.5, z: -1.1, hour: 10.5, day: 1 };
try { Object.assign(P, JSON.parse(localStorage.getItem(SAVE) || '{}')); } catch { /* 저장을 못 읽으면 새로 시작 */ }
const maxHp = () => 105 + P.lv * 15, maxMp = () => 54 + P.lv * 6, needXp = () => 40 + P.lv * 35, power = () => 11 + P.lv * 3;
const pos = new THREE.Vector3(P.x, 0, P.z), cam = { yaw: 0, pitch: 0.245, dist: 21.5, look: new THREE.Vector3() };
const st = { face: 2.75, speed: 0, shoot: 0, cd: { a: 0, q: 0, r: 0, t: 0, dash: 0 }, dash: 0, dir: new THREE.Vector3(), dead: 0, hurt: 0, started: false, shake: 0 };
function save() { P.x = pos.x; P.z = pos.z; try { localStorage.setItem(SAVE, JSON.stringify(P)); } catch { /* 저장 불가 환경 */ } }
setInterval(() => st.started && !st.dead && save(), 8000);

// ── 소리 ────────────────────────────────────
let ac;
function snd(f0, f1, dur, type = 'triangle', vol = 0.08, delay = 0) {
  if (!ac) return;
  const t = ac.currentTime + delay, o = ac.createOscillator(), g = ac.createGain();
  o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(f1, t + dur);
  g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.0001, t + dur); o.connect(g).connect(ac.destination); o.start(t); o.stop(t + dur);
}
const chime = (...n) => n.forEach((f, i) => snd(f, f, 0.5, 'sine', 0.07, i * 0.1));

// ── 입력 ────────────────────────────────────
const keys = {}, mouse = { x: 0, y: 0, down: false, seen: false, drag: false }, stick = { id: null, x: 0, y: 0, ox: 0, oy: 0 };
const ray = new THREE.Raycaster(), plane = new THREE.Plane(new THREE.Vector3(0, 1, 0)), hit = new THREE.Vector3();
addEventListener('keydown', (e) => {
  if (e.code === 'F1') { e.preventDefault(); toggleHelp(); return; }
  if (e.code === 'Space') e.preventDefault();
  if (e.repeat) return; keys[e.code] = true;
  if (!st.started) { if (e.code === 'Enter' || e.code === 'Space') start(); return; }
  if (e.code === 'KeyE') interact();
  if (e.code === 'KeyQ') skill('q'); if (e.code === 'KeyR') skill('r'); if (e.code === 'KeyT') skill('t');
  if (e.code.startsWith('Shift')) dash();
});
addEventListener('keyup', (e) => { keys[e.code] = false; });
addEventListener('blur', () => { for (const k in keys) keys[k] = false; mouse.down = mouse.drag = false; });
addEventListener('contextmenu', (e) => e.preventDefault());
const view = $('view');
view.addEventListener('pointerdown', (e) => {
  if (!st.started) return;
  if (talk.lines) { nextTalk(); return; }
  if (e.pointerType === 'touch') {
    if (stick.id === null && e.clientX < innerWidth * 0.5) { Object.assign(stick, { id: e.pointerId, ox: e.clientX, oy: e.clientY, x: 0, y: 0 }); const s = $('stick'); s.style.cssText = `display:block;left:${e.clientX}px;top:${e.clientY}px`; }
    else mouse.turn = { id: e.pointerId, x: e.clientX };
  } else { mouse.x = e.clientX; mouse.y = e.clientY; if (e.button === 0) { mouse.down = true; mouse.seen = true; } if (e.button === 2) mouse.drag = true; }
});
addEventListener('pointermove', (e) => {
  if (e.pointerId === stick.id) {
    const dx = e.clientX - stick.ox, dy = e.clientY - stick.oy, d = Math.hypot(dx, dy) || 1, k = Math.min(d, 46);
    stick.x = dx / d * k / 46; stick.y = dy / d * k / 46; $('stick').firstChild.style.transform = `translate(${stick.x * 46}px,${stick.y * 46}px)`;
  } else if (mouse.turn && mouse.turn.id === e.pointerId) { cam.yaw -= (e.clientX - mouse.turn.x) * 0.007; mouse.turn.x = e.clientX; }
  else if (e.pointerType !== 'touch') {
    if (mouse.drag) { cam.yaw -= e.movementX * 0.005; cam.pitch = clamp(cam.pitch + e.movementY * 0.003, 0.2, 0.95); }
    mouse.x = e.clientX; mouse.y = e.clientY; mouse.seen = true;
  }
});
const release = (e) => {
  if (e.pointerId === stick.id) { stick.id = null; stick.x = stick.y = 0; $('stick').style.display = 'none'; $('stick').firstChild.style.transform = ''; }
  if (mouse.turn && mouse.turn.id === e.pointerId) mouse.turn = null;
  if (e.pointerType !== 'touch') { if (e.button === 0) mouse.down = false; if (e.button === 2) mouse.drag = false; }
};
addEventListener('pointerup', release); addEventListener('pointercancel', release);
addEventListener('wheel', (e) => { cam.dist = clamp(cam.dist + e.deltaY * 0.012, 12, 30); }, { passive: true });
function toggleHelp(v) { const h = $('help'); h.style.display = (v ?? h.style.display !== 'flex') ? 'flex' : 'none'; }
$('helpClose').onclick = () => toggleHelp(false);
function start() {
  if (st.started) return; st.started = true; document.body.classList.remove('intro'); const t = $('title'); t.style.opacity = 0; t.style.pointerEvents = 'none'; setTimeout(() => t.remove(), 800);
  try { ac = new AudioContext(); } catch { /* 소리 없이 진행 */ } chime(392, 523, 659); toast(regionAt(pos.x, pos.z));
}
$('start').onclick = start;

// ── 기술 단추 ────────────────────────────────
const arrow = (x, y, a, c = '#f2e6c4') => `<g transform="translate(${x} ${y}) rotate(${a})"><path d="M-20 0H14" stroke="#9a5a34" stroke-width="4"/><path d="M12-7 26 0 12 7Z" fill="${c}"/><path d="M-24-6h8l4 6-4 6h-8l4-6Z" fill="#d9483f"/></g>`;
const SK = {
  q: { key: 'Q', mp: 12, cd: 3, name: '세 갈래 화살', svg: arrow(30, 30, -40) + arrow(41, 42, -40) + arrow(52, 54, -40) },
  r: { key: 'R', mp: 18, cd: 6, name: '불화살', svg: `<path d="M14 66Q10 40 30 34 28 18 46 12 42 26 56 30 74 40 62 62 44 78 14 66Z" fill="#d9481f"/><path d="M24 62Q24 46 38 42 40 32 48 30 48 42 56 48 58 64 24 62Z" fill="#ffb43a"/>` + arrow(40, 40, -42, '#fff4c2') },
  t: { key: 'T', mp: 30, cd: 11, name: '화살비', svg: `<ellipse cx="40" cy="62" rx="26" ry="8" fill="none" stroke="#8fd05a" stroke-width="4"/>` + arrow(24, 32, 80) + arrow(41, 42, 90) + arrow(58, 32, 100) },
};
for (const [k, s] of Object.entries(SK)) {
  const b = document.createElement('button'); b.className = 'sk' + (k === 't' ? ' big' : ''); b.title = s.name;
  b.innerHTML = `<div class="ic"><svg viewBox="0 0 80 80">${s.svg}</svg><div class="cd"></div><div class="n2"></div></div><span class="key">${s.key} <s>◆</s>${s.mp}</span>`;
  b.onpointerdown = (e) => { e.preventDefault(); skill(k); }; $('skills').append(b); s.el = b; s.cdEl = b.querySelector('.cd'); s.nEl = b.querySelector('.n2');
}
for (const [id, label, fn] of [['dash', '구르기', () => dash()], ['atk', '공격', null]]) {
  const b = document.createElement('button'); b.className = 'sk'; b.id = id; b.innerHTML = `<div class="ic"><svg viewBox="0 0 80 80">${id === 'atk' ? arrow(38, 42, -40) : '<path d="M18 54 38 26l6 12 18-14-20 32-6-12Z" fill="#9fe0c0"/>'}</svg></div><span class="key">${label}</span>`;
  b.onpointerdown = (e) => { e.preventDefault(); fn ? fn() : (mouse.hold = true); }; b.onpointerup = b.onpointercancel = b.onpointerleave = () => { mouse.hold = false; }; $('skills').append(b);
}

// ── 입자와 화살 ───────────────────────────────
const MAXP = 700, pm = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshBasicMaterial({ fog: false }), MAXP), parts = [], dummy = new THREE.Object3D();
pm.frustumCulled = false; pm.setColorAt(0, new THREE.Color()); scene.add(pm);
function burst(x, y, z, n, color, o = {}) {
  const { spd = 3, size = 0.1, life = 0.6, up = 2, g = 7, glow = 1 } = o;
  for (let i = 0; i < n && parts.length < MAXP; i++) {
    const a = Math.random() * 6.28, s = Math.random() * spd;
    parts.push({ x, y, z, vx: Math.cos(a) * s, vz: Math.sin(a) * s, vy: Math.random() * up + up * 0.2, g, size: size * (0.6 + Math.random() * 0.8), life: life * (0.6 + Math.random() * 0.6), t: 0, c: new THREE.Color(color).multiplyScalar(glow * (0.8 + Math.random() * 0.4)) });
  }
}
const arrowGeoParts = [box(0.05, 0.05, 0.8, '#a8683c'), box(0.11, 0.11, 0.16, '#eef2f4', 0, 0, 0.42), box(0.16, 0.03, 0.2, '#e8434a', 0, 0, -0.36), box(0.03, 0.16, 0.2, '#e8434a', 0, 0, -0.36)];

const arrowGeo = merge(arrowGeoParts), arrowMat = new THREE.MeshLambertMaterial({ vertexColors: true, emissive: '#55432a' }), fireMat = new THREE.MeshBasicMaterial({ color: new THREE.Color(5, 1.8, 0.4) });
const shots = [], rains = [];
function fire(dir, o = {}) {
  const m = new THREE.Mesh(arrowGeo, o.fire ? fireMat : arrowMat); m.position.set(pos.x, hero.position.y + 0.95, pos.z).addScaledVector(dir, 0.6); m.rotation.y = Math.atan2(dir.x, dir.z); if (o.fire) m.scale.setScalar(1.5); scene.add(m);
  shots.push({ m, dir: dir.clone(), v: 24, life: 0.85, dmg: o.dmg || 1, fire: o.fire, alt: 0.95 });
}

// ── 몬스터 ───────────────────────────────────
const mobs = [];
function spawn(kind, x, z) {
  const m = makeMonster(kind), d = KINDS[kind]; scene.add(m);
  const e = { kind, d, m, home: [x, z], p: new THREE.Vector3(x, 0, z), hp: d.hp, face: Math.random() * 6, t: Math.random() * 9, state: 'idle', wait: Math.random() * 3, goal: null, atk: 0, hit: 0, dead: 0, kx: 0, kz: 0 };
  collide(e.p, d.r); mobs.push(e);
}
for (const [x, z] of [[-3, 27], [5, 31], [-8, 36], [1, 40], [10, 38], [-14, 29], [-3, 47], [-24, 2], [22, 20]]) spawn('mushroom', x, z);
for (const [x, z] of [[3, -33], [12, -40], [-4, -45], [6, -52], [-12, -36]]) spawn('boar', x, z);
function nearest(range) {
  let b = null, bd = range; for (const e of mobs) if (!e.dead) { const d = Math.hypot(e.p.x - pos.x, e.p.z - pos.z); if (d < bd) { bd = d; b = e; } } return b;
}
function damage(e, mul) {
  if (e.dead) return;
  const crit = Math.random() < 0.15, n = Math.round(power() * mul * (0.88 + Math.random() * 0.24) * (crit ? 1.8 : 1));
  e.hp -= n; e.hit = 1; e.state = 'chase'; popup(e.p.x, e.m.position.y + e.d.h, e.p.z, n + (crit ? '!' : ''), crit ? '#ffc93c' : '#fff');
  burst(e.p.x, e.m.position.y + 0.7, e.p.z, 7, e.kind === 'boar' ? '#a0764f' : '#ff8b6b', { size: 0.09 }); snd(190, 70, 0.12, 'square', 0.05);
  if (e.hp <= 0) {
    e.dead = 0.01; e.m.userData.bar.visible = false; const g = Math.round(lerp(e.d.gold[0], e.d.gold[1], Math.random())); P.gold += g; gainXp(e.d.xp);
    popup(e.p.x, e.m.position.y + e.d.h + 0.6, e.p.z, '+' + g, '#ffe08a'); burst(e.p.x, e.m.position.y + 0.5, e.p.z, 16, '#ffd35c', { glow: 1.6, size: 0.08, up: 4 });
    if (QUEST[P.step].kill === e.kind) { P.count++; checkQuest(); }
  }
}
function gainXp(n) {
  P.xp += n;
  while (P.xp >= needXp()) { P.xp -= needXp(); P.lv++; P.hp = maxHp(); P.mp = maxMp(); toast(`레벨 ${P.lv} 달성`); chime(523, 659, 784, 1047); burst(pos.x, hero.position.y + 0.3, pos.z, 50, '#ffe58a', { glow: 2.2, up: 6, spd: 2.5, life: 1.1, g: 4 }); }
}
function hurt(n) {
  if (st.dead || st.dash > 0) return;
  P.hp = Math.max(0, P.hp - n); st.hurt = 1; st.shake = 0.25; popup(pos.x, hero.position.y + 1.8, pos.z, '-' + n, '#ff7b6b'); snd(140, 60, 0.2, 'sawtooth', 0.06);
  if (!P.hp) { st.dead = 2.6; toast('쓰러졌습니다. 광장에서 다시 일어납니다'); }
}

// ── 공격과 기술 ───────────────────────────────
function aim(auto) {
  const t = nearest(17), v = new THREE.Vector3();
  if (!auto && mouse.seen && !touch) {
    ray.setFromCamera({ x: mouse.x / innerWidth * 2 - 1, y: 1 - mouse.y / innerHeight * 2 }, camera); plane.constant = -(hero.position.y + 0.8);
    if (ray.ray.intersectPlane(plane, hit)) { v.set(hit.x - pos.x, 0, hit.z - pos.z); const d = clamp(v.length(), 1, 17); if (v.lengthSq() > 0.01) return { dir: v.normalize(), at: pos.clone().addScaledVector(v, d) }; }
  }
  if (t) return { dir: v.set(t.p.x - pos.x, 0, t.p.z - pos.z).normalize(), at: t.p.clone() };
  v.set(Math.sin(st.face), 0, Math.cos(st.face)); return { dir: v, at: pos.clone().addScaledVector(v, 8) };
}
const busy = () => !st.started || st.dead || talk.lines;
function shootPose(dir) { st.face = Math.atan2(dir.x, dir.z); st.shoot = 1; snd(620, 190, 0.14, 'triangle', 0.07); }
function attack(auto) { if (busy() || st.cd.a > 0) return; st.cd.a = 0.42; const a = aim(auto); shootPose(a.dir); fire(a.dir); }
function skill(k) {
  const s = SK[k]; if (busy() || st.cd[k] > 0) return;
  if (P.mp < s.mp) { toast('기력이 부족합니다'); return; }
  P.mp -= s.mp; st.cd[k] = s.cd; const a = aim(); shootPose(a.dir);
  if (k === 'q') for (const o of [-0.2, 0, 0.2]) fire(a.dir.clone().applyAxisAngle(new THREE.Vector3(0, 1, 0), o), { dmg: 1.15 });
  if (k === 'r') { fire(a.dir, { fire: true, dmg: 2.1 }); snd(260, 50, 0.4, 'sawtooth', 0.05); }
  if (k === 't') rains.push({ x: a.at.x, z: a.at.z, t: 0, tick: 0, n: 0 });
}
function dash() {
  if (busy() || st.cd.dash > 0) return; st.cd.dash = 1.1; st.dash = 0.24;
  const v = moveInput(); if (v.lengthSq() < 0.01) v.set(Math.sin(st.face), 0, Math.cos(st.face)); st.dir.copy(v.normalize()); burst(pos.x, hero.position.y + 0.1, pos.z, 12, '#d9c39a', { up: 1 }); snd(300, 120, 0.16, 'sine', 0.08);
}
function moveInput() {
  let r = (keys.KeyD || keys.ArrowRight ? 1 : 0) - (keys.KeyA || keys.ArrowLeft ? 1 : 0) + stick.x, f = (keys.KeyW || keys.ArrowUp ? 1 : 0) - (keys.KeyS || keys.ArrowDown ? 1 : 0) - stick.y;
  const l = Math.hypot(r, f); if (l > 1) { r /= l; f /= l; }
  const s = Math.sin(cam.yaw), c = Math.cos(cam.yaw); return new THREE.Vector3(c * r - s * f, 0, -s * r - c * f);
}

// ── 이야기 ───────────────────────────────────
const QUEST = [
  { t: '언덕지기 마루와 이야기하자', d: '광장 동쪽 길목에 삿갓을 쓴 노인이 서 있다.', at: () => [NPC_POS] },
  { t: '옛길의 표식석 문양 두 개를 읽자', d: '서쪽 솔숲 옛길을 따라가면 이끼 낀 표식석이 있다.', n: 2, at: () => STONES.filter((_, i) => !P.read.includes(i)) },
  { t: '버섯돌이를 물리치자', d: '남쪽 버섯 들판에서 버섯돌이들이 길을 막고 있다.', n: 5, kill: 'mushroom', at: () => [{ x: 0, z: 34 }] },
  { t: '마루에게 돌아가 알리자', d: '문양의 뜻을 마루에게 물어보자.', at: () => [NPC_POS] },
  { t: '돌등 멧돼지를 물리치자', d: '북쪽 등성이의 멧돼지들이 바람길을 막고 있다.', n: 3, kill: 'boar', at: () => [{ x: 3, z: -40 }] },
  { t: '언덕을 자유롭게 둘러보자', d: '첫 장의 이야기를 마쳤다. 바람이 다시 분다.', at: () => [] },
];
P.step = clamp(P.step, 0, QUEST.length - 1);
const talk = { lines: null, i: 0, done: null };
function say(name, lines, done) { Object.assign(talk, { lines, i: 0, done }); $('talkName').textContent = name; $('talkText').textContent = lines[0]; $('talk').style.display = 'block'; }
function nextTalk() {
  if (++talk.i < talk.lines.length) { $('talkText').textContent = talk.lines[talk.i]; return; }
  $('talk').style.display = 'none'; talk.lines = null; talk.done?.();
}
$('talk').onclick = nextTalk; $('prompt').onclick = () => interact();
function advance() { P.step++; P.count = 0; chime(440, 587, 740); toast('새 목표'); save(); }
function checkQuest() { const q = QUEST[P.step]; if (q.n && P.count >= q.n) advance(); }
function target() {
  if (Math.hypot(pos.x - NPC_POS.x, pos.z - NPC_POS.z) < 2.6) return { label: '마루와 이야기하기', npc: true };
  const i = STONES.findIndex((s) => Math.hypot(pos.x - s.x, pos.z - s.z) < 2.8); return i >= 0 ? { label: STONES[i].name + ' 읽기', stone: i } : null;
}
function interact() {
  if (!st.started || st.dead) return; if (talk.lines) { nextTalk(); return; }
  const t = target(); if (!t) return;
  if (t.npc) {
    npc.rotation.y = Math.atan2(pos.x - npc.position.x, pos.z - npc.position.z);
    if (P.step === 0) say('언덕지기 마루', ['오, 활을 멘 젊은이로군. 이 언덕에 바람이 멎은 지 벌써 열흘째라네.', '서쪽 옛길에 표식석 두 개가 있네. 거기 새겨진 문양을 읽어 주겠나?', '내 눈은 이제 흐려서, 돌의 말을 알아볼 수가 없어.'], advance);
    else if (P.step === 3) say('언덕지기 마루', ['바람과 뿌리라. 그렇다면 막힌 곳은 북쪽 등성이겠구먼.', '돌을 짊어진 멧돼지들이 바람길에 눌러앉은 게야. 이걸 받고 힘을 좀 더 써 주게.'], () => { P.gold += 60; advance(); });
    else if (P.step === 5) say('언덕지기 마루', ['들리는가? 솔숲이 다시 노래하는구먼. 고맙네, 젊은이.']);
    else say('언덕지기 마루', ['서두르지 말게. 언덕은 어디 가지 않으니.']);
  } else {
    const first = !P.read.includes(t.stone);
    say(STONES[t.stone].name, t.stone ? ['땅속으로 뻗은 뿌리 문양이다. 손을 대자 희미하게 따뜻하다.', '"뿌리가 깊으면 바람을 두려워하지 않는다."'] : ['세 갈래로 흐르는 바람 문양이다. 푸른 빛이 새어 나온다.', '"바람은 북쪽 등성이에서 태어나 광장에서 쉰다."'], () => {
      if (P.step !== 1 || !first) return; P.read.push(t.stone); P.count = P.read.length; const s = STONES[t.stone]; burst(s.x, heightAt(s.x, s.z) + 1.3, s.z + 0.6, 40, '#7df0ff', { glow: 2, g: -1, life: 1.4, up: 2 }); chime(659, 880); checkQuest();
    });
  }
}

// ── 화면 글자 ────────────────────────────────
const pops = [], v3 = new THREE.Vector3(); let toastT;
function popup(x, y, z, text, color) { const e = document.createElement('div'); e.className = 'dmg'; e.textContent = text; e.style.color = color; $('float').append(e); pops.push({ e, x: x + (Math.random() - 0.5) * 0.5, y, z, t: 0 }); }
function toast(s) { const e = $('toast'); e.textContent = s; e.style.opacity = 1; clearTimeout(toastT); toastT = setTimeout(() => { e.style.opacity = 0; }, 1900); }
const cache = {}; function put(id, v) { if (cache[id] !== v) { cache[id] = v; $(id).textContent = v; } }
const fill = (id, v) => { $(id).style.transform = `scaleX(${clamp(v, 0, 1)})`; };
const mctx = $('map').getContext('2d'); let region = '';
function hud() {
  put('hp', Math.ceil(P.hp)); put('hpMax', maxHp()); put('mp', Math.floor(P.mp)); put('mpMax', maxMp()); put('lv', P.lv); put('gold', P.gold);
  fill('hpFill', P.hp / maxHp()); fill('mpFill', P.mp / maxMp()); fill('xpFill', P.xp / needXp());
  const q = QUEST[P.step], at = q.at(); put('qTitle', q.t + (q.n ? ` (${P.count}/${q.n})` : '')); put('qDesc', q.d);
  let near = null, nd = 1e9; for (const a of at) { const d = Math.hypot(a.x - pos.x, a.z - pos.z); if (d < nd) { nd = d; near = a; } }
  const dirs = ['동쪽', '남동쪽', '남쪽', '남서쪽', '서쪽', '북서쪽', '북쪽', '북동쪽'];
  put('qWhere', near ? `${regionAt(near.x, near.z)} · 지도상 ${dirs[(Math.round(Math.atan2(near.z - pos.z, near.x - pos.x) / (Math.PI / 4)) + 8) % 8]} ${Math.round(nd)}m` : '솔바람 언덕');
  const h = Math.floor(P.hour), m = Math.floor((P.hour % 1) * 6) * 10; put('time', `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}`); put('day', P.day + '일째'); $('clock').classList.toggle('night', P.hour < 6 || P.hour > 18.7);
  const rg = regionAt(pos.x, pos.z); if (rg !== region) { if (region && st.started) toast(rg); region = rg; put('region', rg); }
  for (const [k, s] of Object.entries(SK)) { const c = st.cd[k]; s.nEl.textContent = c > 0 ? c.toFixed(1) : ''; s.cdEl.style.background = c > 0 ? `conic-gradient(#0000 ${360 - c / s.cd * 360}deg,#000b 0)` : 'none'; s.el.classList.toggle('low', P.mp < s.mp); }
  const tg = !talk.lines && !st.dead && st.started && target(), pr = $('prompt'); pr.style.display = tg ? 'block' : 'none'; if (tg) put('prompt', (touch ? '' : 'E  ') + tg.label);
  // 작은 지도
  const S = 220, z = 3.6, C = world.canvas, k = C.width / (HALF * 2); mctx.fillStyle = '#3d5a3a'; mctx.fillRect(0, 0, S, S); mctx.imageSmoothingEnabled = false;
  const w = S / z; mctx.drawImage(C, (pos.x - w / 2 + HALF) * k, (pos.z - w / 2 + HALF) * k, w * k, w * k, 0, 0, S, S);
  const mp = (x, zz) => [(x - pos.x) * z + S / 2, (zz - pos.z) * z + S / 2], dot = (x, zz, r, c) => { const [a, b] = mp(x, zz); mctx.beginPath(); mctx.arc(a, b, r, 0, 7); mctx.fillStyle = c; mctx.fill(); };
  dot(POND.x, POND.z, POND.r * z, '#3f93b5'); dot(0, 0, 5.7 * z, '#9a9d97'); dot(0, 0, 3.9 * z, '#868b8a');
  for (const e of mobs) if (!e.dead) dot(e.p.x, e.p.z, 3, '#e5473c');
  for (const a of at) { let [x, y] = mp(a.x, a.z); const dx = x - S / 2, dy = y - S / 2, d = Math.hypot(dx, dy); if (d > 92) { x = S / 2 + dx / d * 92; y = S / 2 + dy / d * 92; } mctx.fillStyle = '#ffd94a'; mctx.strokeStyle = '#3b2410'; mctx.lineWidth = 2; mctx.beginPath(); mctx.moveTo(x, y - 8); mctx.lineTo(x + 6, y); mctx.lineTo(x, y + 8); mctx.lineTo(x - 6, y); mctx.closePath(); mctx.fill(); mctx.stroke(); }
  mctx.save(); mctx.translate(S / 2, S / 2);
  mctx.rotate(-cam.yaw); mctx.fillStyle = '#fff3'; mctx.beginPath(); mctx.moveTo(0, 0); mctx.arc(0, 0, 40, -2.1, -1.04); mctx.fill(); mctx.rotate(cam.yaw);
  mctx.rotate(Math.PI - st.face); mctx.fillStyle = '#ef4a38'; mctx.strokeStyle = '#fff'; mctx.beginPath(); mctx.moveTo(0, -10); mctx.lineTo(7, 8); mctx.lineTo(0, 4); mctx.lineTo(-7, 8); mctx.closePath(); mctx.fill(); mctx.stroke(); mctx.restore();
}

// ── 하늘과 빛 ────────────────────────────────
const C = (h) => new THREE.Color(h), SKY = [
  // 시각, 안개, 햇빛 색, 햇빛 세기, 주변광 색, 주변광 세기
  [0, C('#16264a'), C('#7d9be8'), 0.9, C('#5a78c0'), 0.9], [5, C('#26365c'), C('#8d9fe0'), 0.8, C('#6a80c0'), 0.9], [6.6, C('#e0b18f'), C('#ffb070'), 2.3, C('#c5b8e0'), 1.2],
  [9, C('#a5cfae'), C('#ffe9c4'), 3.9, C('#cfe8ff'), 1.9], [15, C('#aacfa8'), C('#ffe8c0'), 4, C('#d0e8ff'), 1.9], [18, C('#e0a374'), C('#ff9a55'), 2.7, C('#c9aee0'), 1.2], [19.6, C('#2b3560'), C('#8a9be8'), 0.9, C('#6278c0'), 0.95], [24, C('#16264a'), C('#7d9be8'), 0.9, C('#5a78c0'), 0.9]];
let night = 0;
function sky(t) {
  const h = P.hour; let i = 0; while (SKY[i + 1][0] <= h) i++;
  const a = SKY[i], b = SKY[i + 1], k = (h - a[0]) / (b[0] - a[0]);
  scene.fog.color.copy(a[1]).lerp(b[1], k); scene.background.copy(scene.fog.color); sun.color.copy(a[2]).lerp(b[2], k); sun.intensity = lerp(a[3], b[3], k); hemi.color.copy(a[4]).lerp(b[4], k); hemi.intensity = lerp(a[5], b[5], k);
  night = 1 - smooth(5.2, 7, h) * smooth(19.3, 17.8, h);
  const s = clamp((h - 6) / 12.5, 0, 1), ang = (s - 0.5) * 1.7;
  sun.target.position.set(pos.x, hero.position.y, pos.z); sun.position.set(pos.x + (night > 0.9 ? -25 : Math.sin(ang) * 45 - 12), hero.position.y + 42, pos.z + (night > 0.9 ? -20 : 16));
  const f = 0.9 + Math.sin(t * 11) * 0.06 + Math.sin(t * 17.3) * 0.05; world.lamps.forEach((l) => { l.intensity = (4 + night * 42) * f; });
  const g = 0.9 + night * 3; world.lampMat.color.setRGB(g * 1.1, g * 0.78, g * 0.38);
}

// ── 매 프레임 ────────────────────────────────
hero.rotation.y = st.face;
let last = performance.now(), T = 0, hudT = 0, fireT = 0, moteT = 0;
function tick(dt) {
  T += dt; shared.uTime.value = T; P.hour += dt * 24 / 1080; if (P.hour >= 24) { P.hour -= 24; P.day++; }
  for (const k in st.cd) st.cd[k] = Math.max(0, st.cd[k] - dt);
  st.shoot = Math.max(0, st.shoot - dt * 3.2); st.hurt = Math.max(0, st.hurt - dt * 2); st.shake = Math.max(0, st.shake - dt); st.dash = Math.max(0, st.dash - dt);
  if (st.dead) { st.dead -= dt; if (st.dead <= 0) { st.dead = 0; P.hp = maxHp(); P.mp = maxMp(); pos.set(1.5, 0, -1.1); for (const e of mobs) e.state = 'idle'; save(); } }
  else { P.hp = Math.min(maxHp(), P.hp + dt * (nearest(9) ? 0.6 : 3)); P.mp = Math.min(maxMp(), P.mp + dt * 3.2); }

  const v = busy() ? new THREE.Vector3() : moveInput(), run = 5.4;
  if (st.dash > 0) pos.addScaledVector(st.dir, dt * 17); else pos.addScaledVector(v, dt * run * (st.shoot > 0.3 ? 0.55 : 1));
  collide(pos, 0.35); if (!st.dead) for (const e of mobs) if (!e.dead) { const dx = pos.x - e.p.x, dz = pos.z - e.p.z, d = Math.hypot(dx, dz) || 0.01, r = e.d.r + 0.25; if (d < r) { pos.x += dx / d * (r - d); pos.z += dz / d * (r - d); } }
  st.speed = lerp(st.speed, v.length(), Math.min(1, dt * 12)); if (v.lengthSq() > 0.02 && st.shoot < 0.3) st.face = Math.atan2(v.x, v.z);
  const gy = Math.hypot(pos.x, pos.z) < 5.7 ? 0.08 : heightAt(pos.x, pos.z); hero.position.set(pos.x, lerp(hero.position.y, gy, Math.min(1, dt * 14)), pos.z);
  hero.rotation.y = angleLerp(hero.rotation.y, st.face, Math.min(1, dt * 16)); hero.rotation.z = lerp(hero.rotation.z, st.dead ? 1.5 : 0, Math.min(1, dt * 7));
  animateHuman(hero, T, st.speed, st.shoot, st.dash > 0 ? 1 : 0); animateHuman(npc, T, 0, 0, 0); shared.uPlayer.value.copy(hero.position);
  if (mouse.down) attack(false); if (keys.Space || mouse.hold) attack(true);

  for (const e of mobs) updateMob(e, dt);
  updateShots(dt); updateParticles(dt); sky(T);

  // 화로 불꽃과 떠다니는 꽃가루
  if ((fireT += dt) > 0.05) { fireT = 0; for (const f of world.fires) burst(f.x + (Math.random() - 0.5) * 0.4, f.y, f.z + (Math.random() - 0.5) * 0.4, 1, Math.random() < 0.5 ? '#ff8a2c' : '#ffc14a', { spd: 0.3, up: 1.6, g: -0.6, size: 0.17, glow: 2.4, life: 0.7 }); }
  if ((moteT += dt) > 0.12) { moteT = 0; const a = Math.random() * 6.28, r = 3 + Math.random() * 13, x = pos.x + Math.cos(a) * r, z = pos.z - 4 + Math.sin(a) * r * 0.7; burst(x, heightAt(x, z) + 0.5 + Math.random() * 1.5, z, 1, night > 0.5 ? '#c8ff7a' : '#fff3c4', { spd: 0.6, up: 0.4, g: -0.05, size: 0.055, life: 4, glow: night > 0.5 ? 2.5 : 1.1 }); }
  world.glyphs.forEach((g, i) => { const on = P.read.includes(i) ? 2.4 : 0.9 + Math.sin(T * 2.4) * 0.35; g.material.color.setRGB(0.3 * on, 0.85 * on, on); });

  // 시점
  const intro = !st.started; if (intro) cam.yaw = Math.sin(T * 0.12) * 0.35;
  const want = v3.set(pos.x, hero.position.y + 0.35, pos.z); if (!cam.ready) { cam.look.copy(want); cam.ready = 1; } cam.look.lerp(want, Math.min(1, dt * 7));
  const p = intro ? 0.27 : cam.pitch, d = cam.dist; camera.position.set(cam.look.x + Math.sin(cam.yaw) * Math.cos(p) * d, cam.look.y + Math.sin(p) * d, cam.look.z + Math.cos(cam.yaw) * Math.cos(p) * d);
  camera.position.y = Math.max(camera.position.y, heightAt(camera.position.x, camera.position.z) + 1.4);
  if (st.shake > 0) { camera.position.x += (Math.random() - 0.5) * st.shake; camera.position.y += (Math.random() - 0.5) * st.shake; }
  camera.lookAt(cam.look); camera.updateMatrixWorld();
  const size = renderer.getDrawingBufferSize(new THREE.Vector2()), depth = camera.position.distanceTo(cam.look); v3.copy(hero.position); v3.y += 0.8; v3.project(camera);
  shared.uPScreen.value.set((v3.x + 1) / 2 * size.x, (v3.y + 1) / 2 * size.y, size.y * 0.17, depth);

  for (let i = pops.length - 1; i >= 0; i--) { const q = pops[i]; q.t += dt; if (q.t > 0.95) { q.e.remove(); pops.splice(i, 1); continue; } v3.set(q.x, q.y + q.t * 1.3, q.z).project(camera); q.e.style.transform = `translate(${(v3.x + 1) / 2 * innerWidth}px,${(1 - v3.y) / 2 * innerHeight}px) translate(-50%,-50%) scale(${1 + Math.max(0, 0.15 - q.t) * 5})`; q.e.style.opacity = Math.min(1, (0.95 - q.t) * 3); }
  if ((hudT += dt) > 0.08) { hudT = 0; hud(); world.thin(cam.look.x, cam.look.z); }
}
function updateMob(e, dt) {
  const u = e.m.userData; e.t += dt;
  if (e.dead) { e.dead += dt; e.m.scale.setScalar(Math.max(0.001, 1 - e.dead * 2.5)); if (e.dead > 0.45) e.m.visible = false; if (e.dead > 14) { Object.assign(e, { dead: 0, hp: e.d.hp, state: 'idle', hit: 0 }); e.p.set(e.home[0], 0, e.home[1]); e.m.visible = true; e.m.scale.setScalar(1); } return; }
  const dx = pos.x - e.p.x, dz = pos.z - e.p.z, d = Math.hypot(dx, dz), away = Math.hypot(e.p.x - e.home[0], e.p.z - e.home[1]); let mv = 0;
  if (e.state === 'idle') {
    if (d < 7.5 && !st.dead && st.started) e.state = 'chase';
    else if (e.goal) { const gx = e.goal[0] - e.p.x, gz = e.goal[1] - e.p.z; if (Math.hypot(gx, gz) < 0.4 || (e.wait -= dt) < 0) { e.goal = null; e.wait = 1 + Math.random() * 3; } else { e.face = angleLerp(e.face, Math.atan2(gx, gz), dt * 5); mv = 0.4; } }
    else if ((e.wait -= dt) < 0) { e.goal = [e.home[0] + (Math.random() - 0.5) * 7, e.home[1] + (Math.random() - 0.5) * 7]; e.wait = 5; }
  } else if (e.state === 'chase') {
    if (st.dead || away > 24) { e.state = 'idle'; e.goal = [...e.home]; e.wait = 15; e.hp = e.d.hp; }
    else { e.face = angleLerp(e.face, Math.atan2(dx, dz), dt * 8); if (d < e.d.r + 0.95) { e.state = 'wind'; e.atk = 0; } else mv = 1; }
  } else { // 웅크렸다가 들이받기: 준비 동작 동안 구르면 피할 수 있다
    const was = e.atk; e.atk += dt; if (was < 0.5 && e.atk >= 0.5 && d < e.d.r + 1.35) hurt(Math.round(e.d.dmg * (0.85 + Math.random() * 0.3))); if (e.atk > 1.1) e.state = 'chase';
  }
  if (mv) { e.p.x += Math.sin(e.face) * mv * e.d.speed * dt; e.p.z += Math.cos(e.face) * mv * e.d.speed * dt; }
  for (const o of mobs) if (o !== e && !o.dead) { const ox = e.p.x - o.p.x, oz = e.p.z - o.p.z, od = Math.hypot(ox, oz) || 0.01, r = e.d.r + o.d.r; if (od < r) { e.p.x += ox / od * (r - od) * 0.5; e.p.z += oz / od * (r - od) * 0.5; } }
  e.p.x += e.kx * dt; e.p.z += e.kz * dt; e.kx *= 1 - Math.min(1, dt * 9); e.kz *= 1 - Math.min(1, dt * 9); collide(e.p, e.d.r);
  const y = heightAt(e.p.x, e.p.z), hop = Math.abs(Math.sin(e.t * (mv > 0.5 ? 10 : 6))) * mv; e.m.position.set(e.p.x, y, e.p.z); e.m.rotation.y = e.face;
  let lunge = 0, sq = 1 + Math.sin(e.t * 3) * 0.025; if (e.state === 'wind') { lunge = e.atk < 0.4 ? -e.atk * 0.6 : Math.max(0, 0.6 - Math.abs(e.atk - 0.52) * 3); sq = e.atk < 0.4 ? 1 - e.atk * 0.45 : 1.08; }
  u.body.position.set(0, hop * (e.kind === 'boar' ? 0.1 : 0.22), lunge); u.body.scale.set(2 - sq, sq, 2 - sq); u.legs.forEach((l, i) => { l.rotation.x = Math.sin(e.t * 11 + (i % 2 ? Math.PI : 0) + (i > 1 ? Math.PI : 0)) * 0.7 * mv; });
  e.hit = Math.max(0, e.hit - dt * 6); u.m.emissive.setScalar(e.hit * 0.9); u.bar.visible = e.hp < e.d.hp; u.fg.scale.x = Math.max(0.001, e.hp / e.d.hp); if (u.bar.visible) u.bar.quaternion.copy(e.m.quaternion).invert().multiply(camera.quaternion);
}
function boom(x, z, r, mul) { const y = heightAt(x, z); burst(x, y + 0.5, z, 60, '#ff7a22', { spd: 6, up: 5, size: 0.2, glow: 2.4, life: 0.7 }); burst(x, y + 0.5, z, 25, '#4a3a34', { spd: 3, up: 3, size: 0.26, g: -1, life: 1 }); st.shake = 0.3; snd(120, 30, 0.5, 'sawtooth', 0.12); for (const e of mobs) if (Math.hypot(e.p.x - x, e.p.z - z) < r + e.d.r) damage(e, mul); }
function updateShots(dt) {
  for (let i = shots.length - 1; i >= 0; i--) {
    const s = shots[i]; s.life -= dt; const q = s.m.position; q.addScaledVector(s.dir, s.v * dt); const gy = heightAt(q.x, q.z); q.y = lerp(q.y, gy + s.alt, Math.min(1, dt * 10)); let end = s.life <= 0;
    if (s.fire) burst(q.x, q.y, q.z, 2, '#ff9a35', { spd: 0.6, up: 0.6, g: -1, size: 0.13, glow: 2, life: 0.4 });
    for (const e of mobs) if (!e.dead && Math.hypot(e.p.x - q.x, e.p.z - q.z) < e.d.r + 0.35) { if (!s.fire) { damage(e, s.dmg); e.kx = s.dir.x * 5; e.kz = s.dir.z * 5; } end = true; break; }
    if (end) { if (s.fire) boom(q.x, q.z, 2.8, s.dmg); scene.remove(s.m); shots.splice(i, 1); }
  }
  for (let i = rains.length - 1; i >= 0; i--) {
    const r = rains[i]; r.t += dt; r.tick += dt;
    if (Math.random() < dt * 45) { const a = Math.random() * 6.28, d = Math.sqrt(Math.random()) * 3.4, x = r.x + Math.cos(a) * d, z = r.z + Math.sin(a) * d, m = new THREE.Mesh(arrowGeo, arrowMat); m.rotation.x = Math.PI / 2; m.position.set(x, heightAt(x, z) + 9, z); scene.add(m); falling.push(m); }
    if (r.tick > 0.3 && r.t > 0.35) { r.tick = 0; for (const e of mobs) if (Math.hypot(e.p.x - r.x, e.p.z - r.z) < 3.5 + e.d.r) damage(e, 0.6); }
    if (r.t > 2.1) rains.splice(i, 1);
  }
  for (let i = falling.length - 1; i >= 0; i--) { const m = falling[i]; m.position.y -= dt * 30; const y = heightAt(m.position.x, m.position.z); if (m.position.y < y + 0.2) { burst(m.position.x, y + 0.1, m.position.z, 4, '#cfe88a', { up: 1.5, size: 0.07 }); scene.remove(m); falling.splice(i, 1); } }
}
const falling = [];
function updateParticles(dt) {
  let n = 0;
  for (let i = parts.length - 1; i >= 0; i--) { const q = parts[i]; q.t += dt; if (q.t > q.life) { parts[i] = parts[parts.length - 1]; parts.pop(); } }
  for (const q of parts) { q.vy -= q.g * dt; q.x += q.vx * dt; q.y += q.vy * dt; q.z += q.vz * dt; const k = q.t / q.life; dummy.position.set(q.x, q.y, q.z); dummy.rotation.set(q.t * 3, q.t * 4, 0); dummy.scale.setScalar(q.size * Math.min(1, (1 - k) * 2)); dummy.updateMatrix(); pm.setMatrixAt(n, dummy.matrix); pm.setColorAt(n++, q.c); }
  pm.count = n; pm.instanceMatrix.needsUpdate = true; pm.instanceColor.needsUpdate = true;
}
function draw() { const g = post.grade.material.uniforms; g.uNight.value = night; g.uHurt.value = st.hurt; post.render(scene, camera, camera.position.distanceTo(cam.look)); }
function frame(now) { const dt = Math.min(0.05, (now - last) / 1000); last = now; tick(dt); draw(); requestAnimationFrame(frame); }
hud(); window.__game = { P, pos, st, cam, mobs, tick, draw, start, interact, skill, attack, mouse, renderer, talk, parts };
if (!location.search.includes('test')) requestAnimationFrame(frame);
