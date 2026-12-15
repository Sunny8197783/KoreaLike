// 철질려(鐵蒺藜) 공용: 네 가시 마름쇠 한 개를 1배 픽셀로 그린다(세 가시는 땅을 딛고 한 가시는 위로 선다 — 정사면체 마름쇠).
// 원점 = 땅 위 판정 중심. 가시 길이 L 은 판정 반경 r 에서 정한다(caltropL). 빛은 왼쪽 위에서.
// 6색: 먹 #1a1a1a · 쇠 #544a6b · 쇠 날 #8f979e(1px 능선만) · 달군 적 #8c1f22 · 적 밝음 #e4604f · 백열 #f4a183.
import { hex, clamp, TAU, rand, lerp, ease } from "../../vendor/pixelfx/src/core/index.js";

export const C = {
  O: hex("#1a1a1a"), I2: hex("#544a6b"), S: hex("#8f979e"),
  J: hex("#8c1f22"), H: hex("#e4604f"), W: hex("#f4a183"),
};

// 가시 길이: 판정 반경 r 의 약 0.7 — 1배에서 마름쇠 폭 ≈ 판정 지름의 75%(예전 0.5r+1 은 13px 안에 쇠 허브만 보였다, 검토 review_misc_cj1)
export const caltropL = (r) => clamp(Math.round((0.6 * r + 1.5) * 2) / 2, 7, 13);

/** 가시 넷의 선분(허브 → 끝), 앞뒤 순서(앞이 먼저). rot: 땅 가시 회전, lift: 몸 전체를 위로(튀어오름). */
// 땅 가시 회전: 아래 · 왼쪽 위 · 오른쪽 위 — 선 가시(위)와 겹치지 않아 가시 넷이 모두 보이는 '✚' 실루엣
// (예전 1.2rad 는 오른쪽 위 땅 가시가 선 가시 뒤에 숨어 세 갈래 덩어리로 읽혔다, 검토 review_misc_cj1)
export const ROT = Math.PI / 2 + 0.3;
export function caltropGeom(L, rot = ROT, lift = 0, tilt = 0) {
  const hh = Math.round(L * 0.38);
  const hx = 0, hy = -hh - lift;
  const sp = [];
  for (let k = 0; k < 3; k++) {
    const a = rot + (k * TAU) / 3 + tilt * 0.6;
    const tx = Math.cos(a) * L, ty = Math.sin(a) * L * 0.6 - lift + Math.sin(a + 1) * tilt * 3;
    sp.push({ x0: hx, y0: hy, x1: tx, y1: ty, depth: ty, up: false });
  }
  // 선 가시: 곧게 위로(살짝 뒤로 기움)
  const ux = 0.5 + tilt * 6, uy = hy - L * 0.92;
  sp.push({ x0: hx, y0: hy, x1: ux, y1: uy, depth: hy + 0.6, up: true });
  sp.sort((a, b) => b.depth - a.depth);
  const hw0 = clamp(L * 0.2, 1.4, 2.3);
  return { hx, hy, sp, hw0, L };
}

/**
 * 마름쇠 한 개.
 *  heat  0..1 : 날끝이 얼마나 달았나(1 = 끝 두 마디 백열)
 *  hot   true : 몸 전체가 달아 번쩍(착지·물림 첫 프레임)
 *  glint -1 | 0..1 : 선 가시를 타고 오르는 반짝임 위치
 *  shadow     : 발밑 먹 그림자
 */
