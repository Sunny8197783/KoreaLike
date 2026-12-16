// 철질려진(鐵蒺藜陣, 진화) 공용: 철질려 마름쇠(cheoljillyeo_lib.js)의 같은 정사면체 실루엣을 '금테 두른 진(陣)의 마름쇠'로 키운다.
// 바탕 마름쇠와 다른 점 — 한 치 더 크고(가시 길이 caltropEvoL), 빛 받는 능선이 쇠 회색 대신 금(#e8b931), 날끝 백열이 황백(#fff1b8),
// 쇠뭉치(허브)가 금 고리를 두른 진의 매듭이다. 바닥에는 판정 반경의 검붉은 네 마디 진 테(陣界)가 깔린다.
// 원점 = 땅 위 판정 중심. 빛은 왼쪽 위에서. 기본 형상(caltropGeom·ROT)은 바탕 lib 것을 그대로 쓴다(바탕 파일은 고치지 않는다).
// 6색: 먹 #1a1a1a · 쇠 #544a6b · 달군 적 #8c1f22 · 적 밝음 #e4604f · 금 #e8b931 · 황백 #fff1b8.
import { hex, clamp, TAU, rand, lerp, ease } from "../../vendor/pixelfx/src/core/index.js";
import { ROT, caltropGeom } from "./cheoljillyeo_lib.js";

export { ROT, caltropGeom };

export const C = {
  O: hex("#1a1a1a"), I2: hex("#544a6b"), J: hex("#8c1f22"),
  H: hex("#e4604f"), G: hex("#e8b931"), Y: hex("#fff1b8"),
};

// 가시 길이: 바탕(0.6r+1.5, 7..13)보다 한 치 더 — 진화 마름쇠가 한눈에 더 크다(r12 → 10px, r21 → 15px).
export const caltropEvoL = (r) => clamp(Math.round((0.62 * r + 2.6) * 2) / 2, 8, 15);

/**
 * 진의 마름쇠 한 개.
 *  heat  0..1 : 날끝이 얼마나 달았나(1 = 끝 두 마디 황백)
 *  hot   true : 몸 전체가 달아 번쩍(착지·물림 첫 프레임) — 금·황백
 *  glint -1 | 0..1 : 선 가시를 타고 오르는 금 반짝임 위치
 *  knot  0..1 : 허브 금 매듭 밝기(0 = 금 테만, 1 = 황백 심)
 */
export function drawCaltropEvo(p, cx, cy, g, o = {}) {
  const { heat = 0.5, hot = false, glint = -1, shadow = true, knot = 0 } = o;
  const { hx, hy, sp, hw0, L } = g;
  const B = Math.ceil(L + 4);
  const hub = clamp(L * 0.2, 1.4, 2.3) + 0.6;
  const lx = -0.6, ly = -0.8;
  p.shade(cx - B, cy - B - L, cx + B, cy + B * 0.7, (x0, y0) => {
    const x = x0 - cx, y = y0 - cy;
    const dh = Math.hypot(x - hx, y - hy);
    let inside = null, edge = false;
    if (dh <= hub) {
      if (hot) return dh < 1.1 ? C.Y : C.G;
      // 금 매듭: 바깥 금 고리 + 쇠 속, 빛 받는 쪽 심이 황백
      const lit = (x - hx) * lx + (y - hy) * ly;
      if (dh < 0.9 && knot > 0.5) return C.Y;
      return lit > 0.6 ? C.G : C.I2;
    }
    for (const s of sp) {
      const vx = s.x1 - s.x0, vy = s.y1 - s.y0, len2 = vx * vx + vy * vy, len = Math.sqrt(len2);
      const u = ((x - s.x0) * vx + (y - s.y0) * vy) / len2;
      if (u < -0.2 || u > 1.08) continue;
      const uc = clamp(u, 0, 1);
      const px = s.x0 + vx * uc, py = s.y0 + vy * uc;
      const side = ((x - px) * -vy + (y - py) * vx) / len;
      const d = Math.abs(side);
      const hw = hw0 * Math.pow(1 - uc, 0.85) + 0.45;
      if (d <= hw && u <= 1.0) { inside = { s, u: uc, side, hw }; break; }
      if (d <= hw + 1.0) edge = true;
    }
    if (inside) {
      const { s, u, side, hw } = inside;
      const nx = -(s.y1 - s.y0), ny = s.x1 - s.x0;
      const lit = Math.sign(side) * (nx * lx + ny * ly) > 0;
      if (hot) return u > 0.5 || (lit && Math.abs(side) > hw * 0.3) ? C.Y : C.G;
      const dt = (1 - u) * Math.hypot(s.x1 - s.x0, s.y1 - s.y0);
      if (glint >= 0 && s.up && Math.abs(u - glint) < 0.13 && lit) return C.Y;
      if (dt < 1.2 + heat * 1.2) return heat > 0.4 || dt < 1.2 ? C.Y : C.G;
      // 빛 받는 능선 1px = 금(바탕은 쇠 회색) · 그늘 능선 = 검붉음 · 몸 = 적 밝음
      if (lit && Math.abs(side) > hw - 0.5 && hw > 1.0 && u > 0.2 && u < 0.72) return C.G;
      if (!lit && Math.abs(side) > hw - 0.75) return C.J;
      return C.H;
    }
    if (edge) return C.O;
    if (shadow) {
      const ex = (x - 0.8) / (L * 0.68), ey = (y - 1.2) / (L * 0.3);
      if (ex * ex + ey * ey <= 1) return C.O;
    }
  });
}

