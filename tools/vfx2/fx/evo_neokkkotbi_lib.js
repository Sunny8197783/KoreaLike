// 넋꽃비(진화, M7 재제작) 공용 도구: 넋전 도구(neokjeon_common)를 그대로 쓰고, 진화 전용 그림만 더한다.
//   넋꽃비 = 넋전(오린 종이 인형)이 '넋꽃'(굿판 종이꽃, 지화)을 비처럼 뿌린다. 넋전의 흰 종이 + 붉은 점은 그대로 두고
//   진화 표시로 ① 금(hw) 테·금 꽃술 ② 산호빛 종이꽃잎(jk3) ③ 더 큰 판(꽃이 판정 원을 꽉 채운다)을 더한다.
// 6색: 먹 #1a1a1a · 한지 #b29d76 · 백 #d6cfc1 #f2ece0(allow_white) · 금 #e8b931 · 꽃 #e4604f.
//   (넋전의 #857154·#c8322d 대신 금·꽃을 쓴다 — 진화는 같은 종이 인형에 금빛 꽃이 핀 꼴)
// evo_neokkkotbi_column / _doll / _cast / _hit 가 함께 쓴다. neokjeon_common.js 는 고치지 않는다(기본 무구 원본).
import { hex, TAU, rand } from "../../vendor/pixelfx/src/core/index.js";
import { C as NC, grid, outline, despeckle, blit, unrotate, doll, dims } from "./neokjeon_common.js";

export { grid, outline, despeckle, blit, unrotate, doll, dims, TAU, rand };

export const C = {
  OUT: NC.OUT,             // 먹 외곽
  D: NC.D,                 // 한지 그늘 #b29d76
  S: NC.S,                 // 백 그늘 #d6cfc1
  W: NC.W,                 // 백 빛 #f2ece0
  G: hex("#e8b931"),       // 금(진화 테·꽃술·빛기둥 가장자리)
  F: hex("#e4604f"),       // 꽃(산호빛 종이꽃잎)
};

/** 넋전 인형 색(#857154·#c8322d)을 진화 6색으로: 한지 어두움 → 한지, 적 → 꽃. */
export function remapDoll(g) {
  const { S, c } = g;
  for (let k = 0; k < S * S; k++) {
    if (c[k] === NC.DD) c[k] = C.D;
    else if (c[k] === NC.R) c[k] = C.F;
  }
}

/**
 * 종이꽃(지화 모란) 한 송이: 중심 (cx, cy), 반지름 rad(px). 바깥 꽃잎 n 장(가리비 끝) 꽃 색, 안쪽 겹 백(왼쪽 위 빛 / 오른쪽 아래 그늘),
 * 가운데 금 꽃술. spin: 꽃잎 각 오프셋(rad). open 0..1: 0 = 꽃봉오리(백 원), 1 = 활짝. hot: 전부 백·금(첫 프레임).
 * 외곽선은 따로(outline).
 */
export function flower(g, cx, cy, rad, o = {}) {
  const n = o.n || 8, spin = o.spin || 0, hot = !!o.hot, open = o.open ?? 1;
  const R = Math.ceil(rad) + 1;
  for (let y = -R; y <= R; y++) for (let x = -R; x <= R; x++) {
    const d = Math.hypot(x, y), a = Math.atan2(y, x) - spin;
    const lobe = Math.abs(Math.cos((n / 2) * a));                 // 0 = 꽃잎 사이 오림 금, 1 = 꽃잎 끝
    const edge = rad * (open * (0.66 + 0.34 * Math.pow(lobe, 0.6)) + (1 - open) * 0.62);
    if (d > edge + 0.25) continue;
    const lit = x + y < 0;                                       // 왼쪽 위 빛
    const inner = rad * 0.5, core = Math.max(1.1, rad * 0.2);
    let col;
    if (d <= core) col = C.G;
    else if (hot) col = C.W;                                     // 뜨거운 봉오리: 백(금 꽃술만)
    else if (d <= inner) col = lit ? C.W : C.S;                  // 안쪽 겹: 백
    else if (lobe < 0.28 && open > 0.5) col = C.D;               // 꽃잎 사이 오림 금(한지 그늘)
    else col = d > edge - 0.9 && lit ? C.W : C.F;                // 바깥 겹: 꽃 색, 빛 쪽 끝단만 백
    g.set(cx + x, cy + y, col);
  }
}

