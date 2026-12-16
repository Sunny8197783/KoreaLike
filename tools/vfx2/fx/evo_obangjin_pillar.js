// 오방진 기둥(진화, M7): 진의 다섯 자리(동 청록 · 남 적 · 가운데 황 · 서 백 · 북 흑)에 서는 오방신장기. 원점 = 깃대 발(= 기둥 자리, 판정 원 위).
// 바탕 오방기 깃발(32x56, 깃대 40px)을 키운 것: 금 칠한 깃대 50px + 흰 속 금 창끝 + 더 큰 색 천(접힘 그늘 · 빛) + 금 테 두 겹(윗단 금 선 ·
// 끝단 · 아랫단 화염각) + 흰 속 금 고리 무늬 + 흰 끝 술. 한 색 = 한 시트(o.color).
// o.mode:
//  "rise" (원샷 12f, 16fps): 하늘에서 빛기둥이 내리꽂힘(흰 속 · 금 · 제 색 테) → 기(旗)가 흰 실루엣으로 맺힘 → 접힌 천이 펼쳐지며 불티 →
//          마지막 프레임 = "idle" 0f(오늘 코드는 마지막 프레임을 수명 내내 붙들고 있다). 가운데 황이 먼저, 동 → 남 → 서 → 북 한 프레임씩 늦게.
//  "idle" (루프 8f, 10fps): 천이 물결치고 술이 흔들리며 제 색 빛 알갱이가 깃대를 타고 오른다. 창끝 번쩍(루프 한 번).
// 6색: 먹 · 그늘 · 몸 · 빛 · 금 · 번쩍(흰). 황은 강조가 적, 백은 번쩍이 연황, 흑은 그늘 대신 한지 테(어두운 바닥에서 보이게).
import { clamp, rand, hex, ease } from "../../vendor/pixelfx/src/core/index.js";

const OUT = hex("#1a1a1a"), GOLD = hex("#e8b931"), hexWhite = hex("#f2ece0");
const PAL = {
  cheong: { D: hex("#1d5a58"), M: hex("#2f8c86"), L: hex("#55b8aa"), A: GOLD, H: hexWhite, PD: hex("#1d5a58") },
  jeok: { D: hex("#8c1f22"), M: hex("#c8322d"), L: hex("#e4604f"), A: GOLD, H: hexWhite, PD: hex("#8c1f22") },
  hwang: { D: hex("#a97c1b"), M: hex("#e8b931"), L: hex("#f5d66b"), A: hex("#c8322d"), H: hexWhite, PL: hex("#f5d66b"), PD: hex("#a97c1b") },
  baek: { D: hex("#b29d76"), M: hex("#d6cfc1"), L: hex("#f2ece0"), A: GOLD, H: hex("#fff1b8"), PD: hex("#b29d76") },
  // 흑: 먹 보라 천 + 한지 테(RIM). 그늘 칸은 몸과 같은 색(6색 안).
  heuk: { D: hex("#3f3654"), M: hex("#3f3654"), L: hex("#544a6b"), A: GOLD, H: hex("#e9dcc0"), HOT: hex("#e9dcc0"), RIM: hex("#d2c19c"), PD: hex("#3f3654") },
};
const STAGGER = { hwang: 0, cheong: 1, jeok: 2, baek: 3, heuk: 4 };

const POLE = 50;          // 깃대 꼭대기 y = -POLE
const CW = 21, CH = 19;   // 천 폭·높이
const CT = -48;           // 천 윗단 y
const FT = 4;             // 화염각 깊이
const IDLE_FPS = 10, IDLE_N = 8, IDLE_D = IDLE_N / IDLE_FPS;
const RISE_FPS = 16, RISE_N = 12, RISE_D = RISE_N / RISE_FPS;

export const meta = {
  name: "Obangjin pillar (evo, M7)",
  desc: "A grand five-direction general's banner standing at one of the five formation spots: a gilded 50px pole, white-cored gold spear tip, a large rippling cloth in its direction colour with fold shading, a double gold border with flame teeth, a white-cored ring emblem and a tassel. 'rise' drives it down as a light pillar and unfurls it; 'idle' waves with motes rising up the pole.",
  tags: ["nk2", "prop", "weapon_white", "evolution", "flag"], size: [40, 64], origin: [11, 61], duration: RISE_D, loop: false, fps: RISE_FPS, bg: "dark",
  options: { color: "jeok", seed: 7 },
};

