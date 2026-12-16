// 삼물씻김(진화, M7) 공용 그리기: 쑥물 웅덩이(ssukmul_pool) 가족을 '세 물로, 더 크게·더 밝게·한 겹 더'.
//   맑은물(malgeun, 흰 물가 · 비친 바닥) → 쑥물(ssuk, 쑥빛 물 · 청록 물가) → 향물(hyang, 향 우린 물 · 금 물가)
//   세 웅덩이 모두 같은 뼈대: 판정 끝 = 2px 물가(빛 받는 쪽 반짝) · 세 갈래 씻김 물살이 가운데를 돈다(삼물 = 셋)
//   · 가운데 솟는 물(뜨거운 심 — 흰/금) · 물가를 도는 반짝임 셋 · 가운데서 물가까지 퍼지는 물결 · 물마다 다른 뜬 것(꽃잎 · 쑥잎 · 향 연기).
// 원 중심 = 판정 중심 = 캔버스 원점. 6색/시트(아래 TONES).
import { hex, clamp, TAU, rand, tileNoise } from "../../vendor/pixelfx/src/core/index.js";
import { leaf } from "./ssukmul_pool.js";

export { leaf };

// 웅덩이 색(역할): BODY 바탕 · DEEP 그늘·물결 · MOTIF 뜬 것 · RIM 물가 · GLINT 반짝 · FOAM 거품·뜨거운 심 (+ VEIN 잎맥)
export const POOL = {
  // 맑은물: 바탕을 비운다(바닥이 비친다 = 맑다). 흰 물가 · 물빛 물비늘 · 흰 꽃잎(지화). 흰 무구 예약 백 = 반짝·심.
  malgeun: {
    BODY: 0,
    DEEP: hex("#857154"),   // hj1 물가 안 그늘 · 꽃잎 결
    SHEEN: hex("#9fe0d4"),  // cr4 물비늘·물결(맑은 물빛)
    MOTIF: hex("#d2c19c"),  // hj3 꽃잎
    RIM: hex("#d6cfc1"),    // bk0 물가
    GLINT: hex("#f2ece0"),  // bk1 반짝(예약 백)
    FOAM: hex("#f2ece0"),
    VEIN: hex("#857154"),
  },
  ssuk: {
    BODY: hex("#262b20"),   // gr0 쑥 우린 물
    DEEP: hex("#1d5a58"),   // cr1 물결·그늘
    SHEEN: hex("#1d5a58"),
    MOTIF: hex("#727f5f"),  // gr3 쑥잎
    RIM: hex("#55b8aa"),    // cr3 물가
    GLINT: hex("#9fe0d4"),  // cr4 반짝
    FOAM: hex("#e9dcc0"),   // hj4 거품 · 솟는 물 심
    VEIN: hex("#262b20"),
  },
  hyang: {
    BODY: hex("#3b2219"),   // sk0 향 우린 물(짙은 찻빛 — 금 물가·금 물살이 뜬다)
    DEEP: hex("#6a4a12"),   // hw0 물결·그늘 · 향 재
    SHEEN: hex("#a97c1b"),  // hw1 물비늘 · 연기 꼬리
    MOTIF: hex("#a97c1b"),
    RIM: hex("#e8b931"),    // hw2 금 물가
    GLINT: hex("#fff1b8"),  // hw4 반짝 · 솟는 물 심
    FOAM: hex("#f5d66b"),   // hw3 거품 · 연기 머리
    VEIN: hex("#6a4a12"),
  },
};

// 끼얹음 색(역할): DEEP · MID · RIM · GLINT · FOAM(가장 뜨거움) · MOTIF
export const SPLASH = {
  malgeun: { DEEP: hex("#857154"), MID: hex("#b29d76"), RIM: hex("#9fe0d4"), GLINT: hex("#d6cfc1"), FOAM: hex("#f2ece0"), MOTIF: hex("#d2c19c") },
  ssuk: { DEEP: hex("#1d5a58"), MID: hex("#2f8c86"), RIM: hex("#55b8aa"), GLINT: hex("#9fe0d4"), FOAM: hex("#e9dcc0"), MOTIF: hex("#727f5f") },
  hyang: { DEEP: hex("#6a4a12"), MID: hex("#a97c1b"), RIM: hex("#e8b931"), GLINT: hex("#f5d66b"), FOAM: hex("#fff1b8"), MOTIF: hex("#5a4a37") },
};

export const angDist = (a, b) => Math.abs(((a - b + Math.PI * 3) % TAU) - Math.PI);