/** 판정 원 테(1px). style: "solid" | "dots"(k%3) | "sparse"(k%5). under: 바깥 먹 받침, inner: 안쪽 한 줄 색. */
export function ring(p, r, col, style = "solid", under = true, inner = 0) {
  const R = r + 2;
  p.shade(-R, -R, R, R, (x, y) => {
    const d = Math.hypot(x, y), dd = d - r;
    if (dd > -0.5 && dd <= 0.5) {
      if (style === "solid") return col;
      const k = Math.floor(((Math.atan2(y, x) + Math.PI) / TAU) * r * 2.4);
      if (style === "dots" ? k % 3 !== 2 : k % 5 === 0) return col;
      return;
    }
    if (inner && dd > -1.5 && dd <= -0.5 && style === "solid") return inner;
    if (under && style === "solid" && dd > 0.5 && dd <= 1.5) return C.O;
  });
}

/**
 * 진 테(陣界): 판정 반경 r 에 네 마디 호(각 마디 span 라디안), 마디 양 끝 1px 금 못. 바닥 마름쇠 아래 깔리는 1px 검붉은 경계.
 * a0: 시작 각, col: 호 색, stud: 못 색(null 이면 없음).
 */
export function wardRing(p, r, a0, span, col, stud = null, n = 4) {
  const R = r + 1;
  const step = TAU / n;
  p.shade(-R, -R, R, R, (x, y) => {
    const d = Math.hypot(x, y), dd = d - r;
    if (dd <= -0.5 || dd > 0.5) return;
    let a = Math.atan2(y, x) - a0;
    a = ((a % step) + step) % step;              // 마디 안 위치(0..step)
    const c = step * 0.5;                          // 마디 가운데 = 호, 마디 경계 = 못
    const e = Math.abs(a - c);
    if (e <= span * 0.5) return stud && e > span * 0.5 - 1.1 / r ? stud : col;   // 마디 양 끝 1px = 금 못
  });
}

/** 판정 원 위 안쪽을 겨눈 가시 쐐기 n개(밑 폭 3px → 끝 1px, 먹 테). */
export function thornWedges(p, rr, n, len, col, a0 = 0, tipCol = null, outline = true) {
  for (let i = 0; i < n; i++) {
    const a = a0 + (i * TAU) / n, ca = Math.cos(a), sa = Math.sin(a), tx = -sa, ty = ca;
    const bx = ca * rr, by = sa * rr, kx = ca * (rr - len), ky = sa * (rr - len);
    if (outline) p.tri(bx + ca * 1.2 + tx * 2.4, by + sa * 1.2 + ty * 2.4, bx + ca * 1.2 - tx * 2.4, by + sa * 1.2 - ty * 2.4, kx - ca * 1.6, ky - sa * 1.6, C.O);
    p.tri(bx + tx * 1.5, by + ty * 1.5, bx - tx * 1.5, by - ty * 1.5, kx, ky, col);
    if (tipCol) p.px(Math.round(kx + ca * 0.5), Math.round(ky + sa * 0.5), tipCol);
  }
}

/** 땅을 스치며 바깥으로 튀는 불티 n개(결정적) — 황백 → 금 → 적 → 검붉음으로 식는다. */
export function groundSparks(p, t, n, reach, life, seed, a0 = 0, start = 0) {
  for (let i = 0; i < n; i++) {
    const a = a0 + (i + rand(seed, i, 1) * 0.7) * (TAU / n);
    const lf = life * lerp(0.7, 1.15, rand(seed, i, 2));
    const q = t / lf;
    if (q < 0 || q >= 1) continue;
    const dist = start + (reach * lerp(0.75, 1, rand(seed, i, 3)) - start) * ease.outCubic(q);
    const ca = Math.cos(a), sa = Math.sin(a) * 0.75;
    const x = ca * dist, y = sa * dist - 1 - (1 - q) * 2 * rand(seed, i, 4);
    const len = Math.max(0, Math.round(3 * (1 - q)));
    const c = q < 0.25 ? C.Y : q < 0.5 ? C.G : q < 0.75 ? C.H : C.J;
    for (let k = len; k >= 1; k--) p.px(Math.round(x - ca * k), Math.round(y - sa * k), k === 1 ? c : q < 0.5 ? C.H : C.J);
    p.px(Math.round(x), Math.round(y), c);
  }
}

/** 별 반짝임(+자 4팔). */
export function star(p, x, y, arm, c, tip) {
  p.px(x, y, c);
  for (let k = 1; k <= arm; k++) {
    const cc = k === arm ? tip : c;
    p.px(x + k, y, cc); p.px(x - k, y, cc); p.px(x, y + k, cc); p.px(x, y - k, cc);
  }
}

/** 진 매듭 표(마름모 3x3 + 먹 테): 대형 진의 마디·연결점. lit 0 = 금, 1 = 황백 심. */
export function knotMark(p, x, y, col, core, ink = true) {
  x = Math.round(x); y = Math.round(y);
  if (ink) {
    for (const [dx, dy] of [[0, -2], [-1, -1], [1, -1], [-2, 0], [2, 0], [-1, 1], [1, 1], [0, 2]]) p.px(x + dx, y + dy, C.O);
  }
  p.px(x, y - 1, col); p.px(x - 1, y, col); p.px(x + 1, y, col); p.px(x, y + 1, col);
  p.px(x, y, core);
}