export function frame(o) {
  return { size: [40, 64], origin: [11, 61] };
}

/** 기 한 폭의 픽셀 목록(Map) — ph: 물결 위상, open: 천 펼침 0..1, sw: 술 흔들림 */
function banner(C, ph, open, sw, hwang) {
  const g = new Map();
  const key = (x, y) => x * 1000 + y;
  const set = (x, y, c) => g.set(key(x, y), { x, y, c });
  const cw = Math.max(3, Math.round(CW * open));
  const ch = Math.max(6, Math.round(CH * (0.55 + 0.45 * open)));
  const kx = (Math.PI * 2) / 17;
  const amp = 2.6 * (0.4 + 0.6 * open);
  const wav = (u) => amp * Math.pow(u / CW, 1.1) * Math.sin(kx * u - ph) + 0.8 * (u / CW);
  const slope = (u) => wav(u + 0.5) - wav(u - 0.5);
  const tooth = (s, w) => { const q = ((s % w) + w) % w / w; return Math.round(FT * (q < 0.6 ? q / 0.6 : (1 - q) / 0.4)); };
  const RIMC = C.RIM || C.A;
  for (let u = 0; u < cw + FT; u++) {
    const x = 2 + u, dy = Math.round(wav(u)), s = slope(u);
    const inBody = u < cw;
    const top = CT + dy, bot = CT + ch - 1 + dy;
    for (let y = top; y <= bot + FT; y++) {
      const row = y - top;
      if (inBody && y <= bot) {
        let c = C.M;
        if (u <= 1) c = C.D;                               // 깃대 주머니
        else if (s > 0.4) c = C.D;                         // 접힘 그늘
        else if (s < -0.4) c = C.L;                        // 접힘 빛
        if (row === 0 && u > 1) c = RIMC;                  // 윗단 금(흑: 한지) 선
        else if (row === 1 && u > 1 && c === C.M) c = C.L; // 그 아래 빛
        if (C.RIM && row === ch - 1 && u > 1) c = C.RIM;   // 흑: 아랫단 한지 테
        set(x, y, c);
      } else if (inBody && y > bot) {
        if (u >= 2 && y - bot <= tooth(u - 2, 5)) set(x, y, tooth(u - 2, 5) >= 3 && y - bot === tooth(u - 2, 5) && ((u - 2) % 10) < 5 ? C.H : C.A);
      } else if (!inBody && y <= bot) {
        const tw = tooth(row + 1, 5);
        if (u - cw + 1 <= tw) set(x, y, tw >= 3 && u - cw + 1 === tw && (row % 10) < 5 ? C.H : C.A);
      }
    }
    if (inBody && u >= 2) set(x, bot, C.A);              // 아랫단 금 띠
  }
  // 끝단 금 띠(화염각 바로 안쪽 1px)
  {
    const u = cw - 1, x = 2 + u, dy = Math.round(wav(u));
    for (let y = CT + dy + 1; y <= CT + ch - 1 + dy; y++) set(x, y, C.A);
  }
  // 고리 무늬: 7x7 금 고리 + 흰 속(펼쳐졌을 때만)
  if (open > 0.85) {
    const uc = 11, cx = 2 + uc, cy = CT + Math.round(ch / 2) + Math.round(wav(uc));
    const ring = [[-1, -3], [0, -3], [1, -3], [-2, -2], [2, -2], [-3, -1], [3, -1], [-3, 0], [3, 0], [-3, 1], [3, 1], [-2, 2], [2, 2], [-1, 3], [0, 3], [1, 3]];
    for (const [dx, dyy] of ring) set(cx + dx, cy + dyy, C.A);
    set(cx, cy, C.H); set(cx - 1, cy, C.A); set(cx + 1, cy, C.A); set(cx, cy - 1, C.A); set(cx, cy + 1, C.A);
  }
  // 깃대 2px(금 칠: 빛 쪽 + 그늘 쪽), 흰 고리 두 곳
  const PL = C.PL || GOLD;
  for (let y = -1; y >= -POLE; y--) { set(0, y, PL); set(1, y, C.PD); }
  for (const y of [-14, -28]) { set(0, y, C.H); set(1, y, C.H); }
  // 발 금 깃대 받침
  for (let x = -1; x <= 2; x++) { set(x, -1, PL); set(x, -2, x === 2 ? C.PD : PL); }
  // 창끝: 깃 받침 + 불꽃 날(흰 속)
  const TIP = hwang ? C.L : C.A;
  const tip = [
    [-POLE - 1, [-1, 0, 1, 2], TIP], [-POLE - 2, [0, 1], TIP],
    [-POLE - 3, [-1, 2], TIP], [-POLE - 3, [0, 1], C.H],
    [-POLE - 4, [-1, 2], TIP], [-POLE - 4, [0, 1], C.H],
    [-POLE - 5, [-1, 2], TIP], [-POLE - 5, [0, 1], C.H],
    [-POLE - 6, [0], TIP], [-POLE - 6, [1], C.H], [-POLE - 7, [0, 1], TIP], [-POLE - 8, [1], TIP],
  ];
  for (const [y, xs, c] of tip) for (const x of xs) set(x, y, c);
  // 술: 창끝 받침 아래 깃대 왼쪽, 흔들림 — 몸 · 빛 · 흰 끝
  for (let k = 0; k < 8; k++) {
    const x = -1 - Math.round(clamp(k / 7) * (1.4 + 1.1 * sw));
    set(x, -POLE + k, k < 2 ? C.A : k < 6 ? C.L : C.M);
  }
  set(-2 - Math.round(1.4 + 1.1 * sw), -POLE + 8, C.H);
  return g;
}

