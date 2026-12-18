'use strict';
// 이클립스 서바이버: 이클립스 어웨이크닝의 그림(LPC·도트 캐릭터, 요괴, 스킬 아이콘, 배경음악)으로 만든 뱀서류 생존 게임.
(() => {
// ---------------------------------------------------------------- helpers
const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
const rand = (a, b) => a + Math.random() * (b - a);
const randi = (a, b) => Math.floor(rand(a, b + 1));
const pick = (arr) => arr[Math.floor(Math.random() * arr.length)];
const TAU = Math.PI * 2;
const fmtTime = (s) => `${String(Math.floor(s / 60)).padStart(2, '0')}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
const fmt = (n) => Math.floor(n).toLocaleString('ko-KR');
function hash(x, y, s) {
  let h = (x * 374761393 + y * 668265263 + s * 1442695041) | 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967295;
}
function shuffle(a) { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; }
const $ = (id) => document.getElementById(id);

// the repo serves this page from /survivors/ next to the original game's assets; the published artifact carries them alongside
const BASE = /\/survivors\//.test(location.pathname) ? '../' : '';
const ICON = (n) => `${BASE}assets/icons/${n}.svg`;

// ---------------------------------------------------------------- data
// sheet layout (LPC): walk rows 8..11 = up, left, down, right. F = cell size, foot = px from cell bottom to the feet
// atk = the hero's own attack motion: first LPC row, frame count, seconds per frame, frame the blow lands / the shot leaves.
// hero sheets also carry diagonal rows 21-40 (row 21 + floor(row/4)*4 + diag)
const SHEETS = {
  // code-drawn pixel heroes (tools/build_px_heroes.py): 32px chibi cells, kept crisp
  px_knight: { F: 48, foot: 2, walk: 6, wfps: 10, hero: 1.5, px: true, idle: 4, hurtRow: 16, atk: { row: 12, frames: 5, ft: 0.05, hit: 1 } },
  px_elf: { F: 48, foot: 2, walk: 6, wfps: 11, hero: 1.5, px: true, idle: 4, hurtRow: 16, atk: { row: 12, frames: 5, ft: 0.05, hit: 2 } },
  px_mage: { F: 48, foot: 2, walk: 6, wfps: 10, hero: 1.5, px: true, idle: 4, hurtRow: 16, atk: { row: 12, frames: 5, ft: 0.055, hit: 2 } },
  px_shaman: { F: 48, foot: 2, walk: 6, wfps: 10, hero: 1.5, px: true, idle: 4, hurtRow: 16, atk: { row: 12, frames: 5, ft: 0.055, hit: 2 } },
  px_hwarang: { F: 48, foot: 2, walk: 6, wfps: 11, hero: 1.5, px: true, idle: 4, hurtRow: 16, atk: { row: 12, frames: 5, ft: 0.045, hit: 1 } },
  knight_px: { F: 96, foot: 8, walk: 6, hero: 1.25, diag: true, atk: { row: 12, frames: 6, ft: 0.055, hit: 3 } },
  // Gemini-drawn sheets (tools/build_gem_sheet.py): large painted cells shown scaled down and smoothed;
  // they only have a right-facing attack (mirrored for left), so attacks turn sideways
  gem_knight: { F: 192, foot: 6, walk: 4, wfps: 7, hero: 0.44, smooth: true, sideAtk: true, atk: { row: 12, frames: 4, ft: 0.075, hit: 1 } },
  // foes: base shrinks the painted cell to game size (pre-scaled once on load); no hurt or cast rows of their own
  gem_imp: { F: 192, foot: 6, walk: 4, base: 0.32, sideAtk: true, noHurt: true, noCast: true, atk: { row: 12, frames: 4, ft: 0.09, hit: 1 } },
  mage_white: { F: 64, foot: 3, walk: 8, hero: 1.05, atk: { row: 0, frames: 7, ft: 0.06, hit: 5 } }, // 무녀: arms raised in a spellcast
  knight_dark: { F: 64, foot: 3, walk: 8, hero: 1.05, atk: { row: 12, frames: 6, ft: 0.055, hit: 3 } }, // 화랑: a sword slash
  mage_px: { F: 96, foot: 8, walk: 8, hero: 1.05, diag: true, atk: { row: 4, frames: 8, ft: 0.05, hit: 4 } },
  elf_px: { F: 64, foot: 5, walk: 8, hero: 1.15, diag: true, atk: { row: 16, frames: 13, ft: 0.03, hit: 9 } },
};
const sheetInfo = (s) => SHEETS[s] || { F: 64, foot: 3, walk: 8 };
const FOE_ATK = { row: 12, frames: 6, ft: 0.075, hit: 3 }; // LPC slash: every foe sheet swings a club or claws
// 0 up, 1 left, 2 down, 3 right
const dir4 = (x, y) => (Math.abs(x) > Math.abs(y) ? (x < 0 ? 1 : 3) : (y < 0 ? 0 : 2));
// 0 up-left, 1 down-left, 2 down-right, 3 up-right, -1 when the heading is close to a cardinal direction
function diag4(x, y) {
  const ax = Math.abs(x), ay = Math.abs(y);
  if (ax < 0.45 * ay || ay < 0.45 * ax) return -1;
  return x < 0 ? (y < 0 ? 0 : 1) : (y < 0 ? 3 : 2);
}

const HEROES = [
  { id: 'knight', name: '강철 기사', sheet: 'px_knight', weapon: 'sword', hp: 130, spd: 1, armor: 1, might: 0, area: 0, cd: 0,
    desc: '붉은 갑주의 검객. 단단한 몸으로 요괴 떼 한가운데를 가른다.', perk: '방어 +1 · 체력 130' },
  { id: 'elf', name: '숲의 궁수', sheet: 'px_elf', weapon: 'arrow', hp: 100, spd: 1.14, armor: 0, might: 0, area: 0, cd: 0,
    desc: '바람처럼 달리며 먼 곳의 요괴부터 꿰뚫는다.', perk: '이동 속도 +14%' },
  { id: 'mage', name: '여우 도사', sheet: 'px_mage', weapon: 'foxfire', hp: 90, spd: 1, armor: 0, might: 0.05, area: 0.15, cd: 0.05,
    desc: '여우 탈을 쓴 도사. 여우불과 부적으로 넓게 태운다.', perk: '범위 +15% · 재사용 -5% · 공격 +5%' },
  { id: 'shaman', name: '무녀 설화', sheet: 'px_shaman', weapon: 'holy', hp: 100, spd: 1.02, armor: 0, might: 0, area: 0.1, cd: 0, regen: 0.6, price: 800,
    desc: '방울을 흔들어 요괴가 몰린 곳에 하늘의 빛을 내린다.', perk: '범위 +10% · 초당 회복 +0.6' },
  { id: 'hwarang', name: '화랑 도윤', sheet: 'px_hwarang', weapon: 'flysword', hp: 110, spd: 1.08, armor: 0, might: 0.05, area: 0, cd: 0, crit: 0.1, price: 1200,
    desc: '창을 쥐고 비검을 부리는 신라의 젊은 무사.', perk: '치명타 +10% · 이동 +8% · 공격 +5%' },
];

const WEAPONS = {
  sword: { name: '검기', icon: 'sk_k_charge', evoName: '천검 일섬', evoIcon: 'sk_k_doom', pair: 'might',
    desc: ['바라보는 쪽으로 검기를 날린다.', '피해 +2', '뒤쪽으로도 한 번 더 벤다.', '피해 +3, 범위 +10%', '재사용 -8%', '피해 +4, 범위 +10%', '피해 +4', '피해 +5, 범위 +10%'],
    evoDesc: '주위를 한 바퀴 베는 거대한 검기. 피해 1.6배.' },
  arrow: { name: '신궁', icon: 'sk_e_triple', evoName: '화살비', evoIcon: 'sk_e_rain', pair: 'amount',
    desc: ['가장 가까운 요괴에게 화살을 쏜다.', '피해 +1, 관통 +1', '화살 +1', '재사용 -8%', '피해 +2, 관통 +1', '화살 +1', '피해 +2', '피해 +3, 관통 +2'],
    evoDesc: '하늘에서 화살비가 쏟아지고 화살이 모든 적을 관통한다.' },
  foxfire: { name: '여우불', icon: 'sk_m_fire', evoName: '구미호의 불꽃', evoIcon: 'sk_m_inferno', pair: 'wisdom',
    desc: ['적을 쫓아가 터지는 도깨비불을 날린다.', '피해 +2', '불꽃 +1', '폭발 범위 +15%', '피해 +3', '불꽃 +1', '재사용 -10%', '피해 +5, 폭발 범위 +15%'],
    evoDesc: '아홉 갈래 여우불이 터진 자리에 불바다를 남긴다.' },
  talisman: { name: '수호 부적', icon: 'scroll-town', evoName: '일월 부적', evoIcon: 'sk_e_starfall', pair: 'area',
    desc: ['몸 주위를 도는 부적이 닿는 요괴를 태운다.', '부적 +1', '피해 +2, 지속 +0.5초', '부적 +1', '회전 속도 +20%', '부적 +1', '피해 +3, 범위 +15%', '부적 +1'],
    evoDesc: '해와 달 부적이 쉬지 않고 돈다. 크기와 피해 증가.' },
  lightning: { name: '뇌전', icon: 'sk_m_chain', evoName: '뇌신의 심판', evoIcon: 'sk_k_judge', pair: 'magnet',
    desc: ['화면 안의 요괴에게 벼락을 내린다.', '벼락 +1', '피해 +4', '벼락 +1', '범위 +20%', '벼락 +1', '피해 +6', '벼락 +1, 재사용 -10%'],
    evoDesc: '벼락이 주변 요괴 네 마리에게 연쇄로 튄다.' },
  frost: { name: '서리 결계', icon: 'sk_m_blizzard', evoName: '동장군의 숨결', evoIcon: 'sk_e_frost', pair: 'armor',
    desc: ['주위에 서리 결계를 펼쳐 피해를 주고 느리게 한다.', '범위 +12%', '피해 +1', '범위 +12%', '피해 +2', '범위 +12%', '피해 +2, 둔화 강화', '범위 +15%'],
    evoDesc: '결계가 크게 넓어지고 요괴를 얼려 붙잡는다.' },
  whirl: { name: '회오리 륜', icon: 'sk_e_wind', evoName: '태풍 륜', evoIcon: 'sk_e_energy', pair: 'haste',
    desc: ['날아갔다 돌아오는 칼날 륜을 던진다.', '피해 +2', '륜 +1', '크기 +15%', '피해 +3', '륜 +1', '재사용 -10%', '피해 +5'],
    evoDesc: '거대한 태풍 륜이 더 멀리, 더 많이 날아간다.' },
  meteor: { name: '유성', icon: 'sk_m_meteor', evoName: '일식 유성우', evoIcon: 'sk_m_eclipse', pair: 'growth',
    desc: ['요괴 무리 위로 유성을 떨어뜨린다.', '유성 +1', '피해 +6', '범위 +15%', '유성 +1', '피해 +8', '재사용 -10%', '유성 +1, 피해 +10'],
    evoDesc: '검은 해에서 유성우가 쏟아지고 땅을 불태운다.' },
  quake: { name: '대지 분쇄', icon: 'sk_k_quake', evoName: '천지개벽', evoIcon: 'sk_k_avatar', pair: 'vigor',
    desc: ['땅을 내리쳐 주위로 충격파를 퍼뜨리고 요괴를 잠시 기절시킨다.', '피해 +2', '범위 +15%', '피해 +4', '기절 +0.2초', '재사용 -12%', '범위 +15%', '피해 +6'],
    evoDesc: '충격파가 세 번 연달아 퍼지며 땅이 갈라진다.' },
  phoenix: { name: '불사조', icon: 'sk_e_phoenix', evoName: '주작 강림', evoIcon: 'wings', pair: 'crit',
    desc: ['불사조가 화면을 가로지르며 지나간 길을 불태운다.', '피해 +2', '피해 +4', '불사조 +1', '불길 지속 +40%', '피해 +4', '재사용 -10%', '불사조 +1, 피해 +6'],
    evoDesc: '거대한 주작이 사방에서 날아들고 불길이 오래 남는다.' },
  frozenorb: { name: '빙결 구슬', icon: 'frozen-orb', evoName: '설한 구슬', evoIcon: 'icebolt', pair: 'dur',
    desc: ['천천히 굴러가며 사방으로 얼음 조각을 뿜는 구슬을 던진다.', '조각 피해 +1', '구슬 지속 +0.5초', '조각 피해 +1', '재사용 -10%', '조각 피해 +2', '구슬 +1', '조각 피해 +2, 마지막 폭발 강화'],
    evoDesc: '두 줄기 나선으로 얼음을 뿜고 맞은 요괴를 얼린다.' },
  flysword: { name: '비검', icon: 'sword2', evoName: '만검귀종', evoIcon: 'sword3', pair: 'velocity',
    desc: ['등 뒤에 떠오른 검이 요괴를 향해 날아가 꿰뚫는다.', '검 +1', '피해 +2', '검 +1', '관통 +2', '검 +1', '피해 +3', '검 +1'],
    evoDesc: '하늘을 덮는 검이 두 번씩 쏟아지며 모든 적을 꿰뚫는다.' },
  poison: { name: '독무', icon: 'sk_e_spirit', evoName: '역병의 늪', evoIcon: 'skull', pair: 'area',
    desc: ['독 호리병을 던져 독안개를 피운다. 안개 속 요괴는 느려진다.', '피해 +1', '호리병 +1', '범위 +15%', '피해 +2', '호리병 +1', '지속 +1초', '피해 +3, 범위 +15%'],
    evoDesc: '독안개가 늪이 되어 넓게 퍼지고 훨씬 오래 남는다.' },
  holy: { name: '천벌', icon: 'holy', evoName: '천제의 심판', evoIcon: 'transcend', pair: 'wisdom',
    desc: ['요괴가 가장 몰린 곳에 하늘의 빛기둥을 내린다.', '피해 +6', '범위 +15%', '빛기둥 +1', '피해 +8', '기절 +0.4초', '빛기둥 +1', '피해 +10, 재사용 -10%'],
    evoDesc: '빛기둥 주위로 작은 빛이 연달아 내리꽂히고 체력을 회복한다.' },
};
const W_MAX = 8;

const PASSIVES = {
  might: { name: '힘의 탕약', icon: 'pot-red', desc: '공격력 +10%', max: 5 },
  haste: { name: '바람의 탕약', icon: 'pot-wind', desc: '이동 속도 +10%', max: 5 },
  vigor: { name: '생명의 탕약', icon: 'pot-life', desc: '최대 체력 +20%, 초당 회복 +0.3', max: 5 },
  wisdom: { name: '지혜의 탕약', icon: 'pot-wise', desc: '재사용 대기 -8%', max: 5 },
  magnet: { name: '흡혼 구슬', icon: 'pot-blue', desc: '줍는 거리 +35%', max: 5 },
  area: { name: '확산의 탕약', icon: 'pot-purple', desc: '공격 범위 +10%', max: 5 },
  amount: { name: '분신술', icon: 'pot-orange', desc: '투사체 +1', max: 2 },
  armor: { name: '강철 탕약', icon: 'pot-iron', desc: '받는 피해 -1', max: 5 },
  growth: { name: '깨달음의 탕약', icon: 'pot-exp', desc: '얻는 경험치 +8%', max: 5 },
  crit: { name: '용기의 탕약', icon: 'pot-brave', desc: '치명타 확률 +5%', max: 5 },
  dur: { name: '인내의 탕약', icon: 'pot-green', desc: '효과 지속 시간 +12%', max: 5 },
  velocity: { name: '질풍의 탕약', icon: 'pot-mana', desc: '투사체 속도 +12%', max: 5 },
};
const SLOT_W = 7; // weapon slots

// ---------------------------------------------------------------- skill tree (PoE-style web, allocated with level-up points)
// a node's p adds passive "levels" (same units as the old tonics); small nodes are worth 0.6 of a level
const SMALL = 0.6, HYBRID = 0.4;
const PASSIVE_UNIT = { might: ['공격력', 10, '%'], haste: ['이동 속도', 10, '%'], vigor: ['최대 체력', 20, '%'], wisdom: ['재사용 대기', -8, '%'],
  magnet: ['줍는 거리', 35, '%'], area: ['공격 범위', 10, '%'], amount: ['투사체', 1, ''], armor: ['받는 피해', -1, ''], growth: ['경험치', 8, '%'],
  crit: ['치명타 확률', 5, '%'], dur: ['효과 지속', 12, '%'], velocity: ['투사체 속도', 12, '%'] };
const TREE_BRANCHES = [
  { name: '힘', col: '#e0523a', icon: 'sword', smalls: ['might', 'might', 'might', 'might'], notable: ['패도', { might: 2 }],
    key: ['패왕', { might: 4 }, { hpMul: 0.8 }, '최대 체력 -20%'] },
  { name: '신속', col: '#5fbf9a', icon: 'sprint', smalls: ['haste', 'wisdom', 'haste', 'wisdom'], notable: ['질풍', { haste: 1, wisdom: 1 }],
    key: ['질풍노도', { haste: 2, wisdom: 2 }, { takenMul: 1.15 }, '받는 피해 +15%'] },
  { name: '생명', col: '#d84a6a', icon: 'heart-drop', smalls: ['vigor', 'armor', 'vigor', 'vigor'], notable: ['철벽', { armor: 2 }],
    key: ['불굴', { vigor: 3, armor: 2 }, { speedMul: 0.9 }, '이동 속도 -10%'] },
  { name: '확산', col: '#9a6ad8', icon: 'aura', smalls: ['area', 'dur', 'area', 'dur'], notable: ['광역', { area: 2 }],
    key: ['천지개벽', { area: 4, dur: 2 }, { cdMul: 1.15 }, '재사용 대기 +15%'] },
  { name: '연사', col: '#e8a040', icon: 'arrow-rain', smalls: ['velocity', 'velocity', 'dur', 'velocity'], notable: ['분신', { amount: 1 }],
    key: ['만발', { amount: 2, velocity: 2 }, { dmgMul: 0.8 }, '공격력 -20%'] },
  { name: '행운', col: '#4a9ad8', icon: 'star', smalls: ['magnet', 'crit', 'growth', 'crit'], notable: ['천운', { crit: 2, growth: 1 }],
    key: ['흡혼대법', { magnet: 3, growth: 3, crit: 2 }, { hpMul: 0.9 }, '최대 체력 -10%'] },
];
const BRANCH_OF = {}; // passive -> branch name, for evolution hints
TREE_BRANCHES.forEach((b) => { for (const k of [...b.smalls, ...Object.keys(b.notable[1])]) if (!BRANCH_OF[k]) BRANCH_OF[k] = b.name; });
const TREE = (() => { // centre, six spokes of six nodes, and two rings of hybrid nodes tying neighbouring spokes into a web
  const nodes = { c: { id: 'c', r: 0, a: 0, kind: 'core', name: '각성', p: {}, links: [] } };
  const link = (a, b) => { nodes[a].links.push(b); nodes[b].links.push(a); };
  TREE_BRANCHES.forEach((b, i) => {
    const a = -Math.PI / 2 + (i * Math.PI) / 3;
    const steps = [['small', b.smalls[0]], ['small', b.smalls[1]], ['notable'], ['small', b.smalls[2]], ['small', b.smalls[3]], ['key']];
    let prev = 'c';
    steps.forEach(([kind, k], j) => {
      const id = `b${i}_${j + 1}`, n = { id, r: j + 1, a, kind, branch: i, links: [] };
      if (kind === 'small') { n.p = { [k]: SMALL }; n.name = `${b.name}의 길`; }
      else if (kind === 'notable') { n.name = b.notable[0]; n.p = b.notable[1]; }
      else { n.name = b.key[0]; n.p = b.key[1]; n.mods = b.key[2]; n.cost = b.key[3]; }
      nodes[id] = n; link(prev, id); prev = id;
    });
  });
  for (const r of [2, 4]) TREE_BRANCHES.forEach((b, i) => {
    const j = (i + 1) % 6, nb = TREE_BRANCHES[j], id = `h${r}_${i}`;
    nodes[id] = { id, r: r + 0.25, a: -Math.PI / 2 + (i * Math.PI) / 3 + Math.PI / 6, kind: 'small', hybrid: true, name: `${b.name}·${nb.name} 융합`,
      p: { [b.smalls[0]]: HYBRID, [nb.smalls[0]]: HYBRID }, links: [] };
    link(`b${i}_${r}`, id); link(id, `b${j}_${r}`);
  });
  return nodes;
})();
function nodeText(n) {
  const parts = Object.entries(n.p).map(([k, v]) => {
    const [nm, unit, suf] = PASSIVE_UNIT[k], val = Math.round(v * unit * 10) / 10;
    return `${nm} ${val > 0 ? '+' : ''}${val}${suf}`;
  });
  if (n.cost) parts.push(n.cost);
  return parts.join(', ');
}

const META = {
  might: { name: '공격 수련', icon: 'sword', desc: '공격력 +5%', max: 5, cost: 60 },
  vigor: { name: '체력 수련', icon: 'heart-drop', desc: '최대 체력 +20', max: 5, cost: 50 },
  haste: { name: '경공술', icon: 'sprint', desc: '이동 속도 +5%', max: 3, cost: 80 },
  magnet: { name: '흡혼술', icon: 'sparkles', desc: '줍는 거리 +15%', max: 3, cost: 50 },
  growth: { name: '참선', icon: 'spellbook', desc: '경험치 +5%', max: 5, cost: 70 },
  greed: { name: '보부상 인연', icon: 'gold', desc: '엽전 +15%', max: 5, cost: 60 },
  revive: { name: '환생 부적', icon: 'heal', desc: '쓰러지면 한 번 되살아난다', max: 1, cost: 400 },
  luck: { name: '길몽', icon: 'star', desc: '레벨업 선택지 +1', max: 1, cost: 500 },
  reroll: { name: '점괘', icon: 'hourglass', desc: '판마다 다시 뽑기 +1', max: 3, cost: 80 },
  banish: { name: '봉인술', icon: 'scroll-armor', desc: '판마다 봉인 +1', max: 2, cost: 90 },
};

// foes: hp/spd/dmg at minute 0; hp scales with time. tint = rgba glaze laid over the sprite
const FOES = {
  imp: { name: '꼬마 도깨비', sheet: 'gem_imp', hp: 7, spd: 40, dmg: 5, xp: 1, r: 11, s: 0.85 },
  wolf: { name: '승냥이 요괴', sheet: 'wolfman', hp: 11, spd: 66, dmg: 6, xp: 1, r: 12, s: 1 },
  gangsi: { name: '굶주린 강시', sheet: 'gangsi', hp: 26, spd: 34, dmg: 8, xp: 2, r: 12, s: 1 },
  skel: { name: '백골 귀병', sheet: 'skeleton', hp: 34, spd: 50, dmg: 9, xp: 2, r: 12, s: 1 },
  boar: { name: '멧돼지 요괴', sheet: 'boarman', hp: 50, spd: 56, dmg: 11, xp: 3, r: 13, s: 1.05, charge: true },
  caster: { name: '도깨비불 꼬마', sheet: 'gem_imp', tint: 'rgba(255,150,40,0.38)', hp: 16, spd: 46, dmg: 9, xp: 2, r: 11, s: 0.9, ranged: 'fire' },
  voidcaster: { name: '어둠 술사', sheet: 'skeleton', tint: 'rgba(110,40,200,0.55)', soul: '170,120,255', hp: 120, spd: 50, dmg: 15, xp: 5, r: 12, s: 1.05, ranged: 'void' },
  snowimp: { name: '눈 도깨비', sheet: 'gem_imp', tint: 'rgba(150,215,255,0.5)', hp: 18, spd: 50, dmg: 8, xp: 2, r: 11, s: 0.9 },
  dalgyal: { name: '달걀귀신', sheet: 'zombie', tint: 'rgba(245,245,252,0.72)', hp: 55, spd: 50, dmg: 12, xp: 3, r: 12, s: 1.05, soul: '220,230,255' },
  boss4: { name: '동장군', sheet: 'dokkaebi_big', tint: 'rgba(150,210,255,0.5)', hp: 11000, spd: 50, dmg: 32, xp: 150, r: 28, s: 2.2, boss: 'stomp' },
  dok: { name: '도깨비 장수', sheet: 'dokkaebi', hp: 75, spd: 48, dmg: 12, xp: 3, r: 13, s: 1.05 },
  liz: { name: '이무기 수졸', sheet: 'lizardman', hp: 95, spd: 58, dmg: 14, xp: 4, r: 13, s: 1.05 },
  big: { name: '산도깨비', sheet: 'dokkaebi_big', hp: 230, spd: 40, dmg: 18, xp: 8, r: 18, s: 1.35 },
  frostwolf: { name: '설원 승냥이', sheet: 'wolfman', tint: 'rgba(120,190,255,0.5)', hp: 70, spd: 78, dmg: 13, xp: 3, r: 12, s: 1.05, charge: true },
  wraith: { name: '어둠에 삼켜진 원귀', sheet: 'zombie', tint: 'rgba(130,90,255,0.45)', soul: '170,120,255', hp: 170, spd: 44, dmg: 16, xp: 5, r: 13, s: 1.15 },
  voidskel: { name: '그림자 귀병', sheet: 'skeleton', tint: 'rgba(70,30,140,0.6)', soul: '170,120,255', hp: 140, spd: 60, dmg: 16, xp: 5, r: 13, s: 1.1 },
  jar: { name: '옹기', prop: 'jar', hp: 1, spd: 0, dmg: 0, xp: 0, r: 13, s: 1 },
  lantern: { name: '석등', prop: 'lantern', hp: 1, spd: 0, dmg: 0, xp: 0, r: 12, s: 1 },
  boss1: { name: '저승차사 강림', sheet: 'jeoseung', hp: 2600, spd: 56, dmg: 22, xp: 80, r: 24, s: 1.9, boss: 'dash' },
  boss2: { name: '우두귀왕', sheet: 'minotaur', hp: 9000, spd: 50, dmg: 30, xp: 150, r: 28, s: 2.2, boss: 'stomp' },
  boss3: { name: '어둠의 군주 어둑시니', sheet: 'vampire', tint: 'rgba(90,40,200,0.5)', soul: '170,120,255', hp: 24000, spd: 54, dmg: 36, xp: 220, r: 30, s: 2.5, boss: 'nova', final: true },
  boss5: { name: '묘지기 백골왕', sheet: 'skeleton', tint: 'rgba(235,230,210,0.45)', soul: '220,230,255', hp: 14000, spd: 52, dmg: 30, xp: 180, r: 26, s: 2.3, boss: 'nova' },
};
const WAVES = [
  [0, ['imp']], [1, ['imp', 'wolf', 'imp']], [2, ['wolf', 'gangsi', 'caster']], [3, ['gangsi', 'skel', 'caster']], [4, ['skel', 'boar', 'caster']],
  [5, ['skel', 'boar', 'gangsi', 'caster']], [6, ['boar', 'dok', 'caster']], [7, ['dok', 'liz', 'boar']], [8, ['liz', 'frostwolf', 'caster']],
  [9, ['liz', 'big', 'dok', 'frostwolf']], [10, ['wraith', 'big', 'voidcaster']], [11, ['wraith', 'voidskel', 'frostwolf', 'voidcaster']],
  [12, ['voidskel', 'big', 'liz', 'voidcaster']], [13, ['wraith', 'voidskel', 'big', 'frostwolf']], [14, ['voidskel', 'big', 'frostwolf', 'wraith', 'voidcaster']],
];
// 혈월: a blood moon rises between the bosses; the horde rages for a while and pays out more
const BLOOD_MOONS = [150, 420];
const BLOOD_LEN = 25;
const CAST = { row: 0, frames: 7, ft: 0.09, hit: 5 }; // LPC spellcast
// one floor of the descent: ten minutes, a lesser lord midway, the floor's warden at 9:00, then the way down opens
const FLOOR_LEN = 600;
const EVENTS = [
  { t: 80, type: 'swarm', foe: 'wolf', n: 22 },
  { t: 170, type: 'ring', foe: 'gangsi', n: 30 },
  { t: 270, type: 'boss', foe: 'mid' },
  { t: 360, type: 'swarm', foe: 'boar', n: 30 },
  { t: 450, type: 'ring', foe: 'skel', n: 44 },
  { t: 540, type: 'boss', foe: 'warden' },
];
const RUN_LEN = FLOOR_LEN;
// three nights: ground, props, waves and the foes events swap in are per stage
const STAGES = [
  { id: 'field', name: '갈대 들녘', sub: '첫째 밤', desc: '도깨비와 승냥이가 갈대밭을 헤치고 몰려온다.', diff: 1, hp: 1, gold: 1,
    ground: { base: '#1c2620', blob: ['rgba(40,58,44,0.35)', 'rgba(16,22,20,0.35)'], grass: ['rgba(78,104,74,0.55)', 'rgba(110,130,88,0.45)'], dots: ['rgba(220,120,140,0.6)', 'rgba(230,220,160,0.55)'] },
    props: [[0, 35], [4, 20], [1, 17], [2, 16], [3, 12]], waves: WAVES, swap: {}, mid: 'boss1', warden: 'boss2' },
  { id: 'grave', name: '북망산 무덤골', sub: '둘째 밤', desc: '안개 낀 비석 사이로 강시와 달걀귀신이 떠돈다.', diff: 2, hp: 1.25, gold: 1.35, unlock: { stage: 'field', t: 600, text: '갈대 들녘에서 10분 버티기' },
    ground: { base: '#1f1d26', blob: ['rgba(52,46,64,0.4)', 'rgba(14,12,18,0.4)'], grass: ['rgba(90,84,100,0.45)', 'rgba(70,90,70,0.4)'], dots: ['rgba(200,190,230,0.4)', 'rgba(150,150,170,0.4)'] },
    props: [[1, 38], [2, 22], [0, 18], [3, 14], [4, 8]], fog: true,
    waves: [[0, ['gangsi', 'imp']], [1, ['gangsi', 'skel']], [2, ['skel', 'dalgyal', 'caster']], [3, ['dalgyal', 'gangsi', 'skel']], [4, ['dalgyal', 'skel', 'caster']], [5, ['wraith', 'skel', 'dalgyal']],
      [6, ['wraith', 'dalgyal', 'voidcaster']], [8, ['wraith', 'voidskel', 'dalgyal']], [10, ['wraith', 'voidskel', 'voidcaster']], [12, ['voidskel', 'wraith', 'big']], [14, ['voidskel', 'wraith', 'voidcaster', 'big']]],
    swap: { wolf: 'dalgyal', boar: 'skel', frostwolf: 'voidskel' }, mid: 'boss1', warden: 'boss5' },
  { id: 'snow', name: '한빙 설원', sub: '셋째 밤', desc: '눈보라 속, 얼음 동굴에서 동장군이 깨어난다.', diff: 3, hp: 1.5, gold: 1.7, unlock: { stage: 'grave', t: 600, text: '북망산 무덤골에서 10분 버티기' },
    ground: { base: '#b9c8d8', blob: ['rgba(235,244,252,0.5)', 'rgba(150,170,195,0.35)'], grass: ['rgba(120,140,160,0.35)', 'rgba(250,252,255,0.6)'], dots: ['rgba(255,255,255,0.8)', 'rgba(170,200,230,0.6)'] },
    props: [[5, 30], [6, 30], [7, 22], [0, 10], [3, 8]], snow: true,
    waves: [[0, ['snowimp']], [1, ['snowimp', 'frostwolf']], [2, ['frostwolf', 'snowimp', 'caster']], [3, ['frostwolf', 'skel', 'snowimp']], [4, ['frostwolf', 'boar', 'snowimp']], [6, ['frostwolf', 'dok', 'voidskel']],
      [8, ['big', 'frostwolf', 'liz']], [10, ['big', 'voidskel', 'frostwolf']], [12, ['big', 'voidskel', 'voidcaster']], [14, ['big', 'voidskel', 'frostwolf', 'voidcaster']]],
    swap: { wolf: 'frostwolf', gangsi: 'snowimp', boar: 'frostwolf', skel: 'voidskel', wraith: 'voidskel', boss2: 'boss4' }, mid: 'boss2', warden: 'boss4' },
  { id: 'void', name: '어둑시니의 궁', sub: '넷째 밤', desc: '빛이 닿지 않는 그림자 궁궐. 원귀와 그림자 귀병이 들끓는다.', diff: 4, hp: 1.8, gold: 2.1, unlock: { floor: 4, text: '하강으로 지하 4층까지 내려가기' },
    ground: { base: '#16111f', blob: ['rgba(70,36,110,0.35)', 'rgba(6,4,10,0.5)'], grass: ['rgba(120,80,170,0.35)', 'rgba(70,46,100,0.4)'], dots: ['rgba(200,150,255,0.6)', 'rgba(255,120,200,0.45)'] },
    props: [[1, 32], [2, 26], [3, 20], [0, 10], [4, 6]], voidsky: true,
    waves: [[0, ['imp', 'gangsi']], [1, ['gangsi', 'skel', 'caster']], [2, ['skel', 'voidcaster', 'gangsi']], [3, ['wraith', 'skel', 'voidcaster']], [5, ['wraith', 'voidskel', 'voidcaster']],
      [7, ['voidskel', 'wraith', 'big']], [10, ['voidskel', 'wraith', 'voidcaster', 'big']]],
    swap: { wolf: 'voidskel', boar: 'wraith', frostwolf: 'voidskel' }, mid: 'boss4', warden: 'boss3' },
];
const stageOf = (id) => STAGES.find((st) => st.id === id) || STAGES[0];
const GROUND_PROPS = new Set([0, 4, 5, 7]); // flat props drawn under everyone; the rest are y-sorted with the bodies
// skills whose kills blow the body apart and can set off the next one
const EXPLOSIVE = new Set(['meteor', 'foxfire', 'quake', 'holy', 'phoenix', 'bomb', 'lightning', 'pop']);
// what a broken jar or lantern spills: [kind, weight, value]
const ITEM_DROPS = [['goldbag', 26, 25], ['heal', 22, 30], ['bomb', 16, 0], ['frenzy', 13, 0], ['freeze', 11, 0], ['vacuum', 8, 0], ['xp', 4, 30]];
const ITEM_ICON = { goldbag: 'gold', heal: 'hp-potion', bomb: 'fireball', freeze: 'hourglass', frenzy: 'sk_k_rage', vacuum: 'sparkles', xp: 'awakegem', gold: 'gold' };
const REEL_SYMBOLS = ['gold', 'hp-potion', 'star', 'sparkles', 'crown', 'awakegem'];
const ITEM_LABEL = { goldbag: '엽전 꾸러미', bomb: '벽력탄!', freeze: '정지 부적', frenzy: '광폭 탕약!', vacuum: '흡혼 부적', heal: '약과' };

// ---------------------------------------------------------------- save
const SAVE_KEY = 'eclipse_survivor_v1';
let save = { gold: 0, up: {}, best: null, sound: true, hero: 'knight', stage: 'field', owned: {}, ach: {}, dex: {},
  stats: { kills: 0, bossKills: {}, bestCombo: 0, evolves: 0, bombs: 0, props: 0, clears: {}, best: {}, endlessBest: 0, bestFloor: 1 },
  opt: { shake: true, nums: true, mvol: 0.7, svol: 0.8 } };
try { const s = JSON.parse(localStorage.getItem(SAVE_KEY)); if (s) save = Object.assign(save, s); } catch (e) { /* storage unavailable: play without saving */ }
function fixSave() { // older saves lack the newer sections
  const d = { owned: {}, ach: {}, dex: {}, stage: 'field', stats: {}, opt: {} };
  for (const k in d) if (save[k] === undefined) save[k] = d[k];
  save.stats = Object.assign({ kills: 0, bossKills: {}, bestCombo: 0, evolves: 0, bombs: 0, props: 0, clears: {}, best: {}, endlessBest: 0, bestFloor: 1 }, save.stats);
  save.opt = Object.assign({ shake: true, nums: true, mvol: 0.7, svol: 0.8 }, save.opt);
}
fixSave();
const heroOwned = (h) => !h.price || save.owned[h.id];
function stageOpen(st) {
  if (!st.unlock) return true;
  if (st.unlock.floor) return (save.stats.bestFloor || 1) >= st.unlock.floor;
  return (save.stats.best[st.unlock.stage] || 0) >= st.unlock.t || save.stats.clears[st.unlock.stage];
}
// floors cycle through the lands, starting from the one picked before setting out
const floorStage = (n) => STAGES[(G.startIdx + n - 1) % STAGES.length];
// how deep into the night it feels: floor time plus five minutes for every floor already cleared
const depthT = () => G.t + (G.floor - 1) * 300;
function persist() { try { localStorage.setItem(SAVE_KEY, JSON.stringify(save)); } catch (e) { /* ignore */ } }
// ---------------------------------------------------------------- the lasting tree (bought with 엽전 between runs)
const PT_BRANCHES = [
  { name: '무력', col: '#ff8a6a', icon: 'sword', nodes: [['might', '공격 수련'], ['might', '공격 수련'], ['crit', '날카로운 눈', 1], ['might', '공격 수련'], ['might', '공격 수련'], ['wlv', '숙련된 손', 1], ['might', '패왕의 기세', 1]] },
  { name: '체력', col: '#7dffa8', icon: 'heart-drop', nodes: [['vigor', '체력 수련'], ['vigor', '체력 수련'], ['guard', '철갑', 1], ['vigor', '체력 수련'], ['vigor', '체력 수련'], ['revive', '환생 부적', 1], ['vigor', '불굴의 몸', 1]] },
  { name: '신법', col: '#8ac8ff', icon: 'sprint', nodes: [['haste', '경공술'], ['magnet', '흡혼술'], ['dash', '축지법', 1], ['haste', '경공술'], ['magnet', '흡혼술'], ['dash', '축지법', 1], ['haste', '바람의 발', 1]] },
  { name: '수련', col: '#c8a0ff', icon: 'spellbook', nodes: [['growth', '참선'], ['growth', '참선'], ['pts', '선견지명', 1], ['growth', '참선'], ['growth', '참선'], ['pts', '깨달음의 씨앗', 1], ['growth', '대오각성', 1]] },
  { name: '운명', col: '#ffd76a', icon: 'star', nodes: [['greed', '보부상 인연'], ['reroll', '점괘'], ['banish', '봉인술', 1], ['greed', '보부상 인연'], ['gold0', '노잣돈'], ['luck', '길몽', 1], ['greed', '거상의 운', 1]] },
];
const PT_CROSS = [['magnet', '흡혼술'], ['reroll', '점괘'], ['gold0', '노잣돈'], ['banish', '봉인술'], ['reroll', '점괘']];
const PT_DESC = {
  might: '공격력 +5%', vigor: '최대 체력 +20', haste: '이동 속도 +5%', magnet: '줍는 거리 +15%', growth: '경험치 +5%', greed: '엽전 +15%',
  revive: '쓰러지면 한 번 되살아난다', luck: '레벨업 선택지 +1', reroll: '판마다 다시 뽑기 +1', banish: '판마다 봉인 +1',
  crit: '치명타 확률 +3%', wlv: '시작 무기가 Lv.2로 시작', guard: '방어 +1', dash: '질주 재사용 -15%', pts: '판을 시작할 때 스킬 트리 포인트 +1', gold0: '판을 시작할 때 엽전 40냥',
};
const PT = (() => {
  const T = { root: { id: 'root', a: 0, r: 0, links: [], k: null, name: '수련의 뿌리', cost: 0 } };
  const link = (a, b) => { T[a].links.push(b); T[b].links.push(a); };
  const nb = PT_BRANCHES.length;
  PT_BRANCHES.forEach((B, i) => {
    const a = -Math.PI / 2 + (i * TAU) / nb;
    B.nodes.forEach(([k, name, big], d) => {
      const id = `p${i}_${d}`;
      T[id] = { id, a, r: 1.9 + d * 1.32, links: [], k, name, big: !!big, branch: i, cost: Math.round((50 + d * 45) * (big ? 1.8 : 1) / 10) * 10 };
      link(id, d ? `p${i}_${d - 1}` : 'root');
    });
  });
  PT_CROSS.forEach(([k, name], i) => { // bridges between neighbouring branches
    const id = `x${i}`, a = -Math.PI / 2 + ((i + 0.5) * TAU) / nb;
    T[id] = { id, a, r: 1.9 + 2.6 * 1.32, links: [], k, name, cost: 220, cross: true };
    link(id, `p${i}_2`); link(id, `p${(i + 1) % nb}_3`);
  });
  return T;
})();
let metaLv = {};
function refreshMeta() {
  metaLv = {};
  for (const id of save.ptree) { const n = PT[id]; if (n && n.k) metaLv[n.k] = (metaLv[n.k] || 0) + 1; }
}
const mlv = (k) => metaLv[k] || 0;
const ptOpen = (id) => !save.ptree.includes(id) && PT[id].links.some((l) => save.ptree.includes(l));
if (!Array.isArray(save.ptree)) { // the old upgrade list becomes the tree: hand back what was spent on it
  let spent = 0;
  for (const [id, m] of Object.entries(META)) for (let i = 0; i < (save.up[id] || 0); i++) spent += m.cost * (i + 1);
  save.gold += spent; save.up = {}; save.ptree = ['root'];
  if (spent) save.ptRefund = spent;
}
save.ptree = save.ptree.filter((id) => PT[id]);
if (!save.ptree.includes('root')) save.ptree.unshift('root');
refreshMeta();

// ---------------------------------------------------------------- assets
const IMG = {};
// shrink a large painted sheet once to the size it is drawn at, so crowds blit 1:1 instead of resampling every frame
function prescale(sheet) {
  const info = SHEETS[sheet], im = IMG[sheet];
  if (!info || !info.base || !im || info.prescaled) return;
  const k = clamp(info.base * ZOOM * DPR, 0.1, 1), F2 = Math.max(8, Math.round(info.F * k)), k2 = F2 / info.F;
  const cols = Math.round(im.width / info.F), rows = Math.round(im.height / info.F);
  let src = im, w = im.width, h = im.height;
  while (w * 0.5 > cols * F2) { // halve step by step for a clean result
    const c = document.createElement('canvas'); c.width = Math.round(w / 2); c.height = Math.round(h / 2);
    const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; g.drawImage(src, 0, 0, c.width, c.height);
    src = c; w = c.width; h = c.height;
  }
  const c = document.createElement('canvas'); c.width = cols * F2; c.height = rows * F2;
  const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; g.drawImage(src, 0, 0, c.width, c.height);
  IMG[sheet] = c; info.base /= k2; info.foot *= k2; info.F = F2; info.prescaled = true;
}
function loadImg(key, src) {
  return new Promise((res) => { const im = new Image(); im.onload = () => { IMG[key] = im; res(); }; im.onerror = () => res(); im.src = src; });
}
const ICONS = {};
function icon(n) { if (!ICONS[n]) { const im = new Image(); im.src = ICON(n); ICONS[n] = im; } return ICONS[n]; }
const VARIANT = {};
// a copy of a sheet glazed with a color (hit flash, elite gold, frost/void tints)
function variant(sheet, rgba) {
  const key = sheet + '|' + rgba;
  if (VARIANT[key]) return VARIANT[key];
  const im = IMG[sheet];
  if (!im) return null;
  const c = document.createElement('canvas'); c.width = im.width; c.height = im.height;
  const g = c.getContext('2d');
  g.drawImage(im, 0, 0);
  g.globalCompositeOperation = 'source-atop'; g.fillStyle = rgba; g.fillRect(0, 0, c.width, c.height);
  return (VARIANT[key] = c);
}

// ---------------------------------------------------------------- sound
const SND = (() => {
  let ac = null, master = null, music = null;
  const last = {};
  function init() {
    if (!ac) {
      try { ac = new (window.AudioContext || window.webkitAudioContext)(); master = ac.createGain(); master.gain.value = 0.3 * save.opt.svol; master.connect(ac.destination); } catch (e) { ac = null; }
    }
    if (ac && ac.state === 'suspended') ac.resume();
    if (!music) { music = new Audio(`${BASE}assets/music/cave.mp3`); music.loop = true; music.volume = 0.3 * save.opt.mvol; }
  }
  function tone(f, d, type, v, slide, key, gap) {
    if (!ac || !save.sound) return;
    const now = ac.currentTime;
    if (key) { if (last[key] && now - last[key] < gap) return; last[key] = now; }
    const o = ac.createOscillator(), g = ac.createGain();
    o.type = type; o.frequency.setValueAtTime(f, now);
    if (slide) o.frequency.exponentialRampToValueAtTime(Math.max(30, f * slide), now + d);
    g.gain.setValueAtTime(v, now); g.gain.exponentialRampToValueAtTime(0.0008, now + d);
    o.connect(g); g.connect(master); o.start(now); o.stop(now + d + 0.02);
  }
  let noiseBuf = null;
  function noise(d, v, freq, key, gap) {
    if (!ac || !save.sound) return;
    const now = ac.currentTime;
    if (key) { if (last[key] && now - last[key] < gap) return; last[key] = now; }
    if (!noiseBuf) { noiseBuf = ac.createBuffer(1, ac.sampleRate, ac.sampleRate); const ch = noiseBuf.getChannelData(0); for (let i = 0; i < ch.length; i++) ch[i] = Math.random() * 2 - 1; }
    const s = ac.createBufferSource(), f = ac.createBiquadFilter(), g = ac.createGain();
    s.buffer = noiseBuf; f.type = 'lowpass'; f.frequency.value = freq;
    g.gain.setValueAtTime(v, now); g.gain.exponentialRampToValueAtTime(0.0008, now + d);
    s.connect(f); f.connect(g); g.connect(master); s.start(now); s.stop(now + d);
  }
  let combo = 0, comboT = 0, nextBeat = 0, step = 0;
  // scheduled drum voices for the battle beat
  function kick(at, v) {
    const o = ac.createOscillator(), g = ac.createGain();
    o.type = 'sine'; o.frequency.setValueAtTime(120, at); o.frequency.exponentialRampToValueAtTime(42, at + 0.22);
    g.gain.setValueAtTime(v, at); g.gain.exponentialRampToValueAtTime(0.0008, at + 0.3);
    o.connect(g); g.connect(master); o.start(at); o.stop(at + 0.32);
  }
  function taiko(at, v) {
    const o = ac.createOscillator(), g = ac.createGain();
    o.type = 'triangle'; o.frequency.setValueAtTime(210, at); o.frequency.exponentialRampToValueAtTime(110, at + 0.14);
    g.gain.setValueAtTime(v, at); g.gain.exponentialRampToValueAtTime(0.0008, at + 0.18);
    o.connect(g); g.connect(master); o.start(at); o.stop(at + 0.2);
    hat(at, v * 0.6, 900);
  }
  function hat(at, v, freq = 7000) {
    if (!noiseBuf) { noiseBuf = ac.createBuffer(1, ac.sampleRate, ac.sampleRate); const ch = noiseBuf.getChannelData(0); for (let i = 0; i < ch.length; i++) ch[i] = Math.random() * 2 - 1; }
    const s = ac.createBufferSource(), f = ac.createBiquadFilter(), g = ac.createGain();
    s.buffer = noiseBuf; f.type = freq > 3000 ? 'highpass' : 'lowpass'; f.frequency.value = freq;
    g.gain.setValueAtTime(v, at); g.gain.exponentialRampToValueAtTime(0.0008, at + 0.06);
    s.connect(f); f.connect(g); g.connect(master); s.start(at); s.stop(at + 0.07);
  }
  return {
    init,
    volume() { if (master) master.gain.value = 0.3 * save.opt.svol; if (music) music.volume = 0.3 * save.opt.mvol; },
    music(on) { if (!music) return; if (on && save.sound) music.play().catch(() => {}); else music.pause(); },
    hit() { tone(rand(160, 220), 0.06, 'square', 0.04, 0.5, 'hit', 0.04); },
    kill() { noise(0.08, 0.06, 900, 'kill', 0.05); },
    gem() {
      const now = performance.now();
      combo = now - comboT < 400 ? Math.min(combo + 1, 24) : 0; comboT = now;
      tone(660 * Math.pow(1.035, combo), 0.07, 'sine', 0.05, 1.3, 'gem', 0.028);
    },
    gold() { tone(1320, 0.08, 'triangle', 0.06, 1.2, 'gold', 0.05); tone(1760, 0.1, 'triangle', 0.04, 1, null); },
    hurt() { tone(120, 0.18, 'sawtooth', 0.09, 0.5, 'hurt', 0.15); },
    slash() { noise(0.12, 0.07, 2600, 'slash', 0.08); tone(900, 0.1, 'sine', 0.025, 0.4, null); },
    twang() { tone(330, 0.12, 'triangle', 0.06, 0.6, 'twang', 0.06); noise(0.06, 0.04, 4000, null); },
    whoosh() { noise(0.25, 0.06, 1200, 'whoosh', 0.1); },
    quake() { tone(48, 0.45, 'sine', 0.16, 0.6, 'quake', 0.15); noise(0.45, 0.12, 280, null); },
    holy() { [1568, 2093, 2637].forEach((f, i) => setTimeout(() => tone(f, 0.35, 'triangle', 0.035, 1, null), i * 40)); noise(0.3, 0.05, 6000, 'holy', 0.1); },
    phoenix() { noise(0.6, 0.07, 2200, 'phoenix', 0.15); tone(520, 0.35, 'sawtooth', 0.025, 1.8, null); },
    ice() { tone(1900, 0.09, 'sine', 0.04, 1.4, 'ice', 0.05); },
    glass() { noise(0.08, 0.07, 7000, 'glass', 0.05); tone(2600, 0.06, 'triangle', 0.03, 0.8, null); },
    dash() { noise(0.16, 0.08, 3000, 'dash', 0.1); },
    cast() { tone(300, 0.2, 'sawtooth', 0.025, 1.8, 'cast', 0.12); },
    horn() { tone(110, 1.1, 'sawtooth', 0.06, 1.02, 'horn', 0.5); tone(165, 1.1, 'sawtooth', 0.04, 1.02, null); },
    heart() { if (!ac || !save.sound) return; const now = ac.currentTime; kick(now, 0.12); kick(now + 0.17, 0.08); },
    drums(I) {
      if (!ac || !save.sound) return;
      const now = ac.currentTime;
      if (nextBeat < now) nextBeat = now + 0.05;
      const spb = 60 / (92 + 64 * Math.min(1, I)) / 2, v = 0.35 + 0.65 * Math.min(1, I); // eighth notes
      while (nextBeat < now + 0.15) {
        const s8 = step % 8;
        if (s8 === 0 || s8 === 4 || (I > 0.55 && (s8 === 3 || s8 === 7))) kick(nextBeat, 0.14 * v);
        if (s8 === 2 || s8 === 6) taiko(nextBeat, 0.06 * v);
        if (I > 0.4 && s8 % 2 === 1) hat(nextBeat, 0.018 * v);
        nextBeat += spb; step++;
      }
    },
    pop() { noise(0.12, 0.07, 1400, 'pop', 0.03); tone(160, 0.1, 'sine', 0.06, 0.5, null); },
    crack() { noise(0.18, 0.1, 2400, 'crack', 0.05); tone(420, 0.06, 'square', 0.03, 0.6, null); },
    bomb() { noise(0.9, 0.22, 600, null); tone(45, 0.9, 'sine', 0.25, 0.5, null); setTimeout(() => noise(0.6, 0.1, 300, null), 120); },
    freeze() { [2093, 2637, 3136, 4186].forEach((f, i) => setTimeout(() => tone(f, 0.4, 'sine', 0.035, 0.98, null), i * 50)); noise(0.5, 0.05, 8000, null); },
    frenzy() { tone(90, 0.5, 'sawtooth', 0.08, 2.2, null); tone(135, 0.5, 'sawtooth', 0.05, 2.2, null); noise(0.4, 0.06, 900, null); },
    item() { [784, 988, 1175, 1568].forEach((f, i) => setTimeout(() => tone(f, 0.14, 'triangle', 0.06, 1, null), i * 45)); },
    evolve() { [262, 330, 392, 523, 659, 784].forEach((f, i) => setTimeout(() => { tone(f, 0.9, 'triangle', 0.05, 1, null); tone(f * 2, 0.6, 'sine', 0.02, 1, null); }, i * 70)); noise(1, 0.05, 5000, null); },
    tick() { tone(1500 + Math.random() * 300, 0.025, 'square', 0.02, 1, 'tick', 0.06); },
    reelStop() { tone(220, 0.09, 'square', 0.06, 0.6, null); noise(0.06, 0.05, 1800, null); },
    jackpot() { [523, 659, 784, 1047, 784, 1047, 1319].forEach((f, i) => setTimeout(() => tone(f, 0.22, 'triangle', 0.08, 1, null), i * 85)); setTimeout(() => { for (let i = 0; i < 8; i++) setTimeout(() => tone(1800 + Math.random() * 900, 0.08, 'triangle', 0.04, 1.2, null), i * 50); }, 600); },
    club() { tone(140, 0.08, 'square', 0.03, 0.6, 'club', 0.09); },
    zap() { noise(0.18, 0.09, 5000, 'zap', 0.06); tone(90, 0.2, 'square', 0.05, 0.4, null); },
    boom() { noise(0.35, 0.14, 500, 'boom', 0.08); tone(70, 0.3, 'sine', 0.12, 0.5, null); },
    level() { [523, 659, 784, 1047].forEach((f, i) => setTimeout(() => tone(f, 0.18, 'triangle', 0.08, 1, null), i * 70)); },
    chest() { [392, 523, 659, 784, 1047, 1319].forEach((f, i) => setTimeout(() => tone(f, 0.25, 'triangle', 0.08, 1, null), i * 90)); },
    boss() { tone(55, 1.2, 'sawtooth', 0.12, 0.7, null); noise(1, 0.08, 300, null); },
  };
})();

// ---------------------------------------------------------------- canvas
const cv = $('cv'), ctx = cv.getContext('2d');
let SW = 0, SH = 0, DPR = 1, ZOOM = 1, VW = 0, VH = 0;
function resize() {
  DPR = Math.min(2, window.devicePixelRatio || 1);
  SW = window.innerWidth; SH = window.innerHeight;
  cv.width = Math.round(SW * DPR); cv.height = Math.round(SH * DPR);
  ZOOM = clamp(Math.min(SW, SH) / 520, 0.8, 1.7);
  VW = SW / ZOOM; VH = SH / ZOOM;
}
window.addEventListener('resize', resize);
resize();

// ground: a hand-painted night meadow tile, plus props scattered per chunk
let groundPat = null;
function buildGround(stage = STAGES[0]) {
  const S = 256, c = document.createElement('canvas'); c.width = c.height = S;
  const g = c.getContext('2d'), P = stage.ground;
  g.fillStyle = P.base; g.fillRect(0, 0, S, S);
  for (let i = 0; i < 70; i++) {
    const x = hash(i, 1, 7) * S, y = hash(i, 2, 7) * S, r = 14 + hash(i, 3, 7) * 40;
    const col = hash(i, 4, 7) < 0.5 ? P.blob[0] : P.blob[1];
    for (const ox of [-S, 0, S]) for (const oy of [-S, 0, S]) { g.fillStyle = col; g.beginPath(); g.arc(x + ox, y + oy, r, 0, TAU); g.fill(); }
  }
  for (let i = 0; i < 160; i++) {
    const x = hash(i, 5, 9) * S, y = hash(i, 6, 9) * S, h = 2 + hash(i, 7, 9) * 3;
    g.strokeStyle = hash(i, 8, 9) < 0.7 ? P.grass[0] : P.grass[1];
    g.lineWidth = 1; g.beginPath(); g.moveTo(x - 1.5, y); g.lineTo(x - 2.5, y - h); g.moveTo(x, y); g.lineTo(x, y - h - 1); g.moveTo(x + 1.5, y); g.lineTo(x + 2.5, y - h); g.stroke();
  }
  for (let i = 0; i < 16; i++) {
    const x = hash(i, 10, 3) * S, y = hash(i, 11, 3) * S;
    g.fillStyle = hash(i, 12, 3) < 0.5 ? P.dots[0] : P.dots[1];
    g.fillRect(x, y, 2, 2);
  }
  groundPat = ctx.createPattern(c, 'repeat');
  terrainCache.clear(); nearCache.clear();
}
const CHUNK = 320;
// terrain: a bog that drags at the feet, boulders nobody walks through, bamboo groves that slow the horde
// and swallow fireballs, ice on the snowfield that sends the hero sliding. Laid out once per chunk.
const TERRAIN = { field: [['swamp', 3], ['rocks', 3], ['bamboo', 4]], grave: [['swamp', 4], ['rocks', 4], ['bamboo', 2]], snow: [['ice', 6], ['rocks', 3]], void: [['swamp', 4], ['rocks', 5]] };
const TBIT = { swamp: 1, bamboo: 2, ice: 4 };
const terrainCache = new Map();
function terrainIn(cx, cy) {
  if (!G || G.room) return [];
  const key = (cx + 5000) * 10007 + cy + 5000;
  let t = terrainCache.get(key);
  if (t) return t;
  t = [];
  const sx = cx + G.floor * 7919;
  if (!(cx === 0 && cy === 0) && hash(sx, cy, 91) < 0.42) {
    const table = TERRAIN[G.stage.id] || TERRAIN.field, total = table.reduce((a, x) => a + x[1], 0);
    let r = hash(sx, cy, 92) * total, kind = table[0][0];
    for (const [k, w] of table) { r -= w; if (r <= 0) { kind = k; break; } }
    const x = cx * CHUNK + 70 + hash(sx, cy, 93) * (CHUNK - 140), y = cy * CHUNK + 70 + hash(sx, cy, 94) * (CHUNK - 140);
    if (kind === 'rocks') {
      const n = 2 + Math.floor(hash(sx, cy, 95) * 3);
      for (let i = 0; i < n; i++) t.push({ kind: 'rock', x: x + (hash(sx, cy, 100 + i) - 0.5) * 110, y: y + (hash(sx, cy, 110 + i) - 0.5) * 70, r: 15 + hash(sx, cy, 120 + i) * 17, seed: hash(sx, cy, 130 + i) * 100 });
    } else {
      const rx = 70 + hash(sx, cy, 96) * 60;
      const a = { kind, x, y, rx, ry: rx * (0.5 + hash(sx, cy, 97) * 0.2), seed: hash(sx, cy, 98) * 100 };
      if (kind === 'bamboo') { // the stalks, standing in the grove
        a.stalks = [];
        const n = 14 + Math.floor(hash(sx, cy, 99) * 10);
        for (let i = 0; i < n; i++) {
          const an = hash(sx, cy, 140 + i) * TAU, rr = Math.sqrt(hash(sx, cy, 170 + i)) * 0.9;
          a.stalks.push({ x: x + Math.cos(an) * rx * rr, y: y + Math.sin(an) * a.ry * rr, h: 46 + hash(sx, cy, 200 + i) * 40, w: 2.5 + hash(sx, cy, 230 + i) * 1.5, ph: hash(sx, cy, 260 + i) * TAU });
        }
      }
      t.push(a);
    }
  }
  if (terrainCache.size > 3000) { terrainCache.clear(); nearCache.clear(); }
  terrainCache.set(key, t);
  return t;
}
// what ground the body stands on (bit mask), pushing it out of any boulder it walked into
const nearCache = new Map();
function terrainNear(cx, cy) { // everything that can reach into this chunk, gathered once
  if (G.room) return [];
  const key = (cx + 5000) * 10007 + cy + 5000;
  let t = nearCache.get(key);
  if (t) return t;
  t = [];
  for (let dx = -1; dx <= 1; dx++) for (let dy = -1; dy <= 1; dy++) for (const a of terrainIn(cx + dx, cy + dy)) t.push(a);
  if (nearCache.size > 3000) nearCache.clear();
  nearCache.set(key, t);
  return t;
}
function terrainHit(o, r) {
  const near = terrainNear(Math.floor(o.x / CHUNK), Math.floor(o.y / CHUNK));
  let m = 0;
  if (!near.length) return 0;
  {
    for (const a of near) {
      if (a.kind === 'rock') {
        const ox = o.x - a.x, oy = (o.y - a.y) * 1.4, d = Math.hypot(ox, oy), rr = a.r + r;
        if (d < rr) { const k = d > 0.01 ? (rr - d) / d : 1; o.x += ox * k; o.y += (oy * k) / 1.4; }
      } else {
        const ux = (o.x - a.x) / a.rx, uy = (o.y - a.y) / a.ry;
        if (ux * ux + uy * uy < 1) m |= TBIT[a.kind];
      }
    }
  }
  return m;
}
const probe = { x: 0, y: 0 };
function groundMask(x, y) { probe.x = x; probe.y = y; return terrainHit(probe, 0); }
function drawProp(kind, x, y, r) {
  if (kind === 0) { // stones
    ctx.fillStyle = 'rgba(0,0,0,0.3)'; ctx.beginPath(); ctx.ellipse(x, y + 3, 10 * r, 4 * r, 0, 0, TAU); ctx.fill();
    ctx.fillStyle = '#4a4d4f'; ctx.beginPath(); ctx.ellipse(x, y, 9 * r, 6 * r, 0, 0, TAU); ctx.fill();
    ctx.fillStyle = '#5f6366'; ctx.beginPath(); ctx.ellipse(x - 2 * r, y - 2 * r, 5 * r, 3 * r, 0, 0, TAU); ctx.fill();
  } else if (kind === 1) { // 비석 (grave marker)
    ctx.fillStyle = 'rgba(0,0,0,0.35)'; ctx.beginPath(); ctx.ellipse(x, y + 2, 12, 4, 0, 0, TAU); ctx.fill();
    ctx.fillStyle = '#3d3a37'; ctx.fillRect(x - 10, y - 4, 20, 6);
    ctx.fillStyle = '#6b6862'; ctx.fillRect(x - 6, y - 30, 12, 27);
    ctx.fillStyle = '#7d7a73'; ctx.fillRect(x - 8, y - 34, 16, 5);
    ctx.fillStyle = 'rgba(30,28,26,0.8)'; ctx.fillRect(x - 1, y - 26, 2, 16);
  } else if (kind === 2) { // dead tree
    ctx.fillStyle = 'rgba(0,0,0,0.3)'; ctx.beginPath(); ctx.ellipse(x, y + 2, 16, 5, 0, 0, TAU); ctx.fill();
    ctx.strokeStyle = '#2b2219'; ctx.lineCap = 'round';
    ctx.lineWidth = 6; ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + 2, y - 40); ctx.stroke();
    ctx.lineWidth = 3; ctx.beginPath(); ctx.moveTo(x + 1, y - 26); ctx.lineTo(x - 14, y - 44); ctx.moveTo(x + 2, y - 34); ctx.lineTo(x + 16, y - 52); ctx.moveTo(x + 2, y - 40); ctx.lineTo(x - 2, y - 58); ctx.stroke();
  } else if (kind === 3) { // 석등 (stone lantern) with a faint flame
    ctx.fillStyle = 'rgba(0,0,0,0.35)'; ctx.beginPath(); ctx.ellipse(x, y + 2, 12, 4, 0, 0, TAU); ctx.fill();
    ctx.fillStyle = '#56534e'; ctx.fillRect(x - 9, y - 4, 18, 5); ctx.fillRect(x - 3, y - 22, 6, 18);
    ctx.fillStyle = '#6a665f'; ctx.fillRect(x - 8, y - 34, 16, 12);
    ctx.fillStyle = '#ffb35a'; ctx.fillRect(x - 3, y - 31, 6, 6);
    ctx.fillStyle = '#7a766e'; ctx.beginPath(); ctx.moveTo(x - 13, y - 34); ctx.lineTo(x + 13, y - 34); ctx.lineTo(x, y - 44); ctx.fill();
  } else if (kind === 5) { // ice rock
    ctx.fillStyle = 'rgba(40,60,90,0.25)'; ctx.beginPath(); ctx.ellipse(x, y + 3, 13 * r, 4 * r, 0, 0, TAU); ctx.fill();
    ctx.fillStyle = '#8fb4d6'; ctx.beginPath(); ctx.moveTo(x - 11 * r, y); ctx.lineTo(x - 6 * r, y - 9 * r); ctx.lineTo(x + 2 * r, y - 12 * r); ctx.lineTo(x + 10 * r, y - 4 * r); ctx.lineTo(x + 9 * r, y + 2 * r); ctx.closePath(); ctx.fill();
    ctx.fillStyle = '#d8ecfb'; ctx.beginPath(); ctx.moveTo(x - 6 * r, y - 9 * r); ctx.lineTo(x + 2 * r, y - 12 * r); ctx.lineTo(x + 1 * r, y - 4 * r); ctx.closePath(); ctx.fill();
  } else if (kind === 6) { // snow-laden pine
    ctx.fillStyle = 'rgba(40,60,90,0.25)'; ctx.beginPath(); ctx.ellipse(x, y + 2, 16, 5, 0, 0, TAU); ctx.fill();
    ctx.fillStyle = '#4a3424'; ctx.fillRect(x - 2.5, y - 10, 5, 10);
    for (let i = 0; i < 3; i++) {
      const w = (18 - i * 4) * r, top = y - (14 + i * 13) * r, base = top + 16 * r;
      ctx.fillStyle = '#2f4a3e'; ctx.beginPath(); ctx.moveTo(x - w, base); ctx.lineTo(x, top); ctx.lineTo(x + w, base); ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#f2f8fc'; ctx.beginPath(); ctx.moveTo(x - w * 0.55, top + 8 * r); ctx.lineTo(x, top); ctx.lineTo(x + w * 0.55, top + 8 * r); ctx.quadraticCurveTo(x, top + 5 * r, x - w * 0.55, top + 8 * r); ctx.fill();
    }
  } else if (kind === 7) { // snowdrift
    ctx.fillStyle = 'rgba(255,255,255,0.7)'; ctx.beginPath(); ctx.ellipse(x, y, 22 * r, 6 * r, 0, 0, TAU); ctx.fill();
    ctx.fillStyle = 'rgba(160,185,210,0.35)'; ctx.beginPath(); ctx.ellipse(x + 4 * r, y + 2 * r, 16 * r, 3 * r, 0, 0, TAU); ctx.fill();
  } else { // reeds
    ctx.strokeStyle = '#4f6a46'; ctx.lineWidth = 1.5;
    for (let i = 0; i < 7; i++) { const dx = (i - 3) * 3; ctx.beginPath(); ctx.moveTo(x + dx, y); ctx.quadraticCurveTo(x + dx * 1.5, y - 12, x + dx * 2.2, y - 18 - (i % 3) * 4); ctx.stroke(); }
  }
}
function propsIn(cx, cy) {
  const table = G ? G.stage.props : STAGES[0].props, total = table.reduce((a, t) => a + t[1], 0);
  const out = [], n = Math.floor(hash(cx, cy, 31) * 4);
  for (let i = 0; i < n; i++) {
    let r = hash(cx, cy, 40 + i) * total, kind = table[0][0];
    for (const [k, w] of table) { r -= w; if (r <= 0) { kind = k; break; } }
    out.push({ kind, x: cx * CHUNK + hash(cx, cy, 50 + i) * CHUNK, y: cy * CHUNK + hash(cx, cy, 60 + i) * CHUNK, s: 0.8 + hash(cx, cy, 70 + i) * 0.6 });
  }
  return out;
}

// ---------------------------------------------------------------- run state
let G = null; // current run
let mode = 'loading'; // loading | title | play | levelup | pause | result
const keys = {};
const joy = { on: false, id: null, ox: 0, oy: 0, x: 0, y: 0 };

function newRun(heroId) {
  let hero = HEROES.find((h) => h.id === heroId) || HEROES[0];
  if (!heroOwned(hero)) hero = HEROES[0];
  const stage = stageOpen(stageOf(save.stage)) ? stageOf(save.stage) : STAGES[0];
  buildGround(stage);
  G = {
    stage, startIdx: STAGES.indexOf(stage), floor: 1, total: 0, portal: null, descending: 0, carry: null, hazards: [], blessings: [], shrines: [], shrineT: 45, trial: null, arena: null, rift: null, riftT: rand(150, 380), room: null, pet: null, petShots: [], fusions: [], ffx: [],
    hero, t: 0, kills: 0, gold: 0, lvl: 1, xp: 0, next: xpNeed(1), pendingLv: 0,
    p: { x: 0, y: 0, hp: 1, maxhp: 1, dir: 2, diag: -1, face: 1, moving: false, walkT: 0, inv: 0, hurtT: 0, ax: 1, ay: 0, act: null, queue: [], dashT: 0, dashCd: 0, ghostT: 0 },
    weapons: [], passives: {}, S: {},
    foes: [], shots: [], fx: [], gems: [], nums: [], ebul: [], timers: [], zones: [], decals: [],
    spawnAcc: 0, evIdx: 0, eliteNext: 40, boss: null, shake: 0, revive: mlv('revive') > 0, won: false,
    dmgBy: {}, banner: null, gemCount: 0, rerolls: 3 + mlv('reroll'), banishes: 2 + mlv('banish'), banned: new Set(), sealing: false, tree: new Set(['c']), treePts: 0, treeSel: null, treeBack: null,
    hitstop: 0, zpunch: 0, propT: 3, frenzy: 0, freezeT: 0, popBudget: 10, cam: { x: 0, y: 0 }, warned: {}, edgeWarn: null, blood: 0, bloodIdx: 0,
    combo: 0, comboT: 0, comboBest: 0, comboNext: 100, heartT: 0, flashT: 0,
  };
  addWeapon(hero.weapon);
  G.weapons[0].lv += mlv('wlv');
  G.treePts = mlv('pts'); G.gold = 40 * mlv('gold0');
  recalc(true);
  G.p.hp = G.S.maxhp;
}
function xpNeed(l) { return Math.floor(5 + (l - 1) * 8 + Math.pow(l - 1, 1.75)); }

function recalc(first) {
  // tonic levels come from the allocated tree nodes; keystones add their trade-offs
  G.passives = {};
  const mods = { hpMul: 1, takenMul: 1, speedMul: 1, cdMul: 1, dmgMul: 1, xpMul: 1, greedMul: 1, areaMul: 1, horde: 1, foeHp: 1 };
  for (const b of G.blessings) for (const [k, v] of Object.entries(b.mods)) mods[k] *= v;
  for (const id of G.tree) {
    const n = TREE[id];
    for (const [k, v] of Object.entries(n.p)) G.passives[k] = (G.passives[k] || 0) + v;
    if (n.mods) for (const [k, v] of Object.entries(n.mods)) mods[k] *= v;
  }
  const pv = (k) => G.passives[k] || 0, h = G.hero, S = G.S, oldMax = S.maxhp || 0;
  S.might = 1 + 0.1 * pv('might') + 0.05 * mlv('might') + h.might;
  S.area = 1 + 0.1 * pv('area') + h.area;
  S.cd = Math.max(0.35, 0.88 - 0.07 * pv('wisdom') - h.cd);
  S.amount = Math.floor(pv('amount') + 1e-6);
  S.speed = 138 * h.spd * (1 + 0.1 * pv('haste') + 0.05 * mlv('haste'));
  S.magnet = 56 * (1 + 0.35 * pv('magnet') + 0.15 * mlv('magnet'));
  S.maxhp = (h.hp + 20 * mlv('vigor')) * (1 + 0.2 * pv('vigor'));
  S.regen = 0.3 * pv('vigor') + (h.regen || 0);
  S.armor = pv('armor') + h.armor + mlv('guard');
  S.growth = 1 + 0.08 * pv('growth') + 0.05 * mlv('growth');
  S.greed = 1 + 0.15 * mlv('greed');
  S.crit = 0.06 + 0.05 * pv('crit') + (h.crit || 0) + 0.03 * mlv('crit');
  S.dur = 1 + 0.12 * pv('dur');
  S.vel = 1 + 0.12 * pv('velocity');
  S.might *= mods.dmgMul; S.maxhp *= mods.hpMul; S.speed *= mods.speedMul; S.cd *= mods.cdMul; S.takenMul = mods.takenMul;
  S.growth *= mods.xpMul; S.greed *= mods.greedMul; S.area *= mods.areaMul; S.horde = mods.horde; S.foeHp = mods.foeHp;
  if (!first && S.maxhp > oldMax) G.p.hp += S.maxhp - oldMax;
  G.p.maxhp = S.maxhp;
}

// ---------------------------------------------------------------- weapons
function addWeapon(id) { G.weapons.push({ id, lv: 1, cd: 0.3, evo: false, t: 0, on: 0, ang: 0 }); }
const wget = (id) => G.weapons.find((w) => w.id === id);
function wstats(w) {
  const L = w.lv, S = G.S, m = S.might * fusionBoost(w.id);
  switch (w.id) {
    case 'sword': return { dmg: [12, 14, 14, 17, 17, 21, 25, 30][L - 1] * m * (w.evo ? 1.6 : 1), cd: (L >= 5 ? 1.1 : 1.2) * S.cd * (w.evo ? 0.85 : 1),
      area: S.area * (1 + (L >= 4 ? 0.1 : 0) + (L >= 6 ? 0.1 : 0) + (L >= 8 ? 0.1 : 0)) * (w.evo ? 1.25 : 1), amount: (L >= 3 ? 2 : 1) + S.amount };
    case 'arrow': return { dmg: [9, 10, 10, 10, 12, 12, 14, 17][L - 1] * m, cd: (L >= 4 ? 0.82 : 0.9) * S.cd * (w.evo ? 0.6 : 1),
      amount: 1 + (L >= 3 ? 1 : 0) + (L >= 6 ? 1 : 0) + S.amount + (w.evo ? 2 : 0), pierce: w.evo ? 999 : 1 + (L >= 2 ? 1 : 0) + (L >= 5 ? 1 : 0) + (L >= 8 ? 2 : 0) };
    case 'foxfire': return { dmg: [14, 16, 16, 16, 19, 19, 19, 24][L - 1] * m, cd: (L >= 7 ? 1.45 : 1.6) * S.cd,
      amount: 1 + (L >= 3 ? 1 : 0) + (L >= 6 ? 1 : 0) + S.amount + (w.evo ? 3 : 0), area: S.area * (1 + (L >= 4 ? 0.15 : 0) + (L >= 8 ? 0.15 : 0)) };
    case 'talisman': return { dmg: [8, 8, 10, 10, 10, 10, 13, 13][L - 1] * m * (w.evo ? 1.5 : 1), cd: 3.2 * S.cd, dur: (3.5 + (L >= 3 ? 0.5 : 0)) * S.dur,
      amount: [1, 2, 2, 3, 3, 4, 4, 5][L - 1] + S.amount, area: S.area * (L >= 7 ? 1.15 : 1) * (w.evo ? 1.3 : 1), rot: 3.3 * (L >= 5 ? 1.2 : 1) * (w.evo ? 1.2 : 1) };
    case 'lightning': return { dmg: [20, 20, 24, 24, 24, 24, 30, 30][L - 1] * m, cd: (L >= 8 ? 2.1 : 2.35) * S.cd,
      amount: 1 + (L >= 2 ? 1 : 0) + (L >= 4 ? 1 : 0) + (L >= 6 ? 1 : 0) + (L >= 8 ? 1 : 0) + S.amount, area: S.area * (L >= 5 ? 1.2 : 1) };
    case 'frost': return { dmg: [4, 4, 5, 5, 7, 7, 9, 9][L - 1] * m, tick: w.evo ? 0.4 : 0.55, slow: L >= 7 ? 0.5 : 0.35,
      area: S.area * (1 + 0.12 * ((L >= 2) + (L >= 4) + (L >= 6)) + (L >= 8 ? 0.15 : 0)) * (w.evo ? 1.45 : 1) };
    case 'whirl': return { dmg: [15, 17, 17, 17, 20, 20, 20, 25][L - 1] * m * (w.evo ? 1.4 : 1), cd: (L >= 7 ? 1.35 : 1.5) * S.cd,
      amount: 1 + (L >= 3 ? 1 : 0) + (L >= 6 ? 1 : 0) + S.amount + (w.evo ? 2 : 0), area: S.area * (L >= 4 ? 1.15 : 1) * (w.evo ? 1.6 : 1) };
    case 'meteor': return { dmg: [36, 36, 42, 42, 42, 50, 50, 60][L - 1] * m, cd: (L >= 7 ? 3.1 : 3.4) * S.cd,
      amount: 1 + (L >= 2 ? 1 : 0) + (L >= 5 ? 1 : 0) + (L >= 8 ? 1 : 0) + S.amount + (w.evo ? 3 : 0), area: S.area * (L >= 4 ? 1.15 : 1) * (w.evo ? 1.35 : 1) };
    case 'quake': return { dmg: [16, 18, 18, 22, 22, 22, 22, 28][L - 1] * m * (w.evo ? 1.3 : 1), cd: (L >= 6 ? 2.6 : 3) * S.cd,
      area: S.area * (1 + (L >= 3 ? 0.15 : 0) + (L >= 7 ? 0.15 : 0)) * (w.evo ? 1.25 : 1), stun: L >= 5 ? 0.6 : 0.4, waves: w.evo ? 3 : 1 };
    case 'phoenix': return { dmg: [20, 22, 26, 26, 26, 30, 30, 36][L - 1] * m * (w.evo ? 1.5 : 1), cd: (L >= 7 ? 3.2 : 3.6) * S.cd,
      amount: 1 + (L >= 4 ? 1 : 0) + (L >= 8 ? 1 : 0) + S.amount + (w.evo ? 2 : 0), area: S.area * (w.evo ? 1.6 : 1), burn: (L >= 5 ? 1.4 : 1) * S.dur * (w.evo ? 1.6 : 1) };
    case 'frozenorb': return { dmg: [6, 7, 7, 8, 8, 10, 10, 12][L - 1] * m, cd: (L >= 5 ? 2.9 : 3.2) * S.cd, amount: 1 + (L >= 7 ? 1 : 0) + S.amount,
      life: (2.2 + (L >= 3 ? 0.5 : 0)) * S.dur, arms: w.evo ? 2 : 1, area: S.area, big: L >= 8 };
    case 'flysword': return { dmg: [10, 10, 12, 12, 12, 12, 15, 15][L - 1] * m * (w.evo ? 1.3 : 1), cd: 2.1 * S.cd,
      amount: [1, 2, 2, 3, 3, 4, 4, 5][L - 1] + S.amount + (w.evo ? 3 : 0), pierce: w.evo ? 999 : L >= 5 ? 5 : 3, volleys: w.evo ? 2 : 1 };
    case 'poison': return { dmg: [5, 6, 6, 6, 8, 8, 8, 11][L - 1] * m * (w.evo ? 1.5 : 1), cd: 3 * S.cd, amount: 1 + (L >= 3 ? 1 : 0) + (L >= 6 ? 1 : 0) + S.amount,
      area: S.area * (1 + (L >= 4 ? 0.15 : 0) + (L >= 8 ? 0.15 : 0)) * (w.evo ? 1.5 : 1), dur: (2.6 + (L >= 7 ? 1 : 0)) * S.dur * (w.evo ? 1.8 : 1) };
    case 'holy': return { dmg: [30, 36, 36, 36, 44, 44, 44, 54][L - 1] * m, cd: (L >= 8 ? 3.6 : 4) * S.cd,
      amount: 1 + (L >= 4 ? 1 : 0) + (L >= 7 ? 1 : 0) + S.amount + (w.evo ? 1 : 0), area: S.area * (L >= 3 ? 1.15 : 1) * (w.evo ? 1.2 : 1), stun: L >= 6 ? 1.2 : 0.8 };
  }
  return {};
}
function later(t, fn) { G.timers.push({ t, fn }); }
// the hero's own weapon plays the body's attack motion and lands on its hit frame; borrowed weapons just fire
function act(w, ax, ay, onHit, delay = 0) {
  if (w.id !== G.hero.weapon || !sheetInfo(G.hero.sheet).atk) { later(delay, onHit); return; }
  G.p.queue.push({ ax, ay, onHit });
}
function updateAct(dt) {
  const p = G.p;
  if (!p.act && p.queue.length) {
    const q = p.queue.shift();
    p.act = { t: 0, fired: false, ax: q.ax, ay: q.ay, onHit: q.onHit };
    p.dir = dir4(q.ax, q.ay); p.diag = diag4(q.ax, q.ay);
    if (sheetInfo(G.hero.sheet).sideAtk) { p.dir = q.ax < 0 ? 1 : 3; p.diag = -1; }
    if (Math.abs(q.ax) > 0.2) p.face = q.ax < 0 ? -1 : 1;
  }
  const a = p.act;
  if (!a) return;
  const A = sheetInfo(G.hero.sheet).atk;
  a.t += dt * (1 + 0.7 * p.queue.length); // a backlog of swings plays faster instead of piling up
  const f = Math.floor(a.t / A.ft);
  if (!a.fired && f >= A.hit) { a.fired = true; a.onHit(); }
  if (f >= A.frames) p.act = null;
}

function nearestFoes(x, y, n, range = 9999) {
  const arr = [];
  for (const e of G.foes) { if (e.d.prop) continue; const d = (e.x - x) ** 2 + (e.y - y) ** 2; if (d < range * range) arr.push([d, e]); }
  arr.sort((a, b) => a[0] - b[0]);
  return arr.slice(0, n).map((a) => a[1]);
}
function onScreenFoes() {
  const p = G.p, hw = VW / 2 + 20, hh = VH / 2 + 20;
  return G.foes.filter((e) => !e.d.prop && Math.abs(e.x - p.x) < hw && Math.abs(e.y - p.y) < hh);
}

function fireWeapon(w) {
  const p = G.p, st = wstats(w);
  switch (w.id) {
    case 'sword': {
      const tg = nearestFoes(p.x, p.y, 1, 260)[0];
      const a = tg ? Math.atan2(tg.y - p.y, tg.x - p.x) : Math.atan2(p.ay, p.ax);
      const swing = (dirA, n) => {
        const R = (w.evo ? 128 : 96) * st.area, half = w.evo ? Math.PI : 1.15, side = n % 2 ? -1 : 1;
        G.fx.push({ k: 'swing', a: dirA, R, half, side, t: 0, dur: w.evo ? 0.32 : 0.24, evo: w.evo });
        for (let j = 0; j < 6; j++) { const aa = dirA + rand(-half, half); burst(G.p.x + Math.cos(aa) * R * 0.8, G.p.y - 20 + Math.sin(aa) * R * 0.62, 1, j % 2 ? '#fff0c8' : '#ff8a4a', 160, 2); }
        for (const e of G.foes) {
          const dx = e.x - G.p.x, dy = e.y - G.p.y, d = Math.hypot(dx, dy) || 1;
          if (d > R + e.r) continue;
          let da = Math.atan2(dy, dx) - dirA; while (da > Math.PI) da -= TAU; while (da < -Math.PI) da += TAU;
          if (Math.abs(da) <= half + 0.3 || d < e.r + 16) hurt(e, st.dmg, w.id, (dx / d) * 150, (dy / d) * 150);
        }
        if (w.lv >= 4 || w.evo) { // the cut keeps going as a flying crescent of sword energy
          const dirs = w.evo ? [0, Math.PI / 2, Math.PI, -Math.PI / 2] : [0];
          for (const off of dirs) shoot({ k: 'wave', x: G.p.x + Math.cos(dirA + off) * 24, y: G.p.y - 20 + Math.sin(dirA + off) * 16, a: dirA + off, spd: 560 * G.S.vel, dmg: st.dmg * 0.6, pierce: 999, life: 0.45, r: 26 * st.area, wid: w.id, kb: 90, size: st.area * (w.evo ? 1.3 : 1) });
        }
        SND.slash();
      };
      // each blow is a full swing of the sword; the second (Lv.3+) turns round and cuts behind
      for (let i = 0; i < (w.evo ? 1 : st.amount); i++) {
        const dirA = a + (i % 2 ? Math.PI : 0) + (i >= 2 ? (i - 1) * 0.5 : 0);
        act(w, Math.cos(dirA), Math.sin(dirA), () => swing(dirA, i), i * 0.16);
      }
      break;
    }
    case 'arrow': {
      const targets = nearestFoes(p.x, p.y, st.amount, 560);
      const lead = targets[0], a0 = lead ? Math.atan2(lead.y - p.y, lead.x - p.x) : Math.atan2(p.ay, p.ax);
      // the bow is drawn toward the nearest foe; every arrow in the volley leaves the string on the release frame
      act(w, Math.cos(a0), Math.sin(a0), () => {
        const P = G.p, ox = P.x + Math.cos(a0) * 16, oy = P.y - 26 + Math.sin(a0) * 6;
        for (let i = 0; i < st.amount; i++) {
          const tg = targets[i];
          let a = tg && !tg.dead ? Math.atan2(tg.y - 18 - oy, tg.x - ox) : a0 + (i - (st.amount - 1) / 2) * 0.16;
          if (tg && i > 0 && Math.abs(a - a0) < 0.05) a += (i % 2 ? 1 : -1) * 0.06;
          shoot({ k: 'arrow', x: ox, y: oy, a, spd: 640 * G.S.vel, dmg: st.dmg, pierce: st.pierce, life: 1.2, r: 6, wid: w.id, kb: 60 });
        }
        G.fx.push({ k: 'twang', x: ox, y: oy, a: a0, t: 0, dur: 0.18 });
        SND.twang();
      });
      if (w.evo) {
        for (let i = 0; i < 6; i++) {
          later(0.1 + i * 0.05, () => {
            const tx = G.p.x + rand(-VW / 2.4, VW / 2.4), ty = G.p.y + rand(-VH / 2.4, VH / 2.4);
            G.fx.push({ k: 'rainArrow', x: tx, y: ty, t: 0, dur: 0.25 });
            later(0.25, () => hitArea(tx, ty, 34 * G.S.area, st.dmg, w.id, 40));
          });
        }
      }
      break;
    }
    case 'foxfire': {
      const pool = nearestFoes(p.x, p.y, 10, 600);
      const lead = pool[0], a0 = lead ? Math.atan2(lead.y - p.y, lead.x - p.x) : Math.atan2(p.ay, p.ax);
      // the staff sweeps toward the foe and the flames peel off its tip, fanning out before they home in
      act(w, Math.cos(a0), Math.sin(a0), () => {
        const P = G.p, tx = P.x + Math.cos(a0) * 22, ty = P.y - 30 + Math.sin(a0) * 8;
        G.fx.push({ k: 'boom', x: tx, y: ty, r: 18, t: 0, dur: 0.2, col: w.evo ? '255,100,190' : '255,150,60' });
        for (let i = 0; i < st.amount; i++) {
          const spread = w.evo ? (i / st.amount) * TAU : (i - (st.amount - 1) / 2) * 0.45;
          shoot({ k: 'fox', x: tx, y: ty, a: a0 + spread, spd: 250 * G.S.vel, dmg: st.dmg, pierce: 1, life: 2.6, r: 8, wid: w.id, kb: 0,
            home: pool.length ? pool[i % pool.length] : null, blast: 48 * st.area, burn: w.evo });
        }
        SND.whoosh();
      });
      break;
    }
    case 'talisman':
      w.on = w.evo ? 1e9 : st.dur;
      break;
    case 'lightning': {
      const pool = shuffle(onScreenFoes()).slice(0, st.amount);
      pool.forEach((e, i) => later(i * 0.07, () => {
        if (e.dead) return;
        bolt(e.x, e.y - 10, st, w.id);
        if (w.evo) {
          let from = e; const seen = new Set([e]);
          for (let j = 0; j < 4; j++) {
            const nx = nearestFoes(from.x, from.y, 6, 150).find((f) => !seen.has(f));
            if (!nx) break;
            seen.add(nx);
            G.fx.push({ k: 'chain', x1: from.x, y1: from.y - 14, x2: nx.x, y2: nx.y - 14, t: 0, dur: 0.18 });
            hurt(nx, st.dmg * 0.7, w.id, 0, 0);
            from = nx;
          }
        }
      }));
      break;
    }
    case 'whirl': {
      const tg = nearestFoes(p.x, p.y, 1, 500)[0];
      const base = tg ? Math.atan2(tg.y - p.y, tg.x - p.x) : Math.atan2(p.ay, p.ax);
      for (let i = 0; i < st.amount; i++) {
        const a = base + (i - (st.amount - 1) / 2) * 0.5;
        shoot({ k: 'whirl', x: p.x, y: p.y - 16, a, spd: 430 * (w.evo ? 1.2 : 1) * G.S.vel, dmg: st.dmg, pierce: 999, life: 2.2, r: 15 * st.area, wid: w.id, kb: 90, back: true, rehit: 0.3, spin: 0 });
      }
      break;
    }
    case 'meteor': {
      const pool = shuffle(onScreenFoes());
      for (let i = 0; i < st.amount; i++) {
        const e = pool[i];
        const tx = e ? e.x : p.x + rand(-VW / 3, VW / 3), ty = e ? e.y : p.y + rand(-VH / 3, VH / 3);
        const R = 62 * st.area;
        later(i * 0.15, () => {
          G.fx.push({ k: 'warn', x: tx, y: ty, r: R, t: 0, dur: 0.6 });
          G.fx.push({ k: 'meteor', x: tx, y: ty, t: 0, dur: 0.6, evo: w.evo });
          later(0.6, () => {
            hitArea(tx, ty, R, st.dmg, w.id, 120);
            G.fx.push({ k: 'boom', x: tx, y: ty, r: R, t: 0, dur: 0.45, col: w.evo ? '170,110,255' : '255,140,50' });
            burst(tx, ty, 18, w.evo ? '#b88cff' : '#ffb04a', 220);
            burst(tx, ty, 14, '#5a4636', 300, 4);
            smoke(tx, ty, 5, R * 0.6); hitstop(0.035);
            G.fx.push({ k: 'ring', x: tx, y: ty, r: R * 1.4, t: 0, dur: 0.35, col: w.evo ? '200,150,255' : '255,200,140' });
            decal('scorch', tx, ty, R * 0.75, 3);
            G.fx.push({ k: 'flash', t: 0, dur: 0.12, col: w.evo ? '180,120,255' : '255,200,140' });
            if (w.evo) G.zones.push({ x: tx, y: ty, r: R * 0.8, t: 0, dur: 2.5 * G.S.dur, dmg: st.dmg * 0.12, tick: 0.3, acc: 0, wid: w.id, col: '150,90,255' });
            G.shake = Math.max(G.shake, 5);
            SND.boom();
          });
        });
      }
      break;
    }
    case 'quake': {
      act(w, p.ax, p.ay, () => {
        for (let k = 0; k < st.waves; k++) later(k * 0.28, () => {
          const P = G.p, R = 120 * st.area * (1 + k * 0.25);
          G.fx.push({ k: 'quake', x: P.x, y: P.y, R, t: 0, dur: 0.45, evo: w.evo });
          decal('crack', P.x, P.y, R * 0.75, 2.2);
          for (const e of G.foes) {
            const dx = e.x - P.x, dy = e.y - P.y, d = Math.hypot(dx, dy) || 1;
            if (d < R + e.r) { hurt(e, st.dmg, w.id, (dx / d) * 220, (dy / d) * 220); if (!e.boss) e.stun = Math.max(e.stun || 0, st.stun); }
          }
          for (let i = 0; i < 18; i++) { const a = Math.random() * TAU, r = rand(0.3, 1) * R; burst(P.x + Math.cos(a) * r, P.y + Math.sin(a) * r * 0.7, 1, pick(['#6b5440', '#8a7058', '#4a3a2c']), 160, 4); }
          G.shake = Math.max(G.shake, 9); hitstop(0.04); smoke(P.x, P.y, 6, R * 0.6);
          SND.quake();
        });
      });
      break;
    }
    case 'phoenix': {
      const tg = nearestFoes(p.x, p.y, 1, 600)[0];
      const base = tg ? Math.atan2(tg.y - p.y, tg.x - p.x) : Math.atan2(p.ay, p.ax);
      for (let i = 0; i < st.amount; i++) later(i * 0.22, () => {
        const P = G.p, a = base + (w.evo ? (i * TAU) / st.amount : (i - (st.amount - 1) / 2) * 0.35);
        const R = Math.hypot(VW, VH) / 2 + 60, spd = 560 * G.S.vel, side = rand(-40, 40);
        shoot({ k: 'phoenix', x: P.x - Math.cos(a) * R - Math.sin(a) * side, y: P.y - 20 - Math.sin(a) * R + Math.cos(a) * side, a, spd, dmg: st.dmg, pierce: 999,
          life: (2 * R) / spd + 0.3, r: 22 * st.area, wid: w.id, kb: 120, burn: st.burn, size: st.area, trailAcc: 0 });
        SND.phoenix();
      });
      break;
    }
    case 'frozenorb': {
      const tgs = nearestFoes(p.x, p.y, 3, 500);
      for (let i = 0; i < st.amount; i++) {
        const tg = tgs[i];
        const a = tg ? Math.atan2(tg.y - p.y, tg.x - p.x) : Math.atan2(p.ay, p.ax) + i * 0.6;
        shoot({ k: 'orb', x: p.x, y: p.y - 22, a, spd: 95 * G.S.vel, dmg: st.dmg, pierce: 999, rehit: 0.5, life: st.life, r: 14 * st.area, wid: w.id, kb: 0,
          emit: 0, ang: Math.random() * TAU, arms: st.arms, big: st.big, evo: w.evo, area: st.area, slow: true });
      }
      SND.ice();
      break;
    }
    case 'flysword': {
      const ft = nearestFoes(p.x, p.y, 1, 500)[0], fa = ft ? Math.atan2(ft.y - p.y, ft.x - p.x) : Math.atan2(p.ay, p.ax);
      act(w, Math.cos(fa), Math.sin(fa), () => {
        for (let v = 0; v < st.volleys; v++) for (let i = 0; i < st.amount; i++) later(v * 0.45 + i * 0.05, () => {
          const n = st.amount, off = (i - (n - 1) / 2) * Math.min(0.32, 2.4 / n);
          shoot({ k: 'fly', x: G.p.x, y: G.p.y - 30, a: -Math.PI / 2, spd: 0, dmg: st.dmg, pierce: st.pierce, life: 1.6, r: 9, wid: w.id, kb: 70, wait: 0.32, slot: off, idx: i, trail: [] });
          if (i === 0) SND.whoosh();
        });
      });
      break;
    }
    case 'poison': {
      const pool = shuffle(onScreenFoes());
      for (let i = 0; i < st.amount; i++) {
        const e = pool[i];
        const tx = e ? e.x : p.x + rand(-160, 160), ty = e ? e.y : p.y + rand(-120, 120);
        later(i * 0.12, () => shoot({ k: 'flask', x: G.p.x, y: G.p.y - 30, sx: G.p.x, sy: G.p.y - 30, tx, ty: ty - 6, a: 0, spd: 0, lob: true, life: 0.55, dur0: 0.55,
          dmg: st.dmg, pierce: 0, r: 0, wid: w.id, kb: 0, area: st.area, zdur: st.dur, evo: w.evo, spin: 0 }));
      }
      break;
    }
    case 'holy': {
      const cands = shuffle(onScreenFoes()).slice(0, 14);
      const density = new Map(cands.map((e) => [e, nearFoes(e.x, e.y, 70).length]));
      cands.sort((a, b) => density.get(b) - density.get(a));
      const lead = cands[0], la = lead ? Math.atan2(lead.y - p.y, lead.x - p.x) : Math.atan2(p.ay, p.ax);
      act(w, Math.cos(la), Math.sin(la), () => {
        for (let i = 0; i < st.amount; i++) {
          const e = cands[i];
          const tx = e && !e.dead ? e.x : G.p.x + rand(-150, 150), ty = e && !e.dead ? e.y : G.p.y + rand(-110, 110);
          later(i * 0.2, () => pillar(tx, ty, 62 * st.area, st, w, true));
        }
      });
      break;
    }
  }
}
function pillar(x, y, R, st, w, main) {
  G.fx.push({ k: 'warn', x, y, r: R, t: 0, dur: 0.35, col: '255,225,140' });
  later(0.35, () => {
    G.fx.push({ k: 'pillar', x, y, r: R, t: 0, dur: 0.6 });
    decal('glow', x, y, R, 1.2);
    for (const e of G.foes) {
      const dx = e.x - x, dy = e.y - y;
      if (dx * dx + dy * dy <= (R + e.r) ** 2) { hurt(e, main ? st.dmg : st.dmg * 0.5, w.id, 0, 0); if (!e.boss) e.stun = Math.max(e.stun || 0, st.stun); }
    }
    for (let i = 0; i < 14 && G.fx.length < 700; i++) G.fx.push({ k: 'mote', x: x + rand(-R, R) * 0.8, y: y + rand(-R, R) * 0.5, t: 0, dur: rand(0.6, 1.1) });
    SND.holy();
    if (w.evo && main) {
      G.p.hp = Math.min(G.p.maxhp, G.p.hp + G.p.maxhp * 0.01);
      for (let k = 0; k < 4; k++) { const a = (k / 4) * TAU + Math.random(); later(0.12 * (k + 1), () => pillar(x + Math.cos(a) * R * 1.3, y + Math.sin(a) * R, R * 0.5, st, w, false)); }
    }
  });
}
function decal(k, x, y, r, dur) {
  if (G.decals.length > 150) G.decals.shift();
  G.decals.push({ k, x, y, r, t: 0, dur, seed: Math.floor(Math.random() * 1000) });
}
function bolt(x, y, st, wid) {
  G.fx.push({ k: 'bolt', x, y, t: 0, dur: 0.22, seed: Math.random() * 1000 });
  hitArea(x, y + 10, 30 * st.area, st.dmg, wid, 30);
  burst(x, y + 6, 8, '#bfe3ff', 160);
  decal('scorch', x, y + 10, 20, 1.5);
  G.fx.push({ k: 'ring', x, y: y + 10, r: 46, t: 0, dur: 0.22, col: '170,210,255' });
  G.fx.push({ k: 'boom', x, y: y + 4, r: 38, t: 0, dur: 0.25, col: '150,200,255' });
  if (G.t - G.flashT > 0.18) { G.flashT = G.t; G.fx.push({ k: 'flash', t: 0, dur: 0.08, col: '180,210,255' }); }
  SND.zap();
}
function shoot(o) { o.vx = Math.cos(o.a) * o.spd; o.vy = Math.sin(o.a) * o.spd; o.hit = new Map(); o.t = 0; o.trail = []; G.shots.push(o); }
function hitArea(x, y, R, dmg, wid, kb) {
  for (const e of G.foes) {
    const dx = e.x - x, dy = e.y - 12 - y, rr = R + e.r;
    if (dx * dx + dy * dy <= rr * rr) { const d = Math.hypot(dx, dy) || 1; hurt(e, dmg, wid, (dx / d) * kb, (dy / d) * kb); }
  }
}

function updateWeapons(dt) {
  const p = G.p;
  for (const w of G.weapons) {
    if (w.id === 'frost') {
      const st = wstats(w);
      w.t += dt;
      if (Math.random() < dt * (w.evo ? 26 : 14) && G.fx.length < 700) {
        const a = Math.random() * TAU, r = Math.sqrt(Math.random()) * 52 * st.area;
        G.fx.push({ k: 'snow', x: p.x + Math.cos(a) * r, y: p.y + Math.sin(a) * r * 0.85 - 18, t: 0, dur: 0.9, vx: rand(-12, 12) });
      }
      w.spikeT = (w.spikeT || 0) + dt;
      if (w.spikeT >= (w.evo ? 1.8 : 2.4)) { // ice spikes burst up around the barrier's rim
        w.spikeT = 0;
        const R = 52 * st.area, n = w.evo ? 14 : 8, off = Math.random() * TAU;
        for (let i = 0; i < n; i++) {
          const a = off + (i / n) * TAU, sx = p.x + Math.cos(a) * R * 0.95, sy = p.y + Math.sin(a) * R * 0.8;
          later(i * 0.02, () => {
            G.fx.push({ k: 'spike', x: sx, y: sy, t: 0, dur: 0.55, s: 0.8 + Math.random() * 0.5 });
            burst(sx, sy - 10, 3, '#dff4ff', 140, 2);
            for (const e of nearFoes(sx, sy, 40)) if (Math.hypot(e.x - sx, e.y - sy) < 26 + e.r) hurt(e, st.dmg * 3, w.id, Math.cos(a) * 140, Math.sin(a) * 140);
          });
        }
        SND.ice();
      }
      if (w.t >= st.tick) {
        w.t = 0;
        const R = 52 * st.area;
        for (const e of G.foes) {
          const dx = e.x - p.x, dy = e.y - p.y;
          if (dx * dx + dy * dy <= (R + e.r) ** 2) {
            hurt(e, st.dmg, w.id, 0, 0, true);
            e.slow = Math.max(e.slow, 0.6); e.slowAmt = st.slow;
            if (w.evo && !e.boss && Math.random() < 0.06) e.frozen = 1.2;
          }
        }
      }
      continue;
    }
    if (w.id === 'talisman') {
      const st = wstats(w);
      w.ang += st.rot * dt;
      if (w.on > 0) {
        w.on -= dt;
        const R = 74 * st.area;
        for (let i = 0; i < st.amount; i++) {
          const a = w.ang + (i / st.amount) * TAU, tx = p.x + Math.cos(a) * R, ty = p.y - 16 + Math.sin(a) * R * 0.85;
          for (const e of nearFoes(tx, ty + 12, 40)) {
            const dx = e.x - tx, dy = e.y - 12 - ty, rr = 14 * st.area + e.r;
            if (dx * dx + dy * dy <= rr * rr && (e.tal || 0) <= G.t) { e.tal = G.t + 0.45; hurt(e, st.dmg, w.id, (dx / (Math.hypot(dx, dy) || 1)) * 120, (dy / (Math.hypot(dx, dy) || 1)) * 120); }
          }
        }
        if (w.on <= 0) w.cd = st.cd;
        continue;
      }
    }
    w.cd -= dt * (G.frenzy > 0 ? 2 : 1);
    if (w.cd <= 0) { const st = wstats(w); w.cd = st.cd; fireWeapon(w); }
  }
}

// ---------------------------------------------------------------- foes
const GRID = 80;
let grid = new Map();
function gkey(cx, cy) { return (cx + 4096) * 8192 + (cy + 4096); }
function buildGrid() {
  grid = new Map();
  for (const e of G.foes) {
    const k = gkey(Math.floor(e.x / GRID), Math.floor(e.y / GRID));
    let b = grid.get(k); if (!b) grid.set(k, (b = [])); b.push(e);
  }
}
function nearFoes(x, y, r) {
  const out = [], x0 = Math.floor((x - r) / GRID), x1 = Math.floor((x + r) / GRID), y0 = Math.floor((y - r) / GRID), y1 = Math.floor((y + r) / GRID);
  for (let cx = x0; cx <= x1; cx++) for (let cy = y0; cy <= y1; cy++) { const b = grid.get(gkey(cx, cy)); if (b) for (const e of b) out.push(e); }
  return out;
}

function spawnFoe(id, x, y, opt = {}) {
  const d = FOES[id], T = depthT(), mult = (d.prop ? 0 : d.boss ? 1 + (G.floor - 1) * 0.7 : (1 + T / 200) * (G.S.foeHp || 1)) * G.stage.hp;
  const elite = !!opt.elite;
  const e = {
    id, d, x, y, hp: d.hp * mult * (elite ? 14 : 1), maxhp: 0, spd: d.spd * (d.boss ? 1.05 : Math.min(1.6, 1.05 + T / 2200)) * (elite ? 1.1 : 1) * (opt.spdMul || 1), dmg: d.dmg * (1 + T / 600) * (elite ? 1.5 : 1),
    r: d.r * (elite ? 1.35 : 1), s: d.s * (elite ? 1.4 : 1), dir: 2, walkT: Math.random() * 10, flash: 0, kx: 0, ky: 0, slow: 0, slowAmt: 0, frozen: 0,
    elite, boss: !!d.boss, warden: !!opt.warden, dead: false, vx: opt.vx || 0, vy: opt.vy || 0, rush: opt.rush || 0, skillT: 3, state: '', stT: 0, atk: null, atkCd: Math.random() * 0.5,
    cast: null, chg: '', chgT: 0, chgCd: rand(1, 3),
  };
  if (d.prop) e.hp = 1;
  if (opt.split) { e.hp *= 3; e.s *= 0.9; e.split = true; }
  if (elite) { // 정예 변이: one twist, two from the third floor down
    const n = G.floor >= 3 ? 2 : 1;
    e.aff = [];
    while (e.aff.length < n) { const a = pick(AFF_IDS); if (!e.aff.includes(a)) e.aff.push(a); }
    if (e.aff.includes('shielded')) e.shield = e.shieldMax = e.hp * 0.6;
    e.blinkT = rand(2.5, 4); e.fireT = 0;
  }
  e.maxhp = e.hp;
  G.foes.push(e);
  if (e.warden && !G.room) later(2.2, () => {
    if (e.dead || G.arena) return;
    G.arena = { x: G.p.x, y: G.p.y, R: 560, t: 0 };
    if (G.rift) { burst(G.rift.x, G.rift.y - 30, 14, '#ffe6a0', 160, 2); G.rift = null; }
    showBanner('결계가 닫힌다', '수문장을 쓰러뜨리기 전엔 빠져나갈 수 없다 · 결계는 점점 좁아진다'); SND.horn();
  });
  if (e.boss) {
    G.boss = e;
    showBanner(d.name, e.warden ? `지하 ${G.floor}층의 수문장 · 쓰러뜨리면 아래로 가는 문이 열린다` : '강대한 기운이 다가온다');
    SND.boss();
    G.zpunch = 0.12; G.shake = 12;
  }
  return e;
}
const AFF = {
  burning: { name: '불타는', col: '#ff9a5a' },
  splitting: { name: '분열하는', col: '#8affa0' },
  shielded: { name: '보호막', col: '#9ee8ff' },
  blink: { name: '순간이동', col: '#c8a0ff' },
};
const AFF_IDS = Object.keys(AFF);
function eliteAffix(e, dt, dist) {
  const p = G.p;
  if (e.aff.includes('burning')) { // leaves burning ground behind it
    e.fireT -= dt;
    if (e.fireT <= 0 && e.moving) { e.fireT = 0.4; if (G.hazards.length < 90) G.hazards.push({ k: 'fire', x: e.x + rand(-5, 5), y: e.y + rand(-3, 3), r: 18 * e.s, t: 0, dur: 3.4, dmg: e.dmg * 0.5, seed: Math.random() * 10 }); }
  }
  if (e.aff.includes('blink')) { // marks a spot next to the hero, then steps through the dark onto it
    e.blinkT -= dt;
    if (e.blinkT <= 0 && !e.blinkTo && dist > 130) {
      const a = Math.random() * TAU, r = rand(70, 105);
      e.blinkTo = { x: p.x + Math.cos(a) * r, y: p.y + Math.sin(a) * r * 0.8, t: 0.75 };
      G.fx.push({ k: 'warn', x: e.blinkTo.x, y: e.blinkTo.y, r: 24, t: 0, dur: 0.75, col: '170,110,255' });
    }
    if (e.blinkTo) {
      e.blinkTo.t -= dt;
      if (e.blinkTo.t <= 0) {
        burst(e.x, e.y - 18, 14, '#b080ff', 180, 3);
        e.x = e.blinkTo.x; e.y = e.blinkTo.y; e.blinkTo = null; e.blinkT = rand(4, 6); e.atkCd = 0.35;
        burst(e.x, e.y - 18, 18, '#d8b8ff', 220, 3);
        G.fx.push({ k: 'ring', x: e.x, y: e.y - 14, r: 40, t: 0, dur: 0.3, col: '190,140,255' });
        SND.zap();
      }
    }
  }
}
// the night itself turns on the hero: burning ground left by elites, bolts called down by raging lords
function updateHazards(dt) {
  const p = G.p;
  for (let i = G.hazards.length - 1; i >= 0; i--) {
    const h = G.hazards[i]; h.t += dt;
    const inside = Math.hypot(p.x - h.x, (p.y - h.y) / 0.6) < h.r;
    if (h.k === 'fire') { if (h.t > 0.25 && h.t < h.dur - 0.3 && inside) hurtPlayer(h.dmg); }
    else if (h.k === 'strike' && !h.hit && h.t >= h.delay) {
      h.hit = true;
      G.fx.push({ k: 'boom', x: h.x, y: h.y - 8, r: h.r * 1.3, t: 0, dur: 0.35, col: '255,90,60' });
      burst(h.x, h.y - 6, 12, '#ffb070', 240, 3);
      G.shake = Math.max(G.shake, 6); SND.boom();
      if (inside) hurtPlayer(h.dmg);
    }
    if (h.t >= h.dur) { G.hazards[i] = G.hazards[G.hazards.length - 1]; G.hazards.pop(); }
  }
}
function bossStrikes(e) {
  const p = G.p, n = 4 + (e.phase || 1);
  for (let i = 0; i < n; i++) {
    const a = Math.random() * TAU, r = i === 0 ? 0 : rand(50, 170);
    const delay = 1.05 + i * 0.07;
    G.hazards.push({ k: 'strike', x: p.x + Math.cos(a) * r + p.ax * 30 * (i === 0), y: p.y + Math.sin(a) * r * 0.8 + p.ay * 30 * (i === 0), r: 42, t: 0, delay, dur: delay + 0.25, dmg: e.dmg * 0.9 });
  }
}
function edgePoint(pad = 60) {
  if (G.arena) { const A = G.arena, a = Math.random() * TAU; return { x: A.x + Math.cos(a) * (A.R - 16), y: A.y + Math.sin(a) * (A.R - 16) }; }
  const p = G.p, side = Math.floor(Math.random() * 4), hw = VW / 2 + pad, hh = VH / 2 + pad;
  if (side === 0) return { x: p.x + rand(-hw, hw), y: p.y - hh };
  if (side === 1) return { x: p.x + rand(-hw, hw), y: p.y + hh };
  if (side === 2) return { x: p.x - hw, y: p.y + rand(-hh, hh) };
  return { x: p.x + hw, y: p.y + rand(-hh, hh) };
}
function wavePool() {
  const m = Math.floor(G.t / 60) + Math.min(5, G.floor - 1), waves = G.stage.waves;
  let pool = waves[0][1];
  for (const [min, pl] of waves) if (m >= min) pool = pl;
  return pool;
}
const swapFoe = (id) => G.stage.swap[id] || id;
function updateSpawns(dt) {
  const t = G.t, blood = G.blood > 0;
  const deep = G.floor - 1, wardenUp = G.foes.some((e) => e.warden && !e.dead);
  // with the warden down the floor goes quiet; while it lives the crowd thins so the duel can breathe
  const cap = G.portal ? 50 : wardenUp ? 200 : 330 + deep * 10;
  const target = Math.min(45 + t * 0.42 + deep * 30, cap) * (blood ? 1.25 : 1) * (G.S.horde || 1) * (G.trial ? 1.2 : 1);
  const rate = (3 + t / 26 + deep * 1.5) * (blood ? 1.7 : 1) * (G.portal ? 0.3 : 1);
  G.spawnAcc += dt * rate;
  while (G.spawnAcc >= 1) {
    G.spawnAcc -= 1;
    if (G.foes.length >= target) break;
    const pt = edgePoint();
    spawnFoe(pick(wavePool()), pt.x, pt.y);
  }
  if (G.bloodIdx < BLOOD_MOONS.length && t >= BLOOD_MOONS[G.bloodIdx]) {
    G.bloodIdx++; G.blood = BLOOD_LEN;
    showBanner('혈월', `요괴가 날뛴다 · 경험치 1.5배 · ${BLOOD_LEN}초`);
    SND.horn(); G.zpunch = 0.08;
  }
  if (G.blood > 0) G.blood -= dt;
  // jars and stone lanterns turn up around the hero, waiting to be smashed
  G.propT -= dt;
  if (G.propT <= 0) {
    G.propT = rand(4.5, 7.5);
    if (G.foes.filter((e) => e.d.prop).length < 5) {
      const a = Math.random() * TAU, r = rand(170, Math.min(VW, VH) * 0.46), P = G.p;
      spawnFoe(Math.random() < 0.7 ? 'jar' : 'lantern', P.x + Math.cos(a) * r, P.y + Math.sin(a) * r * 0.8);
    }
  }
  // telegraph charges and encirclements a couple of seconds ahead
  for (let i = G.evIdx; i < EVENTS.length; i++) {
    const ev = EVENTS[i];
    if (G.warned[i] !== undefined || t < ev.t - 2.2 || (ev.type !== 'swarm' && ev.type !== 'ring')) continue;
    G.warned[i] = Math.random() * TAU;
    G.edgeWarn = { a: ev.type === 'swarm' ? G.warned[i] : null, t: 0, dur: 2.2 };
    if (ev.type === 'swarm') showBanner('요괴 떼 접근', '붉게 빛나는 쪽에서 돌진해 온다');
    else showBanner('포위 직전', '사방이 막힌다 · 빈틈으로 빠져나가라');
    SND.horn();
  }
  if (t >= G.eliteNext) {
    G.eliteNext += 50;
    const pt = edgePoint();
    spawnFoe(pick(wavePool()), pt.x, pt.y, { elite: true });
  }
  while (G.evIdx < EVENTS.length && t >= EVENTS[G.evIdx].t) {
    const ev = EVENTS[G.evIdx++], p = G.p;
    const n = Math.round((ev.n || 0) * (1 + deep * 0.15));
    if (ev.type === 'boss') { const pt = edgePoint(40); spawnFoe(G.stage[ev.foe], pt.x, pt.y, { warden: ev.foe === 'warden' }); }
    else if (ev.type === 'ring') {
      const R = Math.hypot(VW, VH) / 2 + 30;
      for (let i = 0; i < n; i++) { const a = (i / n) * TAU; spawnFoe(swapFoe(ev.foe), p.x + Math.cos(a) * R, p.y + Math.sin(a) * R); }
      G.shake = Math.max(G.shake, 5);
    } else if (ev.type === 'swarm') {
      const a = G.warned[G.evIdx - 1] ?? Math.random() * TAU, R = Math.hypot(VW, VH) / 2 + 40;
      const sx = p.x + Math.cos(a) * R, sy = p.y + Math.sin(a) * R, vx = -Math.cos(a), vy = -Math.sin(a);
      for (let i = 0; i < n; i++) {
        const off = (i - n / 2) * 22;
        spawnFoe(swapFoe(ev.foe), sx + -vy * off + rand(-20, 20), sy + vx * off + rand(-30, 30), { vx, vy, rush: 9, spdMul: 1.7 });
      }
      G.shake = Math.max(G.shake, 6); SND.boss();
    }
  }
}

function updateFoes(dt) {
  const p = G.p, far = Math.hypot(VW, VH) * 0.85;
  for (const e of G.foes) {
    if (e.dead) continue;
    e.flash = Math.max(0, e.flash - dt);
    if (e.d.prop) { if (Math.hypot(e.x - p.x, e.y - p.y) > far * 1.2) { e.dead = true; e.gone = true; } continue; }
    if (e.frozen > 0) { e.frozen -= dt; continue; }
    if (e.stun > 0) { e.stun -= dt; e.atk = null; continue; }
    if (e.slow > 0) e.slow -= dt;
    let dx = p.x - e.x, dy = p.y - e.y;
    const dist = Math.hypot(dx, dy) || 1;
    if (e.aff) eliteAffix(e, dt, dist);
    let spd = e.spd * (e.slow > 0 ? 1 - e.slowAmt : 1) * (G.blood > 0 ? 1.15 : 1) * (e.gm & 1 ? 0.65 : e.gm & 2 ? 0.55 : 1);
    let mx, my;
    if (e.rush > 0) { e.rush -= dt; mx = e.vx; my = e.vy; }
    else { mx = dx / dist; my = dy / dist; }
    // chargers: lower the head, scrape the ground, then bolt in a straight line
    if (e.d.charge && !e.rush && !e.atk) {
      e.chgCd -= dt;
      if (e.chg === 'wind') {
        e.chgT -= dt; mx = 0; my = 0; e.dir = dir4(e.dx, e.dy);
        if (e.chgT <= 0) { e.chg = 'go'; e.chgT = 0.55; SND.dash(); }
      } else if (e.chg === 'go') {
        e.chgT -= dt; mx = e.dx; my = e.dy; spd = e.spd * 4.2;
        if (Math.random() < 0.5) G.fx.push({ k: 'spark', x: e.x, y: e.y, vx: -e.dx * 60, vy: -30, t: 0, dur: 0.4, col: '#8a7058', sz: 4 });
        if (e.chgT <= 0) { e.chg = ''; e.chgCd = rand(4, 6.5); }
      } else if (e.chgCd <= 0 && dist > 110 && dist < 300) {
        e.chg = 'wind'; e.chgT = 0.8; e.dx = dx / dist; e.dy = dy / dist;
        G.fx.push({ k: 'dashLine', e, t: 0, dur: 0.8, len: 4.2 * e.spd * 0.55 });
      }
    }
    if (e.boss) {
      const r = bossAI(e, dt, dx / dist, dy / dist);
      if (r) { mx = r.mx; my = r.my; spd = r.spd; }
    }
    // casters keep their distance and lob fire at the hero
    e.atkCd -= dt;
    const reach = e.r + 20;
    if (e.d.ranged && !e.rush) {
      if (e.cast) {
        e.cast.t += dt; mx = 0; my = 0;
        const f = Math.floor(e.cast.t / CAST.ft);
        if (!e.cast.hit && f >= CAST.hit) {
          e.cast.hit = true;
          const a = Math.atan2(p.y - 18 - (e.y - 30 * e.s), p.x - e.x), sp = e.d.ranged === 'void' ? 190 : 165;
          const n = e.d.ranged === 'void' ? 3 : 1;
          for (let i = 0; i < n; i++) { const aa = a + (i - (n - 1) / 2) * 0.22; G.ebul.push({ x: e.x, y: e.y - 30 * e.s, vx: Math.cos(aa) * sp, vy: Math.sin(aa) * sp, r: 7, dmg: e.dmg, life: 4, kind: e.d.ranged }); }
          SND.cast();
        }
        if (f >= CAST.frames) e.cast = null;
      } else if (dist < 300 && e.atkCd <= 0) {
        e.cast = { t: 0, hit: false }; e.atkCd = rand(3, 4.2); e.dir = dir4(dx, dy); mx = 0; my = 0;
      } else if (dist < 170) { mx = -mx; my = -my; }
      else if (dist < 240) { mx = 0; my = 0; e.dir = dir4(dx, dy); }
    } else if (e.chg) { /* charging: no club */ } else if (e.atk) {
      e.atk.t += dt;
      const A = sheetInfo(e.d.sheet).atk || FOE_ATK, f = Math.floor(e.atk.t / A.ft);
      if (!e.atk.hit && f >= A.hit) {
        e.atk.hit = true;
        G.fx.push({ k: 'claw', x: e.x + Math.cos(e.atk.a) * e.r * 1.2, y: e.y - 18 * e.s + Math.sin(e.atk.a) * e.r * 0.6, a: e.atk.a, s: e.s, t: 0, dur: 0.16 });
        if (dist < reach + 16) hurtPlayer(e.dmg);
        SND.club();
      }
      if (f >= A.frames) e.atk = null;
      mx = 0; my = 0;
    } else if (e.rush <= 0 && dist < reach && e.atkCd <= 0 && (!e.boss || !e.state)) {
      e.atk = { t: 0, hit: false, a: Math.atan2(dy, dx) };
      if (sheetInfo(e.d.sheet).sideAtk) e.side = dx < 0 ? 1 : 3;
      e.atkCd = e.boss ? 1.3 : rand(0.9, 1.3);
      e.dir = dir4(dx, dy);
      mx = 0; my = 0;
    } else if (e.rush <= 0 && dist < reach * 0.85 && (!e.boss || !e.state)) { mx = 0; my = 0; e.dir = dir4(dx, dy); }
    // separation from close neighbours
    let sx = 0, sy = 0, n = 0;
    for (const o of nearFoes(e.x, e.y, e.r + 14)) {
      if (o === e || n > 6) continue;
      const ox = e.x - o.x, oy = e.y - o.y, rr = e.r + o.r;
      const d2 = ox * ox + oy * oy;
      if (d2 < rr * rr && d2 > 0.01) { const d = Math.sqrt(d2); const f = (rr - d) / rr; sx += (ox / d) * f; sy += (oy / d) * f; n++; }
    }
    e.x += (mx * spd + sx * 60 + e.kx) * dt;
    e.y += (my * spd + sy * 60 + e.ky) * dt;
    const kd = Math.pow(0.0005, dt); e.kx *= kd; e.ky *= kd;
    e.gm = terrainHit(e, e.r * 0.7);
    if (G.arena) clampArena(e, e.r);
    const moving = Math.abs(mx) > 0.01 || Math.abs(my) > 0.01;
    if (moving) { e.dir = dir4(mx, my); e.walkT += (dt * spd) / (7 * e.s); } // stride: ~7px of ground per frame
    e.moving = moving;
    // charging packs and a dashing reaper hit on contact
    if ((e.rush > 0 || e.state === 'dash' || e.chg === 'go') && dist < e.r + 12 && p.inv <= 0) hurtPlayer(e.dmg);
    // stragglers left far behind come back from the side the player is heading toward
    if (dist > far && !e.boss) {
      if (e.rush > 0) { e.dead = true; e.gone = true; continue; }
      const a = Math.atan2(p.ay, p.ax) + rand(-0.8, 0.8), R = Math.hypot(VW, VH) / 2 + 40;
      e.x = p.x + Math.cos(a) * R; e.y = p.y + Math.sin(a) * R;
    }
  }
}
function bossAI(e, dt, nx, ny) {
  e.skillT -= dt;
  const kind = e.d.boss;
  // below 60% the lord flies into a rage, below 30% it calls bolts down on the hero
  const ph = e.hp < e.maxhp * 0.3 ? 3 : e.hp < e.maxhp * 0.6 ? 2 : 1;
  if (ph > (e.phase || 1)) {
    e.phase = ph; e.spd *= 1.2; e.skillT = Math.min(e.skillT, 0.8);
    showBanner(`${e.d.name} ${ph === 2 ? '격노' : '광란'}`, ph === 2 ? '공격이 빨라지고 거세진다' : '하늘에서 벼락이 떨어진다 · 붉은 원을 피하라');
    SND.horn(); G.shake = 12; G.zpunch = 0.1; hitstop(0.15);
    G.fx.push({ k: 'ring', x: e.x, y: e.y - 20, r: 180, t: 0, dur: 0.5, col: '255,60,40' });
    G.fx.push({ k: 'flash', t: 0, dur: 0.3, col: '255,60,40' });
  }
  const fast = (e.phase || 1) >= 2 ? 0.65 : 1;
  if (e.phase >= 3) { e.strikeT = (e.strikeT ?? 1.2) - dt; if (e.strikeT <= 0) { e.strikeT = 2.8; bossStrikes(e); } }
  if (e.state === 'wind') {
    e.stT -= dt;
    if (e.stT <= 0) {
      if (kind === 'dash') { e.state = 'dash'; e.stT = 0.55; }
      else if (kind === 'stomp') {
        e.state = ''; G.fx.push({ k: 'shock', x: e.x, y: e.y, t: 0, dur: 0.9, R: 260, hitDone: false, dmg: e.dmg * 1.2 }); G.shake = 10; SND.boom();
        if (e.phase >= 2) { const x = e.x, y = e.y; later(0.4, () => { G.fx.push({ k: 'shock', x, y, t: 0, dur: 1.1, R: 360, hitDone: false, dmg: e.dmg }); G.shake = 10; SND.boom(); }); }
      }
    }
    return { mx: 0, my: 0, spd: 0 };
  }
  if (e.state === 'dash') {
    e.stT -= dt;
    if (e.stT <= 0) { // enraged: wheels round and charges again at once
      if (e.phase >= 2 && !e.chained) { e.chained = true; e.state = 'wind'; e.stT = 0.35; e.dx = nx; e.dy = ny; G.fx.push({ k: 'dashLine', e, t: 0, dur: 0.35 }); }
      else { e.state = ''; e.chained = false; }
    }
    return { mx: e.dx, my: e.dy, spd: e.phase >= 2 ? 620 : 540 };
  }
  if (e.skillT <= 0) {
    if (kind === 'dash') { e.skillT = 4 * fast; e.state = 'wind'; e.stT = 0.7; e.dx = nx; e.dy = ny; G.fx.push({ k: 'dashLine', e, t: 0, dur: 0.7 }); }
    else if (kind === 'stomp') { e.skillT = 5 * fast; e.state = 'wind'; e.stT = 0.65; G.fx.push({ k: 'warn', x: e.x, y: e.y, r: 90, t: 0, dur: 0.65, follow: e }); }
    else if (kind === 'nova') {
      e.skillT = 3.2 * fast;
      const n = e.phase >= 2 ? 24 : 18, off = Math.random() * TAU;
      const ring = (o, sp) => { for (let i = 0; i < n; i++) { const a = o + (i / n) * TAU; G.ebul.push({ x: e.x, y: e.y - 30, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, r: 9, dmg: e.dmg * 0.6, life: 5 }); } };
      ring(off, 150);
      if (e.phase >= 2) later(0.45, () => { if (!e.dead) ring(off + Math.PI / n, 120); });
      if (Math.random() < 0.5) for (let i = 0; i < 8; i++) { const a = (i / 8) * TAU; spawnFoe('voidskel', e.x + Math.cos(a) * 90, e.y + Math.sin(a) * 90); }
      SND.zap();
    }
  }
  return null;
}

function hurt(e, dmg, wid, kx, ky, quiet) {
  if (e.dead) return;
  if (e.d.prop) { killFoe(e, wid); return; }
  const crit = Math.random() < G.S.crit;
  const d = Math.max(1, Math.round(dmg * (crit ? 2 : 1) * rand(0.92, 1.08)));
  if (e.shield > 0) { // the ward soaks everything until it shatters, then the elite reels
    e.shield -= d; e.flash = 0.06;
    if (G.nums.length < 110) G.nums.push({ x: e.x + rand(-6, 6), y: e.y - 30 * e.s, v: d, t: 0, shield: true, vx: rand(-20, 20) });
    if (e.shield <= 0) {
      e.shield = 0; e.stun = 1.4; e.atk = null;
      burst(e.x, e.y - 20 * e.s, 22, '#bff0ff', 260, 3);
      G.fx.push({ k: 'ring', x: e.x, y: e.y - 20 * e.s, r: 60, t: 0, dur: 0.35, col: '170,235,255' });
      G.nums.push({ x: e.x, y: e.y - 56 * e.s, v: '보호막 파괴!', t: 0, label: true, col: '#9ee8ff' });
      SND.zap(); hitstop(0.06);
    }
    return;
  }
  e.hp -= d; e.flash = 0.12;
  if (!e.boss) { e.kx += kx * (e.elite ? 0.3 : 1); e.ky += ky * (e.elite ? 0.3 : 1); }
  G.dmgBy[wid] = (G.dmgBy[wid] || 0) + Math.min(d, e.hp + d);
  if (G.nums.length < 110) G.nums.push({ x: e.x + rand(-6, 6), y: e.y - 30 * e.s, v: d, t: 0, crit, vx: rand(-20, 20), big: d >= 60 });
  if (!quiet) {
    SND.hit();
    if (G.fx.length < 560) G.fx.push({ k: 'hit', x: e.x + rand(-5, 5), y: e.y - 18 * e.s + rand(-5, 5), t: 0, dur: crit ? 0.2 : 0.14, a: Math.random() * TAU, crit, ka: Math.atan2(ky, kx) });
    if (crit && G.fx.length < 600) burst(e.x, e.y - 18 * e.s, 4, '#ffd27a', 170, 2);
  }
  if (e.hp <= 0) killFoe(e, wid);
}
function killFoe(e, wid) {
  e.dead = true;
  if (e.d.prop) { breakProp(e); return; }
  G.kills++;
  if (e.aff && e.aff.includes('splitting')) { // bursts into three smaller copies
    const id = e.id, x = e.x, y = e.y;
    later(0.05, () => { for (let i = 0; i < 3; i++) { const a = (i / 3) * TAU + Math.random(), m = spawnFoe(id, x + Math.cos(a) * 14, y + Math.sin(a) * 10, { split: true }); m.kx = Math.cos(a) * 260; m.ky = Math.sin(a) * 200; } });
    burst(x, y - 16, 18, '#8affa0', 220, 3);
  }
  save.stats.kills++; save.dex[e.id] = (save.dex[e.id] || 0) + 1;
  if (e.boss) save.stats.bossKills[e.id] = (save.stats.bossKills[e.id] || 0) + 1;
  if (G.fx.length < 600) G.fx.push({ k: 'ring', x: e.x, y: e.y - 16 * e.s, r: 22 * e.s, t: 0, dur: 0.2, col: '255,245,225' });
  if (EXPLOSIVE.has(wid) && G.popBudget > 0) { // the body bursts and splashes its neighbours
    G.popBudget--;
    const x = e.x, y = e.y - 14 * e.s;
    later(0.06, () => {
      G.fx.push({ k: 'boom', x, y, r: 36, t: 0, dur: 0.28, col: pick(['255,150,60', '255,90,60', '255,200,90']) });
      burst(x, y, 6, '#ffb060', 200, 3);
      hitArea(x, y, 42, (6 + depthT() * 0.03) * G.S.might, 'pop', 120);
      SND.pop();
    });
  }
  SND.kill();
  burst(e.x, e.y - 14, e.boss ? 40 : 8, e.d.tint ? '#a88cff' : '#e8dcc8', e.boss ? 300 : 150);
  const kl = Math.hypot(e.kx, e.ky) || 1, fly = Math.min(260, 90 + kl * 0.6);
  G.fx.push({ k: 'corpse', x: e.x, y: e.y, sheet: e.d.sheet, s: e.s, t: 0, dur: 0.55, dir: e.dir, tint: e.d.tint, vx: (e.kx / kl) * fly, vy: (e.ky / kl) * fly * 0.6, z: 0, vz: 120 + Math.random() * 80, rot: 0, vr: (Math.random() - 0.5) * 10 });
  if (G.fx.length < 640) G.fx.push({ k: 'soul', x: e.x, y: e.y - 20 * e.s, t: 0, dur: 0.8, col: e.d.soul || (e.d.tint ? '170,120,255' : '140,200,255') });
  if (Math.random() < 0.6) decal('ink', e.x, e.y, 10 * e.s, 4);
  G.combo++; G.comboT = 2.2; G.comboPop = 0.15;
  if (G.combo > G.comboBest) G.comboBest = G.combo;
  if (G.combo >= G.comboNext) { G.comboNext += 100; comboBurst(); }
  if (e.elite) { hitstop(0.09); G.shake = Math.max(G.shake, 8); }
  dropGem(e.x, e.y, e.d.xp * (e.elite ? 6 : 1));
  const greed = G.S.greed;
  if (Math.random() < 0.025 * greed) G.gems.push(pickup('gold', e.x + 8, e.y, randi(1, 3)));
  if (Math.random() < 0.01) G.gems.push(pickup('heal', e.x - 8, e.y, 30));
  if (Math.random() < 0.0015) G.gems.push(pickup('vacuum', e.x, e.y + 8, 0));
  const r = Math.random();
  if (r < 0.0012) toss('bomb', e.x, e.y, 0); else if (r < 0.002) toss('freeze', e.x, e.y, 0); else if (r < 0.0028) toss('frenzy', e.x, e.y, 0);
  if (e.elite) { const [k, , v] = rollItem(); toss(k, e.x, e.y, v); }
  if (e.elite || e.boss) G.gems.push(pickup('chest', e.x, e.y, e.boss ? 3 : 1));
  if (e.boss) {
    for (let i = 0; i < 14; i++) G.gems.push(pickup('gold', e.x + rand(-50, 50), e.y + rand(-40, 40), randi(3, 6)));
    if (G.boss === e) G.boss = null;
    G.shake = 16; hitstop(0.4); G.zpunch = 0.15;
    G.fx.push({ k: 'flash', t: 0, dur: 0.4, col: '255,240,210' });
    if (e.warden) {
      if (G.arena) { const A = G.arena; G.fx.push({ k: 'ring', x: A.x, y: A.y, r: A.R, t: 0, dur: 0.6, col: '255,120,90' }); G.arena = null; }
      save.stats.clears[G.stage.id] = (save.stats.clears[G.stage.id] || 0) + 1; checkAch();
      openDescent(e.x, e.y);
    }
  }
}
function rollItem() {
  let r = Math.random() * ITEM_DROPS.reduce((a, d) => a + d[1], 0);
  for (const d of ITEM_DROPS) { r -= d[1]; if (r <= 0) return d; }
  return ITEM_DROPS[0];
}
// an item that pops up out of a broken pot and bounces before it can be picked up
function toss(kind, x, y, v) {
  const g = pickup(kind, x, y, v), a = Math.random() * TAU;
  g.z = 1; g.vz = 260; g.vx = Math.cos(a) * 50; g.vy = Math.sin(a) * 30;
  G.gems.push(g);
}
function breakProp(e) {
  save.stats.props++;
  const jar = e.d.prop === 'jar';
  burst(e.x, e.y - 14, 14, jar ? '#8a5a3a' : '#6a665f', 240, 4);
  burst(e.x, e.y - 14, 8, jar ? '#c88a5a' : '#ffb35a', 180, 3);
  smoke(e.x, e.y - 8, 3, 18);
  G.fx.push({ k: 'boom', x: e.x, y: e.y - 14, r: 34, t: 0, dur: 0.25, col: jar ? '255,200,140' : '255,170,80' });
  decal('scorch', e.x, e.y, 12, 2);
  SND.crack();
  const drops = [rollItem()];
  if (Math.random() < 0.35) drops.push(rollItem());
  G.fx.push({ k: 'reel', x: e.x, y: e.y - 50, t: 0, dur: 1.05, stopAt: 0.6, drops, done: false, seed: Math.floor(Math.random() * 7) });
}
function bombBlast() { // 벽력탄: everything on screen takes a thunderclap
  const p = G.p;
  G.fx.push({ k: 'flash', t: 0, dur: 0.45, col: '255,245,220' });
  hitstop(0.16); G.zpunch = 0.16; G.shake = 20;
  G.fx.push({ k: 'boom', x: p.x, y: p.y - 14, r: 220, t: 0, dur: 0.6, col: '255,170,60' });
  [0, 0.08, 0.16].forEach((d, i) => later(d, () => G.fx.push({ k: 'ring', x: G.p.x, y: G.p.y - 14, r: 160 + i * 140, t: 0, dur: 0.5, col: i === 1 ? '255,120,60' : '255,230,170' })));
  smoke(p.x, p.y, 10, 160); burst(p.x, p.y - 14, 50, '#ffb04a', 420, 4); burst(p.x, p.y - 14, 30, '#ffffff', 300, 2);
  decal('scorch', p.x, p.y, 170, 5); decal('crack', p.x, p.y, 150, 4);
  for (const e of onScreenFoes()) {
    const dx = e.x - p.x, dy = e.y - p.y, d = Math.hypot(dx, dy) || 1;
    hurt(e, e.boss ? 150 + depthT() * 0.4 : 400 + depthT() * 1.2, 'bomb', (dx / d) * 500, (dy / d) * 500, true);
  }
  SND.bomb();
}
function itemLabel(text, col) { G.nums.push({ x: G.p.x, y: G.p.y - 66, v: text, t: 0, label: true, col }); }
const ACHS = [
  ['kill100', '첫 사냥', '요괴 100마리 처치', (s) => [s.kills, 100], 50],
  ['kill1000', '요괴 사냥꾼', '요괴 1,000마리 처치', (s) => [s.kills, 1000], 150],
  ['kill5000', '퇴마사', '요괴 5,000마리 처치', (s) => [s.kills, 5000], 400],
  ['kill20000', '만귀를 벤 자', '요괴 20,000마리 처치', (s) => [s.kills, 20000], 1000],
  ['t5', '다섯 번째 종', '한 판에서 5분 버티기', (s) => [Math.max(0, ...Object.values(s.best), 0), 300], 60],
  ['t10', '열 번째 종', '한 판에서 10분 버티기', (s) => [Math.max(0, ...Object.values(s.best), 0), 600], 150],
  ['clear_field', '갈대 들녘 정복', '갈대 들녘 층의 수문장 처치', (s) => [s.clears.field ? 1 : 0, 1], 300],
  ['clear_grave', '무덤골 정복', '무덤골 층의 수문장 처치', (s) => [s.clears.grave ? 1 : 0, 1], 500],
  ['clear_snow', '설원 정복', '설원 층의 수문장 처치', (s) => [s.clears.snow ? 1 : 0, 1], 800],
  ['clear_void', '궁궐 정복', '어둑시니의 궁 층에서 어둑시니 처치', (s) => [s.clears.void ? 1 : 0, 1], 1200],
  ['floor3', '깊은 곳으로', '지하 3층 도달', (s) => [s.bestFloor || 1, 3], 200],
  ['floor6', '심연의 문턱', '지하 6층 도달', (s) => [s.bestFloor || 1, 6], 500],
  ['floor10', '끝없는 하강', '지하 10층 도달', (s) => [s.bestFloor || 1, 10], 1000],
  ['boss5', '백골왕 격파', '묘지기 백골왕 처치', (s) => [s.bossKills.boss5 || 0, 1], 200],
  ['boss3', '어둑시니 격파', '어둠의 군주 어둑시니 처치', (s) => [s.bossKills.boss3 || 0, 1], 400],
  ['boss1', '저승차사 격파', '저승차사 강림 처치', (s) => [s.bossKills.boss1 || 0, 1], 100],
  ['boss2', '우두귀왕 격파', '우두귀왕 처치', (s) => [s.bossKills.boss2 || 0, 1], 150],
  ['boss4', '동장군 격파', '동장군 처치', (s) => [s.bossKills.boss4 || 0, 1], 250],
  ['combo100', '백 연격', '연격 100 달성', (s) => [s.bestCombo, 100], 80],
  ['combo300', '삼백 연격', '연격 300 달성', (s) => [s.bestCombo, 300], 250],
  ['evo1', '첫 진화', '무기를 처음 진화시키기', (s) => [s.evolves, 1], 100],
  ['evo10', '진화의 대가', '무기 진화 10회', (s) => [s.evolves, 10], 300],
  ['bomb10', '벽력탄 장인', '벽력탄 10번 터뜨리기', (s) => [s.bombs, 10], 120],
  ['props100', '옹기장이의 원수', '옹기·석등 100개 깨기', (s) => [s.props, 100], 120],
  ['dex', '요괴 도감 완성', '모든 요괴를 한 번씩 처치', () => [dexFoes().filter((id) => save.dex[id]).length, dexFoes().length], 500],
];
const dexFoes = () => Object.keys(FOES).filter((id) => !FOES[id].prop);
let toastTimer = 0;
function toast(html) {
  const t = $('toast'); t.innerHTML = html; t.classList.add('on');
  clearTimeout(toastTimer); toastTimer = setTimeout(() => t.classList.remove('on'), 3200);
}
function checkAch() {
  const s = save.stats;
  if (G) { s.bestCombo = Math.max(s.bestCombo, G.comboBest); const sid = G.stage.id; s.best[sid] = Math.max(s.best[sid] || 0, Math.floor(G.t)); s.bestFloor = Math.max(s.bestFloor || 1, G.floor); }
  for (const [id, name, , prog, reward] of ACHS) {
    if (save.ach[id]) continue;
    const [cur, goal] = prog(s);
    if (cur >= goal) {
      save.ach[id] = Date.now(); save.gold += reward;
      toast(`<small>업적 달성</small>${name}<em>+${reward}냥</em>`);
      if (SND.item) SND.item();
    }
  }
  persist();
}
function hitstop(t) { G.hitstop = Math.max(G.hitstop, t); }
// every 100 kills without letting the chain drop, the hero's spirit bursts outward
function comboBurst() {
  const p = G.p, R = 190;
  showBanner(`${G.comboNext - 100} 연격`, '연격 폭발');
  G.fx.push({ k: 'ring', x: p.x, y: p.y - 14, r: R, t: 0, dur: 0.5, col: '255,207,122' });
  G.fx.push({ k: 'pillar', x: p.x, y: p.y, r: 46, t: 0, dur: 0.5 });
  hitArea(p.x, p.y - 14, R, 40 * G.S.might + depthT() * 0.08, 'combo', 260);
  G.gold += 10 * G.S.greed; hitstop(0.08); G.shake = Math.max(G.shake, 8); SND.chest();
}
function pickup(kind, x, y, v) { return { kind, x, y, v, mag: false, vx: 0, vy: 0, bob: Math.random() * TAU }; }
function dropGem(x, y, v) {
  if (G.gems.length > 420) { // too many orbs on the floor: fold this one into an existing far-away orb
    const g = G.gems[Math.floor(Math.random() * G.gems.length)];
    if (g.kind === 'xp') { g.v += v; return; }
  }
  G.gems.push(pickup('xp', x + rand(-4, 4), y + rand(-4, 4), v));
}

// ---------------------------------------------------------------- player
function hurtPlayer(dmg) {
  const p = G.p;
  if (p.inv > 0 || G.won || G.descending) return;
  const d = Math.max(1, Math.round((dmg - G.S.armor) * (G.S.takenMul || 1)));
  p.hp -= d; p.inv = 0.6; p.hurtT = 0.25;
  G.shake = Math.max(G.shake, 6); hitstop(0.05);
  G.combo = Math.floor(G.combo * 0.7); // getting hit costs part of the chain
  SND.hurt();
  if (G.nums.length < 90) G.nums.push({ x: p.x, y: p.y - 50, v: d, t: 0, crit: false, mine: true });
  if (p.hp <= 0) {
    if (G.revive) {
      G.revive = false; p.hp = p.maxhp * 0.6; p.inv = 2.5;
      hitArea(p.x, p.y, 220, 9999, 'revive', 300);
      G.fx.push({ k: 'ring', x: p.x, y: p.y - 14, r: 220, t: 0, dur: 0.6, col: '255,220,150' });
      showBanner('환생', '부적이 타오르며 다시 일어섰다');
    } else { p.hp = 0; endRun(false); }
  }
}
function updatePlayer(dt) {
  const p = G.p;
  let mx = 0, my = 0;
  if (keys.ArrowLeft || keys.KeyA) mx -= 1;
  if (keys.ArrowRight || keys.KeyD) mx += 1;
  if (keys.ArrowUp || keys.KeyW) my -= 1;
  if (keys.ArrowDown || keys.KeyS) my += 1;
  if (joy.on) {
    const jx = joy.x - joy.ox, jy = joy.y - joy.oy, jl = Math.hypot(jx, jy);
    if (jl > 6) { const k = Math.min(1, jl / 50); mx = (jx / jl) * k; my = (jy / jl) * k; }
  }
  const l = Math.hypot(mx, my);
  if (l > 1) { mx /= l; my /= l; }
  // dash: a short burst with i-frames, leaving afterimages
  p.dashCd = Math.max(0, p.dashCd - dt);
  if (G.wantDash && p.dashCd <= 0) {
    G.wantDash = false;
    if (l > 0.05) { p.ax = mx / l; p.ay = my / l; }
    p.dashT = 0.2; p.dashCd = 1.4 * Math.pow(0.85, mlv('dash')); p.inv = Math.max(p.inv, 0.32); p.ddx = p.ax; p.ddy = p.ay;
    SND.dash(); G.fx.push({ k: 'ring', x: p.x, y: p.y - 10, r: 34, t: 0, dur: 0.25, col: '200,230,255' });
  }
  G.wantDash = false;
  if (p.dashT > 0) {
    p.dashT -= dt; mx = p.ddx; my = p.ddy;
    p.ghostT -= dt;
    if (p.ghostT <= 0) { p.ghostT = 0.03; G.fx.push({ k: 'ghost', x: p.x, y: p.y, t: 0, dur: 0.28, ...playerFrame() }); }
  }
  p.moving = l > 0.05 || p.dashT > 0;
  const ground = terrainHit(p, 10);
  p.ground = ground;
  let vx = 0, vy = 0;
  if (p.moving) {
    const slow = (p.dashT > 0 ? 3.4 : p.act ? 0.7 : 1) * (G.frenzy > 0 ? 1.2 : 1) * (ground & 1 && p.dashT <= 0 ? 0.6 : 1); // dash burst / planting the feet / wading through the bog
    vx = mx * G.S.speed * slow; vy = my * G.S.speed * slow;
    const n = Math.hypot(mx, my); p.ax = mx / n; p.ay = my / n;
    if (!p.act) {
      if (Math.abs(mx) > 0.2) p.face = mx < 0 ? -1 : 1;
      p.dir = dir4(mx, my); p.diag = diag4(mx, my);
    }
    p.walkT += dt * (G.S.speed / 125) * (p.dashT > 0 ? 2 : 1);
  }
  if (ground & 4 && p.dashT <= 0) { // ice: the hero keeps sliding and turns slowly
    const k = 1 - Math.exp(-2.2 * dt);
    p.ivx = (p.ivx || 0) + (vx - (p.ivx || 0)) * k; p.ivy = (p.ivy || 0) + (vy - (p.ivy || 0)) * k;
  } else { p.ivx = vx; p.ivy = vy; }
  p.x += p.ivx * dt; p.y += p.ivy * dt;
  if (G.arena) clampArena(p, 14);
  if (G.trial) { const T = G.trial; if (Math.hypot(p.x - T.x, (p.y - T.y) / 0.7) > T.R) failTrial(); }
  updateAct(dt);
  p.inv = Math.max(0, p.inv - dt); p.hurtT = Math.max(0, p.hurtT - dt);
  if (G.S.regen) p.hp = Math.min(p.maxhp, p.hp + G.S.regen * dt);
  // camera leads the run a little so the next threat shows up sooner
  const lead = p.moving ? 46 : 0;
  G.cam.x += (p.x + p.ax * lead - G.cam.x) * Math.min(1, dt * 5);
  G.cam.y += (p.y + p.ay * lead * 0.8 - G.cam.y) * Math.min(1, dt * 5);
  // chain timer, low-health heartbeat
  if (G.comboT > 0) { G.comboT -= dt; if (G.comboT <= 0) { G.combo = 0; G.comboNext = 100; } }
  G.comboPop = Math.max(0, (G.comboPop || 0) - dt);
  G.zpunch *= Math.pow(0.02, dt);
  if (p.hp / p.maxhp < 0.35) { G.heartT -= dt; if (G.heartT <= 0) { G.heartT = 0.75; SND.heart(); } }
  SND.drums(intensity());
}
function intensity() {
  return clamp(G.foes.length / 260, 0, 0.6) + (G.boss ? 0.3 : 0) + (G.blood > 0 ? 0.35 : 0) + (G.edgeWarn ? 0.2 : 0);
}
function playerFrame() {
  const p = G.p, sh = G.hero.sheet, info = sheetInfo(sh);
  let row = 8 + p.dir, col = walkFrame(sh, p.walkT, p.moving);
  if (p.act && info.atk) { row = info.atk.row + p.dir; col = Math.min(info.atk.frames - 1, Math.floor(p.act.t / info.atk.ft)); }
  if (info.diag && p.diag >= 0) row = 21 + Math.floor(row / 4) * 4 + p.diag;
  return { sheet: sh, row, col, s: info.hero || 1 };
}
function updateGems(dt) {
  const p = G.p, M = G.S.magnet;
  for (let i = G.gems.length - 1; i >= 0; i--) {
    const g = G.gems[i];
    if (g.z > 0) { // still bouncing out of the pot
      g.vz -= 760 * dt; g.z = Math.max(0, g.z + g.vz * dt); g.x += g.vx * dt; g.y += g.vy * dt;
      if (g.z === 0) { G.fx.push({ k: 'ring', x: g.x, y: g.y, r: 14, t: 0, dur: 0.2, col: '255,240,200' }); }
      continue;
    }
    const dx = p.x - g.x, dy = p.y - 16 - g.y, d = Math.hypot(dx, dy) || 1;
    if (!g.mag && g.kind !== 'chest' && d < M) g.mag = true;
    if (g.kind === 'chest' && d < 30) g.mag = true;
    if (g.mag) {
      const sp = 380 + (g.sp = (g.sp || 0) + dt * 1500);
      g.x += (dx / d) * sp * dt; g.y += (dy / d) * sp * dt;
      if (d < 16) { collect(g); G.gems[i] = G.gems[G.gems.length - 1]; G.gems.pop(); }
    }
  }
}
function collect(g) {
  if (g.kind === 'xp') {
    gainXp(g.v); SND.gem();
    if (g.v >= 20) { G.fx.push({ k: 'ring', x: G.p.x, y: G.p.y - 16, r: 40, t: 0, dur: 0.3, col: '255,120,100' }); burst(G.p.x, G.p.y - 16, 10, '#ff9a8a', 160, 2); }
  } else if (g.kind === 'goldbag') {
    G.gold += g.v * G.S.greed; SND.gold(); SND.item(); itemLabel(`+${Math.round(g.v * G.S.greed)}냥`, '#ffd76a');
    burst(G.p.x, G.p.y - 20, 18, '#ffd76a', 220, 3);
  } else if (g.kind === 'bomb') { itemLabel(ITEM_LABEL.bomb, '#ffb04a'); bombBlast(); save.stats.bombs++; }
  else if (g.kind === 'freeze') {
    itemLabel(ITEM_LABEL.freeze, '#9ee0ff'); SND.freeze();
    G.freezeT = 5; G.fx.push({ k: 'flash', t: 0, dur: 0.35, col: '170,225,255' });
    G.fx.push({ k: 'ring', x: G.p.x, y: G.p.y - 14, r: 420, t: 0, dur: 0.6, col: '170,225,255' });
    for (const e of G.foes) if (!e.d.prop) { e.frozen = e.boss ? 1.5 : 5; e.atk = null; e.cast = null; e.chg = ''; }
    G.ebul.length = 0;
  } else if (g.kind === 'frenzy') {
    itemLabel(ITEM_LABEL.frenzy, '#ff6a4a'); SND.frenzy();
    G.frenzy = 10; G.zpunch = 0.08; hitstop(0.08);
    G.fx.push({ k: 'pillar', x: G.p.x, y: G.p.y, r: 44, t: 0, dur: 0.5 });
    G.fx.push({ k: 'ring', x: G.p.x, y: G.p.y - 14, r: 120, t: 0, dur: 0.4, col: '255,90,60' });
  }
  else if (g.kind === 'gold') { G.gold += g.v * G.S.greed; SND.gold(); }
  else if (g.kind === 'heal') {
    G.p.hp = Math.min(G.p.maxhp, G.p.hp + g.v); SND.gold(); G.nums.push({ x: G.p.x, y: G.p.y - 50, v: '+' + g.v, t: 0, heal: true });
    for (let i = 0; i < 10; i++) G.fx.push({ k: 'mote', x: G.p.x + rand(-16, 16), y: G.p.y - rand(0, 30), t: 0, dur: rand(0.5, 0.9) });
  } else if (g.kind === 'vacuum') {
    for (const o of G.gems) if (o.kind === 'xp') o.mag = true;
    SND.chest(); itemLabel(ITEM_LABEL.vacuum, '#c8a8ff');
    G.fx.push({ k: 'ring', x: G.p.x, y: G.p.y - 14, r: 300, t: 0, dur: 0.5, col: '190,150,255' });
  } else if (g.kind === 'chest') { // the lid flies open in a column of light before the reward
    G.fx.push({ k: 'chestburst', x: g.x, y: g.y, t: 0, dur: 0.75 });
    G.fx.push({ k: 'flash', t: 0, dur: 0.25, col: '255,225,150' });
    burst(g.x, g.y - 10, 30, '#ffd76a', 300, 3); burst(g.x, g.y - 10, 14, '#ffffff', 220, 2);
    for (let i = 0; i < 6; i++) toss('gold', g.x, g.y - 8, randi(1, 3));
    G.p.inv = Math.max(G.p.inv, 1); hitstop(0.1); SND.chest();
    later(0.55, () => openChest(g.v));
  }
}
function gainXp(v) {
  G.xp += v * G.S.growth * (G.blood > 0 ? 1.5 : 1) * (1 + Math.min(G.combo, 500) / 1000);
  while (G.xp >= G.next) { G.xp -= G.next; G.lvl++; G.next = xpNeed(G.lvl); G.pendingLv++; G.treePts++; }
  if (G.pendingLv > 0 && mode === 'play') openLevelUp();
  else if (mode === 'play') show(null);
}

// ---------------------------------------------------------------- upgrades
const optKey = (o) => o.type + ':' + o.id;
// level-up hand: always offer a mix (something to grow, something new, a tonic) before filling at random
function dealChoices(n) {
  const pool = shuffle(upgradeOptions().filter((o) => !G.banned.has(optKey(o))));
  const hand = [], take = (pred) => { const i = pool.findIndex(pred); if (i >= 0) hand.push(pool.splice(i, 1)[0]); };
  take((o) => evoHint(o));
  take((o) => o.type === 'w' && !o.isNew);
  take((o) => o.type === 'w' && o.isNew);
  take((o) => o.type === 'p');
  if (G.lvl >= 3 && Math.random() < (G.pet ? 0.3 : 0.45)) take((o) => o.type === 'pet');
  while (hand.length < n && pool.length) hand.push(pool.shift());
  return shuffle(hand.slice(0, n));
}
// true when taking this card brings a weapon to its evolution (Lv.8 + its tonic)
function evoHint(o) {
  if (o.type === 'w' && !o.isNew) { const w = wget(o.id); return !w.evo && w.lv === W_MAX - 1 && (G.passives[WEAPONS[o.id].pair] || 0) > 0; }
  if (o.type === 'p' && o.isNew) return G.weapons.some((w) => !w.evo && w.lv >= W_MAX - 1 && WEAPONS[w.id].pair === o.id);
  return false;
}
function upgradeOptions() {
  const opts = [];
  const full = G.weapons.length >= SLOT_W;
  for (const w of G.weapons) if (w.lv < W_MAX) opts.push({ type: 'w', id: w.id });
  if (!full) for (const id of Object.keys(WEAPONS)) if (!wget(id)) opts.push({ type: 'w', id, isNew: true });
  if (!G.pet) opts.push({ type: 'pet', id: pick(Object.keys(PETS)), isNew: true });
  else if (G.pet.lv < PET_MAX) opts.push({ type: 'pet', id: G.pet.id });
  return opts; // tonics now live in the skill tree
}
function applyOption(o) {
  if (o.type === 'w') { const w = wget(o.id); if (w) w.lv++; else addWeapon(o.id); }
  else if (o.type === 'p') G.passives[o.id] = (G.passives[o.id] || 0) + 1;
  else if (o.type === 'evo') { // evolution: a held breath, a pillar of light, three rings
    const w = wget(o.id), P = G.p; w.evo = true; save.stats.evolves++;
    showBanner(WEAPONS[o.id].evoName, '무기가 진화했다');
    hitstop(0.45); G.zpunch = 0.2; G.shake = 10;
    G.fx.push({ k: 'flash', t: 0, dur: 0.5, col: '255,215,140' });
    G.fx.push({ k: 'pillar', x: P.x, y: P.y, r: 70, t: 0, dur: 0.9 });
    [0, 0.12, 0.24].forEach((d, i) => later(d, () => G.fx.push({ k: 'ring', x: G.p.x, y: G.p.y - 14, r: 140 + i * 90, t: 0, dur: 0.6, col: '255,207,122' })));
    burst(P.x, P.y - 20, 40, '#ffd76a', 360, 3);
    for (let i = 0; i < 24; i++) G.fx.push({ k: 'mote', x: P.x + rand(-50, 50), y: P.y - rand(0, 40), t: 0, dur: rand(0.6, 1.2) });
    SND.evolve();
  }
  else if (o.type === 'pet') {
    if (G.pet) { G.pet.lv++; showBanner(`${PETS[G.pet.id].name} Lv.${G.pet.lv}`, PETS[G.pet.id].desc[G.pet.lv - 1]); }
    else { G.pet = { id: o.id, lv: 1, x: G.p.x - 30, y: G.p.y + 6, cd: 1, t: 0, face: 1, z: 0, vz: 0, moving: false, tgt: null }; showBanner(`${PETS[o.id].name}`, '새 동료가 따라나선다'); }
    burst(G.pet.x, G.pet.y - 12, 20, '#ffe6a0', 200, 3);
  }
  else if (o.type === 'fuse') applyFusion(FUSIONS[o.id]);
  else if (o.type === 'heal') G.p.hp = Math.min(G.p.maxhp, G.p.hp + 40);
  else if (o.type === 'gold') G.gold += 25;
  recalc();
}
function optionView(o) {
  if (o.type === 'w') {
    const d = WEAPONS[o.id], w = wget(o.id), lv = w ? w.lv + 1 : 1;
    const pairName = PASSIVES[d.pair].name;
    return { icon: d.icon, name: d.name, lv: `Lv.${lv}`, isNew: !w, desc: d.desc[lv - 1] + (lv === 1 ? ` <span class="pair">진화: Lv.8 + 스킬 트리 「${BRANCH_OF[d.pair]}」 쪽의 ${PASSIVE_UNIT[d.pair][0]} 칸</span>` : ''), evoHint: evoHint(o) };
  }
  if (o.type === 'p') {
    const d = PASSIVES[o.id], lv = (G.passives[o.id] || 0) + 1;
    const pairs = Object.entries(WEAPONS).filter(([, w]) => w.pair === o.id).map(([, w]) => w.name).join('·');
    return { icon: d.icon, name: d.name, lv: `Lv.${lv}`, isNew: lv === 1, desc: d.desc + (lv === 1 && pairs ? ` <span class="pair">진화 짝: ${pairs}</span>` : ''), evoHint: evoHint(o) };
  }
  if (o.type === 'evo') { const d = WEAPONS[o.id]; return { icon: d.evoIcon, name: d.evoName, lv: '진화', evo: true, desc: d.evoDesc }; }
  if (o.type === 'pet') { const d = PETS[o.id], lv = G.pet ? G.pet.lv + 1 : 1; return { src: petIcon(o.id), name: d.name, lv: `Lv.${lv}`, isNew: !G.pet, desc: d.desc[lv - 1] + (lv === 1 ? ' <span class="pair">동료는 한 마리만 · 레벨업으로 성장</span>' : '') }; }
  if (o.type === 'fuse') { const f = FUSIONS[o.id]; return { src: fusionIcon(f), name: f.name, lv: '', evo: true, fuse: true, desc: f.desc }; }
  if (o.type === 'heal') return { icon: 'hp-potion', name: '약과', lv: '', desc: '체력 40 회복' };
  return { icon: 'gold', name: '엽전 꾸러미', lv: '', desc: '엽전 25냥' };
}
function evoReady() {
  return G.weapons.filter((w) => !w.evo && w.lv >= W_MAX && (G.passives[WEAPONS[w.id].pair] || 0) > 0);
}

const screens = ['title', 'select', 'shop', 'levelup', 'pause', 'result', 'ach', 'dex', 'settings', 'tree'];
function show(id) {
  for (const s of screens) $(s).hidden = s !== id;
  $('pauseBtn').hidden = $('dashBtn').hidden = $('treeBtn').hidden = !(id === null && mode === 'play');
  if (G) $('treeBtn').textContent = G.treePts > 0 ? `트리 +${G.treePts}` : '트리';
  $('treeBtn').classList.toggle('has', !!(G && G.treePts > 0));
}

function cardHTML(v) {
  const tag = v.fuse ? '<span class="new evo">합체</span>' : v.evo ? '<span class="new evo">진화</span>' : v.evoHint ? '<span class="new evo">진화 가능</span>' : v.isNew ? '<span class="new">새로움</span>' : '';
  return `<img src="${v.src || ICON(v.icon)}" alt=""><div class="nm">${v.name} <span class="lv">${v.lv}</span>${tag}</div><div class="ds">${v.desc}</div>`;
}
function openLevelUp() {
  mode = 'levelup';
  SND.level();
  $('slot').hidden = true;
  G.sealing = false;
  G.hand = dealChoices(4 + mlv('luck'));
  $('luEyebrow').textContent = `깨달음 · Lv.${G.lvl - G.pendingLv + 1}`;
  renderHand();
  show('levelup');
}
function renderHand() {
  let opts = G.hand;
  if (!opts.length) opts = [{ type: 'heal' }, { type: 'gold' }];
  $('luTitle').textContent = G.sealing ? '봉인할 것을 고른다' : '하나를 고른다';
  const box = $('luCards'); box.innerHTML = '';
  box.classList.toggle('sealing', G.sealing);
  opts.forEach((o, i) => {
    const b = document.createElement('button'); b.className = 'card'; b.innerHTML = cardHTML(optionView(o));
    b.onclick = () => {
      if (G.sealing && (o.type === 'w' || o.type === 'p')) { // seal: never offered again this run; deal a replacement
        G.banned.add(optKey(o)); G.banishes--; G.sealing = false;
        const fresh = dealChoices(8).filter((x) => !G.hand.some((h) => optKey(h) === optKey(x)));
        G.hand.splice(i, 1, ...(fresh.length ? [fresh[0]] : []));
        SND.glass(); renderHand(); return;
      }
      applyOption(o); G.pendingLv--; levelNova(); closeModal();
    };
    box.appendChild(b);
    if (i === 0) setTimeout(() => b.focus(), 30);
  });
  const foot = $('luFoot'); foot.innerHTML = '';
  const mk = (label, title, on, fn, cls = 'btn') => { const b = document.createElement('button'); b.className = cls; b.textContent = label; b.title = title; b.disabled = !on; b.onclick = fn; foot.appendChild(b); };
  mk(`다시 뽑기 ${G.rerolls}`, '선택지를 모두 새로 뽑는다 (R)', G.rerolls > 0, rerollHand);
  mk(G.sealing ? '봉인 취소' : `봉인 ${G.banishes}`, '고른 항목을 이번 판에서 다시 나오지 않게 한다', G.banishes > 0 || G.sealing, () => { G.sealing = !G.sealing; renderHand(); }, G.sealing ? 'btn primary' : 'btn');
  mk('건너뛰기', '체력 25 회복 · 엽전 10냥', true, () => { G.p.hp = Math.min(G.p.maxhp, G.p.hp + 25); G.gold += 10; G.pendingLv--; closeModal(); }, 'btn ghost');
  mk(`스킬 트리 · 포인트 ${G.treePts}`, '레벨업마다 받는 포인트로 트리를 찍는다 (T)', true, () => openTree('levelup'), G.treePts > 0 ? 'btn primary' : 'btn');
  const hint = document.createElement('span'); hint.className = 'sub'; hint.textContent = `숫자 키 1~${opts.length} 선택 · R 다시 뽑기`; foot.appendChild(hint);
}
function rerollHand() {
  if (G.rerolls <= 0) return;
  G.rerolls--; G.sealing = false;
  G.hand = dealChoices(4 + mlv('luck'));
  SND.gem(); renderHand();
}
// 보물 상자: three reels roll first; two alike doubles the coins, three alike is a jackpot with an extra reward
function openChest(n) {
  mode = 'levelup';
  SND.chest();
  const evo = evoReady(), fu = fuseReady();
  const r = Math.random(), jack = n > 1 ? 0.35 : 0.14, pair = n > 1 ? 0.75 : 0.52;
  let match = r < jack ? 3 : r < pair ? 2 : 1;
  const sym = pick(REEL_SYMBOLS), other = shuffle(REEL_SYMBOLS.filter((x) => x !== sym));
  let res = match === 3 ? [sym, sym, sym] : match === 2 ? shuffle([sym, sym, other[0]]) : [sym, other[0], other[1]];
  if (evo.length) { res = [sym, sym, WEAPONS[evo[0].id].evoIcon]; match = Math.max(match === 3 ? 2 : match, 2); } // the last reel lands on the evolution
  if (fu.length) { res = [WEAPONS[fu[0].a].evoIcon, sym, WEAPONS[fu[0].b].evoIcon]; match = 2; evo.push(fu[0]); } // two evolved weapons fuse
  $('luEyebrow').textContent = n > 1 ? '보스의 보물 상자' : '보물 상자';
  $('luTitle').textContent = '운명의 릴이 돈다';
  $('luCards').innerHTML = ''; $('luCards').classList.remove('sealing');
  $('slotMsg').textContent = '';
  $('luFoot').innerHTML = '<span class="sub">클릭하거나 Space를 누르면 바로 멈춘다</span>';
  const slot = $('slot'); slot.hidden = false; slot.className = 'slot';
  show('levelup');
  spinSlot(res, evo.length > 0, () => finishChest(n, match, evo.length > 0));
}
function spinSlot(res, evoReel, done) {
  const reels = [...document.querySelectorAll('#slot .reel')], t0 = performance.now();
  const stops = evoReel ? [700, 1150, 2100] : [700, 1150, 1650]; // an evolution keeps you waiting on the last reel
  const run = { stopped: [false, false, false], skip: false };
  G.slotRun = run;
  reels.forEach((rl) => { rl.className = 'reel spin'; });
  const tick = () => {
    const el = performance.now() - t0;
    let all = true;
    reels.forEach((rl, i) => {
      if (run.stopped[i]) return;
      if (el >= stops[i] || run.skip) {
        run.stopped[i] = true; rl.className = 'reel stop';
        rl.querySelector('img').src = ICON(res[i]);
        SND.reelStop();
      } else {
        all = false;
        rl.querySelector('img').src = ICON(REEL_SYMBOLS[Math.floor(el / 70 + i * 2) % REEL_SYMBOLS.length]);
      }
    });
    if (!all) { SND.tick(); setTimeout(tick, 70); return; }
    G.slotRun = null;
    setTimeout(done, 380);
  };
  tick();
}
function finishChest(n, match, evo) {
  const slot = $('slot'), mul = match === 3 ? 3 : match === 2 ? 2 : 1, extra = match === 3 ? 1 : 0;
  if (match === 3) {
    slot.classList.add('jackpot'); SND.jackpot();
    G.p.hp = G.p.maxhp;
    G.fx.push({ k: 'flash', t: 0, dur: 0.5, col: '255,215,120' });
    for (let i = 0; i < 10; i++) toss('gold', G.p.x, G.p.y - 10, randi(2, 4));
  } else if (match === 2) { slot.classList.add('pair'); SND.gold(); }
  $('slotMsg').textContent = evo && fuseReady().length ? '합체의 릴이 멈췄다' : evo ? '진화의 릴이 멈췄다' : match === 3 ? '대박! 같은 그림 셋 · 보상 하나 더, 엽전 3배, 체력 모두 회복' : match === 2 ? '같은 그림 둘 · 엽전 2배' : '그림은 엇갈렸지만 상자는 열렸다';
  const coins = Math.round(randi(10, 25) * n * G.S.greed * mul);
  G.gold += coins;
  if (n === 1 && !evo) { // pick from three of what you carry (twice on a jackpot)
    let picks = 1 + extra;
    const offer = () => {
      const owned = shuffle(upgradeOptions().filter((x) => !x.isNew && !G.banned.has(optKey(x)))).slice(0, 3);
      if (owned.length <= 1) { // nothing much to choose from: just take it
        if (owned[0]) applyOption(owned[0]);
        return autoChest(picks, coins);
      }
      $('luEyebrow').textContent = `보물 상자 · 엽전 ${coins}냥`;
      $('luTitle').textContent = picks > 1 ? '비급 둘을 고른다 (대박)' : '상자 속 비급 하나를 고른다';
      const box = $('luCards'); box.innerHTML = '';
      owned.forEach((o, i) => {
        const b = document.createElement('button'); b.className = 'card'; b.innerHTML = cardHTML(optionView(o));
        b.onclick = () => { applyOption(o); picks--; if (picks > 0) offer(); else closeModal(); };
        box.appendChild(b);
        if (i === 0) setTimeout(() => b.focus(), 30);
      });
      $('luFoot').innerHTML = '<span class="sub">숫자 키로도 고를 수 있다</span>';
    };
    offer();
    return;
  }
  autoChest(n + extra, coins);
}
function autoChest(count, coins) {
  const got = [];
  for (let i = 0; i < count; i++) {
    const evo = evoReady(), fu = fuseReady();
    let o;
    if (fu.length && i === 0) o = { type: 'fuse', id: FUSIONS.indexOf(fu[0]) };
    else if (evo.length && i === 0) o = { type: 'evo', id: evo[0].id };
    else {
      const owned = upgradeOptions().filter((x) => !x.isNew);
      o = owned.length ? pick(owned) : { type: 'gold' };
    }
    got.push(optionView(o));
    applyOption(o);
  }
  $('luEyebrow').textContent = '보물 상자';
  $('luTitle').textContent = got.some((g) => g.fuse) ? '두 무기가 하나로 합쳐졌다' : got.some((g) => g.evo) ? '무기가 진화했다' : '상자를 열었다';
  $('luCards').innerHTML = got.map((v) => `<div class="card">${cardHTML(v)}</div>`).join('') +
    `<div class="card"><img src="${ICON('gold')}" alt=""><div class="nm">엽전 ${coins}냥</div><div class="ds">상자 바닥에서 엽전을 찾았다.</div></div>`;
  $('luFoot').innerHTML = '';
  const b = document.createElement('button'); b.className = 'btn primary'; b.textContent = '받기';
  b.onclick = closeModal; $('luFoot').appendChild(b);
  setTimeout(() => b.focus(), 30);
}
function levelNova() {
  const p = G.p;
  burst(p.x, p.y - 20, 22, '#9fd4ff', 260, 3);
  for (let i = 0; i < 12; i++) G.fx.push({ k: 'mote', x: p.x + rand(-24, 24), y: p.y - rand(0, 30), t: 0, dur: rand(0.5, 1) });
  G.fx.push({ k: 'ring', x: p.x, y: p.y - 14, r: 150, t: 0, dur: 0.45, col: '140,200,255' });
  G.fx.push({ k: 'pillar', x: p.x, y: p.y, r: 38, t: 0, dur: 0.45 });
  for (const e of G.foes) { const dx = e.x - p.x, dy = e.y - p.y, d = Math.hypot(dx, dy) || 1; if (d < 150 && !e.boss) { e.kx += (dx / d) * 420; e.ky += (dy / d) * 420; } }
}
function openTree(back) {
  G.treeBack = back; mode = 'levelup'; G.treeSel = G.treeSel || null;
  show('tree'); drawTree(); treeInfo();
}
function closeTree() {
  if (G.treeBack === 'levelup' && G.pendingLv > 0) { show('levelup'); renderHand(); return; }
  mode = 'play'; show(null); last = performance.now();
}
const treeOpen = (id) => !G.tree.has(id) && TREE[id].links.some((l) => G.tree.has(l));
function treeLayout() {
  const cv = $('treeCv'), wrap = cv.parentElement, size = Math.min(wrap.clientWidth, 620), dpr = Math.min(2, window.devicePixelRatio || 1);
  if (cv.width !== Math.round(size * dpr)) { cv.width = cv.height = Math.round(size * dpr); cv.style.width = cv.style.height = size + 'px'; }
  return { size, dpr, u: size / 16.4, cx: size / 2, cy: size / 2 };
}
const nodePos = (n, L) => [L.cx + Math.cos(n.a) * n.r * L.u, L.cy + Math.sin(n.a) * n.r * L.u];
const nodeRad = (n, L) => L.u * (n.kind === 'core' ? 0.62 : n.kind === 'key' ? 0.72 : n.kind === 'notable' ? 0.55 : 0.36);
function drawTree() {
  if ($('tree').hidden || !G) return;
  const cv = $('treeCv'), L = treeLayout(), g = cv.getContext('2d'), t = performance.now() / 1000;
  g.setTransform(L.dpr, 0, 0, L.dpr, 0, 0); g.clearRect(0, 0, L.size, L.size);
  // spoke labels
  g.font = `700 ${Math.round(L.u * 0.5)}px "Gowun Batang", serif`; g.textAlign = 'center'; g.textBaseline = 'middle';
  TREE_BRANCHES.forEach((b, i) => { const a = -Math.PI / 2 + (i * Math.PI) / 3; g.fillStyle = b.col; g.fillText(b.name, L.cx + Math.cos(a) * 7.45 * L.u, L.cy + Math.sin(a) * 7.45 * L.u); });
  // edges
  for (const n of Object.values(TREE)) for (const l of n.links) {
    if (l < n.id) continue;
    const [x1, y1] = nodePos(n, L), [x2, y2] = nodePos(TREE[l], L), on = G.tree.has(n.id) && G.tree.has(l);
    g.strokeStyle = on ? '#ffcf7a' : 'rgba(233,215,168,0.18)'; g.lineWidth = on ? 3 : 1.5;
    g.beginPath(); g.moveTo(x1, y1); g.lineTo(x2, y2); g.stroke();
  }
  // nodes
  for (const n of Object.values(TREE)) {
    const [x, y] = nodePos(n, L), r = nodeRad(n, L), have = G.tree.has(n.id), open = treeOpen(n.id);
    const col = n.kind === 'core' ? '#ffcf7a' : n.hybrid ? '#c9c1d8' : TREE_BRANCHES[n.branch].col;
    if (have) { const gr = g.createRadialGradient(x, y, r * 0.3, x, y, r * 2); gr.addColorStop(0, 'rgba(255,207,122,0.45)'); gr.addColorStop(1, 'rgba(255,207,122,0)'); g.fillStyle = gr; g.beginPath(); g.arc(x, y, r * 2, 0, TAU); g.fill(); }
    g.beginPath();
    if (n.kind === 'key') { for (let k = 0; k < 6; k++) { const a = (k / 6) * TAU; g.lineTo(x + Math.cos(a) * r, y + Math.sin(a) * r); } g.closePath(); }
    else g.arc(x, y, r, 0, TAU);
    g.fillStyle = have ? '#2a2016' : '#0e0b12'; g.fill();
    g.lineWidth = n.kind === 'small' ? 2 : 3;
    g.strokeStyle = have ? '#ffcf7a' : open ? `rgba(255,255,255,${0.55 + 0.45 * Math.sin(t * 5)})` : 'rgba(233,215,168,0.3)'; g.stroke();
    if (n.kind !== 'small') { g.lineWidth = 1.5; g.strokeStyle = col; g.beginPath(); g.arc(x, y, r * 0.8, 0, TAU); g.stroke(); }
    const ic = n.kind === 'core' ? 'sparkles' : n.kind === 'small' ? PASSIVES[Object.keys(n.p)[0]].icon : TREE_BRANCHES[n.branch].icon;
    const im = icon(ic), s = r * 1.15;
    if (im.complete && im.naturalWidth) { g.globalAlpha = have ? 1 : open ? 0.85 : 0.35; g.drawImage(im, x - s / 2, y - s / 2, s, s); g.globalAlpha = 1; }
    if (G.treeSel === n.id) { g.strokeStyle = '#ffffff'; g.lineWidth = 2; g.beginPath(); g.arc(x, y, r + 5, 0, TAU); g.stroke(); }
  }
}
function treeInfo() {
  $('treePts').textContent = G.treePts;
  const n = G.treeSel && TREE[G.treeSel], take = $('treeTake');
  if (!n) { $('treeInfo').innerHTML = '가운데 <b>각성</b>에서 이어진 칸부터 눌러서 고른다. 바깥 끝의 큰 육각형은 판을 바꾸는 <b>핵심 능력</b>이다.'; take.disabled = true; return; }
  const kind = n.kind === 'key' ? '핵심 능력' : n.kind === 'notable' ? '주요 능력' : n.kind === 'core' ? '시작점' : '작은 능력';
  const state = G.tree.has(n.id) ? '이미 찍었다' : treeOpen(n.id) ? (G.treePts > 0 ? '찍을 수 있다' : '포인트가 없다 · 레벨업하면 생긴다') : '찍은 칸과 이어진 칸부터 찍을 수 있다';
  $('treeInfo').innerHTML = `<b>${n.name}</b> <span class="tk">${kind}</span><br>${n.kind === 'core' ? '모든 길이 여기서 시작된다' : nodeText(n)}<br><span class="ts">${state}</span>`;
  take.disabled = !(treeOpen(n.id) && G.treePts > 0);
}
function treeClick(ev) {
  const cv = $('treeCv'), rect = cv.getBoundingClientRect(), L = treeLayout(), mx = ev.clientX - rect.left, my = ev.clientY - rect.top;
  let best = null, bd = 1e9;
  for (const n of Object.values(TREE)) { const [x, y] = nodePos(n, L), d = Math.hypot(x - mx, y - my); if (d < bd && d < nodeRad(n, L) + 10) { bd = d; best = n.id; } }
  if (best && best === G.treeSel && treeOpen(best) && G.treePts > 0) { takeNode(); return; } // tap twice to take
  G.treeSel = best; drawTree(); treeInfo();
}
function takeNode() {
  const id = G.treeSel;
  if (!id || !treeOpen(id) || G.treePts <= 0) return;
  G.tree.add(id); G.treePts--; recalc();
  SND.level();
  if (TREE[id].kind !== 'small') toast(`<small>${TREE[id].kind === 'key' ? '핵심 능력' : '주요 능력'}</small>${TREE[id].name}`);
  drawTree(); treeInfo();
}
function closeModal() {
  if (G && G.slotRun) return; // let the reels finish first
  $('slot').hidden = true;
  mode = 'play'; show(null);
  if (G.pendingLv > 0) openLevelUp();
}

// ---------------------------------------------------------------- run flow
function startRun() {
  SND.init(); SND.music(true);
  newRun(save.hero);
  mode = 'play'; show(null);
  showBanner(`지하 1층 · ${G.stage.name}`, '9분에 수문장이 나타난다 · 쓰러뜨리고 더 깊이 내려가라');
  last = performance.now();
}
function endRun(won) {
  if (mode === 'result') return;
  mode = 'result';
  checkAch();
  const depth = G.floor, total = G.total;
  const coins = Math.floor((G.gold + G.kills * 0.05 + (depth - 1) * 90) * G.stage.gold);
  save.gold += coins;
  save.stats.bestFloor = Math.max(save.stats.bestFloor || 1, depth);
  const rec = { t: Math.floor(total), kills: G.kills, floor: depth };
  const bf = (save.best && save.best.floor) || 1;
  if (!save.best || depth > bf || (depth === bf && rec.t > save.best.t)) save.best = rec;
  persist();
  $('rEyebrow').textContent = `${G.stage.name} · 지하 ${depth}층`;
  $('rTitle').textContent = depth > 1 ? `지하 ${depth}층에서 쓰러졌다` : '어둠에 삼켜졌다';
  $('rSub').textContent = depth > 1 ? `${G.hero.name}이(가) ${fmtTime(total)} 동안 ${depth - 1}개 층의 수문장을 쓰러뜨리며 내려갔다.` : `${G.hero.name}이(가) ${fmtTime(total)} 동안 버티다 쓰러졌다.`;
  $('rStats').innerHTML = [['도달한 층', `지하 ${depth}층`], ['버틴 시간', fmtTime(total)], ['처치', fmt(G.kills)], ['레벨', G.lvl], ['얻은 엽전', fmt(coins)]]
    .map(([k, v]) => `<div class="stat"><span>${k}</span><b>${v}</b></div>`).join('');
  $('rDmg').innerHTML = buildTable(true);
  show('result');
}
function buildTable(withDmg) {
  const rows = G.weapons.map((w) => {
    const d = WEAPONS[w.id];
    return `<tr><td><img src="${ICON(w.evo ? d.evoIcon : d.icon)}" alt="">${w.evo ? d.evoName : d.name} <span style="color:var(--muted)">Lv.${w.lv}</span></td><td>${withDmg ? fmt(G.dmgBy[w.id] || 0) + ' 피해' : ''}</td></tr>`;
  });
  for (const f of G.fusions) rows.push(`<tr><td><img src="${fusionIcon(f)}" alt="">${f.name} <span style="color:var(--gold)">합체</span></td><td>${withDmg ? fmt(G.dmgBy['fuse_' + f.id] || 0) + ' 피해' : ''}</td></tr>`);
  if (G.pet) rows.push(`<tr><td><img src="${petIcon(G.pet.id)}" alt="">${PETS[G.pet.id].name} <span style="color:var(--muted)">Lv.${G.pet.lv}</span></td><td>${withDmg ? fmt(G.dmgBy.pet || 0) + ' 피해' : ''}</td></tr>`);
  for (const [id, lv] of Object.entries(G.passives)) {
    const d = PASSIVES[id];
    rows.push(`<tr><td><img src="${ICON(d.icon)}" alt="">${PASSIVE_UNIT[id][0]}</td><td>${nodeText({ p: { [id]: lv } })}</td></tr>`);
  }
  return rows.join('');
}
function pauseGame() {
  if (mode !== 'play') return;
  mode = 'pause';
  $('pauseBuild').innerHTML = buildTable(true);
  show('pause');
  setTimeout(() => $('resume').focus(), 30);
}

let bannerTimer = 0;
function showBanner(t, sub) {
  const b = $('banner');
  b.innerHTML = `${t}<small>${sub || ''}</small>`;
  b.classList.add('on');
  clearTimeout(bannerTimer);
  bannerTimer = setTimeout(() => b.classList.remove('on'), 2400);
}

// ---------------------------------------------------------------- effects
function smoke(x, y, n, r) {
  for (let i = 0; i < n && G.fx.length < 680; i++) G.fx.push({ k: 'smoke', x: x + rand(-r, r) * 0.6, y: y + rand(-r, r) * 0.3, r: r * rand(0.4, 0.8), t: 0, dur: rand(0.6, 1.1) });
}
function burst(x, y, n, col, sp, sz = 3) {
  for (let i = 0; i < n && G.fx.length < 700; i++) {
    const a = Math.random() * TAU, v = rand(0.3, 1) * sp;
    G.fx.push({ k: 'spark', x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - 40, t: 0, dur: rand(0.25, 0.55), col, sz });
  }
}
function updateShots(dt) {
  for (let i = G.shots.length - 1; i >= 0; i--) {
    const s = G.shots[i];
    s.t += dt;
    if (s.home && !s.home.dead) {
      const a = Math.atan2(s.home.y - 14 - s.y, s.home.x - s.x), cur = Math.atan2(s.vy, s.vx);
      let da = a - cur; while (da > Math.PI) da -= TAU; while (da < -Math.PI) da += TAU;
      const na = cur + clamp(da, -4 * dt, 4 * dt);
      s.vx = Math.cos(na) * s.spd; s.vy = Math.sin(na) * s.spd;
    }
    if (s.back) { // boomerang: decelerate, then return to the player
      const p = G.p, k = s.t < 0.55 ? 1 - s.t / 0.55 : 0;
      if (k > 0) { s.vx = Math.cos(s.a) * s.spd * k; s.vy = Math.sin(s.a) * s.spd * k; }
      else {
        const dx = p.x - s.x, dy = p.y - 16 - s.y, d = Math.hypot(dx, dy) || 1, sp = Math.min(600, (s.t - 0.55) * 900);
        s.vx = (dx / d) * sp; s.vy = (dy / d) * sp;
        if (d < 20 && s.t > 0.8) s.life = 0;
      }
      s.spin += dt * 18;
    }
    if (s.k === 'fly' && s.wait > 0) { // hover in a fan above the shoulders, then pick a foe and fly
      const P = G.p;
      s.wait -= dt;
      const hx = P.x + Math.sin(s.slot) * 54, hy = P.y - 44 - Math.cos(s.slot) * 22 + Math.sin(G.t * 8 + s.idx) * 2;
      s.x += (hx - s.x) * Math.min(1, dt * 14); s.y += (hy - s.y) * Math.min(1, dt * 14);
      if (s.wait <= 0) {
        const tgs = nearestFoes(s.x, s.y, 8, 620), tg = tgs[s.idx % Math.max(1, tgs.length)];
        s.a = tg ? Math.atan2(tg.y - 18 - s.y, tg.x - s.x) : -Math.PI / 2 + s.slot;
        s.spd = 760 * G.S.vel; s.vx = Math.cos(s.a) * s.spd; s.vy = Math.sin(s.a) * s.spd;
      }
      continue;
    }
    if (s.lob) { // a thrown gourd: arc to the target, burst into a cloud
      s.life -= dt; s.spin += dt * 12;
      const k = 1 - Math.max(0, s.life) / s.dur0;
      s.x = s.sx + (s.tx - s.sx) * k; s.y = s.sy + (s.ty - s.sy) * k - Math.sin(k * Math.PI) * 90;
      if (s.life <= 0) {
        const R = 56 * s.area;
        G.zones.push({ x: s.tx, y: s.ty + 6, r: R, t: 0, dur: s.zdur, dmg: s.dmg, tick: 0.35, acc: 0, wid: s.wid, col: s.evo ? '150,220,60' : '110,210,90', poison: true, slow: 0.35, seed: Math.random() * 10 });
        G.fx.push({ k: 'boom', x: s.tx, y: s.ty, r: R * 0.8, t: 0, dur: 0.3, col: '130,230,100' });
        burst(s.tx, s.ty, 10, '#bff59a', 160);
        SND.glass();
        G.shots[i] = G.shots[G.shots.length - 1]; G.shots.pop();
      }
      continue;
    }
    s.x += s.vx * dt; s.y += s.vy * dt;
    s.life -= dt;
    if (s.k === 'fly' || s.k === 'arrow') { s.trail.push(s.x, s.y); if (s.trail.length > 12) s.trail.splice(0, 2); }
    if (s.k === 'phoenix') {
      s.trailAcc += dt;
      if (s.trailAcc >= 0.06) {
        s.trailAcc = 0;
        G.zones.push({ x: s.x, y: s.y + 18, r: 24 * s.size, t: 0, dur: 1.2 * s.burn, dmg: s.dmg * 0.08, tick: 0.3, acc: 0, wid: s.wid, col: '255,120,40', fire: true });
      }
      if (G.fx.length < 650) G.fx.push({ k: 'feather', x: s.x + rand(-10, 10), y: s.y + rand(-8, 8), vx: -s.vx * 0.1 + rand(-30, 30), vy: -s.vy * 0.1 + rand(-30, 30), t: 0, dur: rand(0.4, 0.8), r: Math.random() * TAU });
    }
    if (s.k === 'orb') {
      s.emit += dt; s.spin = (s.spin || 0) + dt * 3;
      while (s.emit >= 0.08) {
        s.emit -= 0.08; s.ang += 0.55;
        for (let j = 0; j < s.arms; j++) shard(s, s.ang + j * Math.PI, 1);
      }
      if (s.life <= dt && !s.burst) {
        s.burst = true;
        const n = s.big ? 20 : 12;
        for (let j = 0; j < n; j++) shard(s, (j / n) * TAU, 1.4);
        G.fx.push({ k: 'boom', x: s.x, y: s.y, r: 50 * s.area, t: 0, dur: 0.3, col: '150,210,255' });
        SND.ice();
      }
    }
    if (s.k === 'fox' && Math.random() < 0.6) G.fx.push({ k: 'ember', x: s.x, y: s.y, t: 0, dur: 0.35, col: s.burn ? '255,110,200' : '255,150,60' });
    let spent = false;
    for (const e of nearFoes(s.x, s.y + 12, s.r + 30)) {
      if (e.dead) continue;
      const dx = e.x - s.x, dy = e.y - 14 - s.y, rr = s.r + e.r;
      if (dx * dx + dy * dy > rr * rr) continue;
      const last = s.hit.get(e);
      if (last !== undefined && (!s.rehit || s.t - last < s.rehit)) continue;
      s.hit.set(e, s.t);
      if (s.k === 'fox') { explodeFox(s); spent = true; break; }
      const sp = Math.hypot(s.vx, s.vy) || 1;
      hurt(e, s.dmg, s.wid, (s.vx / sp) * s.kb, (s.vy / sp) * s.kb, s.k === 'shard' || s.k === 'phoenix');
      if ((s.k === 'arrow' || s.k === 'fly') && G.fx.length < 620) burst(s.x, s.y, 4, s.k === 'arrow' ? '#c8ffd8' : '#dce8ff', 150, 2);
      if (s.slow) { e.slow = Math.max(e.slow, 0.8); e.slowAmt = 0.35; if (s.freeze && !e.boss && Math.random() < 0.08) e.frozen = 1; }
      if (--s.pierce <= 0) { spent = true; break; }
    }
    if (!spent && s.life <= 0 && s.k === 'fox') { explodeFox(s); spent = true; }
    if (spent || s.life <= 0) { G.shots[i] = G.shots[G.shots.length - 1]; G.shots.pop(); }
  }
  for (let i = G.ebul.length - 1; i >= 0; i--) {
    const b = G.ebul[i];
    b.x += b.vx * dt; b.y += b.vy * dt; b.life -= dt;
    const p = G.p;
    if (groundMask(b.x, b.y + 24) & 2) { b.life = 0; burst(b.x, b.y, 5, '#9ccf6a', 120, 2); }
    if (Math.hypot(p.x - b.x, p.y - 20 - b.y) < b.r + 10) { hurtPlayer(b.dmg); b.life = 0; }
    if (b.life <= 0) { G.ebul[i] = G.ebul[G.ebul.length - 1]; G.ebul.pop(); }
  }
  for (let i = G.zones.length - 1; i >= 0; i--) {
    const z = G.zones[i];
    z.t += dt; z.acc += dt;
    if (z.acc >= z.tick) {
      z.acc = 0;
      for (const e of nearFoes(z.x, z.y, z.r + 20)) {
        if (Math.hypot(e.x - z.x, e.y - z.y) < z.r + e.r) { hurt(e, z.dmg, z.wid, 0, 0, true); if (z.slow) { e.slow = Math.max(e.slow, 0.5); e.slowAmt = z.slow; } }
      }
    }
    if (z.fire && Math.random() < dt * 6 && G.fx.length < 650) G.fx.push({ k: 'ember', x: z.x + rand(-z.r, z.r) * 0.6, y: z.y - rand(0, 14), t: 0, dur: 0.5, col: '255,140,50' });
    if (z.poison && Math.random() < dt * 9 && G.fx.length < 650) G.fx.push({ k: 'bubble', x: z.x + rand(-z.r, z.r) * 0.7, y: z.y + rand(-z.r, z.r) * 0.4, t: 0, dur: 0.7 });
    if (z.t >= z.dur) { G.zones[i] = G.zones[G.zones.length - 1]; G.zones.pop(); }
  }
}
function shard(o, a, k) {
  if (G.shots.length > 600) return;
  shoot({ k: 'shard', x: o.x, y: o.y, a, spd: 300 * k, dmg: o.dmg, pierce: 1, life: 0.5, r: 5, wid: o.wid, kb: 20, slow: true, freeze: o.evo });
}
function explodeFox(s) {
  hitArea(s.x, s.y, s.blast, s.dmg, s.wid, 90);
  G.fx.push({ k: 'boom', x: s.x, y: s.y, r: s.blast, t: 0, dur: 0.3, col: s.burn ? '255,100,190' : '255,150,60' });
  burst(s.x, s.y, 10, s.burn ? '#ff8ad0' : '#ffc070', 200);
  smoke(s.x, s.y, 3, s.blast * 0.5);
  decal('scorch', s.x, s.y + 12, s.blast * 0.55, 2);
  if (s.burn) G.zones.push({ x: s.x, y: s.y + 12, r: s.blast * 0.8, t: 0, dur: 1.6 * G.S.dur, dmg: s.dmg * 0.15, tick: 0.3, acc: 0, wid: s.wid, col: '255,90,170' });
  SND.boom();
}
function updateFx(dt) {
  for (let i = G.fx.length - 1; i >= 0; i--) {
    const f = G.fx[i];
    f.t += dt;
    if (f.k === 'spark') { f.x += f.vx * dt; f.y += f.vy * dt; f.vy += 300 * dt; f.vx *= 0.96; }
    else if (f.k === 'snow') { f.y += 22 * dt; f.x += f.vx * dt; }
    else if (f.k === 'mote') f.y -= 70 * dt;
    else if (f.k === 'bubble') f.y -= 18 * dt;
    else if (f.k === 'ember') f.y -= 20 * dt;
    else if (f.k === 'feather') { f.x += f.vx * dt; f.y += f.vy * dt + 20 * dt; f.r += dt * 6; }
    else if (f.k === 'corpse') { f.x += f.vx * dt; f.y += f.vy * dt; f.vx *= 0.92; f.vy *= 0.92; f.vz -= 600 * dt; f.z = Math.max(0, f.z + f.vz * dt); f.rot += f.vr * dt * (f.z > 0 ? 1 : 0.2); }
    else if (f.k === 'soul') f.y -= 55 * dt;
    else if (f.k === 'reel') {
      if (!f.done && f.t < f.stopAt) SND.tick();
      if (!f.done && f.t >= f.stopAt) { // the reel lands: out pops the prize
        f.done = true;
        for (const [k, , v] of f.drops) toss(k, f.x, f.y + 40, v);
        G.fx.push({ k: 'ring', x: f.x, y: f.y, r: 26, t: 0, dur: 0.25, col: '255,215,120' });
        SND.reelStop();
      }
    }
    else if (f.k === 'smoke') { f.y -= 14 * dt; }
    if (f.k === 'shock' && !f.hitDone) {
      const p = G.p, rr = (f.t / f.dur) * f.R, d = Math.hypot(p.x - f.x, p.y - f.y);
      if (Math.abs(d - rr) < 22) { f.hitDone = true; hurtPlayer(f.dmg); }
    }
    if (f.t >= f.dur) { G.fx[i] = G.fx[G.fx.length - 1]; G.fx.pop(); }
  }
  if (G.edgeWarn) { G.edgeWarn.t += dt; if (G.edgeWarn.t >= G.edgeWarn.dur) G.edgeWarn = null; }
  for (let i = G.nums.length - 1; i >= 0; i--) {
    const n = G.nums[i]; n.t += dt; n.y -= (n.label ? 26 : 40) * dt; n.x += (n.vx || 0) * dt;
    if (n.t > (n.label ? 1.3 : 0.7)) { G.nums[i] = G.nums[G.nums.length - 1]; G.nums.pop(); }
  }
  for (let i = G.timers.length - 1; i >= 0; i--) {
    const tm = G.timers[i]; tm.t -= dt;
    if (tm.t <= 0) { G.timers.splice(i, 1); tm.fn(); }
  }
  G.shake = Math.max(0, G.shake - dt * 30);
  for (let i = G.decals.length - 1; i >= 0; i--) { const d = G.decals[i]; d.t += dt; if (d.t >= d.dur) G.decals.splice(i, 1); }
}

// ---------------------------------------------------------------- update
// ---------------------------------------------------------------- companions
const PET_MAX = 5;
const PETS = {
  fox: { name: '꼬마 여우', desc: ['요괴에게 달려들어 문다.', '무는 피해 +40%', '더 빨리 달리고 더 자주 문다', '물 때마다 여우불이 주위로 튄다', '두 번씩 물고 피해 +60%'] },
  bird: { name: '아기 불사조', desc: ['어깨 위를 날며 불덩이를 쏜다.', '불덩이 +1', '폭발 범위 +30%', '불덩이 +1, 피해 +40%', '불덩이가 더 빠르고 크게 터진다'] },
  haetae: { name: '아기 해치', desc: ['곁을 따라 걷다가 땅을 굴러 충격파로 요괴를 기절시킨다.', '충격파 범위 +15%', '더 자주 구른다', '충격파 피해 +60%', '충격파가 두 번 퍼진다'] },
};
const drawnCache = {};
function drawnImg(key, make) { // a code-drawn picture as an <img>, made once
  let im = drawnCache[key];
  if (!im) { im = new Image(); im.src = make(); drawnCache[key] = im; }
  return im;
}
const petIconCache = {};
function petIcon(id) {
  if (petIconCache[id]) return petIconCache[id];
  const c = document.createElement('canvas'); c.width = c.height = 64;
  const g = c.getContext('2d');
  const gr = g.createRadialGradient(32, 34, 2, 32, 34, 30); gr.addColorStop(0, 'rgba(255,230,160,0.35)'); gr.addColorStop(1, 'rgba(255,230,160,0)');
  g.fillStyle = gr; g.fillRect(0, 0, 64, 64);
  g.translate(30, id === 'bird' ? 68 : 50); g.scale(2, 2);
  drawPetBody(g, id, 0, 0, 1, 0.4, false);
  return (petIconCache[id] = c.toDataURL());
}
function drawPetBody(g, id, x, y, face, t, moving) {
  g.save(); g.translate(x, y); g.scale(face, 1);
  const run = moving ? Math.sin(t * 18) : 0;
  if (id === 'fox') {
    g.fillStyle = 'rgba(0,0,0,0.3)'; g.beginPath(); g.ellipse(0, 0, 11, 3.5, 0, 0, TAU); g.fill();
    g.save(); g.translate(-9, -9); g.rotate(-0.6 + Math.sin(t * 6) * 0.25); // bushy tail
    g.fillStyle = '#e07a26'; g.beginPath(); g.ellipse(-6, 0, 8, 4.5, 0, 0, TAU); g.fill();
    g.fillStyle = '#fff4e0'; g.beginPath(); g.ellipse(-12, 0, 3.5, 3, 0, 0, TAU); g.fill(); g.restore();
    g.fillStyle = '#5a3420'; for (const [lx, ph] of [[-6, 0], [-3, Math.PI], [4, Math.PI], [7, 0]]) g.fillRect(lx - 1, -5, 2.2, 5 + Math.sin(ph) * run * 1.5);
    g.fillStyle = '#ea8a32'; g.beginPath(); g.ellipse(0, -8 - Math.abs(run) * 0.8, 9, 5, 0, 0, TAU); g.fill();
    g.fillStyle = '#fff0d8'; g.beginPath(); g.ellipse(2, -6.5, 5, 2.5, 0, 0, TAU); g.fill();
    const hy = -13 - Math.abs(run) * 0.8;
    g.fillStyle = '#ea8a32'; g.beginPath(); g.arc(8, hy, 5, 0, TAU); g.fill();
    g.beginPath(); g.moveTo(11, hy - 1); g.lineTo(17, hy + 1.5); g.lineTo(11, hy + 3); g.fill();
    g.fillStyle = '#fff0d8'; g.beginPath(); g.moveTo(10, hy + 1); g.lineTo(16, hy + 2); g.lineTo(10, hy + 3.5); g.fill();
    g.fillStyle = '#c85a1a'; g.beginPath(); g.moveTo(4, hy - 3); g.lineTo(5, hy - 10); g.lineTo(8.5, hy - 4); g.fill(); g.beginPath(); g.moveTo(8, hy - 4); g.lineTo(10.5, hy - 10.5); g.lineTo(12, hy - 3); g.fill();
    g.fillStyle = '#1a1010'; g.fillRect(9, hy - 1.5, 1.6, 1.6); g.fillRect(16.4, hy + 0.8, 1.4, 1.4);
  } else if (id === 'bird') {
    const flap = Math.sin(t * 16);
    g.globalCompositeOperation = 'lighter';
    for (let i = 0; i < 3; i++) { const fx = -6 - i * 4, fy = -2 + Math.sin(t * 10 + i) * 1.5; g.fillStyle = `rgba(255,${150 - i * 30},40,${0.55 - i * 0.12})`; g.beginPath(); g.ellipse(fx, fy, 4 - i * 0.6, 2.2, 0, 0, TAU); g.fill(); }
    const gr = g.createRadialGradient(0, 0, 0, 0, 0, 14); gr.addColorStop(0, 'rgba(255,170,60,0.45)'); gr.addColorStop(1, 'rgba(255,90,20,0)');
    g.fillStyle = gr; g.beginPath(); g.arc(0, 0, 14, 0, TAU); g.fill();
    g.globalCompositeOperation = 'source-over';
    g.fillStyle = '#ff7a2a'; g.save(); g.rotate(-0.5 - flap * 0.6); g.beginPath(); g.ellipse(-2, -5, 3, 8, -0.3, 0, TAU); g.fill(); g.restore();
    g.fillStyle = '#e8401c'; g.beginPath(); g.ellipse(0, 0, 6, 4.5, 0, 0, TAU); g.fill();
    g.fillStyle = '#ffd25a'; g.beginPath(); g.ellipse(1, 1, 3.5, 2.2, 0, 0, TAU); g.fill();
    g.fillStyle = '#ff5a24'; g.beginPath(); g.arc(5, -3.5, 3.4, 0, TAU); g.fill();
    g.fillStyle = '#ffd040'; g.beginPath(); g.moveTo(7.5, -4); g.lineTo(11, -3); g.lineTo(7.5, -2); g.fill();
    g.fillStyle = '#ffe680'; g.beginPath(); g.moveTo(4, -6.5); g.lineTo(3, -10); g.lineTo(6, -6.8); g.fill();
    g.fillStyle = '#1a0808'; g.fillRect(5.5, -4.6, 1.3, 1.3);
    g.fillStyle = '#ff9a3a'; g.save(); g.rotate(0.4 + flap * 0.7); g.beginPath(); g.ellipse(-1, -6, 3, 8, 0.2, 0, TAU); g.fill(); g.restore();
  } else { // 해치: a stocky little lion-dog with a curly mane and one horn
    g.fillStyle = 'rgba(0,0,0,0.3)'; g.beginPath(); g.ellipse(0, 0, 13, 4, 0, 0, TAU); g.fill();
    g.fillStyle = '#3f6e6a'; for (const [lx, ph] of [[-8, 0], [-4, Math.PI], [5, Math.PI], [9, 0]]) g.fillRect(lx - 1.8, -6, 3.6, 6 + Math.sin(ph) * run * 1.5);
    g.fillStyle = '#2c4a6e'; g.beginPath(); g.arc(-12, -12, 3, 0, TAU); g.arc(-14, -15, 2.4, 0, TAU); g.fill();
    g.fillStyle = '#6fb0a8'; g.beginPath(); g.ellipse(0, -10 - Math.abs(run), 12, 7, 0, 0, TAU); g.fill();
    g.fillStyle = '#a8dcd0'; g.beginPath(); g.ellipse(1, -7, 7, 3, 0, 0, TAU); g.fill();
    const hy = -17 - Math.abs(run);
    g.fillStyle = '#2c4a6e'; for (let i = 0; i < 7; i++) { const a = -Math.PI * 0.95 + i * 0.42; g.beginPath(); g.arc(9 + Math.cos(a) * 6.5, hy + Math.sin(a) * 6.5, 2.8, 0, TAU); g.fill(); }
    g.fillStyle = '#7cc0b6'; g.beginPath(); g.arc(10, hy, 5.8, 0, TAU); g.fill();
    g.fillStyle = '#e8c860'; g.beginPath(); g.moveTo(9, hy - 5); g.lineTo(10.5, hy - 11); g.lineTo(12, hy - 5); g.fill();
    g.fillStyle = '#fff'; g.beginPath(); g.arc(12, hy - 1, 1.8, 0, TAU); g.fill(); g.fillStyle = '#1a1a1a'; g.fillRect(12.3, hy - 1.6, 1.2, 1.4);
    g.fillStyle = '#d8f0ea'; g.beginPath(); g.ellipse(14.5, hy + 2, 2.6, 1.8, 0, 0, TAU); g.fill();
    g.fillStyle = '#1a1a1a'; g.fillRect(16, hy + 1.2, 1.2, 1);
  }
  g.restore();
}
function drawPet(P) {
  if (!P) return;
  if (P.id === 'bird') { ctx.fillStyle = 'rgba(0,0,0,0.22)'; ctx.beginPath(); ctx.ellipse(P.x, P.y, 6, 2.2, 0, 0, TAU); ctx.fill(); }
  drawPetBody(ctx, P.id, P.x, P.y - (P.id === 'bird' ? 34 + Math.sin(G.t * 3) * 3 : P.z), P.face, G.t, P.moving);
  if (P.flash > 0) { ctx.globalCompositeOperation = 'lighter'; ctx.fillStyle = `rgba(255,240,200,${P.flash * 2})`; ctx.beginPath(); ctx.arc(P.x, P.y - 12, 14, 0, TAU); ctx.fill(); ctx.globalCompositeOperation = 'source-over'; }
}
function updatePet(dt) {
  const P = G.pet; if (!P) return;
  const p = G.p, m = G.S.might, L = P.lv;
  P.t += dt; P.cd -= dt; P.flash = Math.max(0, (P.flash || 0) - dt);
  if (Math.hypot(P.x - p.x, P.y - p.y) > 600) { P.x = p.x - 30; P.y = p.y + 6; P.tgt = null; }
  const follow = (ox, oy, sp) => {
    const tx = p.x + ox, ty = p.y + oy, dx = tx - P.x, dy = ty - P.y, d = Math.hypot(dx, dy);
    P.moving = d > 6;
    if (d > 4) { const v = Math.min(d * 4, sp); P.x += (dx / d) * v * dt; P.y += (dy / d) * v * dt; if (Math.abs(dx) > 2) P.face = dx < 0 ? -1 : 1; }
  };
  if (P.id === 'fox') {
    const range = 280, cd = Math.max(0.35, 0.9 - L * 0.09), dmg = (14 + 8 * L) * m * (L >= 2 ? 1.4 : 1) * (L >= 5 ? 1.6 : 1);
    if (!P.tgt || P.tgt.dead || Math.hypot(P.tgt.x - p.x, P.tgt.y - p.y) > range) P.tgt = nearestFoes(P.x, P.y, 1, range).find((e) => !e.d.prop) || null;
    if (P.tgt) {
      const e = P.tgt, dx = e.x - P.x, dy = e.y - P.y, d = Math.hypot(dx, dy) || 1, sp = 240 + L * 20;
      P.moving = d > e.r + 6; P.face = dx < 0 ? -1 : 1;
      if (P.moving) { P.x += (dx / d) * sp * dt; P.y += (dy / d) * sp * dt; }
      else if (P.cd <= 0) {
        P.cd = cd; P.flash = 0.15;
        const bites = L >= 5 ? 2 : 1;
        for (let i = 0; i < bites; i++) later(i * 0.12, () => { if (!e.dead) hurt(e, dmg, 'pet', (dx / d) * 120, (dy / d) * 120); });
        G.fx.push({ k: 'claw', x: e.x, y: e.y - 14, a: Math.atan2(dy, dx), s: 0.8, t: 0, dur: 0.16 });
        if (L >= 4) { burst(e.x, e.y - 12, 8, '#ff9a4a', 160, 2); hitArea(e.x, e.y - 12, 44, dmg * 0.5, 'pet', 60); }
      }
    } else follow(-26 * p.face, 8, G.S.speed * 1.3);
  } else if (P.id === 'bird') {
    follow(-18 * p.face, -4, G.S.speed * 1.6);
    if (P.cd <= 0) {
      const n = 1 + (L >= 2 ? 1 : 0) + (L >= 4 ? 1 : 0), tg = nearestFoes(P.x, P.y, n, 320).filter((e) => !e.d.prop);
      if (tg.length) {
        P.cd = Math.max(0.5, 1.25 - L * 0.07);
        tg.forEach((e, i) => later(i * 0.1, () => {
          const sx = P.x + 4 * P.face, sy = P.y - 38, a = Math.atan2(e.y - 16 - sy, e.x - sx), sp = L >= 5 ? 420 : 320;
          G.petShots.push({ x: sx, y: sy, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, life: 1.4, dmg: (16 + 7 * L) * m * (L >= 4 ? 1.4 : 1), R: 34 * G.S.area * (L >= 3 ? 1.3 : 1) * (L >= 5 ? 1.2 : 1) });
        }));
        P.face = tg[0].x < P.x ? -1 : 1;
      }
    }
  } else {
    const R = (85 + L * 12) * G.S.area * (L >= 2 ? 1.15 : 1), dmg = (24 + 12 * L) * m * (L >= 4 ? 1.6 : 1);
    if (P.z > 0 || P.vz) { // the roll-and-slam
      P.vz -= 900 * dt; P.z += P.vz * dt;
      if (P.z <= 0) {
        P.z = 0; P.vz = 0;
        const x = P.x, y = P.y;
        const wave = (r, k) => { G.fx.push({ k: 'ring', x, y: y - 6, r, t: 0, dur: 0.35, col: '140,230,210' }); hitArea(x, y - 6, r, dmg * k, 'pet', 200); for (const e of nearFoes(x, y, r + 20)) if (!e.boss && !e.d.prop) e.stun = Math.max(e.stun || 0, 0.7); };
        wave(R, 1); burst(x, y - 6, 14, '#bff0e6', 200, 3); G.shake = Math.max(G.shake, 4); SND.boom();
        if (L >= 5) later(0.3, () => wave(R * 1.5, 0.6));
      }
    } else {
      follow(30 * p.face, 14, G.S.speed * 1.15);
      if (P.cd <= 0 && nearFoes(P.x, P.y, R).some((e) => !e.d.prop)) { P.cd = Math.max(1.6, 4.2 - L * 0.45); P.vz = 260; P.z = 0.01; }
    }
  }
  for (let i = G.petShots.length - 1; i >= 0; i--) {
    const b = G.petShots[i];
    b.x += b.vx * dt; b.y += b.vy * dt; b.life -= dt;
    let hit = b.life <= 0;
    if (!hit) for (const e of nearFoes(b.x, b.y + 16, 22)) if (!e.dead && !e.d.prop) { hit = true; break; }
    if (hit) {
      hitArea(b.x, b.y + 12, b.R, b.dmg, 'pet', 120);
      G.fx.push({ k: 'boom', x: b.x, y: b.y, r: b.R, t: 0, dur: 0.25, col: '255,140,50' });
      if (G.fx.length < 400) burst(b.x, b.y, 3, '#ffb060', 160, 2);
      G.petShots[i] = G.petShots[G.petShots.length - 1]; G.petShots.pop();
    }
  }
}
function drawPetShots() {
  ctx.globalCompositeOperation = 'lighter';
  for (const b of G.petShots) {
    const gr = ctx.createRadialGradient(b.x, b.y, 0, b.x, b.y, 10);
    gr.addColorStop(0, '#fff2c0'); gr.addColorStop(0.4, 'rgba(255,140,40,0.9)'); gr.addColorStop(1, 'rgba(255,60,0,0)');
    ctx.fillStyle = gr; ctx.beginPath(); ctx.arc(b.x, b.y, 10, 0, TAU); ctx.fill();
    ctx.strokeStyle = 'rgba(255,120,40,0.4)'; ctx.lineWidth = 5; ctx.beginPath(); ctx.moveTo(b.x, b.y); ctx.lineTo(b.x - b.vx * 0.05, b.y - b.vy * 0.05); ctx.stroke();
  }
  ctx.globalCompositeOperation = 'source-over';
}
// ---------------------------------------------------------------- fusion: two evolved weapons become one more
const FUSIONS = [
  { id: 'thunder', a: 'sword', b: 'lightning', name: '뇌명검', desc: '번개를 두른 거대한 검기가 X자로 화면을 가른다. 검기·뇌전 피해 +25%.', cd: 2.6 },
  { id: 'solar', a: 'foxfire', b: 'meteor', name: '태양 낙하', desc: '작은 태양이 요괴가 가장 많은 곳에 떨어져 크게 폭발한다. 여우불·유성 피해 +25%.', cd: 4 },
  { id: 'blades', a: 'arrow', b: 'flysword', name: '만궁만검', desc: '하늘에서 검과 화살이 비처럼 쏟아진다. 신궁·비검 피해 +25%.', cd: 3 },
  { id: 'zero', a: 'frost', b: 'frozenorb', name: '절대영도', desc: '주위를 한순간에 얼려 붙잡고 얼음째 부순다. 서리 결계·빙결 구슬 피해 +25%.', cd: 6 },
];
function fuseReady() {
  return FUSIONS.filter((f) => !G.fusions.includes(f) && wget(f.a) && wget(f.a).evo && wget(f.b) && wget(f.b).evo);
}
const fusionIconCache = {};
function fusionIcon(f) {
  if (fusionIconCache[f.id]) return fusionIconCache[f.id];
  const c = document.createElement('canvas'); c.width = c.height = 64;
  const g = c.getContext('2d'), A = icon(WEAPONS[f.a].evoIcon), B = icon(WEAPONS[f.b].evoIcon);
  const gr = g.createRadialGradient(32, 32, 4, 32, 32, 32); gr.addColorStop(0, 'rgba(255,200,120,0.9)'); gr.addColorStop(1, 'rgba(255,90,40,0)');
  g.fillStyle = gr; g.fillRect(0, 0, 64, 64);
  try {
    g.save(); g.beginPath(); g.moveTo(0, 0); g.lineTo(64, 0); g.lineTo(0, 64); g.closePath(); g.clip(); g.drawImage(A, 4, 4, 56, 56); g.restore();
    g.save(); g.beginPath(); g.moveTo(64, 0); g.lineTo(64, 64); g.lineTo(0, 64); g.closePath(); g.clip(); g.drawImage(B, 4, 4, 56, 56); g.restore();
  } catch (e) { /* icons not loaded yet */ }
  g.strokeStyle = '#fff0c0'; g.lineWidth = 3; g.beginPath(); g.moveTo(60, 4); g.lineTo(4, 60); g.stroke();
  g.strokeStyle = '#ffcf7a'; g.lineWidth = 2; g.strokeRect(2, 2, 60, 60);
  const url = c.toDataURL();
  if (A.complete && B.complete) fusionIconCache[f.id] = url;
  return url;
}
function applyFusion(f) {
  if (G.fusions.includes(f)) return;
  G.fusions.push(f); f.t = 0.5;
  const P = G.p;
  showBanner(f.name, `${WEAPONS[f.a].evoName} + ${WEAPONS[f.b].evoName} · 합체`);
  hitstop(0.5); G.zpunch = 0.22; G.shake = 12;
  G.fx.push({ k: 'flash', t: 0, dur: 0.6, col: '255,190,120' });
  G.fx.push({ k: 'pillar', x: P.x, y: P.y, r: 90, t: 0, dur: 1 });
  [0, 0.1, 0.2, 0.3].forEach((d, i) => later(d, () => G.fx.push({ k: 'ring', x: G.p.x, y: G.p.y - 14, r: 120 + i * 100, t: 0, dur: 0.6, col: i % 2 ? '255,150,80' : '255,230,160' })));
  burst(P.x, P.y - 20, 50, '#ffb070', 380, 3);
  SND.evolve();
}
const fusionBoost = (id) => { for (const f of G.fusions) if (f.a === id || f.b === id) return 1.25; return 1; };
function updateFusions(dt) {
  const p = G.p, m = G.S.might;
  for (const f of G.fusions) {
    f.t -= dt;
    if (f.t > 0) continue;
    f.t = f.cd * G.S.cd / 0.88;
    const wid = 'fuse_' + f.id;
    if (f.id === 'thunder') {
      const a0 = Math.random() * Math.PI, L = 320 * G.S.area;
      for (const a of [a0 + Math.PI / 4, a0 - Math.PI / 4]) {
        G.ffx.push({ k: 'xslash', x: p.x, y: p.y - 16, a, L, t: 0, dur: 0.4 });
        const ux = Math.cos(a), uy = Math.sin(a);
        for (const e of G.foes) {
          if (e.d.prop || e.dead) continue;
          const dx = e.x - p.x, dy = e.y - 16 - p.y, along = dx * ux + dy * uy, off = Math.abs(dx * uy - dy * ux);
          if (Math.abs(along) < L && off < 34 + e.r) hurt(e, 70 * m, wid, ux * Math.sign(along) * 200, uy * Math.sign(along) * 200, true);
        }
      }
      G.shake = Math.max(G.shake, 7); hitstop(0.05); SND.zap();
    } else if (f.id === 'solar') {
      const cands = G.foes.filter((e) => !e.d.prop && Math.hypot(e.x - p.x, e.y - p.y) < 420);
      if (!cands.length) { f.t = 0.5; continue; }
      let best = cands[0], bn = -1;
      for (let i = 0; i < 8; i++) { const e = pick(cands), n = nearFoes(e.x, e.y, 120).length; if (n > bn) { bn = n; best = e; } }
      const x = best.x, y = best.y, R = 150 * G.S.area;
      G.ffx.push({ k: 'sun', x, y, R, t: 0, dur: 0.55 });
      later(0.5, () => {
        hitArea(x, y - 10, R, 140 * m, wid, 320);
        G.fx.push({ k: 'boom', x, y: y - 10, r: R, t: 0, dur: 0.45, col: '255,170,60' });
        G.fx.push({ k: 'ring', x, y: y - 10, r: R * 1.2, t: 0, dur: 0.45, col: '255,220,140' });
        burst(x, y - 10, 16, '#ffcf70', 340, 3);
        G.shake = Math.max(G.shake, 12); G.zpunch = 0.08; SND.boom();
      });
    } else if (f.id === 'blades') {
      const n = 22;
      for (let i = 0; i < n; i++) {
        const a = Math.random() * TAU, r = rand(60, 280) * G.S.area, x = p.x + Math.cos(a) * r, y = p.y + Math.sin(a) * r * 0.8, d = i * 0.035;
        G.ffx.push({ k: 'blade', x, y, t: -d, dur: 0.32, sword: i % 2 === 0 });
        later(d + 0.22, () => { hitArea(x, y - 8, 30, 40 * m, wid, 90); if (i % 3 === 0) burst(x, y - 6, 3, '#e8f0ff', 140, 2); });
      }
      later(0.3, () => SND.zap());
    } else if (f.id === 'zero') {
      const R = 240 * G.S.area;
      G.ffx.push({ k: 'zero', x: p.x, y: p.y, R, t: 0, dur: 0.7 });
      for (const e of G.foes) if (!e.d.prop && Math.hypot(e.x - p.x, (e.y - p.y) / 0.8) < R) { e.frozen = Math.max(e.frozen || 0, e.boss ? 0.8 : 2.4); e.atk = null; e.cast = null; }
      later(0.35, () => { hitArea(p.x, p.y - 10, R, 60 * m, wid, 60); SND.freeze(); });
      G.fx.push({ k: 'flash', t: 0, dur: 0.3, col: '170,225,255' });
      G.shake = Math.max(G.shake, 6);
    }
  }
  for (let i = G.ffx.length - 1; i >= 0; i--) { const e = G.ffx[i]; e.t += dt; if (e.t >= e.dur) { G.ffx[i] = G.ffx[G.ffx.length - 1]; G.ffx.pop(); } }
}
function drawFusionFx() {
  for (const f of G.ffx) {
    if (f.t < 0) continue;
    const k = f.t / f.dur;
    if (f.k === 'xslash') { // a huge blade of light with lightning crawling along it
      const ux = Math.cos(f.a), uy = Math.sin(f.a), L = f.L * Math.min(1, k * 4), a = 1 - k;
      ctx.globalCompositeOperation = 'lighter';
      ctx.strokeStyle = `rgba(140,200,255,${0.5 * a})`; ctx.lineWidth = 22 * (1 - k * 0.6); ctx.lineCap = 'round';
      ctx.beginPath(); ctx.moveTo(f.x - ux * L, f.y - uy * L); ctx.lineTo(f.x + ux * L, f.y + uy * L); ctx.stroke();
      ctx.strokeStyle = `rgba(255,255,255,${0.9 * a})`; ctx.lineWidth = 8 * (1 - k * 0.5);
      ctx.beginPath(); ctx.moveTo(f.x - ux * L, f.y - uy * L); ctx.lineTo(f.x + ux * L, f.y + uy * L); ctx.stroke();
      ctx.strokeStyle = `rgba(200,230,255,${a})`; ctx.lineWidth = 2;
      for (const side of [-1, 1]) {
        ctx.beginPath();
        for (let s = 0; s <= 16; s++) { const t = -1 + s / 8, px = f.x + ux * L * t + uy * side * rand(4, 22), py = f.y + uy * L * t - ux * side * rand(4, 22); if (s) ctx.lineTo(px, py); else ctx.moveTo(px, py); }
        ctx.stroke();
      }
      ctx.globalCompositeOperation = 'source-over';
    } else if (f.k === 'sun') { // a little sun dropping out of the sky with a burning tail
      const h = 320 * (1 - Math.min(1, k / 0.9)), x = f.x - h * 0.4, y = f.y - 10 - h;
      ctx.strokeStyle = `rgba(255,80,40,${0.35 + 0.3 * k})`; ctx.lineWidth = 2;
      ctx.beginPath(); ctx.ellipse(f.x, f.y, f.R, f.R * 0.6, 0, 0, TAU); ctx.stroke();
      ctx.fillStyle = `rgba(255,90,40,${0.15 * k})`; ctx.fill();
      ctx.globalCompositeOperation = 'lighter';
      const tail = ctx.createLinearGradient(x, y, x - 80 * 0.4 - 40, y - 120);
      tail.addColorStop(0, 'rgba(255,200,100,0.8)'); tail.addColorStop(1, 'rgba(255,90,30,0)');
      ctx.strokeStyle = tail; ctx.lineWidth = 26; ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x - 48, y - 120); ctx.stroke();
      const gr = ctx.createRadialGradient(x, y, 0, x, y, 40);
      gr.addColorStop(0, '#fffbe0'); gr.addColorStop(0.35, 'rgba(255,200,80,0.95)'); gr.addColorStop(1, 'rgba(255,80,20,0)');
      ctx.fillStyle = gr; ctx.beginPath(); ctx.arc(x, y, 40, 0, TAU); ctx.fill();
      ctx.globalCompositeOperation = 'source-over';
    } else if (f.k === 'blade') { // a sword or an arrow dropping point-first
      const fall = Math.min(1, k / 0.7), top = f.y - 8 - 220 * (1 - fall);
      ctx.globalCompositeOperation = 'lighter';
      ctx.strokeStyle = `rgba(200,220,255,${0.3 * fall})`; ctx.lineWidth = 6; ctx.beginPath(); ctx.moveTo(f.x, top - 70); ctx.lineTo(f.x, top); ctx.stroke();
      ctx.globalCompositeOperation = 'source-over';
      ctx.save(); ctx.translate(f.x, top);
      if (f.sword) {
        ctx.fillStyle = '#e8eef8'; ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(-3, -6); ctx.lineTo(-3, -28); ctx.lineTo(3, -28); ctx.lineTo(3, -6); ctx.closePath(); ctx.fill();
        ctx.fillStyle = '#c8a040'; ctx.fillRect(-7, -31, 14, 3); ctx.fillStyle = '#5a3a20'; ctx.fillRect(-1.5, -40, 3, 9);
      } else {
        ctx.strokeStyle = '#d8c090'; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(0, -4); ctx.lineTo(0, -30); ctx.stroke();
        ctx.fillStyle = '#e8eef8'; ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(-3.5, -7); ctx.lineTo(3.5, -7); ctx.fill();
        ctx.fillStyle = '#e04a3a'; ctx.beginPath(); ctx.moveTo(0, -24); ctx.lineTo(-4, -32); ctx.lineTo(0, -29); ctx.lineTo(4, -32); ctx.fill();
      }
      ctx.restore();
      if (k > 0.7) { ctx.strokeStyle = `rgba(230,240,255,${(1 - k) * 3})`; ctx.lineWidth = 2; ctx.beginPath(); ctx.ellipse(f.x, f.y, 26 * k, 26 * k * 0.5, 0, 0, TAU); ctx.stroke(); }
    } else if (f.k === 'zero') { // the cold spreads in a ring and leaves ice crystals standing
      const r = f.R * Math.min(1, k * 2.2), a = 1 - k;
      ctx.globalCompositeOperation = 'lighter';
      const gr = ctx.createRadialGradient(f.x, f.y, r * 0.6, f.x, f.y, r);
      gr.addColorStop(0, 'rgba(150,210,255,0)'); gr.addColorStop(1, `rgba(190,235,255,${0.55 * a})`);
      ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(f.x, f.y, r, r * 0.8, 0, 0, TAU); ctx.fill();
      ctx.globalCompositeOperation = 'source-over';
      ctx.fillStyle = `rgba(225,245,255,${0.85 * a})`;
      for (let i = 0; i < 16; i++) {
        const an = (i / 16) * TAU, cx = f.x + Math.cos(an) * r * 0.85, cy = f.y + Math.sin(an) * r * 0.68, h = 10 + (i % 3) * 6;
        ctx.beginPath(); ctx.moveTo(cx - 4, cy); ctx.lineTo(cx, cy - h); ctx.lineTo(cx + 4, cy); ctx.closePath(); ctx.fill();
      }
    }
  }
}
// ---------------------------------------------------------------- shrines, trials, the barrier and the rift
const BLESSINGS = [
  { name: '패도의 축복', icon: 'sword', bless: '공격력 +30%', curse: '받는 피해 +25%', mods: { dmgMul: 1.3, takenMul: 1.25 } },
  { name: '질풍의 축복', icon: 'sprint', bless: '이동 속도 +20% · 재사용 -10%', curse: '최대 체력 -20%', mods: { speedMul: 1.2, cdMul: 0.9, hpMul: 0.8 } },
  { name: '현자의 축복', icon: 'spellbook', bless: '경험치 +40%', curse: '요괴 수 +25%', mods: { xpMul: 1.4, horde: 1.25 } },
  { name: '황금의 축복', icon: 'gold', bless: '엽전 +60%', curse: '요괴 체력 +20%', mods: { greedMul: 1.6, foeHp: 1.2 } },
  { name: '만상의 축복', icon: 'aura', bless: '범위 +25%', curse: '공격력 -10%', mods: { areaMul: 1.25, dmgMul: 0.9 } },
  { name: '철벽의 축복', icon: 'scroll-armor', bless: '받는 피해 -25%', curse: '이동 속도 -12%', mods: { takenMul: 0.75, speedMul: 0.88 } },
  { name: '흡혼의 축복', icon: 'hourglass', bless: '재사용 -18%', curse: '요괴 체력 +25%', mods: { cdMul: 0.82, foeHp: 1.25 } },
];
const SHRINE = {
  bless: { name: '축복의 신당', hint: '축복과 저주를 함께 받는다', col: '255,215,130' },
  trial: { name: '시련의 제단', hint: '결계 안에서 20초를 버티면 보물', col: '255,90,70' },
  offer: { name: '서낭당', hint: '엽전을 바치면 회복과 선물', col: '150,230,170' },
};
const offerCost = () => 40 + G.floor * 30;
function updateWorld(dt) {
  const p = G.p;
  // a shrine turns up now and then, somewhere off to the side
  if (!G.room && !G.arena && !G.portal) {
    G.shrineT -= dt;
    if (G.shrineT <= 0 && G.shrines.length < 2) {
      G.shrineT = rand(60, 85);
      const a = Math.random() * TAU, d = rand(360, 520), r = Math.random();
      const sh = { kind: r < 0.4 ? 'bless' : r < 0.7 ? 'trial' : 'offer', x: p.x + Math.cos(a) * d, y: p.y + Math.sin(a) * d, hold: 0, t: 0, life: 100, used: false, cool: 0 };
      terrainHit(sh, 40); G.shrines.push(sh);
      toast(`<small>${SHRINE[sh.kind].name}</small>${SHRINE[sh.kind].hint} · 화면 가장자리 표시를 따라가라`);
    }
  }
  for (let i = G.shrines.length - 1; i >= 0; i--) {
    const sh = G.shrines[i]; sh.t += dt; sh.cool = Math.max(0, sh.cool - dt);
    if (G.room) continue;
    const near = Math.hypot(p.x - sh.x, (p.y - sh.y) / 0.7) < 46;
    if (!sh.used && near && !sh.cool && !G.trial) {
      sh.hold += dt;
      if (sh.hold >= 1.1) { sh.hold = 0; useShrine(sh); }
    } else sh.hold = Math.max(0, sh.hold - dt * 2);
    if ((sh.used && sh.t > sh.goneAt) || (!sh.used && sh.t > sh.life && !near)) { G.shrines[i] = G.shrines[G.shrines.length - 1]; G.shrines.pop(); }
  }
  // the trial: hold out inside the ring while the horde pours in from its edge
  if (G.trial) {
    const T = G.trial; T.t -= dt; T.waveT -= dt;
    if (T.waveT <= 0) {
      T.waveT = 2.4;
      const n = 8 + G.floor * 2, pool = wavePool();
      for (let i = 0; i < n; i++) { const a = (i / n) * TAU + Math.random(); spawnFoe(swapFoe(pick(pool)), T.x + Math.cos(a) * (T.R + 40), T.y + Math.sin(a) * (T.R + 40) * 0.7); }
    }
    if (T.t <= 0) {
      G.trial = null;
      G.gems.push(pickup('chest', T.x, T.y, 2));
      showBanner('시련 통과', '제단 위에 보물 상자가 내려앉았다'); SND.jackpot();
      G.fx.push({ k: 'ring', x: T.x, y: T.y, r: T.R, t: 0, dur: 0.6, col: '255,215,130' });
    }
  }
  // the barrier around the warden closes in
  if (G.arena) { const A = G.arena; A.t += dt; A.R = Math.max(250, 560 - A.t * 7); }
  // a hidden rift opens once a floor
  if (!G.rift && !G.room && !G.arena && !G.portal && G.t >= G.riftT) {
    G.riftT = 1e9;
    const a = Math.random() * TAU, d = rand(300, 440);
    G.rift = { x: p.x + Math.cos(a) * d, y: p.y + Math.sin(a) * d, t: 0, life: 45, hold: 0 };
    terrainHit(G.rift, 30);
    showBanner('숨겨진 균열', '어딘가에 금빛 틈이 벌어졌다 · 45초 안에 들어가라'); SND.chest();
  }
  if (G.rift && !G.room && !G.arena) {
    const R = G.rift; R.t += dt;
    if (Math.hypot(p.x - R.x, (p.y - R.y) / 0.7) < 34) { R.hold += dt; if (R.hold >= 0.8) enterRoom(); }
    else R.hold = Math.max(0, R.hold - dt * 2);
    if (G.rift && R.t > R.life) { burst(R.x, R.y - 30, 14, '#ffe6a0', 160, 2); G.rift = null; }
  }
  if (G.room) updateRoom(dt);
}
function useShrine(sh) {
  const p = G.p;
  if (sh.kind === 'offer') {
    const cost = offerCost();
    if (G.gold < cost) { sh.cool = 3; toast(`<small>서낭당</small>엽전이 모자란다 · ${cost}냥 필요 (지금 ${Math.floor(G.gold)}냥)`); SND.glass(); return; }
    G.gold -= cost; sh.used = true; sh.goneAt = sh.t + 2.5;
    p.hp = Math.min(p.maxhp, p.hp + p.maxhp * 0.5); G.treePts++;
    for (let i = 0; i < 2; i++) { const [k, , v] = rollItem(); toss(k, sh.x, sh.y - 10, v); }
    G.nums.push({ x: p.x, y: p.y - 50, v: '+' + Math.round(p.maxhp * 0.5), t: 0, heal: true });
    burst(sh.x, sh.y - 30, 26, '#a8ffc0', 220, 3); SND.chest(); show(null);
    showBanner('서낭신이 응답했다', `엽전 ${cost}냥 · 체력 회복 · 트리 포인트 +1 · 선물 둘`);
  } else if (sh.kind === 'trial') {
    sh.used = true; sh.goneAt = sh.t + 22;
    G.trial = { x: sh.x, y: sh.y, R: 170, t: 20, waveT: 0.6, sh };
    showBanner('시련의 제단', '붉은 결계 밖으로 나가면 실패한다 · 20초를 버텨라'); SND.horn();
  } else openBlessing(sh);
}
function failTrial() {
  const T = G.trial; G.trial = null;
  if (T.sh) T.sh.goneAt = T.sh.t + 1;
  showBanner('시련 실패', '결계를 벗어났다'); SND.glass();
  G.fx.push({ k: 'ring', x: T.x, y: T.y, r: T.R, t: 0, dur: 0.5, col: '120,120,120' });
}
function openBlessing(sh) {
  mode = 'levelup'; G.shrineOpen = true; SND.level();
  $('slot').hidden = true;
  $('luEyebrow').textContent = '축복의 신당';
  $('luTitle').textContent = '축복 하나를 받는다 · 저주도 함께 온다';
  const box = $('luCards'); box.innerHTML = ''; box.classList.remove('sealing');
  const offers = shuffle(BLESSINGS.filter((b) => !G.blessings.includes(b))).slice(0, 3);
  const done = () => { G.shrineOpen = false; closeModal(); };
  offers.forEach((b, i) => {
    const el = document.createElement('button'); el.className = 'card';
    el.innerHTML = `<img src="${ICON(b.icon)}" alt=""><div class="nm">${b.name}</div><div class="ds"><span style="color:#8fe0a0">${b.bless}</span><br><span style="color:#ff8a7a">저주 · ${b.curse}</span></div>`;
    el.onclick = () => {
      G.blessings.push(b); recalc(); sh.used = true; sh.goneAt = sh.t + 2;
      burst(sh.x, sh.y - 30, 26, '#ffe08a', 220, 3); SND.jackpot();
      done(); showBanner(b.name, `${b.bless} · 저주 ${b.curse}`);
    };
    box.appendChild(el);
    if (i === 0) setTimeout(() => el.focus(), 30);
  });
  const foot = $('luFoot'); foot.innerHTML = '';
  const skip = document.createElement('button'); skip.className = 'btn ghost'; skip.textContent = '그냥 지나친다';
  skip.onclick = () => { sh.cool = 6; done(); };
  foot.appendChild(skip);
  show('levelup');
}
function clampArena(o, r) {
  const A = G.arena, dx = o.x - A.x, dy = o.y - A.y, d = Math.hypot(dx, dy), lim = A.R - r;
  if (d > lim) { o.x = A.x + (dx / d) * lim; o.y = A.y + (dy / d) * lim; }
}
// ---- the bonus room behind the rift
const ROOM_GROUND = { base: '#2a2216', blob: ['rgba(90,70,30,0.35)', 'rgba(20,14,6,0.35)'], grass: ['rgba(200,170,90,0.35)', 'rgba(150,120,60,0.35)'], dots: ['rgba(255,220,120,0.8)', 'rgba(255,250,210,0.6)'] };
const ROOMS = {
  treasure: { name: '보물 동굴', sub: '옹기와 석등을 모조리 깨라', t: 25 },
  hunt: { name: '정예 사냥터', sub: '정예 요괴를 사냥해 상자를 챙겨라', t: 30 },
  goldrain: { name: '엽전 비', sub: '하늘에서 엽전이 쏟아진다', t: 20 },
};
function enterRoom() {
  const p = G.p, kind = pick(Object.keys(ROOMS)), R = ROOMS[kind];
  G.room = { kind, t: R.t, rainT: 0, back: { x: p.x, y: p.y, foes: G.foes, ebul: G.ebul, hazards: G.hazards, gems: G.gems, zones: G.zones, decals: G.decals } };
  G.foes = []; G.ebul = []; G.hazards = []; G.gems = []; G.zones = []; G.decals = [];
  G.rift = null;
  p.x = 60000 + G.floor * 3000; p.y = 60000; G.cam.x = p.x; G.cam.y = p.y; p.inv = 1;
  buildGround({ ground: ROOM_GROUND });
  G.fx = G.fx.filter((f) => f.k === 'flash');
  G.fx.push({ k: 'flash', t: 0, dur: 0.5, col: '255,235,180' });
  if (kind === 'treasure') {
    for (let i = 0; i < 14; i++) { const a = (i / 14) * TAU, r = rand(90, 240); spawnFoe(i % 4 ? 'jar' : 'lantern', p.x + Math.cos(a) * r, p.y + Math.sin(a) * r * 0.8); }
    for (let i = 0; i < 2; i++) G.gems.push(pickup('chest', p.x + (i ? 120 : -120), p.y - 90, 1));
  } else if (kind === 'hunt') {
    const pool = wavePool();
    for (let i = 0; i < 4; i++) { const a = (i / 4) * TAU + 0.4; spawnFoe(swapFoe(pick(pool)), p.x + Math.cos(a) * 240, p.y + Math.sin(a) * 180, { elite: true }); }
    for (let i = 0; i < 16; i++) { const a = Math.random() * TAU; spawnFoe(swapFoe(pick(pool)), p.x + Math.cos(a) * 300, p.y + Math.sin(a) * 220); }
  }
  showBanner(`균열 · ${R.name}`, `${R.sub} · ${R.t}초`); SND.jackpot();
}
function updateRoom(dt) {
  const Rm = G.room, p = G.p;
  Rm.t -= dt;
  if (Rm.kind === 'goldrain') {
    Rm.rainT -= dt;
    while (Rm.rainT <= 0) {
      Rm.rainT += 0.07;
      const g = pickup(Math.random() < 0.06 ? 'goldbag' : 'gold', p.x + rand(-260, 260), p.y + rand(-200, 200), 0);
      g.v = g.kind === 'goldbag' ? 20 : randi(2, 5); g.z = rand(160, 260); g.vz = -60; G.gems.push(g);
    }
  }
  if (Rm.t <= 0) leaveRoom();
}
function leaveRoom() {
  const Rm = G.room, b = Rm.back, p = G.p;
  for (const g of G.gems) { // leftovers are swept up on the way out
    if (g.kind === 'xp') gainXp(g.v);
    else if (g.kind === 'gold' || g.kind === 'goldbag') G.gold += g.v * G.S.greed;
    else if (g.kind === 'chest') b.gems.push(pickup('chest', b.x + rand(-40, 40), b.y + 50, g.v));
  }
  G.room = null;
  G.foes = b.foes; G.ebul = b.ebul; G.hazards = b.hazards; G.gems = b.gems; G.zones = b.zones; G.decals = b.decals;
  p.x = b.x; p.y = b.y; G.cam.x = p.x; G.cam.y = p.y; p.inv = 1.5;
  buildGround(G.stage);
  G.fx = G.fx.filter((f) => f.k === 'flash');
  G.fx.push({ k: 'flash', t: 0, dur: 0.5, col: '255,235,180' });
  burst(p.x, p.y - 16, 24, '#ffe6a0', 240, 3);
  showBanner('균열이 닫혔다', '원래 자리로 돌아왔다');
}
// ---- drawing
function drawTerrainGround(list) {
  const st = G.stage.id;
  for (const a of list) {
    if (a.kind === 'swamp') {
      const c = st === 'grave' ? ['60,48,76', '130,110,150'] : st === 'void' ? ['40,16,70', '150,90,230'] : ['46,62,42', '100,120,74'];
      ctx.fillStyle = `rgba(${c[1]},0.35)`; ctx.beginPath(); ctx.ellipse(a.x, a.y, a.rx + 6, a.ry + 5, 0, 0, TAU); ctx.fill();
      ctx.fillStyle = `rgba(${c[0]},0.9)`; ctx.beginPath(); ctx.ellipse(a.x, a.y, a.rx, a.ry, 0, 0, TAU); ctx.fill();
      ctx.strokeStyle = `rgba(${c[1]},0.4)`; ctx.lineWidth = 1.5;
      for (let i = 0; i < 3; i++) { // slow ripples
        const k = ((G.t * 0.35 + i / 3 + a.seed) % 1), rx = a.rx * 0.2 + a.rx * 0.5 * k;
        ctx.globalAlpha = 1 - k; ctx.beginPath(); ctx.ellipse(a.x + Math.cos(a.seed + i * 2) * a.rx * 0.3, a.y + Math.sin(a.seed + i * 2) * a.ry * 0.3, rx * 0.4, rx * 0.2, 0, 0, TAU); ctx.stroke();
      }
      ctx.globalAlpha = 1;
      ctx.fillStyle = st === 'void' ? 'rgba(200,140,255,0.5)' : 'rgba(110,150,80,0.85)';
      for (let i = 0; i < 4; i++) { const an = a.seed * 3 + i * 1.7, r = 0.55 + 0.3 * hash(i, a.seed, 3); ctx.beginPath(); ctx.ellipse(a.x + Math.cos(an) * a.rx * r, a.y + Math.sin(an) * a.ry * r, 6, 3.5, 0, 0.3, TAU - 0.3); ctx.lineTo(a.x + Math.cos(an) * a.rx * r, a.y + Math.sin(an) * a.ry * r); ctx.fill(); }
      const bub = (G.t * 1.3 + a.seed) % 1;
      ctx.strokeStyle = `rgba(${c[1]},${0.7 * (1 - bub)})`; ctx.beginPath(); ctx.arc(a.x + Math.sin(a.seed * 5 + Math.floor(G.t * 1.3)) * a.rx * 0.5, a.y + Math.cos(a.seed * 7 + Math.floor(G.t * 1.3)) * a.ry * 0.4, 2 + bub * 4, 0, TAU); ctx.stroke();
    } else if (a.kind === 'ice') {
      const gr = ctx.createLinearGradient(a.x - a.rx, a.y - a.ry, a.x + a.rx, a.y + a.ry);
      gr.addColorStop(0, 'rgba(200,235,255,0.85)'); gr.addColorStop(0.5, 'rgba(160,210,245,0.8)'); gr.addColorStop(1, 'rgba(215,240,255,0.85)');
      ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(a.x, a.y, a.rx, a.ry, 0, 0, TAU); ctx.fill();
      ctx.strokeStyle = 'rgba(255,255,255,0.8)'; ctx.lineWidth = 1.5; ctx.stroke();
      ctx.strokeStyle = 'rgba(110,160,200,0.5)'; ctx.lineWidth = 1;
      ctx.beginPath();
      for (let i = 0; i < 5; i++) { const an = a.seed + i * 1.3; ctx.moveTo(a.x, a.y); ctx.lineTo(a.x + Math.cos(an) * a.rx * 0.7, a.y + Math.sin(an) * a.ry * 0.7); ctx.lineTo(a.x + Math.cos(an + 0.3) * a.rx * 0.9, a.y + Math.sin(an + 0.3) * a.ry * 0.9); }
      ctx.stroke();
      const sh = ((G.t * 0.25 + a.seed) % 1.6) - 0.3; // a glint sliding across
      if (sh > 0 && sh < 1) { ctx.strokeStyle = 'rgba(255,255,255,0.7)'; ctx.lineWidth = 3; ctx.beginPath(); ctx.moveTo(a.x - a.rx * 0.8 + sh * a.rx * 1.6, a.y - a.ry * 0.5); ctx.lineTo(a.x - a.rx * 0.95 + sh * a.rx * 1.6, a.y + a.ry * 0.5); ctx.stroke(); }
    } else if (a.kind === 'bamboo') {
      ctx.fillStyle = st === 'grave' ? 'rgba(40,46,36,0.75)' : 'rgba(30,52,28,0.7)';
      ctx.beginPath(); ctx.ellipse(a.x, a.y, a.rx, a.ry, 0, 0, TAU); ctx.fill();
      ctx.fillStyle = 'rgba(150,170,90,0.35)';
      for (let i = 0; i < 10; i++) ctx.fillRect(a.x + (hash(i, a.seed, 5) - 0.5) * a.rx * 1.6, a.y + (hash(i, a.seed, 6) - 0.5) * a.ry * 1.4, 4, 1.5);
    }
  }
}
function drawRock(a) {
  const st = G.stage.id, r = a.r, x = a.x, y = a.y;
  ctx.fillStyle = 'rgba(0,0,0,0.35)'; ctx.beginPath(); ctx.ellipse(x, y + 2, r * 1.1, r * 0.45, 0, 0, TAU); ctx.fill();
  const base = st === 'void' ? ['#2a1d3a', '#4a3466', '#120a1c'] : st === 'snow' ? ['#6f7f90', '#98a8b8', '#4a5462'] : st === 'grave' ? ['#4a4652', '#6e6a78', '#2c2a32'] : ['#56584e', '#7c7e70', '#34352e'];
  ctx.beginPath();
  const n = 8;
  for (let i = 0; i <= n; i++) { const an = Math.PI + (i / n) * Math.PI, rr = r * (0.82 + 0.25 * hash(i, a.seed, 9)); const px = x + Math.cos(an) * rr, py = y - 2 + Math.sin(an) * rr * 1.15; if (i) ctx.lineTo(px, py); else ctx.moveTo(px, py); }
  ctx.quadraticCurveTo(x, y + r * 0.35, x - r * 0.85, y - 2);
  ctx.fillStyle = base[0]; ctx.fill();
  ctx.strokeStyle = base[2]; ctx.lineWidth = 1.5; ctx.stroke();
  ctx.fillStyle = base[1]; ctx.beginPath(); ctx.ellipse(x - r * 0.25, y - r * 0.7, r * 0.42, r * 0.22, -0.3, 0, TAU); ctx.fill();
  ctx.strokeStyle = base[2]; ctx.lineWidth = 1; ctx.beginPath(); ctx.moveTo(x + r * 0.1, y - r * 0.9); ctx.lineTo(x + r * 0.25, y - r * 0.45); ctx.lineTo(x + r * 0.1, y - r * 0.1); ctx.stroke();
  if (st === 'snow') { ctx.fillStyle = 'rgba(250,252,255,0.95)'; ctx.beginPath(); ctx.ellipse(x - r * 0.1, y - r * 0.92, r * 0.62, r * 0.22, 0, Math.PI, TAU); ctx.fill(); }
  if (st === 'void') { ctx.strokeStyle = `rgba(190,120,255,${0.5 + 0.3 * Math.sin(G.t * 3 + a.seed)})`; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.moveTo(x - r * 0.4, y - r * 0.2); ctx.lineTo(x - r * 0.1, y - r * 0.6); ctx.lineTo(x + r * 0.3, y - r * 0.5); ctx.stroke(); }
  if (st === 'field' || st === 'grave') { ctx.fillStyle = st === 'grave' ? 'rgba(110,130,100,0.7)' : 'rgba(90,130,70,0.75)'; ctx.beginPath(); ctx.ellipse(x + r * 0.35, y - r * 0.25, r * 0.3, r * 0.14, 0.4, 0, TAU); ctx.fill(); }
}
function drawStalk(sk) {
  const sway = Math.sin(G.t * 1.6 + sk.ph) * 3, top = sk.y - sk.h, grave = G.stage.id === 'grave';
  const P = G.p, near = sk.y > P.y - 4 && Math.abs(sk.x - P.x) < 34 && sk.y - P.y < sk.h + 10; // see-through when the hero is behind it
  if (near) ctx.globalAlpha = 0.35;
  ctx.strokeStyle = grave ? '#6d7a5a' : '#5f9a3e'; ctx.lineWidth = sk.w;
  ctx.beginPath(); ctx.moveTo(sk.x, sk.y); ctx.quadraticCurveTo(sk.x, sk.y - sk.h * 0.5, sk.x + sway, top); ctx.stroke();
  ctx.strokeStyle = grave ? '#46503a' : '#3d6a28'; ctx.lineWidth = sk.w + 1;
  for (let k = 1; k < 4; k++) { const f = k / 4, nx = sk.x + sway * f * f, ny = sk.y - sk.h * f; ctx.beginPath(); ctx.moveTo(nx - sk.w * 0.7, ny); ctx.lineTo(nx + sk.w * 0.7, ny); ctx.stroke(); }
  ctx.fillStyle = grave ? 'rgba(120,130,90,0.9)' : 'rgba(110,170,70,0.9)';
  for (let k = 0; k < 3; k++) { const an = sk.ph + k * 2.1, lx = sk.x + sway, ly = top + 4 + k * 5; ctx.save(); ctx.translate(lx, ly); ctx.rotate(Math.cos(an) * 0.9 + Math.sin(G.t * 2 + sk.ph) * 0.1); ctx.beginPath(); ctx.ellipse(8, 0, 9, 2.2, 0, 0, TAU); ctx.fill(); ctx.restore(); }
  ctx.globalAlpha = 1;
}
function drawShrine(sh) {
  const x = sh.x, y = sh.y, S = SHRINE[sh.kind], fade = sh.used ? Math.max(0, 1 - (sh.t - (sh.goneAt - 2)) / 2) : 1;
  ctx.globalAlpha = fade;
  // glow on the ground
  ctx.globalCompositeOperation = 'lighter';
  const gr = ctx.createRadialGradient(x, y, 0, x, y, 70);
  gr.addColorStop(0, `rgba(${S.col},${sh.used ? 0.1 : 0.28 + 0.08 * Math.sin(G.t * 3)})`); gr.addColorStop(1, `rgba(${S.col},0)`);
  ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(x, y, 70, 42, 0, 0, TAU); ctx.fill();
  ctx.globalCompositeOperation = 'source-over';
  ctx.fillStyle = 'rgba(0,0,0,0.35)'; ctx.beginPath(); ctx.ellipse(x, y + 2, 30, 10, 0, 0, TAU); ctx.fill();
  if (sh.kind === 'bless') { // a little shrine house: stone steps, red posts, a tiled roof with upturned eaves
    ctx.fillStyle = '#6a6458'; ctx.fillRect(x - 24, y - 6, 48, 8); ctx.fillStyle = '#857e70'; ctx.fillRect(x - 20, y - 12, 40, 7);
    ctx.fillStyle = '#9a2b22'; ctx.fillRect(x - 17, y - 46, 5, 34); ctx.fillRect(x + 12, y - 46, 5, 34);
    ctx.fillStyle = '#2a1a14'; ctx.fillRect(x - 12, y - 42, 24, 30);
    ctx.fillStyle = `rgba(255,220,140,${0.6 + 0.3 * Math.sin(G.t * 4)})`; ctx.beginPath(); ctx.arc(x, y - 26, 6, 0, TAU); ctx.fill();
    ctx.fillStyle = '#2c3036';
    ctx.beginPath(); ctx.moveTo(x - 32, y - 44); ctx.quadraticCurveTo(x - 20, y - 48, x - 14, y - 60); ctx.lineTo(x + 14, y - 60); ctx.quadraticCurveTo(x + 20, y - 48, x + 32, y - 44); ctx.lineTo(x + 26, y - 50); ctx.lineTo(x - 26, y - 50); ctx.closePath(); ctx.fill();
    ctx.fillStyle = '#4a5058'; ctx.fillRect(x - 15, y - 63, 30, 4);
    ctx.fillStyle = '#d8b25a'; ctx.fillRect(x - 3, y - 70, 6, 7);
  } else if (sh.kind === 'trial') { // a blood-red altar slab between two fire bowls
    ctx.fillStyle = '#3a3438'; ctx.beginPath(); ctx.moveTo(x - 26, y); ctx.lineTo(x - 20, y - 18); ctx.lineTo(x + 20, y - 18); ctx.lineTo(x + 26, y); ctx.closePath(); ctx.fill();
    ctx.fillStyle = '#58504f'; ctx.fillRect(x - 22, y - 24, 44, 7);
    ctx.strokeStyle = `rgba(255,70,50,${0.6 + 0.4 * Math.sin(G.t * 5)})`; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.moveTo(x - 10, y - 12); ctx.lineTo(x, y - 6); ctx.lineTo(x + 10, y - 12); ctx.moveTo(x, y - 6); ctx.lineTo(x, y - 15); ctx.stroke();
    for (const bx of [x - 34, x + 34]) {
      ctx.fillStyle = '#4a4040'; ctx.fillRect(bx - 2, y - 22, 4, 22); ctx.fillStyle = '#5c5250'; ctx.beginPath(); ctx.ellipse(bx, y - 22, 8, 3, 0, 0, TAU); ctx.fill();
      ctx.globalCompositeOperation = 'lighter';
      for (let i = 0; i < 3; i++) { const h = 10 + 5 * Math.sin(G.t * 12 + i * 2 + bx); const fg = ctx.createLinearGradient(bx, y - 22, bx, y - 22 - h); fg.addColorStop(0, 'rgba(255,90,40,0.8)'); fg.addColorStop(1, 'rgba(255,220,120,0)'); ctx.fillStyle = fg; ctx.beginPath(); ctx.ellipse(bx + (i - 1) * 3, y - 22 - h / 2, 3, h / 2, 0, 0, TAU); ctx.fill(); }
      ctx.globalCompositeOperation = 'source-over';
    }
  } else { // 서낭당: a cairn of stones, a pole and a rope hung with five-colour cloth
    const stones = [[-14, 0, 10], [2, 0, 11], [16, 0, 8], [-6, -10, 9], [8, -10, 8], [1, -19, 7]];
    for (const [sx, sy, r] of stones) { ctx.fillStyle = '#6a6a62'; ctx.beginPath(); ctx.ellipse(x + sx, y + sy - r * 0.6, r, r * 0.7, 0, 0, TAU); ctx.fill(); ctx.fillStyle = '#85857a'; ctx.beginPath(); ctx.ellipse(x + sx - 2, y + sy - r, r * 0.5, r * 0.3, 0, 0, TAU); ctx.fill(); }
    ctx.fillStyle = '#5a3e26'; ctx.fillRect(x + 22, y - 62, 4, 62);
    ctx.strokeStyle = '#c8b48a'; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.moveTo(x + 24, y - 56); ctx.quadraticCurveTo(x, y - 40, x - 22, y - 30); ctx.stroke();
    const cols = ['#d23a2a', '#2a6ad2', '#e8c83a', '#f0f0f0', '#2a9a4a'];
    for (let i = 0; i < 7; i++) { const f = (i + 0.5) / 7, cx = x + 24 - f * 46, cy = y - 56 + f * 22 + Math.sin(f * Math.PI) * 6; ctx.fillStyle = cols[i % 5]; ctx.save(); ctx.translate(cx, cy); ctx.rotate(Math.sin(G.t * 3 + i) * 0.25); ctx.fillRect(-2, 0, 4, 12 + (i % 3) * 3); ctx.restore(); }
  }
  ctx.globalAlpha = 1;
  if (!sh.used) {
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.font = '700 12px "Gowun Batang", serif'; ctx.lineWidth = 3; ctx.strokeStyle = 'rgba(0,0,0,0.85)';
    const lab = sh.kind === 'offer' ? `${S.name} · ${offerCost()}냥` : S.name;
    ctx.strokeText(lab, x, y - 84); ctx.fillStyle = `rgb(${S.col})`; ctx.fillText(lab, x, y - 84);
    if (sh.hold > 0) { ctx.strokeStyle = 'rgba(255,245,215,0.95)'; ctx.lineWidth = 3; ctx.beginPath(); ctx.ellipse(x, y, 46, 30, 0, -Math.PI / 2, -Math.PI / 2 + TAU * Math.min(1, sh.hold / 1.1)); ctx.stroke(); }
  }
}
function drawTrial() {
  const T = G.trial; if (!T) return;
  const pulse = 0.55 + 0.3 * Math.sin(G.t * 6);
  ctx.strokeStyle = `rgba(255,70,50,${pulse})`; ctx.lineWidth = 3; ctx.setLineDash([10, 8]); ctx.lineDashOffset = -G.t * 30;
  ctx.beginPath(); ctx.ellipse(T.x, T.y, T.R, T.R * 0.7, 0, 0, TAU); ctx.stroke(); ctx.setLineDash([]);
  ctx.fillStyle = 'rgba(255,60,40,0.06)'; ctx.fill();
  ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.font = '700 20px "Gowun Batang", serif'; ctx.lineWidth = 4; ctx.strokeStyle = 'rgba(0,0,0,0.8)';
  const tx = `시련 ${Math.ceil(T.t)}`; ctx.strokeText(tx, T.x, T.y - T.R * 0.7 - 14); ctx.fillStyle = '#ff9a7a'; ctx.fillText(tx, T.x, T.y - T.R * 0.7 - 14);
}
function drawArena() { // the warden's barrier: a wall of light with talisman posts, the outside sunk in red dark
  const A = G.arena; if (!A) return;
  ctx.save();
  ctx.fillStyle = 'rgba(30,0,10,0.45)';
  ctx.beginPath(); ctx.rect(A.x - 4000, A.y - 4000, 8000, 8000); ctx.arc(A.x, A.y, A.R, 0, TAU, true); ctx.fill();
  ctx.globalCompositeOperation = 'lighter';
  const gr = ctx.createRadialGradient(A.x, A.y, A.R - 30, A.x, A.y, A.R + 6);
  gr.addColorStop(0, 'rgba(255,60,60,0)'); gr.addColorStop(0.8, `rgba(255,70,60,${0.25 + 0.1 * Math.sin(G.t * 4)})`); gr.addColorStop(1, 'rgba(255,200,160,0.6)');
  ctx.fillStyle = gr; ctx.beginPath(); ctx.arc(A.x, A.y, A.R + 6, 0, TAU); ctx.arc(A.x, A.y, A.R - 30, 0, TAU, true); ctx.fill();
  ctx.globalCompositeOperation = 'source-over';
  const n = Math.floor((A.R * TAU) / 70);
  for (let i = 0; i < n; i++) {
    const an = (i / n) * TAU + A.t * 0.05, px = A.x + Math.cos(an) * A.R, py = A.y + Math.sin(an) * A.R;
    if (Math.abs(px - G.cam.x) > VW * 0.7 || Math.abs(py - G.cam.y) > VH * 0.7) continue;
    ctx.fillStyle = '#3a2418'; ctx.fillRect(px - 1.5, py - 26, 3, 26);
    ctx.fillStyle = '#f0d880'; ctx.fillRect(px - 5, py - 34, 10, 16);
    ctx.fillStyle = '#c0281e'; ctx.fillRect(px - 3, py - 31, 6, 2); ctx.fillRect(px - 1, py - 28, 2, 8);
    ctx.fillStyle = `rgba(255,120,90,${0.5 + 0.4 * Math.sin(G.t * 6 + i)})`; ctx.beginPath(); ctx.arc(px, py - 38, 2.5, 0, TAU); ctx.fill();
  }
  ctx.restore();
}
function drawRift() {
  const R = G.rift; if (!R) return;
  const k = Math.min(1, R.t / 0.6), x = R.x, y = R.y, h = 70 * k, w = 9 + 3 * Math.sin(G.t * 6);
  const left = R.life - R.t;
  ctx.globalCompositeOperation = 'lighter';
  const gr = ctx.createRadialGradient(x, y - h / 2, 0, x, y - h / 2, 70);
  gr.addColorStop(0, 'rgba(255,230,160,0.5)'); gr.addColorStop(1, 'rgba(255,200,100,0)');
  ctx.fillStyle = gr; ctx.beginPath(); ctx.arc(x, y - h / 2, 70, 0, TAU); ctx.fill();
  ctx.fillStyle = `rgba(255,245,210,${0.9 * (left < 8 ? 0.5 + 0.5 * Math.sin(G.t * 14) : 1)})`;
  ctx.beginPath(); ctx.moveTo(x, y);
  for (let i = 1; i <= 6; i++) { const f = i / 6; ctx.lineTo(x + (i % 2 ? w : w * 0.4) * Math.sin(f * Math.PI), y - h * f); }
  for (let i = 5; i >= 0; i--) { const f = i / 6; ctx.lineTo(x - (i % 2 ? w * 0.4 : w) * Math.sin(f * Math.PI), y - h * f); }
  ctx.fill();
  for (let i = 0; i < 6; i++) { const a = G.t * 2 + i, r = 18 + 10 * Math.sin(G.t * 3 + i); ctx.fillStyle = 'rgba(255,225,150,0.7)'; ctx.fillRect(x + Math.cos(a) * r, y - h / 2 + Math.sin(a) * r * 1.4, 2, 2); }
  ctx.globalCompositeOperation = 'source-over';
  ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.font = '700 12px "Gowun Batang", serif'; ctx.lineWidth = 3; ctx.strokeStyle = 'rgba(0,0,0,0.85)';
  const lab = `숨겨진 균열 · ${Math.ceil(left)}초`; ctx.strokeText(lab, x, y - h - 14); ctx.fillStyle = '#ffe6a0'; ctx.fillText(lab, x, y - h - 14);
  if (R.hold > 0) { ctx.strokeStyle = 'rgba(255,245,215,0.95)'; ctx.lineWidth = 3; ctx.beginPath(); ctx.ellipse(x, y, 34, 22, 0, -Math.PI / 2, -Math.PI / 2 + TAU * Math.min(1, R.hold / 0.8)); ctx.stroke(); }
}
// ---------------------------------------------------------------- descent
function openDescent(x, y) {
  const p = G.p, a = Math.atan2(y - p.y, x - p.x) || 0, d = clamp(Math.hypot(x - p.x, y - p.y), 140, 220);
  G.portal = { x: p.x + Math.cos(a) * d, y: p.y + Math.sin(a) * d, t: 0, hold: 0 };
  for (const g of G.gems) if (g.kind === 'xp' || g.kind === 'gold') g.mag = true;
  later(1.5, () => { showBanner('하강의 문이 열렸다', `문 위에 잠시 서 있으면 지하 ${G.floor + 1}층으로 내려간다`); SND.horn(); });
}
const PORTAL_R = 44, PORTAL_HOLD = 1.1;
function updatePortal(dt) {
  const P = G.portal;
  if (!P) return;
  P.t += dt;
  const d = Math.hypot(G.p.x - P.x, (G.p.y - P.y) / 0.6);
  if (d < PORTAL_R && P.t > 1.2) {
    P.hold += dt;
    if (P.hold >= PORTAL_HOLD) { G.descending = 0.001; G.carry = null; SND.boom(); G.zpunch = 0.2; G.shake = 8; }
  } else P.hold = Math.max(0, P.hold - dt * 2);
  // embers spiral into the pit
  if (G.fx.length < 520 && Math.random() < dt * 30) {
    const a = Math.random() * TAU, r = PORTAL_R * rand(1.6, 2.4);
    G.fx.push({ k: 'spark', x: P.x + Math.cos(a) * r, y: P.y + Math.sin(a) * r * 0.55, vx: -Math.cos(a) * r * 1.6 - Math.sin(a) * 60, vy: (-Math.sin(a) * r * 1.6 + Math.cos(a) * 60) * 0.55, t: 0, dur: 0.6, col: pick(['#c8a0ff', '#ffd88a', '#8a5aff']), sz: 3 });
  }
}
function doDescend() {
  // whatever is still lying around comes along: experience and coins now, chests on the next floor
  const carry = { xp: 0, chests: [] };
  for (const g of G.gems) {
    if (g.kind === 'xp') carry.xp += g.v;
    else if (g.kind === 'gold' || g.kind === 'goldbag') G.gold += g.v * G.S.greed;
    else if (g.kind === 'chest') carry.chests.push(g.v);
  }
  G.carry = carry;
  G.floor++;
  save.stats.bestFloor = Math.max(save.stats.bestFloor || 1, G.floor);
  G.stage = floorStage(G.floor); buildGround(G.stage);
  G.t = 0; G.evIdx = 0; G.warned = {}; G.edgeWarn = null; G.eliteNext = 40; G.bloodIdx = 0; G.blood = 0;
  G.propT = 2; G.spawnAcc = 0; G.flashT = 0; G.freezeT = 0;
  G.foes.length = 0; G.ebul.length = 0; G.gems.length = 0; G.hazards.length = 0; G.petShots.length = 0; G.ffx.length = 0; G.zones.length = 0; G.decals.length = 0; G.nums.length = 0;
  G.fx = G.fx.filter((f) => f.k === 'flash');
  G.boss = null; G.portal = null; G.arena = null; G.trial = null; G.rift = null; G.shrines.length = 0; G.shrineT = 45; G.riftT = rand(150, 380);
  const p = G.p; p.hp = Math.min(p.maxhp, p.hp + p.maxhp * 0.3); p.inv = 2;
  G.cam.x = p.x; G.cam.y = p.y;
  persist();
}
function landDescent() {
  const p = G.p, c = G.carry || { xp: 0, chests: [] };
  G.carry = null;
  G.fx.push({ k: 'shock', x: p.x, y: p.y, t: 0, dur: 0.7, R: 220, hitDone: true, dmg: 0 });
  burst(p.x, p.y - 10, 26, '#c8a0ff', 260, 3);
  G.shake = 10; SND.boom();
  showBanner(`지하 ${G.floor}층 · ${G.stage.name}`, `요괴가 더 강해졌다 · 체력 30% 회복`);
  c.chests.forEach((v, i) => G.gems.push(pickup('chest', p.x + (i - (c.chests.length - 1) / 2) * 40, p.y + 60, v)));
  if (c.xp) gainXp(c.xp);
}
function update(dt) {
  if (G.descending) { // falling through the gate: the screen goes black, the next floor is laid out, then it fades back in
    G.descending += dt;
    if (!G.carry && G.descending >= 0.75) doDescend();
    if (G.descending >= 1.6) { G.descending = 0; landDescent(); }
    updateFx(dt);
    return;
  }
  if (!G.room) G.t += dt;
  G.total += dt;
  G.popBudget = 10;
  G.achT = (G.achT || 0) + dt;
  if (G.achT >= 2) { G.achT = 0; checkAch(); }
  if (G.frenzy > 0) G.frenzy -= dt;
  if (G.freezeT > 0) G.freezeT -= dt;
  updatePlayer(dt);
  buildGrid();
  if (!G.room) updateSpawns(dt);
  updateWorld(dt);
  updateWeapons(dt);
  updatePet(dt);
  updateFusions(dt);
  updateShots(dt);
  updateFoes(dt);
  updateFx(dt);
  updateGems(dt);
  updatePortal(dt);
  updateHazards(dt);
  for (let i = G.foes.length - 1; i >= 0; i--) if (G.foes[i].dead) { G.foes[i] = G.foes[G.foes.length - 1]; G.foes.pop(); }
}

// ---------------------------------------------------------------- render
function drawSprite(sheet, x, y, s, row, col, img, g = ctx) {
  const info = sheetInfo(sheet), F = info.F, im = img || IMG[sheet];
  if (!im) return;
  const b = info.base || 1, size = F * s * b;
  if (info.smooth) g.imageSmoothingEnabled = true;
  g.drawImage(im, col * F, row * F, F, F, Math.round(x - size / 2), Math.round(y - size + info.foot * s * b), size, size);
  if (info.smooth) g.imageSmoothingEnabled = false;
}
const WHITE_SHEETS = {};
function whiteSheet(sheet) { // the sheet as a pure white silhouette, for hit flashes
  if (WHITE_SHEETS[sheet] || !IMG[sheet]) return WHITE_SHEETS[sheet];
  const im = IMG[sheet], c = document.createElement('canvas');
  c.width = im.width; c.height = im.height;
  const g = c.getContext('2d'); g.drawImage(im, 0, 0); g.globalCompositeOperation = 'source-in'; g.fillStyle = '#fff'; g.fillRect(0, 0, c.width, c.height);
  return (WHITE_SHEETS[sheet] = c);
}
function walkFrame(sheet, t, moving) {
  const info = sheetInfo(sheet), n = info.walk;
  return moving ? 1 + (Math.floor(t * (info.wfps || 11)) % n) : 0;
}
function shadow(x, y, w) { ctx.fillStyle = 'rgba(0,0,0,0.32)'; ctx.beginPath(); ctx.ellipse(x, y, w, w * 0.38, 0, 0, TAU); ctx.fill(); }

function render() {
  ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
  ctx.imageSmoothingEnabled = false;
  if (!G) { ctx.fillStyle = '#0c0b10'; ctx.fillRect(0, 0, SW, SH); drawTitleBackdrop(); return; }
  const p = G.p;
  const sk = save.opt.shake ? G.shake : 0, shx = sk ? rand(-sk, sk) : 0, shy = sk ? rand(-sk, sk) : 0;
  const Z = ZOOM * (1 + G.zpunch), vw = SW / Z, vh = SH / Z;
  const camX = G.cam.x - vw / 2 + shx, camY = G.cam.y - 20 - vh / 2 + shy;
  ctx.setTransform(DPR * Z, 0, 0, DPR * Z, -camX * DPR * Z, -camY * DPR * Z);
  // ground
  ctx.fillStyle = groundPat; ctx.fillRect(camX - 2, camY - 2, vw + 4, vh + 4);
  const c0x = Math.floor(camX / CHUNK) - 1, c1x = Math.floor((camX + vw) / CHUNK) + 1, c0y = Math.floor(camY / CHUNK) - 1, c1y = Math.floor((camY + vh) / CHUNK) + 1;
  const props = [];
  for (let cx = c0x; cx <= c1x; cx++) for (let cy = c0y; cy <= c1y; cy++) for (const pr of propsIn(cx, cy)) props.push(pr);
  const terr = [];
  for (let cx = c0x; cx <= c1x; cx++) for (let cy = c0y; cy <= c1y; cy++) for (const a of terrainIn(cx, cy)) terr.push(a);
  drawTerrainGround(terr);
  for (const pr of props) if (GROUND_PROPS.has(pr.kind)) drawProp(pr.kind, pr.x, pr.y, pr.s);
  // ground effects
  for (const d of G.decals) drawDecal(d);
  for (const z of G.zones) drawZone(z);
  drawPortal();
  drawTrial();
  drawHazards();
  const frost = wget('frost');
  if (frost) {
    const st = wstats(frost), R = 52 * st.area;
    const gr = ctx.createRadialGradient(p.x, p.y, R * 0.2, p.x, p.y, R);
    gr.addColorStop(0, 'rgba(150,210,255,0.02)'); gr.addColorStop(0.85, `rgba(150,210,255,${frost.evo ? 0.22 : 0.14})`); gr.addColorStop(1, 'rgba(200,235,255,0.35)');
    ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(p.x, p.y, R, R * 0.85, 0, 0, TAU); ctx.fill();
  }
  for (const f of G.fx) if (f.k === 'warn') {
    const x = f.follow ? f.follow.x : f.x, y = f.follow ? f.follow.y : f.y;
    const wc = f.col || '255,70,50';
    ctx.strokeStyle = `rgba(${wc},${0.4 + 0.4 * Math.sin(f.t * 30)})`; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.ellipse(x, y, f.r, f.r * 0.7, 0, 0, TAU); ctx.stroke();
    ctx.fillStyle = `rgba(${wc},${0.12 * f.t / f.dur})`; ctx.fill();
  } else if (f.k === 'shock') {
    const rr = (f.t / f.dur) * f.R;
    ctx.strokeStyle = `rgba(255,190,120,${1 - f.t / f.dur})`; ctx.lineWidth = 10;
    ctx.beginPath(); ctx.ellipse(f.x, f.y, rr, rr * 0.7, 0, 0, TAU); ctx.stroke();
  } else if (f.k === 'dashLine' && !f.e.dead) {
    ctx.strokeStyle = `rgba(255,40,40,${0.25 + 0.3 * (f.t / f.dur)})`; ctx.lineWidth = f.e.r * 1.6;
    ctx.beginPath(); ctx.moveTo(f.e.x, f.e.y); ctx.lineTo(f.e.x + f.e.dx * (f.len || 300), f.e.y + f.e.dy * (f.len || 300)); ctx.stroke();
  }
  // pickups
  for (const g of G.gems) drawPickup(g);
  // y-sorted bodies
  const bodies = [];
  for (const pr of props) if (!GROUND_PROPS.has(pr.kind)) bodies.push({ y: pr.y, pr });
  for (const a of terr) { if (a.kind === 'rock') bodies.push({ y: a.y, rock: a }); else if (a.stalks) for (const sk of a.stalks) bodies.push({ y: sk.y, stalk: sk }); }
  for (const sh of G.shrines) bodies.push({ y: sh.y, shrine: sh });
  if (G.rift) bodies.push({ y: G.rift.y, rift: true });
  if (G.pet) bodies.push({ y: G.pet.y, pet: true });
  for (const e of G.foes) bodies.push({ y: e.y, e });
  for (const f of G.fx) if (f.k === 'corpse' || f.k === 'ghost') bodies.push({ y: f.y - 1, c: f });
  bodies.push({ y: p.y, me: true });
  bodies.sort((a, b) => a.y - b.y);
  for (const b of bodies) {
    if (b.pr) drawProp(b.pr.kind, b.pr.x, b.pr.y, b.pr.s);
    else if (b.rock) drawRock(b.rock);
    else if (b.stalk) drawStalk(b.stalk);
    else if (b.shrine) drawShrine(b.shrine);
    else if (b.rift) drawRift();
    else if (b.pet) drawPet(G.pet);
    else if (b.e) drawFoe(b.e);
    else if (b.c && b.c.k === 'ghost') { // dash afterimage
      const c = b.c; ctx.globalAlpha = 0.45 * (1 - c.t / c.dur);
      drawSprite(c.sheet, c.x, c.y, c.s, c.row, c.col, variant(c.sheet, 'rgba(140,200,255,0.75)'));
      ctx.globalAlpha = 1;
    } else if (b.c) { // knocked off its feet, tumbling away and fading
      const c = b.c, k = c.t / c.dur;
      ctx.globalAlpha = 1 - k * k;
      ctx.save(); ctx.translate(c.x, c.y - c.z); ctx.rotate(c.rot);
      const img = c.t < 0.07 ? variant(c.sheet, 'rgba(255,255,255,1)') : variant(c.sheet, c.tint ? 'rgba(40,10,60,0.55)' : 'rgba(20,10,30,0.5)');
      if (sheetInfo(c.sheet).noHurt) drawSprite(c.sheet, 0, 0, c.s, 10, 0, img); // no fall frames: the standing pose tumbles
      else drawSprite(c.sheet, 0, 0, c.s, 20, Math.min(5, Math.floor(k * 6)), img);
      ctx.restore(); ctx.globalAlpha = 1;
    } else drawPlayer();
  }
  drawArena();
  // projectiles & air effects
  ctx.globalCompositeOperation = 'lighter';
  for (const f of G.fx) if (f.k === 'ember') {
    const a = 1 - f.t / f.dur;
    ctx.fillStyle = `rgba(${f.col},${a * 0.6})`; ctx.beginPath(); ctx.arc(f.x, f.y, 5 * a + 1, 0, TAU); ctx.fill();
  }
  ctx.globalCompositeOperation = 'source-over';
  for (const s of G.shots) drawShot(s);
  drawPetShots();
  drawFusionFx();
  drawTalismans();
  for (const f of G.fx) drawFx(f);
  ctx.globalCompositeOperation = 'lighter';
  for (const b of G.ebul) {
    const fire = b.kind === 'fire', pulse = 1 + 0.15 * Math.sin(G.t * 20 + b.x);
    const gr = ctx.createRadialGradient(b.x, b.y, 1, b.x, b.y, b.r * 2.2 * pulse);
    gr.addColorStop(0, fire ? '#fff2d0' : '#f0e0ff'); gr.addColorStop(0.35, fire ? 'rgba(255,110,40,0.95)' : 'rgba(140,76,255,0.95)'); gr.addColorStop(1, fire ? 'rgba(255,40,0,0)' : 'rgba(60,0,140,0)');
    ctx.fillStyle = gr; ctx.beginPath(); ctx.arc(b.x, b.y, b.r * 2.2 * pulse, 0, TAU); ctx.fill();
    ctx.strokeStyle = fire ? 'rgba(255,120,40,0.35)' : 'rgba(150,90,255,0.35)'; ctx.lineWidth = b.r;
    ctx.beginPath(); ctx.moveTo(b.x, b.y); ctx.lineTo(b.x - b.vx * 0.08, b.y - b.vy * 0.08); ctx.stroke();
  }
  ctx.globalCompositeOperation = 'source-over';
  // damage numbers
  ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
  for (const n of G.nums) {
    if (!save.opt.nums && !n.label && !n.mine && !n.heal) continue;
    const a = 1 - Math.max(0, n.t - (n.label ? 1 : 0.4)) / 0.3;
    const pop = n.t < 0.09 ? 1.8 - (n.t / 0.09) * 0.8 : 1; // numbers slam in, then settle
    if (n.label) {
      ctx.globalAlpha = a; ctx.save(); ctx.translate(n.x, n.y); ctx.scale(pop, pop);
      ctx.font = '700 18px "Gowun Batang", serif'; ctx.lineWidth = 5; ctx.strokeStyle = 'rgba(0,0,0,0.85)'; ctx.strokeText(n.v, 0, 0);
      ctx.fillStyle = n.col; ctx.fillText(n.v, 0, 0); ctx.restore();
      continue;
    }
    ctx.globalAlpha = a;
    ctx.save(); ctx.translate(n.x, n.y); ctx.scale(pop, pop);
    const size = n.crit ? 19 : n.big ? 16 : n.mine ? 16 : 13;
    ctx.font = `700 ${size}px "Gowun Dodum", sans-serif`;
    const txt = n.crit ? n.v + '!' : n.v;
    ctx.lineWidth = n.crit ? 4 : 3; ctx.strokeStyle = n.crit ? 'rgba(90,20,0,0.95)' : 'rgba(0,0,0,0.85)'; ctx.strokeText(txt, 0, 0);
    ctx.fillStyle = n.shield ? '#9ee8ff' : n.mine ? '#ff5a4a' : n.heal ? '#7dffa8' : n.crit ? '#ffb43a' : n.big ? '#ffe9b8' : '#ffffff';
    ctx.fillText(txt, 0, 0);
    ctx.restore();
  }
  ctx.globalAlpha = 1;
  drawWeather(camX, camY, Z);
  // eclipse darkness: a light pool around the hero, deepening as the night goes on
  ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
  const px = (p.x - camX) * Z, py = (p.y - 20 - camY) * Z;
  const night = Math.min(0.88, 0.35 + 0.35 * Math.min(1, G.t / FLOOR_LEN) + (G.floor - 1) * 0.025 + (G.stage.voidsky ? 0.08 : 0));
  const vg = ctx.createRadialGradient(px, py, Math.min(SW, SH) * 0.22, px, py, Math.hypot(SW, SH) * 0.62);
  vg.addColorStop(0, 'rgba(10,4,16,0)'); vg.addColorStop(1, `rgba(10,4,16,${night})`);
  ctx.fillStyle = vg; ctx.fillRect(0, 0, SW, SH);
  if (G.boss) { ctx.fillStyle = `rgba(120,10,20,${0.08 + 0.05 * Math.sin(G.t * 3)})`; ctx.fillRect(0, 0, SW, SH); }
  if (G.blood > 0) { // blood moon: everything soaks red and pulses
    const fade = Math.min(1, G.blood, BLOOD_LEN - G.blood);
    ctx.fillStyle = `rgba(150,0,20,${(0.16 + 0.06 * Math.sin(G.t * 5)) * fade})`; ctx.fillRect(0, 0, SW, SH);
  }
  if (G.freezeT > 0) { ctx.fillStyle = `rgba(120,190,255,${0.14 * Math.min(1, G.freezeT)})`; ctx.fillRect(0, 0, SW, SH); }
  drawEdgeWarn();
  drawDanger(px, py);
  drawOffscreen(camX, camY, Z);
  for (const f of G.fx) if (f.k === 'flash') { ctx.fillStyle = `rgba(${f.col},${0.18 * (1 - f.t / f.dur)})`; ctx.fillRect(0, 0, SW, SH); }
  if (p.hurtT > 0) { ctx.fillStyle = `rgba(200,20,20,${p.hurtT * 0.6})`; ctx.fillRect(0, 0, SW, SH); }
  if (G.descending) { // black out while falling, then fade back in on the new floor
    const k = G.descending < 0.75 ? G.descending / 0.75 : Math.max(0, 1 - (G.descending - 0.75) / 0.85);
    ctx.fillStyle = `rgba(4,2,8,${k})`; ctx.fillRect(0, 0, SW, SH);
    if (G.descending > 0.5 && G.descending < 1.4) {
      ctx.globalAlpha = Math.min(1, (G.descending - 0.5) * 4) * Math.min(1, (1.4 - G.descending) * 4);
      ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.font = '700 34px "Gowun Batang", serif'; ctx.fillStyle = '#e9d7a8';
      ctx.fillText(`지하 ${G.carry ? G.floor : G.floor + 1}층`, SW / 2, SH / 2 - 10);
      ctx.font = '15px "Gowun Dodum", sans-serif'; ctx.fillStyle = '#b8a6d8'; ctx.fillText(G.stage.name, SW / 2, SH / 2 + 26);
      ctx.globalAlpha = 1;
    }
  }
  drawHUD();
  if (joy.on) {
    ctx.strokeStyle = 'rgba(233,215,168,0.35)'; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.arc(joy.ox, joy.oy, 50, 0, TAU); ctx.stroke();
    const jx = joy.x - joy.ox, jy = joy.y - joy.oy, l = Math.hypot(jx, jy), k = l > 50 ? 50 / l : 1;
    ctx.fillStyle = 'rgba(233,215,168,0.45)'; ctx.beginPath(); ctx.arc(joy.ox + jx * k, joy.oy + jy * k, 18, 0, TAU); ctx.fill();
  }
}
// 무덤골 fog drifts across the world; 설원 snow falls in screen space
function drawWeather(camX, camY, Z) {
  const st = G.stage;
  if (st.fog) {
    for (let i = 0; i < 9; i++) {
      const wx = hash(i, 1, 77) * 1600 + G.t * (8 + i * 2), wy = hash(i, 2, 77) * 1100;
      const x = ((wx - camX) % 1600 + 1600) % 1600 - 300 + camX, y = ((wy - camY) % 1100 + 1100) % 1100 - 200 + camY, r = 160 + hash(i, 3, 77) * 140;
      const gr = ctx.createRadialGradient(x, y, 0, x, y, r);
      gr.addColorStop(0, 'rgba(190,185,215,0.16)'); gr.addColorStop(1, 'rgba(190,185,215,0)');
      ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(x, y, r, r * 0.45, 0, 0, TAU); ctx.fill();
    }
  }
  if (st.voidsky) { // violet motes drifting up out of the dark
    ctx.save(); ctx.setTransform(DPR, 0, 0, DPR, 0, 0); ctx.globalCompositeOperation = 'lighter';
    for (let i = 0; i < 46; i++) {
      const sp = 14 + hash(i, 4, 19) * 26, x = ((hash(i, 5, 19) * SW + Math.sin(G.t * 0.7 + i) * 24 - camX * Z * 0.25) % SW + SW) % SW;
      const y = ((hash(i, 6, 19) * SH - G.t * sp - camY * Z * 0.25) % SH + SH) % SH, a = 0.25 + 0.25 * Math.sin(G.t * 2 + i);
      ctx.fillStyle = i % 3 ? `rgba(170,110,255,${a})` : `rgba(255,120,210,${a})`;
      ctx.beginPath(); ctx.arc(x, y, 1.2 + hash(i, 7, 19) * 2, 0, TAU); ctx.fill();
    }
    ctx.restore();
  }
  if (st.snow) {
    ctx.save(); ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
    ctx.fillStyle = 'rgba(255,255,255,0.85)';
    for (let i = 0; i < 90; i++) {
      const sp = 30 + hash(i, 4, 9) * 50, x = ((hash(i, 5, 9) * SW + Math.sin(G.t + i) * 18 - camX * Z * 0.3) % SW + SW) % SW, y = ((hash(i, 6, 9) * SH + G.t * sp - camY * Z * 0.3) % SH + SH) % SH;
      ctx.beginPath(); ctx.arc(x, y, 1 + hash(i, 7, 9) * 1.6, 0, TAU); ctx.fill();
    }
    ctx.restore();
  }
}
// red glow on the edge a charge is coming from, or all round for an encirclement
function drawEdgeWarn() {
  const w = G.edgeWarn;
  if (!w) return;
  const pulse = 0.5 + 0.5 * Math.sin(w.t * 18), a = (0.25 + 0.35 * pulse) * Math.min(1, (w.dur - w.t) * 4);
  if (w.a === null) {
    const g = ctx.createRadialGradient(SW / 2, SH / 2, Math.min(SW, SH) * 0.3, SW / 2, SH / 2, Math.hypot(SW, SH) * 0.55);
    g.addColorStop(0, 'rgba(255,30,30,0)'); g.addColorStop(1, `rgba(255,30,30,${a})`);
    ctx.fillStyle = g; ctx.fillRect(0, 0, SW, SH);
    return;
  }
  const cx = SW / 2 + Math.cos(w.a) * SW, cy = SH / 2 + Math.sin(w.a) * SH;
  const g = ctx.createRadialGradient(cx, cy, 0, cx, cy, Math.max(SW, SH) * 0.95);
  g.addColorStop(0, `rgba(255,30,30,${a * 1.4})`); g.addColorStop(1, 'rgba(255,30,30,0)');
  ctx.fillStyle = g; ctx.fillRect(0, 0, SW, SH);
  // chevrons pointing at the threat
  const ex = SW / 2 + Math.cos(w.a) * (SW / 2 - 50), ey = SH / 2 + Math.sin(w.a) * (SH / 2 - 60);
  ctx.save(); ctx.translate(clamp(ex, 40, SW - 40), clamp(ey, 80, SH - 40)); ctx.rotate(w.a);
  ctx.strokeStyle = `rgba(255,220,200,${0.5 + 0.5 * pulse})`; ctx.lineWidth = 4; ctx.lineCap = 'round';
  for (let i = 0; i < 3; i++) { const o = i * 14 - ((w.t * 40) % 14); ctx.beginPath(); ctx.moveTo(o - 8, -12); ctx.lineTo(o + 4, 0); ctx.lineTo(o - 8, 12); ctx.stroke(); }
  ctx.restore();
}
function drawDanger(px, py) {
  const p = G.p, r = p.hp / p.maxhp;
  if (r >= 0.35) return;
  const beat = Math.pow(Math.max(0, Math.sin(G.t * 8.4)), 6), a = (0.35 - r) / 0.35 * (0.35 + 0.35 * beat);
  const g = ctx.createRadialGradient(px, py, Math.min(SW, SH) * 0.25, px, py, Math.hypot(SW, SH) * 0.6);
  g.addColorStop(0, 'rgba(200,0,0,0)'); g.addColorStop(1, `rgba(200,0,0,${a})`);
  ctx.fillStyle = g; ctx.fillRect(0, 0, SW, SH);
}
// arrows on the screen edge for elites, bosses and chests out of view
function drawHazards() {
  for (const h of G.hazards) {
    if (h.k === 'fire') {
      const a = Math.min(1, h.t / 0.25, (h.dur - h.t) / 0.5), r = h.r * (0.8 + 0.2 * Math.min(1, h.t * 4));
      const gr = ctx.createRadialGradient(h.x, h.y, 0, h.x, h.y, r);
      gr.addColorStop(0, `rgba(255,170,60,${0.5 * a})`); gr.addColorStop(0.6, `rgba(220,60,20,${0.35 * a})`); gr.addColorStop(1, 'rgba(120,20,0,0)');
      ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(h.x, h.y, r, r * 0.6, 0, 0, TAU); ctx.fill();
      ctx.globalCompositeOperation = 'lighter';
      for (let i = 0; i < 3; i++) { // little licking flames
        const fx = h.x + Math.cos(h.seed + i * 2.1) * r * 0.45, fy = h.y + Math.sin(h.seed + i * 2.1) * r * 0.25;
        const fh = (8 + 6 * Math.sin(G.t * 12 + h.seed + i * 3)) * a;
        const fg = ctx.createLinearGradient(fx, fy, fx, fy - fh);
        fg.addColorStop(0, `rgba(255,120,40,${0.7 * a})`); fg.addColorStop(1, 'rgba(255,230,120,0)');
        ctx.fillStyle = fg; ctx.beginPath(); ctx.ellipse(fx, fy - fh / 2, 3.5, fh / 2, 0, 0, TAU); ctx.fill();
      }
      ctx.globalCompositeOperation = 'source-over';
    } else if (h.k === 'strike' && !h.hit) { // a red target filling in, and the bolt dropping out of the sky
      const k = clamp(h.t / h.delay, 0, 1);
      ctx.strokeStyle = `rgba(255,60,40,${0.5 + 0.4 * Math.sin(h.t * 26)})`; ctx.lineWidth = 2;
      ctx.beginPath(); ctx.ellipse(h.x, h.y, h.r, h.r * 0.6, 0, 0, TAU); ctx.stroke();
      ctx.fillStyle = `rgba(255,50,30,${0.28 * k})`; ctx.beginPath(); ctx.ellipse(h.x, h.y, h.r * k, h.r * 0.6 * k, 0, 0, TAU); ctx.fill();
      if (k > 0.55) {
        const f = (k - 0.55) / 0.45, top = h.y - 260 * (1 - f) - 30;
        ctx.globalCompositeOperation = 'lighter';
        ctx.strokeStyle = `rgba(255,200,140,${0.8 * f})`; ctx.lineWidth = 6;
        ctx.beginPath(); ctx.moveTo(h.x + 8, top - 60); ctx.lineTo(h.x, top); ctx.stroke();
        ctx.fillStyle = `rgba(255,240,200,${f})`; ctx.beginPath(); ctx.arc(h.x, top, 6, 0, TAU); ctx.fill();
        ctx.globalCompositeOperation = 'source-over';
      }
    }
  }
}
function drawPortal() {
  const P = G.portal;
  if (!P) return;
  const k = Math.min(1, P.t / 0.9), R = PORTAL_R * (0.3 + 0.7 * k) * (1 + 0.04 * Math.sin(P.t * 5)), x = P.x, y = P.y;
  // the pit
  const gr = ctx.createRadialGradient(x, y, 0, x, y, R * 1.7);
  gr.addColorStop(0, 'rgba(0,0,0,0.97)'); gr.addColorStop(0.45, 'rgba(30,8,60,0.92)'); gr.addColorStop(0.75, 'rgba(140,80,255,0.4)'); gr.addColorStop(1, 'rgba(140,80,255,0)');
  ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(x, y, R * 1.7, R * 1.7 * 0.55, 0, 0, TAU); ctx.fill();
  ctx.save(); ctx.translate(x, y); ctx.scale(1, 0.55);
  ctx.globalCompositeOperation = 'lighter';
  // swirling arms
  ctx.lineCap = 'round';
  for (let i = 0; i < 6; i++) {
    const a0 = P.t * 2.6 + (i / 6) * TAU;
    ctx.strokeStyle = i % 2 ? `rgba(200,150,255,${0.55 * k})` : `rgba(255,210,140,${0.35 * k})`; ctx.lineWidth = i % 2 ? 3 : 2;
    ctx.beginPath();
    for (let s = 0; s <= 18; s++) { const f = s / 18, a = a0 + f * 2.8, r = R * 1.35 * (1 - f * 0.88); if (s) ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r); else ctx.moveTo(Math.cos(a) * r, Math.sin(a) * r); }
    ctx.stroke();
  }
  // rune ring
  ctx.rotate(-P.t * 0.7);
  ctx.strokeStyle = `rgba(255,215,140,${0.75 * k})`; ctx.lineWidth = 2;
  ctx.beginPath(); ctx.arc(0, 0, R * 1.5, 0, TAU); ctx.stroke();
  ctx.beginPath(); ctx.arc(0, 0, R * 1.62, 0, TAU); ctx.stroke();
  ctx.fillStyle = `rgba(255,225,160,${0.9 * k})`;
  for (let i = 0; i < 12; i++) {
    ctx.save(); ctx.rotate((i / 12) * TAU); ctx.translate(R * 1.56, 0); ctx.rotate(Math.PI / 4);
    ctx.fillRect(-2.5, -2.5, 5, 5); ctx.restore();
  }
  ctx.restore();
  // light column
  const bg = ctx.createLinearGradient(x, y, x, y - 170);
  bg.addColorStop(0, `rgba(170,120,255,${0.32 * k})`); bg.addColorStop(1, 'rgba(170,120,255,0)');
  ctx.fillStyle = bg; ctx.fillRect(x - R * 0.8, y - 170, R * 1.6, 170);
  ctx.globalCompositeOperation = 'source-over';
  // stand-on progress
  if (P.hold > 0) {
    ctx.strokeStyle = 'rgba(255,245,215,0.95)'; ctx.lineWidth = 4;
    ctx.beginPath(); ctx.ellipse(x, y, R * 1.85, R * 1.85 * 0.55, 0, -Math.PI / 2, -Math.PI / 2 + TAU * Math.min(1, P.hold / PORTAL_HOLD)); ctx.stroke();
  }
  ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.font = '700 12px "Gowun Batang", serif';
  ctx.lineWidth = 3; ctx.strokeStyle = 'rgba(0,0,0,0.8)'; const lab = `지하 ${G.floor + 1}층으로`;
  ctx.globalAlpha = k; ctx.strokeText(lab, x, y - R * 1.2 - 14); ctx.fillStyle = '#e8d4ff'; ctx.fillText(lab, x, y - R * 1.2 - 14); ctx.globalAlpha = 1;
}
function drawOffscreen(camX, camY, Z) {
  const marks = [];
  if (G.portal) marks.push([G.portal.x, G.portal.y, '#c8a0ff', 15]);
  if (G.rift) marks.push([G.rift.x, G.rift.y - 30, '#fff0b0', 13]);
  for (const sh of G.shrines) if (!sh.used) marks.push([sh.x, sh.y - 30, `rgb(${SHRINE[sh.kind].col})`, 11]);
  for (const e of G.foes) if (e.elite || e.boss) marks.push([e.x, e.y - 20, e.boss ? '#ff4a3a' : '#ffcf7a', e.boss ? 13 : 9]);
  for (const g of G.gems) if (g.kind === 'chest') marks.push([g.x, g.y, '#7fe0ff', 9]);
  for (const [x, y, col, size] of marks) {
    const sx = (x - camX) * Z, sy = (y - camY) * Z;
    if (sx > 0 && sx < SW && sy > 70 && sy < SH) continue;
    const cx = SW / 2, cy = SH / 2, a = Math.atan2(sy - cy, sx - cx);
    const k = Math.min(Math.abs((SW / 2 - 22) / (Math.cos(a) || 1e-6)), Math.abs((SH / 2 - 30) / (Math.sin(a) || 1e-6)));
    const ex = clamp(cx + Math.cos(a) * k, 22, SW - 22), ey = clamp(cy + Math.sin(a) * k, 84, SH - 22);
    ctx.save(); ctx.translate(ex, ey); ctx.rotate(a);
    ctx.fillStyle = col; ctx.globalAlpha = 0.65 + 0.35 * Math.sin(G.t * 8);
    ctx.beginPath(); ctx.moveTo(size, 0); ctx.lineTo(-size * 0.7, -size * 0.75); ctx.lineTo(-size * 0.7, size * 0.75); ctx.closePath(); ctx.fill();
    ctx.restore(); ctx.globalAlpha = 1;
  }
}
function drawPlayer() {
  const p = G.p, sh = G.hero.sheet;
  shadow(p.x, p.y, 14);
  if (G.frenzy > 0) { // red battle fury licking up around the hero
    ctx.globalCompositeOperation = 'lighter';
    for (let i = 0; i < 6; i++) {
      const a = G.t * 3 + (i / 6) * TAU, fx = p.x + Math.cos(a) * 14, fy = p.y - 6 + Math.sin(a) * 5, h = 18 + 10 * Math.sin(G.t * 14 + i);
      const gr = ctx.createLinearGradient(fx, fy, fx, fy - h);
      gr.addColorStop(0, 'rgba(255,80,40,0.55)'); gr.addColorStop(1, 'rgba(255,200,80,0)');
      ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(fx, fy - h / 2, 5, h / 2, 0, 0, TAU); ctx.fill();
    }
    ctx.globalCompositeOperation = 'source-over';
  }
  if (p.inv > 0 && Math.floor(p.inv * 20) % 2 === 0) ctx.globalAlpha = 0.5;
  const info = sheetInfo(sh);
  let row = 8 + p.dir, col = walkFrame(sh, p.walkT, p.moving);
  if (!p.moving && info.idle != null) { row = info.idle + p.dir; col = Math.floor(G.t * 6) % 8; } // breathing, with a blink
  if (p.act && info.atk) { row = info.atk.row + p.dir; col = Math.min(info.atk.frames - 1, Math.floor(p.act.t / info.atk.ft)); }
  else if (p.hurtT > 0 && info.hurtRow != null) { row = info.hurtRow + p.dir; col = p.hurtT > 0.12 ? 0 : 1; } // flinch
  if (info.diag && p.diag >= 0) row = 21 + Math.floor(row / 4) * 4 + p.diag;
  drawSprite(sh, p.x, p.y, info.hero || 1, row, col);
  if (p.hurtT > 0.1 && info.px) { // white hit flash over the sprite
    ctx.globalAlpha = Math.min(1, (p.hurtT - 0.1) * 6) * 0.85;
    drawSprite(sh, p.x, p.y, info.hero || 1, row, col, whiteSheet(sh));
  }
  ctx.globalAlpha = 1;
  // hp bar under the feet
  const w = 36, pct = clamp(p.hp / p.maxhp, 0, 1);
  ctx.fillStyle = 'rgba(0,0,0,0.75)'; ctx.fillRect(p.x - w / 2 - 1, p.y + 6, w + 2, 5);
  ctx.fillStyle = pct > 0.3 ? '#c3272b' : '#ff4a3a'; ctx.fillRect(p.x - w / 2, p.y + 7, w * pct, 3);
  const dc = 1 - p.dashCd / 1.4; // dash readiness under the health bar
  ctx.fillStyle = 'rgba(0,0,0,0.6)'; ctx.fillRect(p.x - w / 2, p.y + 12, w, 2);
  ctx.fillStyle = dc >= 1 ? '#8ad4ff' : 'rgba(138,212,255,0.45)'; ctx.fillRect(p.x - w / 2, p.y + 12, w * dc, 2);
}
function drawBreakable(e) {
  const x = e.x, y = e.y, wob = e.flash > 0 ? Math.sin(G.t * 60) * 2 : 0;
  ctx.globalCompositeOperation = 'lighter';
  ctx.fillStyle = `rgba(255,200,120,${0.12 + 0.06 * Math.sin(G.t * 4 + x)})`; ctx.beginPath(); ctx.arc(x, y - 16, 26, 0, TAU); ctx.fill();
  ctx.globalCompositeOperation = 'source-over';
  if (e.d.prop === 'jar') { // 옹기: a dark glazed earthenware pot
    shadow(x, y, 13);
    ctx.fillStyle = '#4a2c1a'; ctx.beginPath(); ctx.ellipse(x + wob, y - 14, 13, 15, 0, 0, TAU); ctx.fill();
    ctx.fillStyle = '#6b4128'; ctx.beginPath(); ctx.ellipse(x - 3 + wob, y - 17, 8, 10, 0, 0, TAU); ctx.fill();
    ctx.fillStyle = '#3a2112'; ctx.fillRect(x - 7 + wob, y - 31, 14, 4);
    ctx.fillStyle = 'rgba(255,230,190,0.5)'; ctx.fillRect(x - 6 + wob, y - 22, 2, 7);
    ctx.strokeStyle = 'rgba(30,16,8,0.7)'; ctx.lineWidth = 1; ctx.beginPath(); ctx.moveTo(x - 11 + wob, y - 12); ctx.quadraticCurveTo(x + wob, y - 8, x + 11 + wob, y - 12); ctx.stroke();
  } else drawProp(3, x + wob, y, 1);
}
function drawFoe(e) {
  if (e.d.prop) { drawBreakable(e); return; }
  const sh = e.d.sheet;
  shadow(e.x, e.y, e.r * 1.05);
  let img = IMG[sh];
  if (e.d.tint) img = variant(sh, e.d.tint) || img;
  if (e.elite) img = variant(sh, 'rgba(255,200,80,0.35)') || img;
  if (e.frozen > 0) img = variant(sh, 'rgba(170,220,255,0.6)') || img;
  const si = sheetInfo(sh), wn = si.walk || 8, A = si.atk || FOE_ATK;
  let col = e.frozen > 0 || !e.moving ? 0 : 1 + (Math.floor((e.walkT * wn) / 8) % wn), row = 8 + e.dir;
  if (e.atk && !(e.frozen > 0)) { row = A.row + (si.sideAtk ? e.side || 3 : e.dir); col = Math.min(A.frames - 1, Math.floor(e.atk.t / A.ft)); }
  if (e.cast && !(e.frozen > 0)) {
    if (si.noCast) { row = A.row + (e.dir === 1 ? 1 : 3); col = Math.min(A.frames - 1, Math.floor((e.cast.t / (CAST.ft * CAST.frames)) * A.frames)); } // borrow the swing
    else { row = CAST.row + e.dir; col = Math.min(CAST.frames - 1, Math.floor(e.cast.t / CAST.ft)); }
    const glow = Math.min(1, e.cast.t / (CAST.ft * CAST.hit));
    ctx.globalCompositeOperation = 'lighter';
    ctx.fillStyle = e.d.ranged === 'void' ? `rgba(150,80,255,${0.5 * glow})` : `rgba(255,120,40,${0.5 * glow})`;
    ctx.beginPath(); ctx.arc(e.x, e.y - 40 * e.s, 4 + 8 * glow, 0, TAU); ctx.fill();
    ctx.globalCompositeOperation = 'source-over';
  }
  if (e.chg === 'wind') { e.x += rand(-1.2, 1.2); col = 0; }
  if (e.aff) drawAffixUnder(e);
  if (e.elite || e.boss) {
    ctx.globalCompositeOperation = 'lighter';
    const rage = e.boss && e.phase >= 2, R = 34 * e.s * (rage ? 1.25 + 0.1 * Math.sin(G.t * 10) : 1);
    const gr = ctx.createRadialGradient(e.x, e.y - 20 * e.s, 2, e.x, e.y - 20 * e.s, R);
    gr.addColorStop(0, rage ? 'rgba(255,40,30,0.55)' : e.boss ? 'rgba(200,40,60,0.35)' : 'rgba(255,190,80,0.3)'); gr.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = gr; ctx.beginPath(); ctx.arc(e.x, e.y - 20 * e.s, R, 0, TAU); ctx.fill();
    ctx.globalCompositeOperation = 'source-over';
  }
  drawSprite(sh, e.x, e.y, e.s, row, col, img);
  if (e.flash > 0) { ctx.globalAlpha = Math.min(1, e.flash * 8) * 0.8; drawSprite(sh, e.x, e.y, e.s, row, col, variant(sh, 'rgba(255,255,255,1)')); ctx.globalAlpha = 1; }
  if (e.aff) drawAffixOver(e);
  if (e.elite && e.hp < e.maxhp) {
    const w = 40; ctx.fillStyle = 'rgba(0,0,0,0.7)'; ctx.fillRect(e.x - w / 2, e.y + 6, w, 4);
    ctx.fillStyle = '#ffcf7a'; ctx.fillRect(e.x - w / 2, e.y + 6, w * clamp(e.hp / e.maxhp, 0, 1), 4);
  }
}
function drawAffixUnder(e) {
  const x = e.x, y = e.y;
  ctx.globalCompositeOperation = 'lighter';
  if (e.aff.includes('burning')) for (let i = 0; i < 5; i++) {
    const a = G.t * 2 + (i / 5) * TAU, fx = x + Math.cos(a) * e.r, fy = y - 2 + Math.sin(a) * e.r * 0.4, h = 14 + 8 * Math.sin(G.t * 13 + i * 2);
    const g = ctx.createLinearGradient(fx, fy, fx, fy - h);
    g.addColorStop(0, 'rgba(255,90,30,0.6)'); g.addColorStop(1, 'rgba(255,210,90,0)');
    ctx.fillStyle = g; ctx.beginPath(); ctx.ellipse(fx, fy - h / 2, 4, h / 2, 0, 0, TAU); ctx.fill();
  }
  if (e.aff.includes('splitting')) {
    const k = (G.t * 1.4) % 1;
    ctx.strokeStyle = `rgba(120,255,150,${0.6 * (1 - k)})`; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.ellipse(x, y, e.r * (1 + k * 1.2), e.r * (1 + k * 1.2) * 0.45, 0, 0, TAU); ctx.stroke();
  }
  if (e.aff.includes('blink')) {
    ctx.fillStyle = 'rgba(170,110,255,0.5)';
    for (let i = 0; i < 6; i++) { const a = -G.t * 3 + (i / 6) * TAU; ctx.beginPath(); ctx.arc(x + Math.cos(a) * e.r * 1.3, y - 16 * e.s + Math.sin(a) * e.r * 0.6, 2.2, 0, TAU); ctx.fill(); }
  }
  ctx.globalCompositeOperation = 'source-over';
}
function drawAffixOver(e) {
  const x = e.x, top = e.y - 46 * e.s;
  if (e.shield > 0) { // a hexagon ward, cracking as it wears down
    const k = e.shield / e.shieldMax, R = 26 * e.s, cy = e.y - 20 * e.s;
    ctx.globalCompositeOperation = 'lighter';
    ctx.fillStyle = `rgba(120,210,255,${0.08 + 0.1 * k})`; ctx.strokeStyle = `rgba(170,235,255,${0.35 + 0.4 * k})`; ctx.lineWidth = 2;
    ctx.beginPath();
    for (let i = 0; i <= 6; i++) { const a = (i / 6) * TAU + G.t * 0.5; const px = x + Math.cos(a) * R, py = cy + Math.sin(a) * R * 1.1; if (i) ctx.lineTo(px, py); else ctx.moveTo(px, py); }
    ctx.fill(); ctx.stroke();
    ctx.globalCompositeOperation = 'source-over';
    const w = 40; ctx.fillStyle = 'rgba(0,0,0,0.7)'; ctx.fillRect(x - w / 2, e.y + 12, w, 3);
    ctx.fillStyle = '#9ee8ff'; ctx.fillRect(x - w / 2, e.y + 12, w * k, 3);
  }
  ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.font = '700 11px "Gowun Batang", serif'; ctx.lineWidth = 3; ctx.strokeStyle = 'rgba(0,0,0,0.85)';
  const parts = e.aff.map((a) => AFF[a]);
  let tw = 0; for (const p of parts) tw += ctx.measureText(p.name).width + 6;
  let cx = x - tw / 2 + 3;
  for (const p of parts) { const w = ctx.measureText(p.name).width; ctx.strokeText(p.name, cx + w / 2, top); ctx.fillStyle = p.col; ctx.fillText(p.name, cx + w / 2, top); cx += w + 6; }
}
function itemHalo(x, y, col, r) { // a pulsing glow with slowly turning rays so items read at a glance
  ctx.globalCompositeOperation = 'lighter';
  const gr = ctx.createRadialGradient(x, y, 0, x, y, r);
  gr.addColorStop(0, `rgba(${col},${0.45 + 0.15 * Math.sin(G.t * 6)})`); gr.addColorStop(1, `rgba(${col},0)`);
  ctx.fillStyle = gr; ctx.beginPath(); ctx.arc(x, y, r, 0, TAU); ctx.fill();
  ctx.save(); ctx.translate(x, y); ctx.rotate(G.t * 1.5);
  ctx.fillStyle = `rgba(${col},0.22)`;
  for (let i = 0; i < 4; i++) { ctx.rotate(TAU / 4); ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(-3, -r * 1.3); ctx.lineTo(3, -r * 1.3); ctx.fill(); }
  ctx.restore(); ctx.globalCompositeOperation = 'source-over';
}
function drawPickup(g) {
  const bob = Math.sin(G.t * 4 + g.bob) * 2 - (g.z || 0);
  if (g.z > 0) { ctx.fillStyle = 'rgba(0,0,0,0.25)'; ctx.beginPath(); ctx.ellipse(g.x, g.y + 4, 7, 3, 0, 0, TAU); ctx.fill(); }
  if (g.mag && g.kind === 'xp') { // streak behind orbs flying in
    const dx = G.p.x - g.x, dy = G.p.y - 16 - g.y, d = Math.hypot(dx, dy) || 1;
    ctx.globalCompositeOperation = 'lighter'; ctx.strokeStyle = 'rgba(140,200,255,0.4)'; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.moveTo(g.x, g.y + bob); ctx.lineTo(g.x - (dx / d) * 14, g.y + bob - (dy / d) * 14); ctx.stroke();
    ctx.globalCompositeOperation = 'source-over';
  }
  if (g.kind === 'bomb') { // 벽력탄: an iron ball with a hissing fuse
    itemHalo(g.x, g.y + bob, '255,140,60', 24);
    ctx.fillStyle = '#1c1a1e'; ctx.beginPath(); ctx.arc(g.x, g.y + bob, 9, 0, TAU); ctx.fill();
    ctx.fillStyle = '#4a4650'; ctx.beginPath(); ctx.arc(g.x - 3, g.y + bob - 3, 3, 0, TAU); ctx.fill();
    ctx.strokeStyle = '#a07a4a'; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(g.x + 5, g.y + bob - 7); ctx.quadraticCurveTo(g.x + 9, g.y + bob - 14, g.x + 6, g.y + bob - 17); ctx.stroke();
    ctx.fillStyle = Math.random() < 0.5 ? '#fff4a0' : '#ff8a3a'; ctx.beginPath(); ctx.arc(g.x + 6 + rand(-1, 1), g.y + bob - 18 + rand(-1, 1), 2.5, 0, TAU); ctx.fill();
    return;
  }
  if (g.kind === 'freeze' || g.kind === 'frenzy' || g.kind === 'goldbag') {
    const col = g.kind === 'freeze' ? '150,210,255' : g.kind === 'frenzy' ? '255,80,60' : '255,210,100';
    itemHalo(g.x, g.y + bob, col, 22);
    const im = icon(g.kind === 'freeze' ? 'hourglass' : g.kind === 'frenzy' ? 'sk_k_rage' : 'gold');
    if (im.complete) ctx.drawImage(im, g.x - 12, g.y + bob - 12, 24, 24);
    return;
  }
  if (g.kind === 'heal' || g.kind === 'vacuum') itemHalo(g.x, g.y + bob, g.kind === 'heal' ? '255,170,90' : '170,120,255', 18);
  if (g.kind === 'xp') {
    const big = g.v >= 20, mid = g.v >= 4, r = big ? 6 : mid ? 4.5 : 3.5;
    const core = big ? '#ff8a7a' : mid ? '#8affc4' : '#8ac8ff', glow = big ? '255,80,60' : mid ? '60,220,140' : '70,150,255';
    ctx.fillStyle = `rgba(${glow},0.25)`; ctx.beginPath(); ctx.arc(g.x, g.y + bob, r * 2.2, 0, TAU); ctx.fill();
    ctx.fillStyle = core; ctx.beginPath(); ctx.arc(g.x, g.y + bob, r, 0, TAU); ctx.fill();
    ctx.fillStyle = '#ffffff'; ctx.fillRect(g.x - r * 0.45, g.y + bob - r * 0.5, r * 0.5, r * 0.5);
  } else if (g.kind === 'gold') { // 엽전: round coin with a square hole
    ctx.fillStyle = '#7a5a1c'; ctx.beginPath(); ctx.arc(g.x, g.y + bob + 1, 6, 0, TAU); ctx.fill();
    ctx.fillStyle = '#e8c35a'; ctx.beginPath(); ctx.arc(g.x, g.y + bob, 6, 0, TAU); ctx.fill();
    ctx.fillStyle = '#5c4314'; ctx.fillRect(g.x - 2, g.y + bob - 2, 4, 4);
  } else if (g.kind === 'heal') { // 약과
    ctx.fillStyle = '#7a3c12'; ctx.beginPath(); ctx.arc(g.x, g.y + bob, 8, 0, TAU); ctx.fill();
    ctx.fillStyle = '#c4732a';
    for (let i = 0; i < 8; i++) { const a = (i / 8) * TAU; ctx.beginPath(); ctx.arc(g.x + Math.cos(a) * 6, g.y + bob + Math.sin(a) * 6, 3, 0, TAU); ctx.fill(); }
    ctx.fillStyle = '#e8a65a'; ctx.beginPath(); ctx.arc(g.x, g.y + bob, 4, 0, TAU); ctx.fill();
  } else if (g.kind === 'vacuum') {
    ctx.fillStyle = 'rgba(160,120,255,0.35)'; ctx.beginPath(); ctx.arc(g.x, g.y + bob, 14, 0, TAU); ctx.fill();
    const im = icon('sparkles'); if (im.complete) ctx.drawImage(im, g.x - 11, g.y + bob - 11, 22, 22);
  } else if (g.kind === 'chest') {
    ctx.globalCompositeOperation = 'lighter';
    ctx.fillStyle = `rgba(255,200,90,${0.25 + 0.15 * Math.sin(G.t * 5)})`; ctx.beginPath(); ctx.arc(g.x, g.y - 6, 26, 0, TAU); ctx.fill();
    ctx.globalCompositeOperation = 'source-over';
    const im = icon('chest'); if (im.complete) ctx.drawImage(im, g.x - 16, g.y - 22 + bob, 32, 32);
  }
}
function drawDecal(d) {
  const k = d.t / d.dur, a = 1 - k * k;
  if (d.k === 'scorch') {
    const gr = ctx.createRadialGradient(d.x, d.y, 0, d.x, d.y, d.r);
    gr.addColorStop(0, `rgba(12,8,6,${0.55 * a})`); gr.addColorStop(0.7, `rgba(20,12,8,${0.3 * a})`); gr.addColorStop(1, 'rgba(20,12,8,0)');
    ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(d.x, d.y, d.r, d.r * 0.65, 0, 0, TAU); ctx.fill();
  } else if (d.k === 'crack') { // ground split by the shockwave
    ctx.strokeStyle = `rgba(18,12,8,${0.8 * a})`; ctx.lineWidth = 3; ctx.lineCap = 'round';
    for (let i = 0; i < 9; i++) {
      const base = (i / 9) * TAU + hash(i, 1, d.seed) * 0.5;
      let x = d.x, y = d.y;
      ctx.beginPath(); ctx.moveTo(x, y);
      for (let j = 1; j <= 4; j++) {
        const a2 = base + (hash(i, j, d.seed) - 0.5) * 0.7, r = d.r * (0.2 + 0.2 * j) * (0.7 + 0.5 * hash(i, j + 9, d.seed));
        x = d.x + Math.cos(a2) * r; y = d.y + Math.sin(a2) * r * 0.65; ctx.lineTo(x, y);
      }
      ctx.stroke();
    }
    ctx.strokeStyle = `rgba(255,170,90,${0.35 * a * (1 - k)})`; ctx.lineWidth = 1; ctx.stroke();
  } else if (d.k === 'ink') { // 먹물: a splash of ink where a yokai fell
    ctx.fillStyle = `rgba(14,10,18,${0.5 * a})`;
    ctx.beginPath(); ctx.ellipse(d.x, d.y, d.r, d.r * 0.55, 0, 0, TAU); ctx.fill();
    for (let i = 0; i < 5; i++) {
      const ang = hash(i, 3, d.seed) * TAU, r = d.r * (0.9 + hash(i, 4, d.seed) * 0.9), sz = d.r * (0.12 + hash(i, 5, d.seed) * 0.2);
      ctx.beginPath(); ctx.ellipse(d.x + Math.cos(ang) * r, d.y + Math.sin(ang) * r * 0.55, sz, sz * 0.6, 0, 0, TAU); ctx.fill();
    }
  } else if (d.k === 'glow') {
    ctx.globalCompositeOperation = 'lighter';
    const gr = ctx.createRadialGradient(d.x, d.y, 0, d.x, d.y, d.r);
    gr.addColorStop(0, `rgba(255,230,160,${0.35 * a})`); gr.addColorStop(1, 'rgba(255,230,160,0)');
    ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(d.x, d.y, d.r, d.r * 0.65, 0, 0, TAU); ctx.fill();
    ctx.globalCompositeOperation = 'source-over';
  }
}
function drawZone(z) {
  const k = z.t / z.dur, a = Math.min(1, z.t * 6) * (1 - k * k);
  if (z.poison) { // a low green fog of drifting puffs
    for (let i = 0; i < 6; i++) {
      const ang = (i / 6) * TAU + G.t * 0.6 + (z.seed || 0), rr = z.r * 0.45;
      const x = z.x + Math.cos(ang) * rr, y = z.y + Math.sin(ang) * rr * 0.6, r = z.r * (0.55 + 0.1 * Math.sin(G.t * 3 + i));
      const gr = ctx.createRadialGradient(x, y, 0, x, y, r);
      gr.addColorStop(0, `rgba(${z.col},${0.4 * a})`); gr.addColorStop(1, `rgba(${z.col},0)`);
      ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(x, y, r, r * 0.7, 0, 0, TAU); ctx.fill();
    }
    return;
  }
  const gr = ctx.createRadialGradient(z.x, z.y, 0, z.x, z.y, z.r);
  if (z.fire) {
    ctx.globalCompositeOperation = 'lighter';
    const fl = 0.8 + 0.2 * Math.sin(G.t * 20 + z.x);
    gr.addColorStop(0, `rgba(255,220,120,${0.4 * a * fl})`); gr.addColorStop(0.5, `rgba(${z.col},${0.3 * a * fl})`); gr.addColorStop(1, `rgba(${z.col},0)`);
  } else { gr.addColorStop(0, `rgba(${z.col},${0.35 * a})`); gr.addColorStop(1, `rgba(${z.col},0)`); }
  ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(z.x, z.y, z.r, z.r * 0.7, 0, 0, TAU); ctx.fill();
  ctx.globalCompositeOperation = 'source-over';
}
function drawTrail(s, col, w) {
  const t = s.trail;
  if (!t || t.length < 4) return;
  ctx.globalCompositeOperation = 'lighter'; ctx.lineCap = 'round';
  for (let i = 2; i < t.length; i += 2) {
    ctx.strokeStyle = `rgba(${col},${(i / t.length) * 0.5})`; ctx.lineWidth = w * (i / t.length);
    ctx.beginPath(); ctx.moveTo(t[i - 2], t[i - 1]); ctx.lineTo(t[i], t[i + 1]); ctx.stroke();
  }
  ctx.globalCompositeOperation = 'source-over';
}
function drawShot(s) {
  if (s.k === 'orb') {
    ctx.globalCompositeOperation = 'lighter';
    const R = s.r * (s.evo ? 1.3 : 1);
    const gr = ctx.createRadialGradient(s.x, s.y, 1, s.x, s.y, R * 2.2);
    gr.addColorStop(0, '#ffffff'); gr.addColorStop(0.3, 'rgba(150,215,255,0.9)'); gr.addColorStop(1, 'rgba(60,140,255,0)');
    ctx.fillStyle = gr; ctx.beginPath(); ctx.arc(s.x, s.y, R * 2.2, 0, TAU); ctx.fill();
    ctx.strokeStyle = 'rgba(220,245,255,0.85)'; ctx.lineWidth = 1.5;
    for (let i = 0; i < 6; i++) { const a = s.spin + (i / 6) * TAU; ctx.beginPath(); ctx.moveTo(s.x + Math.cos(a) * R * 0.3, s.y + Math.sin(a) * R * 0.3); ctx.lineTo(s.x + Math.cos(a) * R * 1.3, s.y + Math.sin(a) * R * 1.3); ctx.stroke(); }
    ctx.globalCompositeOperation = 'source-over';
    return;
  }
  if (s.k === 'wave') { // flying crescent of sword energy
    const a = Math.atan2(s.vy, s.vx), fade = Math.min(1, s.life / 0.15), R = 26 * s.size;
    ctx.save(); ctx.translate(s.x, s.y); ctx.rotate(a);
    ctx.globalCompositeOperation = 'lighter';
    for (const [rr, w, c] of [[1, 12, `rgba(255,90,50,${0.45 * fade})`], [0.92, 6, `rgba(255,190,110,${0.8 * fade})`], [0.86, 2.5, `rgba(255,250,235,${fade})`]]) {
      ctx.strokeStyle = c; ctx.lineWidth = w * s.size; ctx.lineCap = 'round';
      ctx.beginPath(); ctx.ellipse(-R * 0.5, 0, R * 0.8 * rr, R * 1.25 * rr, 0, -1.2, 1.2); ctx.stroke();
    }
    ctx.restore(); ctx.globalCompositeOperation = 'source-over';
    return;
  }
  if (s.k === 'shard') {
    const a = Math.atan2(s.vy, s.vx);
    ctx.save(); ctx.translate(s.x, s.y); ctx.rotate(a);
    ctx.globalCompositeOperation = 'lighter';
    ctx.strokeStyle = 'rgba(140,200,255,0.35)'; ctx.lineWidth = 3; ctx.beginPath(); ctx.moveTo(-14, 0); ctx.lineTo(0, 0); ctx.stroke();
    ctx.globalCompositeOperation = 'source-over';
    ctx.fillStyle = '#e8f7ff'; ctx.beginPath(); ctx.moveTo(7, 0); ctx.lineTo(0, -2.5); ctx.lineTo(-5, 0); ctx.lineTo(0, 2.5); ctx.fill();
    ctx.restore();
    return;
  }
  if (s.k === 'phoenix') { // body of flame, beating wings, a streaming tail
    const a = Math.atan2(s.vy, s.vx), z = s.size, flap = Math.sin(s.t * 22);
    ctx.save(); ctx.translate(s.x, s.y); ctx.rotate(a); ctx.scale(z, z);
    ctx.globalCompositeOperation = 'lighter';
    const tail = ctx.createLinearGradient(-90, 0, 0, 0);
    tail.addColorStop(0, 'rgba(255,60,20,0)'); tail.addColorStop(1, 'rgba(255,150,40,0.8)');
    ctx.fillStyle = tail; ctx.beginPath(); ctx.moveTo(0, -6); ctx.quadraticCurveTo(-50, -14 - flap * 4, -95, -4); ctx.quadraticCurveTo(-50, 14 + flap * 4, 0, 6); ctx.fill();
    for (const side of [-1, 1]) {
      const wg = ctx.createLinearGradient(0, 0, -10, side * 40);
      wg.addColorStop(0, 'rgba(255,230,140,0.95)'); wg.addColorStop(1, 'rgba(255,70,20,0.1)');
      ctx.fillStyle = wg; ctx.beginPath(); ctx.moveTo(6, 0);
      ctx.quadraticCurveTo(-4, side * (30 + flap * 14), -26, side * (38 + flap * 18));
      ctx.quadraticCurveTo(-14, side * 12, -16, 0); ctx.fill();
    }
    const body = ctx.createRadialGradient(4, 0, 1, 0, 0, 18);
    body.addColorStop(0, '#fffbe6'); body.addColorStop(0.4, 'rgba(255,190,70,0.95)'); body.addColorStop(1, 'rgba(255,80,20,0)');
    ctx.fillStyle = body; ctx.beginPath(); ctx.ellipse(0, 0, 20, 10, 0, 0, TAU); ctx.fill();
    ctx.restore(); ctx.globalCompositeOperation = 'source-over';
    return;
  }
  if (s.k === 'fly') { // a hovering then darting sword with a pale streak
    drawTrail(s, '170,210,255', 6);
    const a = s.wait > 0 ? -Math.PI / 2 + s.slot * 0.4 : Math.atan2(s.vy, s.vx);
    ctx.save(); ctx.translate(s.x, s.y); ctx.rotate(a);
    ctx.globalCompositeOperation = 'lighter';
    ctx.fillStyle = 'rgba(150,200,255,0.25)'; ctx.beginPath(); ctx.ellipse(2, 0, 20, 6, 0, 0, TAU); ctx.fill();
    ctx.globalCompositeOperation = 'source-over';
    ctx.fillStyle = '#dfe7ee'; ctx.beginPath(); ctx.moveTo(18, 0); ctx.lineTo(-2, -2.6); ctx.lineTo(-2, 2.6); ctx.fill();
    ctx.fillStyle = '#ffffff'; ctx.fillRect(-2, -0.6, 17, 1.2);
    ctx.fillStyle = '#c9a45c'; ctx.fillRect(-4, -5, 2.5, 10);
    ctx.fillStyle = '#3a2a1c'; ctx.fillRect(-11, -1.5, 7, 3);
    ctx.fillStyle = '#b3241c'; ctx.fillRect(-13, -1, 2, 2);
    ctx.restore();
    return;
  }
  if (s.k === 'flask') { // 호리병: a green glass gourd tumbling through the air
    ctx.fillStyle = 'rgba(0,0,0,0.25)'; ctx.beginPath(); ctx.ellipse(s.sx + (s.tx - s.sx) * (1 - s.life / s.dur0), s.sy + (s.ty - s.sy) * (1 - s.life / s.dur0) + 36, 7, 3, 0, 0, TAU); ctx.fill();
    ctx.save(); ctx.translate(s.x, s.y); ctx.rotate(s.spin);
    ctx.fillStyle = 'rgba(120,220,100,0.9)'; ctx.beginPath(); ctx.arc(0, 4, 6, 0, TAU); ctx.fill(); ctx.beginPath(); ctx.arc(0, -4, 4, 0, TAU); ctx.fill();
    ctx.fillStyle = '#e8fbd8'; ctx.fillRect(-2, 1, 2, 3);
    ctx.fillStyle = '#8a5a2a'; ctx.fillRect(-1.5, -10, 3, 3);
    ctx.restore();
    return;
  }
  if (s.k === 'arrow') {
    drawTrail(s, '200,255,220', 3);
    const a = Math.atan2(s.vy, s.vx);
    ctx.save(); ctx.translate(s.x, s.y); ctx.rotate(a);
    ctx.strokeStyle = 'rgba(200,255,220,0.35)'; ctx.lineWidth = 3; ctx.beginPath(); ctx.moveTo(-26, 0); ctx.lineTo(-6, 0); ctx.stroke();
    ctx.fillStyle = '#e9d7a8'; ctx.fillRect(-14, -1, 18, 2);
    ctx.fillStyle = '#e6f6ff'; ctx.beginPath(); ctx.moveTo(9, 0); ctx.lineTo(3, -3.5); ctx.lineTo(3, 3.5); ctx.fill();
    ctx.fillStyle = '#5fbf9a'; ctx.fillRect(-16, -3, 4, 2); ctx.fillRect(-16, 1, 4, 2);
    ctx.restore();
  } else if (s.k === 'fox') {
    ctx.globalCompositeOperation = 'lighter';
    const c = s.burn ? '255,110,200' : '255,150,60';
    const gr = ctx.createRadialGradient(s.x, s.y, 1, s.x, s.y, 16);
    gr.addColorStop(0, '#fff6e0'); gr.addColorStop(0.35, `rgba(${c},0.9)`); gr.addColorStop(1, `rgba(${c},0)`);
    ctx.fillStyle = gr; ctx.beginPath(); ctx.arc(s.x, s.y, 16, 0, TAU); ctx.fill();
    ctx.globalCompositeOperation = 'source-over';
  } else if (s.k === 'whirl') {
    ctx.save(); ctx.translate(s.x, s.y); ctx.rotate(s.spin);
    const r = s.r;
    ctx.fillStyle = 'rgba(200,230,255,0.18)'; ctx.beginPath(); ctx.arc(0, 0, r * 1.3, 0, TAU); ctx.fill();
    ctx.fillStyle = '#cfd6dd'; ctx.strokeStyle = '#4b5560'; ctx.lineWidth = 1.5;
    for (let i = 0; i < 4; i++) { ctx.rotate(TAU / 4); ctx.beginPath(); ctx.moveTo(0, -3); ctx.quadraticCurveTo(r * 0.8, -r * 0.6, r, 0); ctx.lineTo(0, 3); ctx.fill(); ctx.stroke(); }
    ctx.fillStyle = '#7a6232'; ctx.beginPath(); ctx.arc(0, 0, 4, 0, TAU); ctx.fill();
    ctx.restore();
  }
}
function drawTalismans() {
  const w = wget('talisman');
  if (!w || w.on <= 0) return;
  const st = wstats(w), p = G.p, R = 74 * st.area;
  for (let i = 0; i < st.amount; i++) {
    const a = w.ang + (i / st.amount) * TAU, x = p.x + Math.cos(a) * R, y = p.y - 16 + Math.sin(a) * R * 0.85;
    const sz = 14 * st.area;
    ctx.globalCompositeOperation = 'lighter';
    ctx.fillStyle = w.evo ? (i % 2 ? 'rgba(160,190,255,0.35)' : 'rgba(255,190,90,0.4)') : 'rgba(255,90,60,0.3)';
    ctx.beginPath(); ctx.arc(x, y, sz * 1.4, 0, TAU); ctx.fill();
    ctx.globalCompositeOperation = 'source-over';
    // 부적: yellow paper slip with red brush strokes
    ctx.save(); ctx.translate(x, y); ctx.rotate(Math.sin(G.t * 6 + i) * 0.25);
    ctx.fillStyle = '#f2d36b'; ctx.fillRect(-sz * 0.38, -sz * 0.7, sz * 0.76, sz * 1.4);
    ctx.strokeStyle = '#b3241c'; ctx.lineWidth = 1.6;
    ctx.beginPath(); ctx.moveTo(0, -sz * 0.55); ctx.lineTo(0, sz * 0.5); ctx.moveTo(-sz * 0.22, -sz * 0.25); ctx.lineTo(sz * 0.22, -sz * 0.25);
    ctx.moveTo(-sz * 0.2, sz * 0.05); ctx.lineTo(sz * 0.2, sz * 0.2); ctx.stroke();
    ctx.restore();
  }
}
function drawFx(f) {
  const p = G.p, k = f.t / f.dur;
  switch (f.k) {
    case 'swing': { // sword trail: a crescent that sweeps around the body, thick at the blade, thin at the tail
      const cx = p.x, cy = p.y - 20, sq = 0.78, sweepEnd = 0.55;
      const u = Math.min(1, f.t / (f.dur * sweepEnd)), ease = 1 - (1 - u) * (1 - u) * (1 - u);
      const fade = f.t < f.dur * sweepEnd ? 1 : 1 - (f.t - f.dur * sweepEnd) / (f.dur * (1 - sweepEnd));
      const sgn = f.side, a0 = f.a - f.half * sgn, head = a0 + 2 * f.half * sgn * ease;
      const trail = Math.min(Math.abs(head - a0), f.evo ? 4.2 : 1.9);
      const N = 18, R = f.R * 0.82, col = f.evo ? '255,215,140' : '255,96,52';
      const pt = (s, r) => { const th = head - sgn * trail * (1 - s); return [cx + Math.cos(th) * r, cy + Math.sin(th) * r * sq]; };
      const outer = (s) => R * (0.9 + 0.1 * s), inner = (s) => R * (0.9 - 0.3 * Math.pow(s, 1.6));
      ctx.globalCompositeOperation = 'lighter';
      for (let i = 0; i < N; i++) {
        const s0 = i / N, s1 = (i + 1) / N;
        ctx.fillStyle = `rgba(${col},${fade * s1 * s1 * 0.95})`;
        const [x0, y0] = pt(s0, outer(s0)), [x1, y1] = pt(s1, outer(s1)), [x2, y2] = pt(s1, inner(s1)), [x3, y3] = pt(s0, inner(s0));
        ctx.beginPath(); ctx.moveTo(x0, y0); ctx.lineTo(x1, y1); ctx.lineTo(x2, y2); ctx.lineTo(x3, y3); ctx.closePath(); ctx.fill();
      }
      ctx.strokeStyle = `rgba(255,244,220,${fade * 0.95})`; ctx.lineWidth = 2.5; ctx.lineCap = 'round';
      ctx.beginPath();
      for (let i = 0; i <= N; i++) { const s = i / N; if (s < 0.35) continue; const [x, y] = pt(s, outer(s)); if (s < 0.36) ctx.moveTo(x, y); else ctx.lineTo(x, y); }
      ctx.stroke();
      ctx.globalCompositeOperation = 'source-over';
      break;
    }
    case 'twang': { // bowstring snap at the release point
      ctx.globalCompositeOperation = 'lighter';
      ctx.strokeStyle = `rgba(200,255,230,${1 - k})`; ctx.lineWidth = 2;
      for (const d of [-0.5, 0, 0.5]) {
        const a = f.a + Math.PI + d, r0 = 4 + 10 * k, r1 = 10 + 14 * k;
        ctx.beginPath(); ctx.moveTo(f.x + Math.cos(a) * r0, f.y + Math.sin(a) * r0); ctx.lineTo(f.x + Math.cos(a) * r1, f.y + Math.sin(a) * r1); ctx.stroke();
      }
      ctx.globalCompositeOperation = 'source-over';
      break;
    }
    case 'claw': { // a foe's club/claw connecting
      ctx.save(); ctx.translate(f.x, f.y); ctx.rotate(f.a); ctx.scale(f.s, f.s);
      ctx.strokeStyle = `rgba(255,235,220,${0.85 * (1 - k)})`; ctx.lineWidth = 2; ctx.lineCap = 'round';
      for (let i = -1; i <= 1; i++) { ctx.beginPath(); ctx.arc(-6, i * 5, 12 + 4 * k, -0.7, 0.7); ctx.stroke(); }
      ctx.restore();
      break;
    }
    case 'ring': {
      const x = f.follow ? p.x : f.x, y = f.follow ? p.y - 14 : f.y;
      ctx.globalCompositeOperation = 'lighter';
      ctx.strokeStyle = `rgba(${f.col},${1 - k})`; ctx.lineWidth = 14 * (1 - k) + 2;
      ctx.beginPath(); ctx.ellipse(x, y, f.r * (0.5 + 0.5 * k), f.r * 0.8 * (0.5 + 0.5 * k), 0, 0, TAU); ctx.stroke();
      ctx.globalCompositeOperation = 'source-over';
      break;
    }
    case 'boom': {
      ctx.globalCompositeOperation = 'lighter';
      const r = f.r * (0.4 + 0.6 * k);
      const gr = ctx.createRadialGradient(f.x, f.y, 0, f.x, f.y, r);
      gr.addColorStop(0, `rgba(255,250,220,${1 - k})`); gr.addColorStop(0.5, `rgba(${f.col},${0.7 * (1 - k)})`); gr.addColorStop(1, `rgba(${f.col},0)`);
      ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(f.x, f.y, r, r * 0.8, 0, 0, TAU); ctx.fill();
      if (k < 0.35) { ctx.fillStyle = `rgba(255,255,255,${0.9 * (1 - k / 0.35)})`; ctx.beginPath(); ctx.ellipse(f.x, f.y, f.r * 0.35, f.r * 0.28, 0, 0, TAU); ctx.fill(); }
      ctx.strokeStyle = `rgba(${f.col},${0.7 * (1 - k)})`; ctx.lineWidth = 3 * (1 - k) + 0.5;
      ctx.beginPath(); ctx.ellipse(f.x, f.y, f.r * (0.6 + 0.7 * k), f.r * 0.8 * (0.6 + 0.7 * k), 0, 0, TAU); ctx.stroke();
      ctx.globalCompositeOperation = 'source-over';
      break;
    }
    case 'bolt': case 'chain': {
      const x1 = f.k === 'bolt' ? f.x + 20 : f.x1, y1 = f.k === 'bolt' ? f.y - 420 : f.y1, x2 = f.k === 'bolt' ? f.x : f.x2, y2 = f.k === 'bolt' ? f.y : f.y2;
      ctx.globalCompositeOperation = 'lighter';
      for (const [w, c] of [[16, `rgba(90,140,255,${0.25 * (1 - k)})`], [8, `rgba(130,180,255,${0.55 * (1 - k)})`], [3, `rgba(245,250,255,${1 - k})`]]) {
        ctx.strokeStyle = c; ctx.lineWidth = w; ctx.beginPath(); ctx.moveTo(x1, y1);
        const n = 9;
        for (let i = 1; i < n; i++) {
          const t = i / n, j = (hash(i, Math.floor(f.t * 30), f.seed | 0 || 3) - 0.5) * 30;
          ctx.lineTo(x1 + (x2 - x1) * t + j, y1 + (y2 - y1) * t + j * 0.3);
        }
        ctx.lineTo(x2, y2); ctx.stroke();
      }
      if (f.k === 'bolt') {
        ctx.fillStyle = `rgba(200,225,255,${0.6 * (1 - k)})`; ctx.beginPath(); ctx.ellipse(x2, y2 + 10, 40, 16, 0, 0, TAU); ctx.fill();
        ctx.strokeStyle = `rgba(200,230,255,${0.7 * (1 - k)})`; ctx.lineWidth = 1.5; // side forks
        for (let b = 0; b < 3; b++) {
          const t0 = 0.3 + b * 0.2, bx = x1 + (x2 - x1) * t0, by = y1 + (y2 - y1) * t0, dir = hash(b, 7, f.seed | 0) < 0.5 ? -1 : 1;
          ctx.beginPath(); ctx.moveTo(bx, by); ctx.lineTo(bx + dir * 22, by + 26); ctx.lineTo(bx + dir * 30, by + 54); ctx.stroke();
        }
      }
      ctx.globalCompositeOperation = 'source-over';
      break;
    }
    case 'meteor': {
      const y = f.y - 520 * (1 - k), x = f.x - 260 * (1 - k);
      ctx.globalCompositeOperation = 'lighter';
      const c = f.evo ? '170,110,255' : '255,140,50';
      ctx.strokeStyle = `rgba(${c},0.5)`; ctx.lineWidth = 10; ctx.beginPath(); ctx.moveTo(x - 120, y - 240); ctx.lineTo(x, y); ctx.stroke();
      const gr = ctx.createRadialGradient(x, y, 1, x, y, 22);
      gr.addColorStop(0, '#fffbe8'); gr.addColorStop(0.4, `rgba(${c},0.9)`); gr.addColorStop(1, `rgba(${c},0)`);
      ctx.fillStyle = gr; ctx.beginPath(); ctx.arc(x, y, 22, 0, TAU); ctx.fill();
      ctx.globalCompositeOperation = 'source-over';
      break;
    }
    case 'rainArrow': {
      const y = f.y - 200 * (1 - k);
      ctx.strokeStyle = 'rgba(220,255,230,0.8)'; ctx.lineWidth = 2;
      ctx.beginPath(); ctx.moveTo(f.x - 30 * (1 - k) - 10, y - 24); ctx.lineTo(f.x - 30 * (1 - k), y); ctx.stroke();
      break;
    }
    case 'spark': {
      const a = 1 - k, sz = f.sz || 3; ctx.fillStyle = f.col; ctx.globalAlpha = a; ctx.fillRect(f.x - sz / 2, f.y - sz / 2, sz, sz); ctx.globalAlpha = 1;
      break;
    }
    case 'hit': { // a quick four-point spark where the blow lands
      ctx.globalCompositeOperation = 'lighter';
      ctx.strokeStyle = f.crit ? `rgba(255,210,110,${1 - k})` : `rgba(255,255,255,${0.9 * (1 - k)})`; ctx.lineWidth = f.crit ? 2.5 : 1.6;
      const r0 = 2 + 6 * k, r1 = (f.crit ? 20 : 11) + 8 * k;
      if (f.ka !== undefined && !Number.isNaN(f.ka)) { // a slash streak along the blow
        ctx.strokeStyle = `rgba(255,${f.crit ? 200 : 240},${f.crit ? 120 : 230},${0.8 * (1 - k)})`; ctx.lineWidth = (f.crit ? 4 : 2.5) * (1 - k);
        const ca = Math.cos(f.ka + 0.6), sa = Math.sin(f.ka + 0.6), L = f.crit ? 22 : 14;
        ctx.beginPath(); ctx.moveTo(f.x - ca * L, f.y - sa * L); ctx.lineTo(f.x + ca * L, f.y + sa * L); ctx.stroke();
        ctx.strokeStyle = f.crit ? `rgba(255,210,110,${1 - k})` : `rgba(255,255,255,${0.9 * (1 - k)})`; ctx.lineWidth = f.crit ? 2.5 : 1.6;
      }
      ctx.beginPath();
      for (let i = 0; i < 4; i++) { const a = f.a + (i * Math.PI) / 2; ctx.moveTo(f.x + Math.cos(a) * r0, f.y + Math.sin(a) * r0); ctx.lineTo(f.x + Math.cos(a) * r1, f.y + Math.sin(a) * r1); }
      ctx.stroke();
      ctx.globalCompositeOperation = 'source-over';
      break;
    }
    case 'quake': {
      const r = f.R * (0.15 + 0.85 * (1 - (1 - k) * (1 - k)));
      ctx.strokeStyle = f.evo ? `rgba(255,200,110,${0.8 * (1 - k)})` : `rgba(210,170,120,${0.75 * (1 - k)})`; ctx.lineWidth = 12 * (1 - k) + 2;
      ctx.beginPath(); ctx.ellipse(f.x, f.y, r, r * 0.65, 0, 0, TAU); ctx.stroke();
      ctx.strokeStyle = `rgba(90,70,50,${0.5 * (1 - k)})`; ctx.lineWidth = 20 * (1 - k);
      ctx.beginPath(); ctx.ellipse(f.x, f.y, r * 0.8, r * 0.52, 0, 0, TAU); ctx.stroke();
      break;
    }
    case 'pillar': { // a shaft of light from the sky
      const grow = Math.min(1, k * 6), fade = k < 0.5 ? 1 : 1 - (k - 0.5) / 0.5, w = f.r * 0.75 * (0.6 + 0.4 * grow) * (0.4 + 0.6 * fade);
      ctx.globalCompositeOperation = 'lighter';
      const top = f.y - 720;
      const lg = ctx.createLinearGradient(f.x - w, 0, f.x + w, 0);
      lg.addColorStop(0, 'rgba(255,220,140,0)'); lg.addColorStop(0.35, `rgba(255,230,160,${0.55 * fade})`); lg.addColorStop(0.5, `rgba(255,255,240,${0.95 * fade})`);
      lg.addColorStop(0.65, `rgba(255,230,160,${0.55 * fade})`); lg.addColorStop(1, 'rgba(255,220,140,0)');
      ctx.fillStyle = lg; ctx.fillRect(f.x - w, top, w * 2, (f.y - top) * grow);
      const gr = ctx.createRadialGradient(f.x, f.y, 0, f.x, f.y, f.r * 1.2);
      gr.addColorStop(0, `rgba(255,250,220,${0.8 * fade})`); gr.addColorStop(1, 'rgba(255,220,140,0)');
      ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(f.x, f.y, f.r * 1.2, f.r * 0.75, 0, 0, TAU); ctx.fill();
      ctx.globalCompositeOperation = 'source-over';
      break;
    }
    case 'mote': {
      ctx.globalCompositeOperation = 'lighter';
      ctx.fillStyle = `rgba(255,235,170,${1 - k})`; ctx.beginPath(); ctx.arc(f.x, f.y, 2.2 * (1 - k) + 0.8, 0, TAU); ctx.fill();
      ctx.globalCompositeOperation = 'source-over';
      break;
    }
    case 'feather': {
      ctx.save(); ctx.translate(f.x, f.y); ctx.rotate(f.r);
      ctx.globalCompositeOperation = 'lighter';
      ctx.fillStyle = `rgba(255,${150 + 80 * (1 - k)},60,${0.8 * (1 - k)})`; ctx.beginPath(); ctx.ellipse(0, 0, 5, 1.8, 0, 0, TAU); ctx.fill();
      ctx.restore(); ctx.globalCompositeOperation = 'source-over';
      break;
    }
    case 'snow': {
      ctx.strokeStyle = `rgba(235,248,255,${0.9 * Math.sin(k * Math.PI)})`; ctx.lineWidth = 1;
      ctx.beginPath(); ctx.moveTo(f.x - 2.5, f.y); ctx.lineTo(f.x + 2.5, f.y); ctx.moveTo(f.x, f.y - 2.5); ctx.lineTo(f.x, f.y + 2.5); ctx.stroke();
      break;
    }
    case 'bubble': {
      ctx.strokeStyle = `rgba(190,250,150,${0.8 * (1 - k)})`; ctx.lineWidth = 1;
      ctx.beginPath(); ctx.arc(f.x, f.y, 2 + 3 * k, 0, TAU); ctx.stroke();
      break;
    }
    case 'flash': case 'ghost': case 'corpse': break; // drawn elsewhere
    case 'soul': { // a wisp of the spirit leaving the body
      ctx.globalCompositeOperation = 'lighter';
      const a = 1 - k, r = 7 * (1 - k * 0.5);
      const gr = ctx.createRadialGradient(f.x, f.y, 0, f.x, f.y, r * 2);
      gr.addColorStop(0, `rgba(230,245,255,${0.8 * a})`); gr.addColorStop(0.4, `rgba(${f.col},${0.5 * a})`); gr.addColorStop(1, `rgba(${f.col},0)`);
      ctx.fillStyle = gr; ctx.beginPath(); ctx.ellipse(f.x + Math.sin(f.t * 12) * 3, f.y, r, r * 1.8, 0, 0, TAU); ctx.fill();
      ctx.globalCompositeOperation = 'source-over';
      break;
    }
    case 'spike': { // a cluster of ice shards punching up out of the ground, then shattering
      const rise = Math.min(1, k * 5), fade = k < 0.6 ? 1 : 1 - (k - 0.6) / 0.4, h = 30 * f.s * rise;
      ctx.globalCompositeOperation = 'lighter';
      ctx.fillStyle = `rgba(150,210,255,${0.35 * fade})`; ctx.beginPath(); ctx.ellipse(f.x, f.y, 16 * f.s, 6 * f.s, 0, 0, TAU); ctx.fill();
      ctx.globalCompositeOperation = 'source-over';
      for (const [dx, hh, w] of [[-6, 0.7, 5], [0, 1, 7], [6, 0.6, 5]]) {
        ctx.fillStyle = `rgba(210,240,255,${0.9 * fade})`;
        ctx.beginPath(); ctx.moveTo(f.x + dx * f.s - w * f.s * 0.5, f.y); ctx.lineTo(f.x + dx * f.s * 1.3, f.y - h * hh); ctx.lineTo(f.x + dx * f.s + w * f.s * 0.5, f.y); ctx.fill();
        ctx.fillStyle = `rgba(120,180,240,${0.7 * fade})`;
        ctx.beginPath(); ctx.moveTo(f.x + dx * f.s * 1.3, f.y - h * hh); ctx.lineTo(f.x + dx * f.s + w * f.s * 0.5, f.y); ctx.lineTo(f.x + dx * f.s, f.y); ctx.fill();
      }
      break;
    }
    case 'chestburst': { // light column and turning rays where a chest bursts open
      const fade = k < 0.5 ? 1 : 1 - (k - 0.5) / 0.5;
      ctx.globalCompositeOperation = 'lighter';
      const lg = ctx.createLinearGradient(f.x - 30, 0, f.x + 30, 0);
      lg.addColorStop(0, 'rgba(255,215,120,0)'); lg.addColorStop(0.5, `rgba(255,240,190,${0.8 * fade})`); lg.addColorStop(1, 'rgba(255,215,120,0)');
      ctx.fillStyle = lg; ctx.fillRect(f.x - 30, f.y - 500, 60, 500);
      ctx.save(); ctx.translate(f.x, f.y - 12); ctx.rotate(f.t * 2.5);
      for (let i = 0; i < 10; i++) {
        ctx.rotate(TAU / 10);
        ctx.fillStyle = `rgba(255,220,140,${0.35 * fade})`;
        ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(-6, -90 - 40 * k); ctx.lineTo(6, -90 - 40 * k); ctx.fill();
      }
      ctx.restore(); ctx.globalCompositeOperation = 'source-over';
      break;
    }
    case 'reel': { // a small slot window over a broken jar
      const fade = f.t > f.dur - 0.2 ? (f.dur - f.t) / 0.2 : 1, sz = 26, x = f.x, y = f.y - Math.min(1, f.t * 8) * 6;
      ctx.globalAlpha = fade;
      ctx.fillStyle = 'rgba(12,10,16,0.85)'; ctx.fillRect(x - sz / 2 - 3, y - sz / 2 - 3, sz + 6, sz + 6);
      ctx.strokeStyle = f.done ? '#ffcf7a' : '#7a6232'; ctx.lineWidth = 1.5; ctx.strokeRect(x - sz / 2 - 3, y - sz / 2 - 3, sz + 6, sz + 6);
      const list = Object.values(ITEM_ICON);
      const name = f.done ? ITEM_ICON[f.drops[0][0]] : list[(Math.floor(f.t * 22) + f.seed) % list.length];
      const im = icon(name), pop = f.done ? 1 + 0.4 * Math.max(0, 1 - (f.t - f.stopAt) * 6) : 1, d = sz * pop;
      if (im.complete && im.naturalWidth) {
        if (!f.done) { ctx.save(); ctx.beginPath(); ctx.rect(x - sz / 2, y - sz / 2, sz, sz); ctx.clip(); ctx.drawImage(im, x - d / 2, y - d / 2 + ((f.t * 400) % sz) - sz / 2, d, d); ctx.restore(); }
        else ctx.drawImage(im, x - d / 2, y - d / 2, d, d);
      }
      if (f.done && f.drops.length > 1) { ctx.font = '700 11px "Gowun Dodum", sans-serif'; ctx.textAlign = 'center'; ctx.lineWidth = 3; ctx.strokeStyle = '#000'; ctx.strokeText('×2', x + sz / 2 + 4, y - sz / 2); ctx.fillStyle = '#ffcf7a'; ctx.fillText('×2', x + sz / 2 + 4, y - sz / 2); }
      ctx.globalAlpha = 1;
      break;
    }
    case 'smoke': {
      const r = f.r * (0.6 + 0.8 * k);
      ctx.fillStyle = `rgba(40,34,32,${0.35 * (1 - k)})`; ctx.beginPath(); ctx.arc(f.x, f.y, r, 0, TAU); ctx.fill();
      break;
    }
  }
}

function drawHUD() {
  const top = 0, pad = 10;
  // xp bar across the top
  ctx.fillStyle = 'rgba(8,6,10,0.85)'; ctx.fillRect(0, top, SW, 16);
  const pct = clamp(G.xp / G.next, 0, 1);
  const gr = ctx.createLinearGradient(0, 0, SW, 0); gr.addColorStop(0, '#3a6fd1'); gr.addColorStop(1, '#8ac8ff');
  ctx.fillStyle = gr; ctx.fillRect(0, top + 2, SW * pct, 12);
  ctx.font = '700 12px "Gowun Dodum", sans-serif'; ctx.textAlign = 'right'; ctx.textBaseline = 'middle';
  ctx.fillStyle = '#efe6cf'; ctx.fillText(`Lv.${G.lvl}`, SW - pad, top + 8);
  // timer
  ctx.textAlign = 'center'; ctx.font = '700 26px "Gowun Batang", serif';
  ctx.lineWidth = 4; ctx.strokeStyle = 'rgba(0,0,0,0.8)';
  const tt = fmtTime(Math.min(G.t, 5999));
  ctx.strokeText(tt, SW / 2, 40); ctx.fillStyle = G.t >= FLOOR_LEN && !G.portal ? '#ff6a5a' : '#e9d7a8'; ctx.fillText(tt, SW / 2, 40);
  { // which floor, and what is left to do on it
    ctx.font = '700 12px "Gowun Batang", serif'; ctx.lineWidth = 3;
    const fl = `지하 ${G.floor}층 · ${G.stage.name}`;
    if (!G.boss) { ctx.strokeText(fl, SW / 2, 62); ctx.fillStyle = '#c8b8e8'; ctx.fillText(fl, SW / 2, 62); }
    if (G.portal && !G.boss) {
      ctx.font = '700 13px "Gowun Batang", serif'; const pl = '하강의 문이 열렸다';
      ctx.strokeText(pl, SW / 2, 78); ctx.fillStyle = `rgba(210,180,255,${0.7 + 0.3 * Math.sin(G.t * 5)})`; ctx.fillText(pl, SW / 2, 78);
    }
    ctx.font = '700 26px "Gowun Batang", serif'; ctx.lineWidth = 4;
  }
  // kills & coins
  ctx.font = '13px "Gowun Dodum", sans-serif'; ctx.textAlign = 'right';
  const right = SW - 56;
  const ks = `처치 ${fmt(G.kills)}`, gs = `엽전 ${fmt(G.gold)}`;
  ctx.strokeText(ks, right, 34); ctx.fillStyle = '#efe6cf'; ctx.fillText(ks, right, 34);
  ctx.strokeText(gs, right, 52); ctx.fillStyle = '#e8c35a'; ctx.fillText(gs, right, 52);
  // chain counter
  if (G.combo >= 5) {
    const pop = 1 + (G.comboPop || 0) * 2.2, tier = G.combo >= 200 ? '#ff6a3a' : G.combo >= 100 ? '#ffb43a' : G.combo >= 50 ? '#ffe08a' : '#efe6cf';
    ctx.save(); ctx.translate(SW - 16, 92); ctx.scale(pop, pop);
    ctx.textAlign = 'right'; ctx.font = '700 30px "Gowun Batang", serif'; ctx.lineWidth = 5; ctx.strokeStyle = 'rgba(0,0,0,0.85)';
    ctx.strokeText(G.combo, 0, 0); ctx.fillStyle = tier; ctx.fillText(G.combo, 0, 0);
    ctx.restore();
    ctx.textAlign = 'right'; ctx.font = '700 12px "Gowun Dodum", sans-serif'; ctx.lineWidth = 3;
    const sub = `연격 · 경험치 +${Math.round(Math.min(G.combo, 500) / 10)}%`;
    ctx.strokeText(sub, SW - 16, 114); ctx.fillStyle = '#efe6cf'; ctx.fillText(sub, SW - 16, 114);
    ctx.fillStyle = 'rgba(0,0,0,0.6)'; ctx.fillRect(SW - 96, 122, 80, 3);
    ctx.fillStyle = tier; ctx.fillRect(SW - 96, 122, 80 * clamp(G.comboT / 2.2, 0, 1), 3);
  }
  { // timed effects under the clock
    const tags = [];
    if (G.room) tags.push([`균열 · ${ROOMS[G.room.kind].name} ${Math.ceil(G.room.t)}초`, '#ffe6a0']);
    if (G.blood > 0) tags.push([`혈월 ${Math.ceil(G.blood)}초`, '#ff6a6a']);
    if (G.frenzy > 0) tags.push([`광폭 ${Math.ceil(G.frenzy)}초`, '#ff9a5a']);
    if (G.freezeT > 0) tags.push([`정지 ${Math.ceil(G.freezeT)}초`, '#9ee0ff']);
    ctx.textAlign = 'center'; ctx.font = '700 13px "Gowun Batang", serif'; ctx.lineWidth = 3;
    tags.forEach(([t, c], i) => { const y = (G.boss ? 100 : G.portal ? 96 : 80) + i * 17; ctx.strokeText(t, SW / 2, y); ctx.fillStyle = c; ctx.fillText(t, SW / 2, y); });
  }
  // weapon & passive slots
  let x = pad, y = 24;
  const sz = SW < 500 ? 24 : 28;
  for (const w of G.weapons) {
    const d = WEAPONS[w.id];
    slot(icon(w.evo ? d.evoIcon : d.icon), x, y, sz, w.evo ? '#ffcf7a' : 'rgba(233,215,168,0.4)', w.lv);
    x += sz + 3;
  }
  for (const f of G.fusions) { slot(drawnImg('fu_' + f.id, () => fusionIcon(f)), x, y, sz, '#ff9a5a', ''); x += sz + 3; }
  if (G.pet) { slot(drawnImg('pet_' + G.pet.id, () => petIcon(G.pet.id)), x, y, sz, '#8affc4', G.pet.lv); x += sz + 3; }
  x = pad; y += sz + 4;
  for (const [id, lv] of Object.entries(G.passives)) { slot(icon(PASSIVES[id].icon), x, y, sz * 0.8, 'rgba(233,215,168,0.25)', Math.round(lv * 10) / 10); x += sz * 0.8 + 3; }
  // boss bar
  if (G.boss) {
    const b = G.boss, bw = Math.min(420, SW - 40), bx = (SW - bw) / 2, by = 62;
    ctx.fillStyle = 'rgba(0,0,0,0.75)'; ctx.fillRect(bx - 2, by - 2, bw + 4, 12);
    ctx.fillStyle = '#c3272b'; ctx.fillRect(bx, by, bw * clamp(b.hp / b.maxhp, 0, 1), 8);
    ctx.font = '700 13px "Gowun Batang", serif'; ctx.textAlign = 'center';
    const bn = b.d.name + (b.phase >= 3 ? ' · 광란' : b.phase >= 2 ? ' · 격노' : '');
    ctx.strokeText(bn, SW / 2, by + 22); ctx.fillStyle = b.phase >= 2 ? '#ff8a6a' : '#ffd0c0'; ctx.fillText(bn, SW / 2, by + 22);
    ctx.fillStyle = 'rgba(255,255,255,0.5)'; for (const m of [0.6, 0.3]) ctx.fillRect(bx + bw * m - 1, by - 2, 2, 12);
  }
}
function slot(im, x, y, s, border, lv) {
  ctx.fillStyle = 'rgba(8,6,10,0.75)'; ctx.fillRect(x, y, s, s);
  if (im.complete && im.naturalWidth) ctx.drawImage(im, x + 1, y + 1, s - 2, s - 2);
  ctx.strokeStyle = border; ctx.lineWidth = 1; ctx.strokeRect(x + 0.5, y + 0.5, s - 1, s - 1);
  ctx.font = '700 10px "Gowun Dodum", sans-serif'; ctx.textAlign = 'right'; ctx.textBaseline = 'bottom';
  ctx.lineWidth = 3; ctx.strokeStyle = '#000'; ctx.strokeText(lv, x + s - 1, y + s); ctx.fillStyle = '#fff'; ctx.fillText(lv, x + s - 1, y + s);
  ctx.textBaseline = 'middle';
}

// title backdrop: a slow parade of the foes under the eclipse
const parade = [];
function drawTitleBackdrop() {
  const t = performance.now() / 1000;
  ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
  ctx.imageSmoothingEnabled = false;
  if (groundPat) { ctx.save(); ctx.translate(-(t * 20) % 256, 0); ctx.fillStyle = groundPat; ctx.fillRect(0, 0, SW + 256, SH); ctx.restore(); }
  if (!parade.length) {
    const ids = ['imp', 'wolf', 'gangsi', 'skel', 'boar', 'dok', 'liz', 'big', 'wraith'];
    for (let i = 0; i < 26; i++) parade.push({ id: pick(ids), x: Math.random(), y: 0.45 + Math.random() * 0.55, sp: rand(0.02, 0.05) });
    parade.sort((a, b) => a.y - b.y);
  }
  for (const f of parade) {
    const d = FOES[f.id], x = ((f.x + t * f.sp) % 1.2 - 0.1) * SW, y = f.y * SH;
    const img = d.tint ? variant(d.sheet, d.tint) : IMG[d.sheet];
    shadow(x, y, 12 * d.s * 1.4);
    drawSprite(d.sheet, x, y, d.s * 1.4, 11, 1 + Math.floor(t * 8 + f.x * 10) % 8, img);
  }
  const vg = ctx.createRadialGradient(SW / 2, SH * 0.35, 40, SW / 2, SH * 0.5, Math.hypot(SW, SH) * 0.7);
  vg.addColorStop(0, 'rgba(10,4,16,0.35)'); vg.addColorStop(1, 'rgba(10,4,16,0.92)');
  ctx.fillStyle = vg; ctx.fillRect(0, 0, SW, SH);
}

// ---------------------------------------------------------------- menus
function refreshTitle() {
  $('tGold').textContent = fmt(save.gold);
  $('tBest').textContent = save.best ? `${save.best.floor ? `지하 ${save.best.floor}층 · ` : ''}${fmtTime(save.best.t)} · ${fmt(save.best.kills)}처치` : '—';
  const s = save.sound ? '소리 켜짐' : '소리 꺼짐';
  $('sndBtn').textContent = s; $('sndBtn2').textContent = s;
}
function buildStages() {
  const box = $('stages'); box.innerHTML = '';
  for (const st of STAGES) {
    const open = stageOpen(st), b = document.createElement('button');
    b.className = 'stage' + (save.stage === st.id ? ' sel' : '') + (open ? '' : ' locked');
    const best = save.stats.best[st.id], clear = save.stats.clears[st.id];
    b.innerHTML = `<span class="st-sub">${st.sub}</span><b>${st.name}</b><span class="st-diff">${'●'.repeat(st.diff)}${'○'.repeat(4 - st.diff)} · 엽전 ×${st.gold}</span>` +
      `<span class="st-desc">${open ? st.desc : '잠김 · ' + st.unlock.text}</span><span class="st-rec">${clear ? '정복함' : best ? '최고 ' + fmtTime(best) : '&nbsp;'}</span>`;
    b.onclick = () => { if (!open) { toast(`<small>잠긴 밤</small>${st.unlock.text}`); return; } save.stage = st.id; persist(); buildStages(); };
    box.appendChild(b);
  }
}
function buildHeroes() {
  buildStages();
  const box = $('heroes'); box.innerHTML = '';
  for (const h of HEROES) {
    const b = document.createElement('button'), own = heroOwned(h);
    b.className = 'hero' + (save.hero === h.id ? ' sel' : '') + (own ? '' : ' locked');
    const wd = WEAPONS[h.weapon];
    b.innerHTML = `<canvas width="96" height="96" data-sheet="${h.sheet}"></canvas><h3>${h.name}</h3><p>${h.desc}</p><div class="wpn"><img src="${ICON(wd.icon)}" alt="">${wd.name}</div>` +
      `<div class="perk">${own ? h.perk : `잠김 · 엽전 ${h.price}냥으로 해금`}</div>`;
    b.onclick = () => {
      if (!own) {
        if (save.gold < h.price) { toast(`<small>엽전이 모자란다</small>${h.name} 해금에 ${h.price}냥 필요 (보유 ${fmt(save.gold)}냥)`); return; }
        save.gold -= h.price; save.owned[h.id] = true; SND.init(); SND.chest(); toast(`<small>새 각성자</small>${h.name}이(가) 합류했다`);
      }
      save.hero = h.id; persist(); buildHeroes();
    };
    b.ondblclick = () => { if (heroOwned(h)) { save.hero = h.id; startRun(); } };
    box.appendChild(b);
  }
}
function buildAch() {
  const done = ACHS.filter(([id]) => save.ach[id]).length;
  $('achCount').textContent = `${done} / ${ACHS.length}`;
  $('achList').innerHTML = ACHS.map(([id, name, desc, prog, reward]) => {
    const [cur, goal] = prog(save.stats), ok = !!save.ach[id], pct = Math.min(1, cur / goal);
    return `<div class="ach${ok ? ' ok' : ''}"><div><b>${name}</b><span>${desc}</span><div class="bar"><i style="width:${(pct * 100).toFixed(0)}%"></i></div></div><em>${ok ? '달성' : `${fmt(Math.min(cur, goal))} / ${fmt(goal)}`}<br>${reward}냥</em></div>`;
  }).join('');
}
function buildDex() {
  const ids = dexFoes(), seen = ids.filter((id) => save.dex[id]).length;
  $('dexCount').textContent = `${seen} / ${ids.length}`;
  const box = $('dexList'); box.innerHTML = '';
  for (const id of ids) {
    const d = FOES[id], n = save.dex[id] || 0, card = document.createElement('div');
    card.className = 'dexcard' + (n ? '' : ' unknown') + (d.boss ? ' boss' : '');
    card.innerHTML = `<canvas width="88" height="88"></canvas><b>${n ? d.name : '???'}</b><span>${n ? `처치 ${fmt(n)}` : '아직 만나지 못했다'}</span>`;
    box.appendChild(card);
    const g = card.querySelector('canvas').getContext('2d'); g.imageSmoothingEnabled = false;
    const sc = d.boss ? 1.05 : 1.3;
    drawSprite(d.sheet, 44, 84, sc, 10, 0, n ? null : variant(d.sheet, 'rgba(10,8,14,1)'), g);
  }
}
function buildSettings() {
  $('optShake').checked = save.opt.shake; $('optNums').checked = save.opt.nums;
  $('optMusic').value = Math.round(save.opt.mvol * 100); $('optSfx').value = Math.round(save.opt.svol * 100);
}
let settingsBack = 'title';
function animateHeroes() {
  if ($('select').hidden) return;
  const t = performance.now() / 1000;
  for (const c of document.querySelectorAll('#heroes canvas')) {
    const g = c.getContext('2d'), sh = c.dataset.sheet, info = sheetInfo(sh);
    g.clearRect(0, 0, 96, 96); g.imageSmoothingEnabled = false;
    if (!IMG[sh]) continue;
    drawSprite(sh, 48, 92, info.px ? 1.95 : info.smooth ? info.hero * 1.45 : info.F === 96 ? 1.45 : 1.5, 10, 1 + Math.floor(t * (info.wfps || 9)) % info.walk, null, g);
  }
}
let ptSel = null;
function ptLayout() {
  const cv = $('ptCv'), wrap = cv.parentElement, size = Math.min(wrap.clientWidth || 600, 600), dpr = Math.min(2, window.devicePixelRatio || 1);
  if (cv.width !== Math.round(size * dpr)) { cv.width = cv.height = Math.round(size * dpr); cv.style.width = cv.style.height = size + 'px'; }
  return { size, dpr, u: size / 24.5, cx: size / 2, cy: size / 2 + size * 0.02 };
}
const ptPos = (n, L) => [L.cx + Math.cos(n.a) * n.r * L.u, L.cy + Math.sin(n.a) * n.r * L.u];
const ptRad = (n, L) => L.u * (n.id === 'root' ? 0.85 : n.big ? 0.62 : 0.46);
function drawPTree() {
  if ($('shop').hidden) return;
  const cv = $('ptCv'), L = ptLayout(), g = cv.getContext('2d'), t = performance.now() / 1000;
  g.setTransform(L.dpr, 0, 0, L.dpr, 0, 0); g.clearRect(0, 0, L.size, L.size);
  g.font = `700 ${Math.round(L.u * 0.62)}px "Gowun Batang", serif`; g.textAlign = 'center'; g.textBaseline = 'middle';
  PT_BRANCHES.forEach((b, i) => { const a = -Math.PI / 2 + (i * TAU) / PT_BRANCHES.length, r = 11.4 * L.u; g.fillStyle = b.col; g.fillText(b.name, L.cx + Math.cos(a) * r, L.cy + Math.sin(a) * r * 0.96); });
  for (const n of Object.values(PT)) for (const l of n.links) {
    if (l < n.id) continue;
    const [x1, y1] = ptPos(n, L), [x2, y2] = ptPos(PT[l], L), on = save.ptree.includes(n.id) && save.ptree.includes(l);
    g.strokeStyle = on ? '#ffcf7a' : 'rgba(233,215,168,0.18)'; g.lineWidth = on ? 3 : 1.5;
    g.beginPath(); g.moveTo(x1, y1); g.lineTo(x2, y2); g.stroke();
  }
  for (const n of Object.values(PT)) {
    const [x, y] = ptPos(n, L), r = ptRad(n, L), have = save.ptree.includes(n.id), open = ptOpen(n.id), afford = open && save.gold >= n.cost;
    const col = n.id === 'root' ? '#ffcf7a' : n.cross ? '#c9c1d8' : PT_BRANCHES[n.branch].col;
    if (have) { const gr = g.createRadialGradient(x, y, r * 0.3, x, y, r * 2); gr.addColorStop(0, 'rgba(255,207,122,0.45)'); gr.addColorStop(1, 'rgba(255,207,122,0)'); g.fillStyle = gr; g.beginPath(); g.arc(x, y, r * 2, 0, TAU); g.fill(); }
    g.beginPath();
    if (n.big) { for (let k = 0; k < 8; k++) { const a = (k / 8) * TAU + Math.PI / 8; g.lineTo(x + Math.cos(a) * r, y + Math.sin(a) * r); } g.closePath(); } else g.arc(x, y, r, 0, TAU);
    g.fillStyle = have ? '#2a2016' : '#0e0b12'; g.fill();
    g.lineWidth = n.big ? 3 : 2;
    g.strokeStyle = have ? '#ffcf7a' : afford ? `rgba(255,255,255,${0.55 + 0.45 * Math.sin(t * 5)})` : open ? 'rgba(233,215,168,0.6)' : 'rgba(233,215,168,0.25)'; g.stroke();
    if (n.big || n.id === 'root') { g.lineWidth = 1.5; g.strokeStyle = col; g.beginPath(); g.arc(x, y, r * 0.78, 0, TAU); g.stroke(); }
    const ic = n.id === 'root' ? 'sparkles' : META[n.k] ? META[n.k].icon : PT_BRANCHES[n.branch] ? PT_BRANCHES[n.branch].icon : 'star';
    const im = icon(n.k === 'crit' ? 'sk_k_rage' : n.k === 'wlv' ? 'sk_k_charge' : n.k === 'guard' ? 'scroll-armor' : n.k === 'dash' ? 'sprint' : n.k === 'pts' ? 'spellbook' : n.k === 'gold0' ? 'gold' : ic), sz = r * 1.2;
    if (im.complete && im.naturalWidth) { g.globalAlpha = have ? 1 : open ? 0.85 : 0.35; g.drawImage(im, x - sz / 2, y - sz / 2, sz, sz); g.globalAlpha = 1; }
    if (ptSel === n.id) { g.strokeStyle = '#ffffff'; g.lineWidth = 2; g.beginPath(); g.arc(x, y, r + 5, 0, TAU); g.stroke(); }
  }
}
function ptInfo() {
  $('sGold').textContent = fmt(save.gold);
  const n = ptSel && PT[ptSel], take = $('ptTake');
  if (!n) {
    $('ptInfo').innerHTML = save.ptRefund ? `예전 영구 강화에 쓴 엽전 <b>${fmt(save.ptRefund)}냥</b>을 돌려받았다. 이제 가운데 뿌리에서 이어진 칸부터 엽전으로 찍는다.` : '가운데 <b>수련의 뿌리</b>에서 이어진 칸부터 엽전으로 찍는다. 큰 팔각형은 특별한 능력이다.';
    take.disabled = true; take.textContent = '배우기'; return;
  }
  if (n.id === 'root') { $('ptInfo').innerHTML = '<b>수련의 뿌리</b><br>모든 길이 여기서 시작된다.'; take.disabled = true; return; }
  const have = save.ptree.includes(n.id), open = ptOpen(n.id);
  const state = have ? '이미 배웠다' : open ? (save.gold >= n.cost ? '배울 수 있다' : `엽전이 모자란다 (보유 ${fmt(save.gold)}냥)`) : '배운 칸과 이어진 칸부터 배울 수 있다';
  $('ptInfo').innerHTML = `<b>${n.name}</b> <span class="tk">${n.big ? '특별' : n.cross ? '연결' : PT_BRANCHES[n.branch].name}</span><br>${PT_DESC[n.k]} · 지금 ${mlv(n.k)}단계<br><span class="ts">${state}</span>`;
  take.textContent = have ? '배움' : `배우기 · ${n.cost}냥`;
  take.disabled = !(open && save.gold >= n.cost);
}
function ptClick(ev) {
  const cv = $('ptCv'), rect = cv.getBoundingClientRect(), L = ptLayout(), mx = ev.clientX - rect.left, my = ev.clientY - rect.top;
  let best = null, bd = 1e9;
  for (const n of Object.values(PT)) { const [x, y] = ptPos(n, L), d = Math.hypot(x - mx, y - my); if (d < bd && d < ptRad(n, L) + 10) { bd = d; best = n.id; } }
  if (best && best === ptSel && ptOpen(best) && save.gold >= PT[best].cost) { ptTake(); return; }
  ptSel = best; drawPTree(); ptInfo();
}
function ptTake() {
  const n = PT[ptSel];
  if (!n || !ptOpen(n.id) || save.gold < n.cost) return;
  save.gold -= n.cost; save.ptree.push(n.id); delete save.ptRefund; refreshMeta(); persist();
  SND.init(); SND.gold(); if (n.big) { SND.level(); toast(`<small>영구 트리</small>${n.name} · ${PT_DESC[n.k]}`); }
  drawPTree(); ptInfo();
}
function spentOnMeta() { let s = 0; for (const id of save.ptree) s += PT[id] ? PT[id].cost : 0; return s; }
function buildShop() { ptSel = null; drawPTree(); ptInfo(); }
$('ptCv').addEventListener('click', ptClick);
$('ptTake').onclick = ptTake;

$('goSelect').onclick = () => { SND.init(); buildHeroes(); show('select'); setTimeout(() => $('startRun').focus(), 30); };
$('goShop').onclick = () => { show('shop'); buildShop(); };
$('goAch').onclick = () => { buildAch(); show('ach'); };
$('goDex').onclick = () => { show('dex'); setTimeout(buildDex, 10); };
$('goSettings').onclick = () => { settingsBack = 'title'; buildSettings(); show('settings'); };
$('pauseSettings').onclick = () => { settingsBack = 'pause'; buildSettings(); show('settings'); };
$('settingsBack').onclick = () => { if (settingsBack === 'pause') { show('pause'); } else { refreshTitle(); show('title'); } };
$('optShake').onchange = (e) => { save.opt.shake = e.target.checked; persist(); };
$('optNums').onchange = (e) => { save.opt.nums = e.target.checked; persist(); };
$('optMusic').oninput = (e) => { save.opt.mvol = e.target.value / 100; SND.volume(); persist(); };
$('optSfx').oninput = (e) => { save.opt.svol = e.target.value / 100; SND.volume(); persist(); };
$('startRun').onclick = startRun;
$('refund').onclick = () => { save.gold += spentOnMeta(); save.ptree = ['root']; refreshMeta(); persist(); buildShop(); };
for (const b of document.querySelectorAll('[data-back]')) b.onclick = () => { refreshTitle(); show('title'); };
function toggleSound() { save.sound = !save.sound; persist(); refreshTitle(); SND.init(); SND.music(save.sound && (mode === 'play' || mode === 'pause' || mode === 'levelup')); }
$('sndBtn').onclick = toggleSound; $('sndBtn2').onclick = toggleSound;
$('resume').onclick = () => { mode = 'play'; show(null); last = performance.now(); };
$('giveUp').onclick = () => { mode = 'play'; endRun(false); };
$('again').onclick = startRun;
$('toTitle').onclick = () => { G = null; mode = 'title'; SND.music(false); refreshTitle(); show('title'); };
$('pauseBtn').onclick = pauseGame;
$('treeBtn').onclick = () => { if (mode === 'play') openTree('play'); };
$('treeCv').addEventListener('click', treeClick);
$('treeTake').onclick = takeNode;
$('treeClose').onclick = closeTree;
$('slot').addEventListener('click', () => { if (G && G.slotRun) G.slotRun.skip = true; });
$('dashBtn').addEventListener('pointerdown', (e) => { e.preventDefault(); if (mode === 'play') G.wantDash = true; });

// ---------------------------------------------------------------- input
window.addEventListener('keydown', (e) => {
  keys[e.code] = true;
  if (e.code === 'KeyT' && G) { if (mode === 'play') { openTree('play'); return; } if (!$('tree').hidden) { closeTree(); return; } }
  if (!$('tree').hidden && e.code === 'Escape') { closeTree(); return; }
  if (e.code === 'Escape' || e.code === 'KeyP') { if (mode === 'play') pauseGame(); else if (mode === 'pause' && $('settings').hidden) $('resume').click(); }
  if (mode === 'levelup' && G && G.slotRun && (e.code === 'Space' || e.code === 'Enter')) { G.slotRun.skip = true; e.preventDefault(); return; }
  if (mode === 'levelup' && /^Digit[1-6]$/.test(e.code)) { const b = $('luCards').querySelectorAll('button.card')[+e.code.slice(5) - 1]; if (b) b.click(); }
  if (mode === 'levelup' && e.code === 'KeyR' && G && G.hand && !G.shrineOpen && $('luTitle').textContent !== '상자 속 비급 하나를 고른다') rerollHand();
  if (mode === 'play' && e.code.startsWith('Arrow')) e.preventDefault();
  if (mode === 'play' && (e.code === 'Space' || e.code === 'ShiftLeft' || e.code === 'ShiftRight') && !e.repeat) { G.wantDash = true; e.preventDefault(); }
});
window.addEventListener('keyup', (e) => { keys[e.code] = false; });
window.addEventListener('blur', () => { for (const k in keys) keys[k] = false; joy.on = false; pauseGame(); });
document.addEventListener('visibilitychange', () => { if (document.hidden) pauseGame(); });
cv.addEventListener('pointerdown', (e) => {
  if (mode !== 'play') return;
  joy.on = true; joy.id = e.pointerId; joy.ox = joy.x = e.clientX; joy.oy = joy.y = e.clientY;
  try { cv.setPointerCapture(e.pointerId); } catch (err) { /* ignore */ }
});
cv.addEventListener('pointermove', (e) => { if (joy.on && e.pointerId === joy.id) { joy.x = e.clientX; joy.y = e.clientY; } });
const endJoy = (e) => { if (e.pointerId === joy.id) joy.on = false; };
cv.addEventListener('pointerup', endJoy); cv.addEventListener('pointercancel', endJoy);

// ---------------------------------------------------------------- loop
let last = performance.now();
function frame(now) {
  const dt = Math.min(0.05, (now - last) / 1000); last = now;
  if (mode === 'play' && G) {
    let d = dt;
    if (G.hitstop > 0) { G.hitstop -= dt; d = dt * 0.1; } // a beat of near-freeze on heavy blows
    update(d);
  }
  render();
  animateHeroes();
  drawTree();
  drawPTree();
  requestAnimationFrame(frame);
}

async function boot() {
  const sheets = new Set(HEROES.map((h) => h.sheet));
  for (const f of Object.values(FOES)) if (f.sheet) sheets.add(f.sheet);
  await Promise.all([...sheets].map((sh) => loadImg(sh, `${BASE}assets/sprites/${sh}.png`)));
  for (const sh of sheets) prescale(sh);
  buildGround(stageOf(save.stage));
  const ic = new Set(['chest', 'sparkles', 'gold']);
  for (const w of Object.values(WEAPONS)) { ic.add(w.icon); ic.add(w.evoIcon); }
  for (const p of Object.values(PASSIVES)) ic.add(p.icon);
  ic.forEach(icon);
  $('loading').hidden = true;
  mode = 'title'; refreshTitle(); show('title');
  requestAnimationFrame(frame);
}
// local testing hook: ?debug exposes the run state
if (/[?&]debug/.test(location.search)) window.__eclipse = { get G() { return G; }, setT(t) { G.t = t; G.evIdx = EVENTS.findIndex((e) => e.t >= t); if (G.evIdx < 0) G.evIdx = EVENTS.length; }, descend() { G.descending = 0.001; G.carry = null; }, spawn(id, opt = {}, dx = 120, dy = 0, aff) { const e = spawnFoe(id, G.p.x + dx, G.p.y + dy, opt); if (aff) { e.aff = aff; e.shield = 0; if (aff.includes('shielded')) e.shield = e.shieldMax = e.hp * 0.6; } return e.hp; }, PT, drawPet(g, id) { drawPetBody(g, id, 0, 0, 1, 0.4, true); }, apply(o) { applyOption(o); }, chest(n) { openChest(n); }, addW(id, lv, evo) { if (!wget(id)) addWeapon(id); const w = wget(id); w.lv = lv; w.evo = !!evo; recalc(); }, terrain(cx, cy) { return terrainIn(cx, cy); }, killWarden() { const e = G.foes.find((f) => f.warden && !f.dead); if (e) killFoe(e, 'test'); return !!e; } };
boot();
})();
