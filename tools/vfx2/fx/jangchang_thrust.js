// 장창 찌르기(M7 재제작): 판정 길이만큼 뻗는 긴 창 + 붉은 상모 술. 길이 o.len = 실제 판정 길이(크기 사다리), 16 방향.
// 원점(피벗) = 판정 선분의 가운데(손 쪽 끝 −len/2, 창끝 +len/2). 동쪽(+x)을 향해 그리고, 화가(painter)가 방향마다 1배로 다시 그린다.
// 0f: 판정 띠 전체(길이 × 폭 o.w)를 채운 흰빛 창 모양 섬광 + 그 안에 먹 그림자 창(어디까지·얼마나 넓게 찌르는지 한눈에)
// 1f: 창 본체(붉은 칠 자루 · 한지빛 잎날 · 붉은 상모 술이 뒤로 휘날림) + 판정 폭 가장자리 속도선 + 창끝 별빛
// 2~3f: 창이 손 쪽으로 빠지며 식고, 창끝에서 한지·주홍 부스러기가 앞으로 흩어진다.
// 6색: 외곽 #1a1a1a · 적 3단(#8c1f22 #c8322d #e4604f) · 한지 #e9dcc0 · 황백 #fff1b8.
import { hex, clamp, rand, lerp, ease } from "../../vendor/pixelfx/src/core/index.js";
import { ink } from "../../vendor/pixelfx/src/fx/korean/_g1.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"), H: hex("#e9dcc0"), YH: hex("#fff1b8"),
};
const FPS = 30, N = 4, GAP = 9, MARGIN = 18;

export const meta = {
  name: "Jangchang thrust (M7)",
  desc: "Long spear thrust drawn at the true hit length and width: a white lance-shaped flash fills the hit band with the spear in ink silhouette, then the red-lacquered spear with a cream leaf blade and a streaming red sangmo tassel, edge speed lines and a tip star; it pulls back and sheds flecks.",
  tags: ["nk2", "melee", "weapon_red", "thrust", "spear", "one-shot", "directional"],
  size: [228, 228], origin: [114, 114], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { len: 175, w: 13, seed: 11 },
};

export function frame(o) {
  const H = Math.ceil(o.len / 2) + MARGIN;
  return { size: [H * 2, H * 2], origin: [H, H] };
}

// 잎날 반폭: s = 창끝에서 소켓까지 0..1. 가늘고 긴 버들잎 — 앞 55% 에서 가장 넓고 목에서 좁아진다.
const bladeHalf = (s) => (s < 0.55 ? 2.6 * Math.pow(s / 0.55, 0.62) : lerp(2.6, 1.1, (s - 0.55) / 0.45));

/** 창 한 자루. tip = 창끝 x, back = 자루 끝 x. mode: "shadow"(섬광 속 먹 그림자) | "lit" | "norm" | "cool". stream 0..1 술이 뒤로 뻗는 정도.
 *  가로축은 y = 0.5(화소 가운데) — 축 방향일 때 날·자루가 위아래 대칭인 홀수 줄이 된다. */