function paint(p, g, sil) {
  const cells = [...g.values()];
  const has = (x, y) => g.has(x * 1000 + y);
  for (const c of cells) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
    if (!has(c.x + dx, c.y + dy)) p.px(c.x + dx, c.y + dy, OUT);
  }
  for (const c of cells) p.px(c.x, c.y, sil || c.c);
}

/** 발 그림자 + 발 금 고리(기둥이 땅에 박힌 자리) */
function foot(p, C, hot) {
  for (let x = -3; x <= 4; x++) p.px(x, 0, OUT);
  for (let x = -2; x <= 3; x++) p.px(x, 1, OUT);
  if (hot) { p.px(-4, 0, C.A); p.px(5, 0, C.A); }
}

/** 서 있는 기(루프 8f, 10fps) — evo_obangjin_pillar_idle.js 가 쓴다. rise 마지막 프레임 = 이 0f. */
export const IDLE = { FPS: IDLE_FPS, N: IDLE_N, D: IDLE_D };
export function drawIdle(p, t, o, glint = true) {
  const C = PAL[o.color] || PAL.jeok;
  const hw = o.color === "hwang";
  {
    const ph = (t / IDLE_D) * Math.PI * 2;
    const f = Math.floor((t / IDLE_D) * IDLE_N + 1e-6) % IDLE_N;
    foot(p, C, false);
    // 깃대를 타고 오르는 제 색 빛 알갱이 둘(깃대 오른쪽 1px 떨어져, 천 아래)
    for (let i = 0; i < 2; i++) {
      const q = ((t / IDLE_D) + i * 0.5) % 1;
      const y = Math.round(-3 - q * 24), x = i === 0 ? 3 : -2;
      p.px(x, y, q < 0.6 ? C.L : C.M);
      if (q < 0.75) p.px(x, y + 1, C.D === C.M ? C.L : C.M);
      if (q > 0.15 && q < 0.45) p.px(x, y - 1, C.H);
    }
    paint(p, banner(C, ph, 1, Math.sin(ph + 1.2), hw));
    if (glint && (f === 0 || f === 1)) {
      const hy = -POLE - 5, arm = f === 0 ? 3 : 1;
      for (let k = 2; k <= arm + 1; k++) { p.px(-k, hy, C.H); p.px(1 + k, hy, C.H); }
      if (f === 0) { p.px(0, hy - 5, C.H); p.px(1, hy - 5, C.H); p.px(1, hy - 6, C.H); }
    }
  }
}

