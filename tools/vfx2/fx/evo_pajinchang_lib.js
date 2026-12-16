// 파진창(破陣槍, 장창 진화) 공용 그리기 — 금빛 큰 창날 · 금장 고리 자루 · 두 겹 상모 술 · 나선 창기 · 창끝 파진(破陣) 물결.
// 장창(jangchang_thrust.js)과 같은 집안(붉은 칠 자루 + 버들잎 날 + 붉은 상모)이되, 한지빛 날 → 금빛 날, 자루 2px → 3px,
// 술 한 겹 → 두 겹 + 금 끈, 그리고 판정 띠를 감아 도는 나선 창기와 창끝 활 모양 물결이 더해진다.
// 동쪽(+x)을 향해 그리고, 축은 y = 0.5(가운데 화소 줄) — 축 방향일 때 위아래 대칭 홀수 줄.
import { hex, clamp, rand, lerp, ease } from "../../vendor/pixelfx/src/core/index.js";

// 6색: 외곽 먹 · 적 3단 · 금 · 황백(뜨거운 심)
export const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"), G: hex("#e8b931"), YH: hex("#fff1b8"),
};

/** 화소 줄 오프셋(가운데 줄 0). */
export const row = (y) => Math.round(y - 0.5);

/** 잎날 반폭(화소 줄 단위): s = 창끝 0 → 날 뿌리 1. 앞 45% 에서 가장 넓고 목에서 좁아진다. */
const bladeHalf = (s, M) => (s < 0.45 ? M * Math.pow(s / 0.45, 0.58) : lerp(M, M * 0.42, (s - 0.45) / 0.55));

/**
 * 파진창 한 자루. tip = 창끝 x, back = 자루 끝 x, HL = 날 길이, BM = 날 최대 반폭(줄).
 * mode: "shadow"(섬광 속 먹 그림자) | "lit" | "norm" | "cool". stream 0..1 술이 뒤로 뻗는 정도.
 * parts: { shaft, tassel, socket, blade } — 투사체(창기 잔상)는 자루·술 없이 날만 쓴다.
 */