function spear(p, tip, back, L, mode, stream, seed) {
  const HL = Math.round(clamp(L * 0.11, 15, 24));
  const xs = tip - HL;                     // 잎날 뿌리(소켓 앞)
  const sock0 = xs - 4;
  const shadow = mode === "shadow", cool = mode === "cool";
  // 자루: 2px(위 R 빛 · 아래 RD). 손 쪽 끝은 점점이 끊어진다.
  if (sock0 - back > 1) {
    p.shade(back, -2, sock0, 2, (x, y) => {
      const yy = Math.round(y - 0.5);
      if (yy < -1 || yy > 0) return;
      if (shadow) return yy < 0 ? C.R : C.RD;   // 섬광 속 자루는 붉은 심(띠를 두 줄로 가르지 않게)
      if (cool) return C.RD;
      const u = (x - back) / Math.max(1, sock0 - back);
      if (u < 0.07 && (Math.floor(x) & 1)) return;
      return yy < 0 ? (mode === "lit" && u > 0.5 ? C.RH : C.R) : C.RD;
    });
  }
  // 상모 술: 소켓 뒤에 붙은 붉은 털 뭉치가 뒤로 흩날린다(앞 좁고 뒤 넓은 붓 모양, 끝은 다섯 갈래)
  const TL = lerp(10, 21, stream), ax = sock0 + 1;
  const tufts = [-4.4, -2.2, 0, 2.2, 4.4];
  p.shade(ax - TL - 1, -7, ax + 0.5, 8, (x, y) => {
    const yy = y - 0.5, u = (ax - x) / TL;          // u: 0 소켓 → 1 끝
    if (u < 0 || u > 1) return;
    const spread = lerp(1.2, 5, Math.pow(Math.min(1, u / 0.75), 0.9)) * lerp(0.75, 1.05, stream);
    const droop = u * u * (cool ? 2 : 1);
    const dy = yy - droop, v = dy / spread;          // −1 위 … 1 아래
    if (Math.abs(v) > 1) return;
    if (u > 0.62) {                                  // 갈래 끝: 갈래 사이를 파낸다
      let best = 9, bk = 0;
      for (let k = 0; k < tufts.length; k++) { const d = Math.abs(v * 5 - tufts[k]); if (d < best) { best = d; bk = k; } }
      const reach = 0.8 + 0.2 * rand(seed, bk, 7);
      if (u > reach || best > lerp(1.6, 0.45, (u - 0.62) / 0.38)) return;
    }
    if (shadow) return v < -0.3 ? C.RH : C.R;
    if (cool) return v < -0.3 ? C.R : C.RD;
    // 결: 털 흐름을 따라가는 1px 어두운 가닥 한 줄(가운데 조금 아래)
    const strand = Math.abs(dy - spread * 0.25) < 0.5 && u > 0.2;
    if (v < -0.4) return C.RH;
    if (v < 0.45) return strand ? C.RD : C.R;
    return C.RD;
  });
  // 소켓(투겁): 4px, 반폭 2 — 한지 테 두 줄 사이 적
  p.shade(sock0, -3, xs + 0.5, 4, (x, y) => {
    const yy = Math.round(y - 0.5);
    if (Math.abs(yy) > 1) return;
    if (shadow) return C.OUT;
    const k = Math.floor(x - sock0);
    if (k === 0 || k === 3) return cool ? C.RD : C.H;
    return yy < 0 ? C.R : C.RD;
  });
  // 잎날
  p.shade(xs, -4, tip + 0.5, 5, (x, y) => {
    const s = (tip - x) / HL;
    if (s < 0 || s > 1) return;
    const yy = y - 0.5, hw = bladeHalf(s);
    if (Math.abs(yy) > hw + 0.25) return;
    if (shadow) return C.OUT;
    if (cool) return yy < 0 ? C.H : C.RD;
    if (yy < -0.5) return mode === "lit" ? C.YH : C.H;   // 빛 받는 위 날
    return C.H;
  });
  // 날 등줄(능): 1px, 앞쪽이 가장 밝다
  if (!shadow && !cool) p.line(tip - 3, 0.5, xs + 2, 0.5, (u) => (u < 0.4 ? C.YH : C.H));
  if (shadow) p.line(tip - 2, 0.5, xs + 3, 0.5, C.RD);
}

/** 판정 띠 모양 섬광: 손에서 가늘게 시작해 판정 폭 o.w 까지 부풀고, 창끝에서 뾰족하게 모인다. */
function lance(p, back, tip, W, hot) {
  const span = tip - back, hw0 = W / 2;
  const half = (x) => {
    const u = (x - back) / span;
    if (u < 0 || x > tip + 4) return -1;
    if (u < 0.78) return lerp(1.2, hw0 + 0.4, ease.outCubic(u / 0.78));
    return hw0 * Math.pow(clamp((tip + 4 - x) / (tip + 4 - (back + span * 0.78))), 0.7);
  };
  p.shade(back, -hw0 - 2, tip + 5, hw0 + 2, (x, y) => {
    const h = half(x), yy = y - 0.5;
    if (h <= 0 || Math.abs(yy) > h) return;
    const v = Math.abs(yy) / h;
    if (!hot) return v > 0.7 ? C.H : undefined;
    return v > 0.78 ? C.H : C.YH;
  });
}