export function draw(p, t, o) {
  const C = PAL[o.color] || PAL.jeok;
  const hw = o.color === "hwang";
  const seed = o.seed;
  const WHITE = C.HOT || hexWhite;
  if (t >= RISE_D - 1e-6) return;
  const f = Math.floor(t * RISE_FPS + 1e-6);
  const k = f - (STAGGER[o.color] ?? 0);
  if (k < 0) {
    // 아직: 자리에 금 점 하나가 떨린다(곧 선다)
    if (k === -1) { p.px(0, 0, C.A); p.px(1, 0, C.A); }
    return;
  }
  // 물결 위상: 마지막 프레임(f = RISE_N - 1)에서 idle 0f 와 같게
  const ph = ((f - (RISE_N - 1)) / RISE_FPS / IDLE_D) * Math.PI * 2;
  const sw = Math.sin(ph + 1.2);
  if (k === 0) {
    // 하늘에서 내리꽂히는 빛기둥: 흰 속 4px · 금 · 제 색 · 먹
    for (let y = -61; y <= 0; y++) {
      for (let x = -1; x <= 2; x++) p.px(x, y, WHITE);
      p.px(-2, y, GOLD); p.px(3, y, GOLD);
      p.px(-3, y, C.L); p.px(4, y, C.L);
      p.px(-4, y, OUT); p.px(5, y, OUT);
    }
    for (let j = 5; j <= 10; j++) { const c = j <= 7 ? GOLD : C.L; p.px(-j + 1, 0, c); p.px(j, 0, c); }
    for (let j = -1; j <= 2; j++) p.px(j, 1, WHITE);
    return;
  }
  if (k === 1) {
    // 기가 흰 실루엣으로 맺힘(천은 반쯤) + 남은 가는 빛기둥
    foot(p, C, true);
    for (let y = -61; y < -POLE - 8; y++) { p.px(0, y, WHITE); p.px(1, y, WHITE); p.px(-1, y, GOLD); p.px(2, y, GOLD); }
    paint(p, banner(C, ph, 0.45, sw, hw), WHITE);
    for (let j = 4; j <= 9; j++) { p.px(-j + 1, 0, j <= 6 ? GOLD : C.L); p.px(j, 0, j <= 6 ? GOLD : C.L); }
    return;
  }
  const open = k === 2 ? 0.55 : k === 3 ? 0.85 : 1;
  if (k >= 4) {
    // 펼쳐진 뒤: 서 있는 기와 같은 그림(물결 · 술 · 알갱이) — 마지막 프레임 = idle 0f
    const ti = ((((f - (RISE_N - 1)) / RISE_FPS) % IDLE_D) + IDLE_D) % IDLE_D;
    drawIdle(p, ti, o, false);
    if (k === 4) { p.px(-4, 0, C.A); p.px(5, 0, C.A); }
  } else {
    foot(p, C, true);
    paint(p, banner(C, ph, open, sw, hw));
  }
  if (k === 2) for (let y = -61; y < -POLE - 8; y += 2) { p.px(0, y, C.H); p.px(1, y + 1, C.H); }
  // 불티: 발에서 튀어 오름(k 2..7)
  for (let i = 0; i < 6; i++) {
    const t0 = 1 + rand(seed, i, 1) * 1.2, life = 3 + rand(seed, i, 2) * 3;
    const q = (k - t0) / life;
    if (q < 0 || q > 1) continue;
    const dir = i % 2 ? 1 : -1;
    const sx = dir * (3 + ease.outQuad(q) * lerp0(5, 12, rand(seed, i, 3))) + (dir > 0 ? 1 : 0);
    const sy = -Math.sin(Math.PI * q) * lerp0(8, 18, rand(seed, i, 4)) + q * 3;
    p.px(Math.round(sx), Math.round(sy), q < 0.35 ? C.H : q < 0.7 ? C.A : C.L);
  }
  // 창끝 번쩍(펼쳐진 첫 순간)
  if (k === 2 || k === 3) {
    const hy = -POLE - 5, arm = k === 2 ? 4 : 2;
    for (let j = 2; j <= arm + 1; j++) { p.px(-j, hy, C.H); p.px(1 + j, hy, C.H); }
  }
}

function lerp0(a, b, t) { return a + (b - a) * t; }