export function drawCaltrop(p, cx, cy, g, o = {}) {
  const { heat = 0.5, hot = false, glint = -1, shadow = true, cool = 0 } = o;
  const { hx, hy, sp, hw0, L } = g;
  const B = Math.ceil(L + 4);
  const hub = clamp(L * 0.2, 1.4, 2.2) + 0.55;   // 쇠 허브는 작게(가시가 주인공)
  const lx = -0.6, ly = -0.8;   // 빛 방향(왼쪽 위)
  p.shade(cx - B, cy - B - L, cx + B, cy + B * 0.7, (x0, y0) => {
    const x = x0 - cx, y = y0 - cy;
    // 허브(가시가 모이는 쇠뭉치)
    const dh = Math.hypot(x - hx, y - hy);
    let inside = null, edge = false;
    if (dh <= hub) {
      if (hot) return dh < 0.9 ? C.W : C.H;
      const lit = (x - hx) * lx + (y - hy) * ly;
      return lit > 0.5 ? C.S : C.I2;
    }
    for (const s of sp) {
      const vx = s.x1 - s.x0, vy = s.y1 - s.y0, len2 = vx * vx + vy * vy, len = Math.sqrt(len2);
      let u = ((x - s.x0) * vx + (y - s.y0) * vy) / len2;
      if (u < -0.2 || u > 1.08) continue;
      const uc = clamp(u, 0, 1);
      const px = s.x0 + vx * uc, py = s.y0 + vy * uc;
      const side = ((x - px) * -vy + (y - py) * vx) / len;   // 부호 있는 옆 거리
      const d = Math.abs(side);
      const hw = hw0 * Math.pow(1 - uc, 0.85) + 0.42;
      if (d <= hw && u <= 1.0) {
        inside = { s, u: uc, side, hw };
        break;
      }
      if (d <= hw + 1.0) edge = true;
    }
    if (inside) {
      const { s, u, side, hw } = inside;
      const nx = -(s.y1 - s.y0), ny = s.x1 - s.x0;
      const lit = Math.sign(side) * (nx * lx + ny * ly) > 0;     // 빛 받는 쪽
      if (hot) return u > 0.55 || (lit && Math.abs(side) > hw * 0.3) ? C.W : C.H;
      // 날끝: 달군 마디
      const dt = (1 - u) * Math.hypot(s.x1 - s.x0, s.y1 - s.y0);   // 날끝까지 남은 px
      if (glint >= 0 && s.up && Math.abs(u - glint) < 0.12 && lit) return C.W;
      if (!cool) {
        // 가시 전체가 달군 쇠: 몸 = 적 밝음, 그늘 능선 = 검붉음, 날끝 = 백열(맥동하며 1~2px 로 늘었다 줄었다), 허브만 쇠.
        // 예전 쇠 보라 몸 + 날끝만 붉음(또 검붉은 몸)은 1배 13px 에서 어두운 점으로 묻혔다(검토 review_misc_cj1·cj8).
        if (dt < 1.2 + heat * 1.1) return heat > 0.4 || dt < 1.2 ? C.W : C.H;
        if (!lit && Math.abs(side) > hw - 0.75) return C.J;
        return C.H;
      }
      if (lit && Math.abs(side) > hw - 0.75 && u < 0.8) return C.S;   // 빛 받는 능선 1px
      return C.I2;
    }
    if (edge) return C.O;
    if (shadow) {
      const ex = (x - 0.8) / (L * 0.66), ey = (y - 1.2) / (L * 0.28);
      if (ex * ex + ey * ey <= 1) return C.O;
    }
  });
}

/** 판정 원 테(1px). style: "solid" | "dots"(k%3) | "sparse"(k%5). col: 색, under: 바깥 먹 받침. */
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

/** 판정 원 위 안쪽을 향한 가시 눈금(n개). len: 길이 px, col 색, a0 시작 각. */
export function thornTicks(p, r, n, len, col, a0 = 0, tipCol = null) {
  for (let i = 0; i < n; i++) {
    const a = a0 + (i * TAU) / n, ca = Math.cos(a), sa = Math.sin(a);
    for (let k = 0; k < len; k++) {
      const rr = r - k;
      p.px(Math.round(ca * rr), Math.round(sa * rr), k === len - 1 && tipCol ? tipCol : col);
    }
  }
}

/** 땅을 스치며 바깥으로 튀는 불티 n개(결정적). t: 경과(s), reach: 멈추는 거리, life: 수명. */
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
    const c = q < 0.3 ? C.W : q < 0.65 ? C.H : C.J;
    for (let k = len; k >= 1; k--) p.px(Math.round(x - ca * k), Math.round(y - sa * k), k === 1 ? c : C.J);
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

/** 판정 원 위 안쪽을 겨눈 쇠가시 쐐기 n개(밑 폭 3px → 끝 1px, 먹 테). rr: 밑 반경, len: 길이. */
export function thornWedges(p, rr, n, len, col, a0 = 0, tipCol = null, outline = true) {
  for (let i = 0; i < n; i++) {
    const a = a0 + (i * TAU) / n, ca = Math.cos(a), sa = Math.sin(a), tx = -sa, ty = ca;
    const bx = ca * rr, by = sa * rr, kx = ca * (rr - len), ky = sa * (rr - len);
    if (outline) p.tri(bx + ca * 1.2 + tx * 2.4, by + sa * 1.2 + ty * 2.4, bx + ca * 1.2 - tx * 2.4, by + sa * 1.2 - ty * 2.4, kx - ca * 1.6, ky - sa * 1.6, C.O);
    p.tri(bx + tx * 1.5, by + ty * 1.5, bx - tx * 1.5, by - ty * 1.5, kx, ky, col);
    if (tipCol) p.px(Math.round(kx + ca * 0.5), Math.round(ky + sa * 0.5), tipCol);
  }
}