// 꽃잎 그림(1배): W 빛 끝 · F 꽃잎 · S 뒷면 백 그늘 · D 뒷면 한지. 크기 3/2 는 외곽(먹)을 따로 두를 만큼 뭉친 칸, 1 은 2칸, 0 은 1칸.
const PET = {
  3: [[".WF", "WFF", "FF."], ["WFF", ".FF"], ["FF", "WF", "F."], [".SD", "SD."]],   // 앞면 물방울 → 기울어짐 → 옆 → 뒷면
  2: [["WF", "F."], ["WF", ".F"], ["F", "F"], ["SD"]],
  1: [["WF"], ["W", "F"], ["FF"], ["SD"]],
  0: [["F"], ["F"], ["S"], ["F"]],
};
const PC = { W: C.W, F: C.F, S: C.S, D: C.D, G: C.G };

/**
 * 꽃잎 한 장: size 3 = 3x3 물방울(앞면 백 끝), 2 = 3칸, 1 = 2칸, 0 = 1칸. st 0..3 = 뒤집힘(앞면 → 기울어짐 → 옆 → 뒷면).
 * under = true 면 이미 칠한 칸은 덮지 않는다. 외곽은 부르는 쪽이 outline 으로.
 */
export function petal(g, x, y, size, st, under = true) {
  x = Math.round(x); y = Math.round(y);
  st = ((st % 4) + 4) % 4;
  const spr = PET[Math.max(0, Math.min(3, size))][st];
  spr.forEach((row, j) => [...row].forEach((ch, i) => {
    if (ch === ".") return;
    if (under) g.under(x + i, y + j, PC[ch]); else g.set(x + i, y + j, PC[ch]);
  }));
}

// 작은 종이꽃(화환 마디): 5x5 다섯 꽃잎 + 금 꽃술 · 3x3 십자. 왼쪽 위 꽃잎 끝은 백.
const MINI = {
  5: [".WF..", "WFFF.", ".FGF.", "FFFFF", ".F.F."],
  4: [".WF.", "WFGF", ".FF.", "F..F"],
  3: [".W.", "FGF", ".F."],
};
export function miniFlower(g, x, y, size = 5, under = false) {
  x = Math.round(x); y = Math.round(y);
  const spr = MINI[size] || MINI[3], o = (spr.length - 1) >> 1;
  spr.forEach((row, j) => [...row].forEach((ch, i) => {
    if (ch === ".") return;
    if (under) g.under(x + i - o, y + j - o, PC[ch]); else g.set(x + i - o, y + j - o, PC[ch]);
  }));
}

/** 금 반짝(십자 5칸, 가운데 백). small = 가운데 + 위아래만. */
export function glint(g, x, y, small = false) {
  x = Math.round(x); y = Math.round(y);
  g.set(x, y, C.W);
  g.under(x, y - 1, C.G); g.under(x, y + 1, C.G);
  if (!small) { g.under(x - 1, y, C.G); g.under(x + 1, y, C.G); }
}

/** 판정 원(반경 r) 고리: 1배 격자의 원 둘레 칸에 fn(d, ang) → 색|0 (d = 원에서 거리, 안쪽 음수). */
export function ring(g, cx, cy, r, w0, w1, fn) {
  const R = Math.ceil(r + w1) + 1;
  for (let y = -R; y <= R; y++) for (let x = -R; x <= R; x++) {
    const d = Math.hypot(x + 0.5, y + 0.5) - r;
    if (d < w0 || d > w1) continue;
    const c = fn(d, Math.atan2(y + 0.5, x + 0.5));
    if (c) g.set(cx + x, cy + y, c);
  }
}