/** 꽃잎(지화 한 잎): 각도 th(45° 단위) 로 누운 물방울꼴 4~6px + 결 + 끝 반짝. */
export function petal(p, x, y, th, L, c) {
  const ca = Math.cos(th), sa = Math.sin(th), W = L * 0.36;
  const R = L + 1;
  p.shade(x - R, y - R, x + R, y + R, (px, py) => {
    const dx = px - x, dy = py - y, u = dx * ca + dy * sa + L * 0.5, v = -dx * sa + dy * ca;
    if (u < 0 || u > L) return 0;
    const h = W * Math.sin(Math.PI * Math.pow(u / L, 0.75));
    if (Math.abs(v) > h + 0.25) return 0;
    if (u > L - 1.6 && v <= 0) return c.GLINT;
    if (u < 1.6) return c.VEIN;
    return c.MOTIF;
  });
}

// 지화(흰 종이꽃) 7×7: 네 잎이 열십자 틈으로 갈리고(종이를 오려 접은 꽃), 가운데 결색 심. W 반짝 · w 잎 · h 결.
const FLOWER = [
  [".WW.ww."],
  ["WWW.www"],
  ["WWw.wwh"],
  ["...h..."],
  ["Www.whh"],
  ["www.whh"],
  [".ww.hh."],
].map((r) => r[0]);
// 꽃잎 한 장 5×4(물에 떠 끝이 들린 잎) — 두 방향(좌우 뒤집기)
const PETAL = ["..WW.", ".WWww", "hwwh.", ".hh.."];

function stamp(p, rows, x, y, map, flip) {
  const H = rows.length, W = rows[0].length, x0 = Math.round(x - W / 2), y0 = Math.round(y - H / 2);
  for (let r = 0; r < H; r++) for (let q = 0; q < W; q++) {
    const c = map[rows[r][flip ? W - 1 - q : q]];
    if (c) p.px(x0 + q, y0 + r, c);
  }
}

/** 지화 한 송이(7×7, 가운데 = x, y). */
export function flower(p, x, y, flip, c) {
  stamp(p, FLOWER, x, y, { W: c.GLINT, w: c.MOTIF, h: c.VEIN }, flip);
}

/** 꽃잎 한 장(5×4). */
export function petal5(p, x, y, flip, c) {
  stamp(p, PETAL, x, y, { W: c.GLINT, w: c.MOTIF, h: c.VEIN }, flip);
}

/** 향 연기 한 가닥: 바닥(x, y)에서 위로 S 자로 오르는 1px 줄. k = 0..1 진행(오르며 머리 밝고 꼬리 어둡게, 끝은 끊김). */
export function wisp(p, x, y, H, k, sway, c) {
  const top = H * clamp(k * 1.6), bot = H * clamp((k - 0.45) * 1.8);
  let last = null;
  for (let h = bot; h <= top; h += 0.5) {
    const xx = Math.round(x + Math.sin((h / H) * Math.PI * 1.6 + sway) * (1 + h / H * 2.2));
    const yy = Math.round(y - h);
    const key = xx * 4096 + yy;
    if (key === last) continue;
    last = key;
    const u = (h - bot) / Math.max(1, top - bot);
    p.px(xx, yy, u > 0.5 ? c.FOAM : c.SHEEN);
  }
}

/**
 * 세 갈래 씻김 물살(픽셀 셰이더용): 가운데(0.16r)에서 물가 안쪽(reach·r)까지 휘어 감긴 띠 셋. rot = 회전각(한 루프 1/3 바퀴 = 이음매 없음).
 * 띠 폭은 가운데 마디 2.4px → 두 끝 1px 로 가늘어지고, 도는 쪽(앞) 가장자리는 반짝 · 뒤는 물가색 · 두 끝은 그늘색.
 * 반환: "GLINT" | "RIM" | "DEEP" | null
 */
export function swirlAt(d, a, r, rot, opt = {}) {
  const d0 = r * 0.16, d1 = r * (opt.reach || 0.8), turn = opt.turn || 1.9;
  if (d < d0 - 1 || d > d1 + 1) return null;
  const u = clamp((d - d0) / (d1 - d0));
  const hw = 0.5 + 0.75 * Math.sin(Math.PI * u);              // 반폭(px)
  for (let k = 0; k < 3; k++) {
    const th = rot + (k * TAU) / 3 - turn * u;
    let da = ((a - th + Math.PI * 3) % TAU) - Math.PI;          // + = 도는 쪽(앞)
    // 나선이라 반지름 방향으로도 기울어 있다: 각 차이를 띠에 수직인 거리로
    const slope = (turn * d) / (d1 - d0);
    const dist = (da * d) / Math.sqrt(1 + slope * slope);
    if (Math.abs(dist) > hw) continue;
    if (u < 0.1 || u > 0.92) return "DEEP";
    if (u < 0.22 || u > 0.8) return dist > 0 ? "RIM" : "DEEP";
    return dist > 0 ? "GLINT" : "RIM";
  }
  return null;
}

