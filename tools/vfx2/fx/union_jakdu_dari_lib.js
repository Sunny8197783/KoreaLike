// 작두다리(결합: 대작두 + 베가르기) 공용 그림 도구 — 팔레트·균열 모양·선 작두날·길베 천 띠.
// 바탕 작두(jakdu_shockwave.js / jakdu_blades.js)의 균열·날 그리기를 이 결합용으로 옮겨 와 금빛 달굼·흰 길베를 더했다
// (바탕 무구 파일은 건드리지 않는다). 6색: 먹 #221c2e · 짙은 적 #8c1f22 · 적 #c8322d · 금 #e8b931 · 옅은 금 #f5d66b · 백 #f2ece0.
import { hex, clamp, rand, TAU, lerp } from "../../vendor/pixelfx/src/core/index.js";

export const C = {
  INK: hex("#221c2e"), RD: hex("#8c1f22"), R: hex("#c8322d"), G: hex("#e8b931"), LG: hex("#f5d66b"), W: hex("#f2ece0"),
};

/** 달굼 색(앞면이 지난 뒤 흐른 초): 백 → 옅은 금 → 금 → 적 → 짙은 적 → 0(먹으로 식음). */
export const heatCol = (age) => (age < 0.04 ? C.W : age < 0.08 ? C.LG : age < 0.13 ? C.G : age < 0.3 ? C.R : age < 0.44 ? C.RD : 0);

/** 균열 모양(결정적): 바탕 작두보다 갈래가 많다(10~16). 갈래마다 꺾인 점 목록 [x, y, d] 와 가지 하나. */
export function cracks(r, seed) {
  const NC = Math.round(clamp(r / 11, 10, 16)) & ~1, out = [];
  const ks = clamp(r / 100, 1, 1.8), ja = clamp(r / 100, 1, 1.6);
  const k0 = rand(seed, 1) * TAU;
  for (let i = 0; i < NC; i++) {
    const main = i % 2 === 0;
    const a = k0 + (i / NC) * TAU + (rand(seed, i, 2) - 0.5) * (TAU / NC) * 0.6;
    const L = main ? r - 4 : r * lerp(0.45, 0.72, rand(seed, i, 3));
    const r0 = 6;
    const ca = Math.cos(a), sa = Math.sin(a), px = -sa, py = ca;
    const pts = [[ca * r0, sa * r0, r0]];
    let d = r0, side = rand(seed, i, 4) < 0.5 ? -1 : 1;
    while (d < L) {
      d = Math.min(L, d + lerp(7, 12, rand(seed, i, d | 0, 5)) * ks);
      const j = d >= L ? 0 : side * lerp(1.5, 3.5, rand(seed, i, d | 0, 6)) * ja * clamp(d / 24, 0.4, 1);
      side = -side;
      pts.push([ca * d + px * j, sa * d + py * j, d]);
    }
    let br = null;
    if (pts.length > 3) {
      const bi = 1 + Math.floor(rand(seed, i, 7) * (pts.length - 2));
      const b = pts[bi], ba = a + (rand(seed, i, 8) < 0.5 ? -1 : 1) * lerp(0.35, 0.6, rand(seed, i, 9));
      const bl = Math.min(L - b[2], lerp(0.18, 0.3, rand(seed, i, 10)) * r);
      if (bl > 6) {
        br = [[b[0], b[1], b[2]]];
        const nb = Math.max(2, Math.round(bl / (8 * ks)));
        const bpx = -Math.sin(ba), bpy = Math.cos(ba);
        for (let q = 1; q <= nb; q++) {
          const u = q / nb, jj = q === nb ? 0 : (q % 2 ? 1 : -1) * lerp(1, 2.5, rand(seed, i, q, 12));
          br.push([b[0] + Math.cos(ba) * bl * u + bpx * jj, b[1] + Math.sin(ba) * bl * u + bpy * jj, b[2] + bl * u]);
        }
      }
    }
    out.push({ pts, br, main, L, a });
  }
  return out;
}

/** 꺾인 선을 d ≤ dmax 까지. ink 면 먹 갈라짐(안쪽 ink px 까지는 심 둘레 3px 틈, 끝은 (+1,+1) 그림자), 아니면 colAt(d) 색 심. */
export function drawCrack(p, pts, dmax, colAt, ink) {
  for (let k = 1; k < pts.length; k++) {
    const [x0, y0, d0] = pts[k - 1], [x1, y1, d1] = pts[k];
    if (d0 >= dmax) break;
    const u = d1 > dmax ? (dmax - d0) / (d1 - d0) : 1;
    const xe = lerp(x0, x1, u), ye = lerp(y0, y1, u);
    if (ink) {
      p.line(x0 + 1, y0 + 1, xe + 1, ye + 1, C.INK);
      if (d0 < ink) {
        p.line(x0 - 1, y0, xe - 1, ye, C.INK); p.line(x0, y0 - 1, xe, ye - 1, C.INK);
        p.line(x0 + 1, y0, xe + 1, ye, C.INK); p.line(x0, y0 + 1, xe, ye + 1, C.INK);
      }
    } else {
      const c = colAt((d0 + lerp(d0, d1, u)) * 0.5);
      if (c) p.line(x0, y0, xe, ye, c);
    }
  }
}