export function spear(p, tip, back, HL, BM, mode, stream, seed, parts = {}) {
  const { shaft = true, tassel = true, socket = true, blade = true, bandEvery = 38 } = parts;
  const xs = tip - HL;                       // 날 뿌리
  const sock0 = xs - 6;                      // 투겁(소켓) 6px
  const shadow = mode === "shadow", cool = mode === "cool", lit = mode === "lit";
  // ── 자루 3px: 위 빛(RH/R) · 가운데 R · 아래 RD. 금장 고리(2px)가 일정 간격으로. 손 쪽 끝은 점점이 끊어진다.
  if (shaft && sock0 - back > 1) {
    p.shade(back, -3, sock0, 4, (x, y) => {
      const yy = row(y);
      if (yy < -1 || yy > 1) return;
      const u = (x - back) / Math.max(1, sock0 - back);
      const fx = Math.floor(x);
      if (!shadow && u < 0.06 && (fx & 1)) return;
      const band = ((Math.floor(sock0 - x) % bandEvery) + bandEvery) % bandEvery;
      const isBand = !shadow && (band === 8 || band === 9) && x < sock0 - 4;
      if (shadow) return yy < 0 ? C.R : yy === 0 ? C.RD : C.RD;
      if (cool) return isBand ? C.G : yy < 0 ? C.R : C.RD;
      if (isBand) return yy < 0 ? C.YH : C.G;
      if (yy < 0) return lit && u > 0.45 ? C.RH : C.R;
      return yy === 0 ? C.R : C.RD;
    });
  }
  // ── 상모 술 두 겹: 뒤 큰 술(RD/R) + 앞 작은 술(R/RH), 둘 다 앞 좁고 뒤 넓은 붓 모양, 끝은 갈래.
  if (tassel) {
    const ax = sock0 + 1;
    const layer = (TL, spreadMax, droopK, cols, nt, sd) => {
      const tufts = [];
      for (let k = 0; k < nt; k++) tufts.push(lerp(-5, 5, nt === 1 ? 0.5 : k / (nt - 1)));
      p.shade(ax - TL - 1, -spreadMax - 4, ax + 0.5, spreadMax + 5, (x, y) => {
        const yy = y - 0.5, u = (ax - x) / TL;
        if (u < 0 || u > 1) return;
        const spread = lerp(1.6, spreadMax, Math.pow(Math.min(1, u / 0.72), 0.85)) * lerp(0.78, 1.05, stream);
        const droop = u * u * droopK * (cool ? 1.6 : 1);
        const dy = yy - droop, v = dy / spread;
        if (Math.abs(v) > 1) return;
        if (u > 0.6) {
          let best = 9, bk = 0;
          for (let k = 0; k < tufts.length; k++) { const d = Math.abs(v * 5 - tufts[k]); if (d < best) { best = d; bk = k; } }
          const reach = 0.8 + 0.2 * rand(sd, bk, 7);
          if (u > reach || best > lerp(1.5, 0.45, (u - 0.6) / 0.4)) return;
        }
        if (shadow) return v < -0.3 ? cols[2] : cols[1];
        if (cool) return v < -0.3 ? C.R : C.RD;
        const strand = Math.abs(dy - spread * 0.28) < 0.5 && u > 0.22;
        if (v < -0.42) return cols[2];
        if (v < 0.45) return strand ? cols[0] : cols[1];
        return cols[0];
      });
    };
    layer(lerp(14, 30, stream), 7.2, 3, [C.RD, C.R, C.R], 6, seed);          // 뒤 큰 술
    layer(lerp(9, 19, stream), 4.2, 1.2, [C.R, C.R, C.RH], 4, seed + 3);      // 앞 작은 술(밝음)
  }
  // ── 투겁: 6px, 반폭 2줄 — 금 테 두 줄 사이 적, 앞쪽에 금빛 귀(뒤로 휜 작은 갈고리) 한 쌍.
  if (socket) {
    p.shade(sock0, -4, xs + 0.5, 5, (x, y) => {
      const yy = row(y);
      if (Math.abs(yy) > 2) return;
      if (shadow) return C.OUT;
      const k = Math.floor(x - sock0);
      if (Math.abs(yy) === 2 && (k < 1 || k > 4)) return;   // 가장자리 줄은 둥글게
      if (k === 0 || k === 1 || k === 5) return cool ? C.RD : yy < 0 ? C.YH : C.G;
      return yy < 0 ? C.R : C.RD;
    });
    // 금빛 귀: 날 뿌리에서 위아래로 뒤로 휘는 갈고리(초승달 코등이) — 장창에는 없는 진화 표지
    const ec = shadow ? C.OUT : cool ? C.RD : null;
    for (const sg of [-1, 1]) {
      const pts = [[xs + 1, 0.5 + sg * 2], [xs, 0.5 + sg * 3], [xs - 1, 0.5 + sg * 4], [xs - 2, 0.5 + sg * 5], [xs - 3, 0.5 + sg * 5], [xs - 4, 0.5 + sg * 5], [xs - 5, 0.5 + sg * 4]];
      for (let i = 0; i < pts.length; i++) {
        const c = ec || (i >= 5 ? C.G : sg < 0 ? C.YH : C.G);
        p.px(pts[i][0], pts[i][1], c);
      }
    }
  }
  // ── 잎날(금빛): 위 반 황백 · 아래 반 금, 가운데 등줄 앞은 황백 · 뒤는 금.
  if (blade) {
    p.shade(xs, -BM - 2, tip + 0.5, BM + 3, (x, y) => {
      const s = (tip - x) / HL;
      if (s < 0 || s > 1) return;
      const yy = y - 0.5, hw = bladeHalf(s, BM);
      if (Math.abs(yy) > hw + 0.3) return;
      if (shadow) return C.OUT;
      const r = row(y);
      if (cool) return r < 0 ? C.G : r === 0 ? C.G : C.RD;
      if (r === 0) return s < 0.55 ? C.YH : C.G;            // 등줄
      if (r < 0) return C.YH;
      return Math.abs(yy) > hw - 0.9 && s > 0.12 && s < 0.85 ? C.G : C.G;
    });
    if (shadow) p.line(tip - 3, 0.5, xs + 3, 0.5, C.RD);
  }
}

/**
 * 판정 띠 모양 섬광: 손에서 가늘게 시작해 판정 폭 W 까지 부풀고, 창끝에서 뾰족하게 모인다.
 * 심 황백 · 테 금. 반환값 없음(외곽은 호출자가 ink 로 두른다).
 */