/**
 * 가운데 솟는 물(뜨거운 심): 바닥 물결 고리 둘(밖으로 번짐) + 봉긋한 물 + 3px 물기둥이 한 루프에 두 번 솟았다 가라앉고
 * 물방울 넷이 양옆으로 떨어진다. ph 0..1 루프, 크기 s(px).
 */
export function fountain(p, ph, s, c) {
  const q2 = (ph * 2) % 1, w = TAU * q2;
  // 바닥 물결 고리 둘: 봉긋 둘레에서 밖으로(반 박자 차)
  for (const k of [0, 0.5]) {
    const v = (q2 + k) % 1, rx = Math.round(s * 0.7 + v * s * 0.9), ry = Math.max(2, Math.round(rx * 0.45));
    p.shade(-rx - 1, -ry - 1, rx + 1, ry + 1, (x, y) => {
      const e = (x / rx) ** 2 + (y / ry) ** 2;
      if (e > 1 || e <= Math.pow((rx - 1.1) / rx, 2)) return 0;
      if (v > 0.75 && (Math.floor(Math.atan2(y, x) * rx * 0.5) & 1)) return 0;       // 잦아들며 끊긴다
      return y < 0 ? (v < 0.5 ? c.GLINT : c.RIM) : c.DEEP;
    });
  }
  // 봉긋한 물
  const bx = Math.max(4, Math.round(s * 0.55)), by = Math.max(2, Math.round(s * 0.26));
  p.shade(-bx - 1, -by - 1, bx + 1, by + 1, (x, y) => {
    const e = (x / bx) ** 2 + (y / by) ** 2;
    if (e > 1) return 0;
    if (e > 0.6) return y > 0 ? c.DEEP : c.RIM;
    if (y < 0 && x < 0) return c.FOAM;
    return c.GLINT;
  });
  // 물기둥(3px): 높이 0.45s..1.1s 로 솟았다 가라앉는다
  const h = Math.round(s * (0.75 + 0.35 * Math.sin(w)));
  for (let yy = 0; yy < h; yy++) {
    const y = -yy, top = yy >= h - 2;
    p.px(-1, y, top ? c.FOAM : c.GLINT);
    p.px(0, y, top ? c.FOAM : yy < 2 ? c.GLINT : c.FOAM);
    if (yy < h - 1) p.px(1, y, c.RIM);
  }
  // 꼭대기 물꽃: 좌우로 1px 벌어진 왕관
  const ty = -h;
  p.px(0, ty, c.FOAM); p.px(-2, ty + 1, c.GLINT); p.px(2, ty + 1, c.RIM);
  // 떨어지는 물방울 넷(솟는 박자마다, 좌우 두 높이)
  for (const [sx, hk, dl] of [[-1, 0.9, 0], [1, 0.75, 0.15], [-1, 0.55, 0.3], [1, 1.0, 0.45]]) {
    const q = (q2 + dl) % 1;
    if (q < 0.06 || q > 0.94) continue;
    const x = Math.round(sx * (2 + q * s * 0.75)), y = Math.round(-h * hk * 4 * q * (1 - q) * 0.9 - by * 0.5 + q * by);
    p.px(x, y, q < 0.5 ? c.FOAM : c.GLINT);
    if (q > 0.3) p.px(x, y - 1, c.RIM);
  }
}

/** 물가 반짝 머리: 작은 십자 빛(k = -1..1 맥동). */
export function sparkle(p, x, y, k, c) {
  p.px(x, y, c.FOAM);
  if (k > -0.4) { p.px(x - 1, y, c.GLINT); p.px(x + 1, y, c.GLINT); p.px(x, y - 1, c.GLINT); p.px(x, y + 1, c.GLINT); }
  if (k > 0.4) { p.px(x - 2, y, c.GLINT); p.px(x + 2, y, c.GLINT); p.px(x, y - 2, c.GLINT); p.px(x, y + 2, c.GLINT); }
}

export { tileNoise, rand };