/**
 * 판정 테 위에 곧게 선 작두날 하나(날끝이 위, 날이 바깥쪽 dir 을 본다). bx 가운데, by 땅 줄, h 날 높이(0 이면 땅의 틈만),
 * look: "white" · "gold" · "hot" · "cool" · "far"(먼 쪽 달군 날). slitCol: 틈만 그릴 때 달군 색.
 * 모양(폭 5 + 먹 외곽): 등(dir 반대쪽 1열) 짙게 · 몸 · 날(dir 쪽 1열) 밝게. 위 4줄은 날 쪽으로 모이는 뾰족한 날끝, 밑동은 굴대 구멍 + 땅에 박힌 틀.
 */
export function standBlade(p, bx, by, h, dir, look, slitCol) {
  // 땅에 박힌 작두틀(먹 2줄, 가운데 달군 틈)
  for (let x = bx - 4; x <= bx + 4; x++) p.px(x, by + 1, C.INK);
  if (h <= 0) {
    for (let x = bx - 3; x <= bx + 3; x++) p.px(x, by, slitCol || C.R);
    p.px(bx - 4, by, C.INK); p.px(bx + 4, by, C.INK);
    return;
  }
  const edge = look === "white" ? C.W : look === "gold" ? C.W : look === "hot" ? C.LG : look === "far" ? C.G : C.G;
  const body = look === "white" ? C.LG : look === "gold" ? C.G : look === "hot" ? C.R : look === "far" ? C.RD : C.RD;
  const lite = look === "white" ? C.W : look === "gold" ? C.LG : look === "hot" ? C.G : look === "far" ? C.R : C.R;
  const spine = look === "white" ? C.G : look === "gold" ? C.R : look === "hot" ? C.RD : C.INK;
  const ty = by - h;
  // 줄마다 [왼, 오른] (dir = +1 기준, 날은 오른쪽): 위 4줄은 오른쪽으로 모이는 날끝
  const span = (k) => (k === 0 ? [1, 1] : k === 1 ? [0, 1] : k === 2 ? [-1, 1] : k === 3 ? [-2, 1] : [-3, 1]);
  const X = (u) => bx + (dir > 0 ? u : -u - 1);
  for (let y = ty; y <= by; y++) {
    const k = y - ty, [l, rr] = span(k);
    // 외곽
    p.px(X(l - 1), y, C.INK); p.px(X(rr + 1), y, C.INK);
    if (k === 0) { p.px(X(l), y - 1, C.INK); p.px(X(rr + 1), y - 1, C.INK); }
    if (k >= 1 && k <= 3) p.px(X(l), y - 1, C.INK);
    for (let u = l; u <= rr; u++) {
      let c = u === rr ? edge : u === l && k >= 4 ? spine : body;
      if (k >= 3 && u === rr - 1 && (k + bx) % 4 === 0) c = lite;                       // 날 따라 내려가는 광택 마디
      if (y === by - 2 && u === -2 && h >= 8) c = C.INK;                                 // 굴대 구멍
      if (y === by) c = u === rr ? lite : C.INK;                                         // 땅에 박힌 밑동
      p.px(X(u), y, c);
    }
  }
}

/**
 * 길베 천 띠(판정 테 안쪽에 깔린 흰 길): 테에서 안쪽 s∈[0, 7) — 0 먹 테두리 · 1~4 백(주름마다 옅은 금 골 1px) · 5 옅은 금 그늘 · 6 먹.
 * vis(ang) 가 false 인 각도는 비운다(펼쳐지는 중·점선). rollAt(ang) 이 참이면 펼쳐지는 끝의 말린 천 뭉치(한 px 두껍고 밝다).
 */
export function clothRing(p, r, f, vis, rollAt) {
  const R1 = r + 2;
  const per = Math.max(20, Math.round((r * TAU) / 8));       // 주름 간격 ≈ 8px
  p.shade(-R1, -R1, R1, R1, (x, y) => {
    const d = Math.hypot(x, y);
    if (d > r + 1.5 || d < r - 8) return;
    const ang = Math.atan2(y, x);
    if (!vis(ang)) return;
    const wob = Math.sin(ang * 9 + f * 0.9) * 0.55;            // 천이 살짝 들썩인다(1px)
    const roll = rollAt ? rollAt(ang) : false;
    const s = r + wob - d + (roll ? 1 : 0);
    if (s < -0.5 || s >= 7) return;
    const g = ((ang + Math.PI) / TAU) * per;
    const pf = g - Math.floor(g);
    const crease = pf < 1 / 8;                                   // 접힌 골(1px 옅은 금)
    const fold = pf < 1.6 / 8;                                  // 골 아래 그늘(안쪽 줄 금)
    if (s < 0.5) return C.INK;
    if (s < 1.5) return C.W;
    if (s < 4.5) return roll ? C.W : crease ? C.LG : C.W;
    if (s < 5.5) return roll ? C.LG : fold ? C.G : C.LG;
    if (s < 6.5) return C.INK;
  });
}