export function lance(p, back, tip, W) {
  const span = tip - back, hw0 = W / 2;
  const half = (x) => {
    const u = (x - back) / span;
    if (u < 0 || x > tip + 3) return -1;
    if (u < 0.8) return lerp(1.5, hw0 + 0.3, ease.outCubic(u / 0.8));
    return hw0 * Math.pow(clamp((tip + 3 - x) / (tip + 3 - (back + span * 0.8))), 0.62);
  };
  p.shade(back, -hw0 - 2, tip + 4, hw0 + 2, (x, y) => {
    const h = half(x), yy = y - 0.5;
    if (h <= 0 || Math.abs(yy) > h) return;
    const v = Math.abs(yy) / h;
    // 심 황백(가운데 55%) · 바깥 금 — 흰빛 면을 줄여 연타 5번의 번쩍임을 누그러뜨리되 띠 전체는 그대로 보인다
    return v > 0.55 ? C.G : C.YH;
  });
}

/**
 * 나선 창기: 띠 안을 감아 도는 두 가닥(위상 0 · π). 앞(cos θ > 0)인 조각만 / 뒤인 조각만 골라 그려 창 앞뒤로 엇갈리게.
 * x0..x1 구간, 진폭 A(띠 가운데 기준, 양 끝에서 0 으로 모임), 파장 lam, 위상 ph. which: "front"|"back"|"all".
 * col(u, front) → 색(u 0 뒤 → 1 앞).
 */
export function helix(p, x0, x1, A, lam, ph, which, col, gapFn) {
  const k = (Math.PI * 2) / lam, n = Math.max(2, Math.ceil(x1 - x0));
  for (const base of [0, Math.PI]) {
    let prev = null;
    for (let i = 0; i <= n; i++) {
      const x = x0 + ((x1 - x0) * i) / n, u = i / n;
      const env = Math.min(1, u / 0.22) * Math.min(1, (1 - u) / 0.14);
      const th = k * (x - x1) + ph + base;
      const y = 0.5 + A * env * Math.sin(th);
      const front = Math.cos(th) >= 0;
      const keep = (which === "all" || (which === "front") === front) && !(gapFn && gapFn(u));
      if (prev && keep && prev.keep) p.line(prev.x, prev.y, x, y, col(u, front));
      prev = { x, y, keep };
    }
  }
}

/** 활 모양 물결(파진): 중심 (cx, 0.5), 반지름 R, ±halfDeg. 점으로 이은 1px 곡선(회전해도 끊기지 않게). col(u) u 0 위 끝 → 1 아래 끝. */
export function bow(p, cx, R, halfDeg, col, gapFn) {
  const h = (halfDeg * Math.PI) / 180, n = Math.max(6, Math.ceil(R * h * 2));
  let prev = null;
  for (let i = 0; i <= n; i++) {
    const u = i / n, a = -h + 2 * h * u;
    const x = cx + Math.cos(a) * R, y = 0.5 + Math.sin(a) * R;
    const keep = !(gapFn && gapFn(u));
    if (prev && keep && prev.keep) p.line(prev.x, prev.y, x, y, col(u));
    prev = { x, y, keep };
  }
}

/** 창끝 별빛: 화면 기준 + 모양(방향과 무관하게 늘 똑바로) + 대각 점 + 앞 빛줄기. ang = 화가 회전각. */
export function tipStar(p, x, s, ang, fwd = 12) {
  if (s <= 0) return;
  const y = 0.5, ca = Math.cos(ang), sa = Math.sin(ang);
  const sx = [ca, -sa], sy = [sa, ca];
  const arm = (v, n0, n, c) => p.line(x + v[0] * n0, y + v[1] * n0, x + v[0] * n, y + v[1] * n, c);
  const Ls = Math.max(1, Math.round(5 * s));
  for (const k of [1, -1]) {
    arm([sx[0] * k, sx[1] * k], 1, Ls, (u) => (u < 0.55 ? C.YH : C.G));
    arm([sy[0] * k, sy[1] * k], 1, Ls, (u) => (u < 0.55 ? C.YH : C.G));
  }
  if (s > 0.7) for (const [a, b] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) {
    p.px(x + (sx[0] * a + sy[0] * b) * 2, y + (sx[1] * a + sy[1] * b) * 2, C.G);
  }
  if (fwd > 0) p.line(x + 2, y, x + Math.round(fwd * s), y, (u) => (u < 0.5 ? C.YH : C.G));
  p.px(x, y, C.YH);
}

export { clamp, rand, lerp, ease };