/** 창끝 별빛: 화면 기준 + 모양 반짝임(방향과 무관하게 늘 똑바로) + 창 방향으로 뻗는 앞 빛줄기. ang = 화가 회전각. */
function tipStar(p, x, s, ang) {
  if (s <= 0) return;
  const y = 0.5, ca = Math.cos(ang), sa = Math.sin(ang);
  const sx = [ca, -sa], sy = [sa, ca];                 // 화면 x·y 축의 지역 좌표
  const arm = (v, n, c) => p.line(x + v[0], y + v[1], x + v[0] * n, y + v[1] * n, c);
  const Ls = Math.max(1, Math.round(3 * s));
  for (const k of [1, -1]) { arm([sx[0] * k, sx[1] * k], Ls, C.YH); arm([sy[0] * k, sy[1] * k], Ls, C.YH); }
  if (s > 0.7) for (const [a, b] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) p.px(x + (sx[0] * a + sy[0] * b) * 2, y + (sx[1] * a + sy[1] * b) * 2, C.H);
  p.line(x + 2, y, x + Math.round(10 * s), y, (u) => (u < 0.5 ? C.YH : C.H));
  p.px(x, y, C.YH);
}

export function draw(p, t, o) {
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const L = o.len, W = o.w, seed = o.seed;
  const B = -L / 2, T = L / 2, back = B + GAP;
  if (f === 0) {
    // ① 판정 띠 전체 섬광 + 먹 그림자 창
    ink(p, () => lance(p, back, T, W, true), C.OUT);
    spear(p, T, back + 2, L, "shadow", 0.3, seed);
    return;
  }
  // 창끝 위치: 1~2f 끝까지, 3f 부터 손 쪽으로 빠진다
  const pull = [0, 0, 0, 0.2][f];
  const tip = T - (T - back) * pull, sb = back;     // 자루 뒤끝은 손에 남는다(몸 뒤로 빠지는 부분은 가려진 셈)
  const mode = f === 1 ? "lit" : f === 2 ? "norm" : "cool";
  // ② 판정 폭 가장자리 속도선(한지 1px): 판정 띠의 두 변을 따라 앞으로 내달리며 짧아진다
  if (f <= 3) {
    const hy = Math.floor(W / 2);
    const seg = [[0.3, 0.9], [0.58, 0.94], [0.84, 0.97]][f - 1];
    const x0 = back + (T - back) * seg[0], x1 = back + (T - back) * seg[1];
    for (const side of [-1, 1]) {
      const y = 0.5 + side * hy;
      p.line(x0, y, x1, y, f === 1 ? (u) => (u > 0.8 ? C.YH : C.H) : C.H);
    }
  }
  // ③ 창 본체(먹 외곽)
  ink(p, () => spear(p, tip, sb, L, mode, f === 1 ? 1 : f === 2 ? 0.8 : 0.4, seed), C.OUT);
  // ④ 창끝 별빛
  if (f <= 2) tipStar(p, Math.round(tip) - 1, f === 1 ? 1 : 0.5, o.angle || 0);
  // ⑤ 부스러기: 창끝에서 옆으로 튀는 2px 조각(한지·주홍) — 판정 끝을 넘어 앞으로 번지지 않게 양옆으로만
  if (f === 2) {
    for (let i = 0; i < 4; i++) {
      const side = i % 2 ? 1 : -1, a = side * lerp(0.75, 1.35, rand(seed, i, 0));
      const d = lerp(5, 9, rand(seed, i, 1)), bx = tip - 3 - (i >> 1) * 4;
      const x = bx + Math.cos(a) * d, y = 0.5 + Math.sin(a) * d;
      p.line(x - Math.cos(a) * 1.4, y - Math.sin(a) * 1.4, x, y, i < 2 ? C.H : C.RH);
    }
  }
}
