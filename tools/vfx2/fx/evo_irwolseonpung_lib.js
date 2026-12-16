// 일월선풍(진화) 공용 그리기: 부채꼴 띠(band) · 바람 갈고리(curl) — buchae_gust.js 의 것을 진화용으로 복사해 넓혔다
// (기본 무구 파일은 고치지 않는다). 해(日)·달(月) 문장(sun / moon)은 부채 지면·회오리 심·끌어오기 고리가 함께 쓴다.
import { hex } from "../../vendor/pixelfx/src/core/index.js";

// 진화 부채 6색: 먹 · 한지 그늘 · 한지 · 금 · 옅은 금 · 예약 백(흰 무구)
export const CG = {
  OUT: hex("#1a1a1a"), D: hex("#857154"), L: hex("#d2c19c"), G: hex("#e8b931"), P: hex("#fff1b8"), W: hex("#f2ece0"),
};

// 부채꼴 둘레 띠: 반지름 rad(바깥) 에서 안으로 w(u) px, 각 a0..a1. col(u, e, ww) — e = 바깥에서 잰 px 깊이(0 = 바깥 테).
export function band(p, rad, w, a0, a1, col, wMaxHint = 12) {
  const wf = typeof w === "function";
  const wMax = wf ? wMaxHint : w;
  const ri = Math.max(0, rad - wMax - 1);
  let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
  const pts = [a0, a1];
  for (const q of [-Math.PI, -Math.PI / 2, 0, Math.PI / 2, Math.PI]) if (a0 < q && a1 > q) pts.push(q);
  for (const a of pts) for (const r of [ri, rad]) {
    const x = Math.cos(a) * r, y = Math.sin(a) * r;
    x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y);
  }
  const span = a1 - a0;
  p.shade(x0 - 1, y0 - 1, x1 + 1, y1 + 1, (x, y) => {
    const d = Math.hypot(x, y);
    if (d > rad || d < ri) return;
    let g = Math.atan2(y, x);
    if (g < a0) g += Math.PI * 2;
    if (g > a1) g -= Math.PI * 2;
    if (g < a0 || g > a1) return;
    const u = (g - a0) / span, ww = wf ? w(u) : w;
    const e = rad - d;
    if (ww <= 0 || e >= ww) return;
    return col(u, e, ww);
  });
}

// 바람 갈고리: (x, y) 에서 접선 (tx, ty) 로 나가 side 로 말리는 나선. k = 0..1 식음. pal = [뜨거움..식음] 4색.
export function curl(p, x, y, tx, ty, side, rr, turns, k, pal) {
  const [c0, c1, c2, c3] = pal;
  const nx = -ty * side, ny = tx * side;
  const cx = x + nx * rr, cy = y + ny * rr;
  const a0 = Math.atan2(y - cy, x - cx);
  const steps = Math.max(12, Math.round(rr * 7 * turns));
  let px = x, py = y;
  for (let i = 1; i <= steps; i++) {
    const s = i / steps, a = a0 + side * s * turns * Math.PI * 2;
    const r = rr * (1 - 0.45 * s);
    const qx = cx + Math.cos(a) * r, qy = cy + Math.sin(a) * r;
    const c = s < 0.3 ? (k < 0.35 ? c0 : k < 0.7 ? c1 : c2) : s < 0.7 ? (k < 0.5 ? c1 : c2) : k < 0.5 ? c2 : c3;
    if (s < 0.4 && rr >= 4) {
      const ix = (cx - qx) / r, iy = (cy - qy) / r;
      p.line(px + ix, py + iy, qx + ix, qy + iy, k < 0.5 ? c2 : c3);
    }
    p.line(px, py, qx, qy, c);
    px = qx; py = qy;
  }
}

// 해 문장: 먹 테 원판(금) + 옅은 금 속 + 흰 심, 빛살 8(길고 짧게 번갈아) — rot 로 돈다. rs = 원판 반지름.
// pal = { OUT, G, P, W, ray } (ray = 빛살 색, 0 이면 빛살 없음)
export function sun(p, x, y, rs, rot, pal, rays = 8) {
  const { OUT, G, P, W } = pal;
  p.shade(x - rs - 2, y - rs - 2, x + rs + 2, y + rs + 2, (px, py) => {
    const d = Math.hypot(px - x, py - y);
    if (d > rs + 1) return;
    if (d > rs) return OUT;
    if (d < rs * 0.3) return W;
    if (d < rs * 0.7) return P;
    return G;
  });
  if (pal.ray) {
    for (let i = 0; i < rays; i++) {
      const a = rot + (i * Math.PI * 2) / rays, ca = Math.cos(a), sa = Math.sin(a);
      const r0 = rs + 2, r1 = rs + (i % 2 ? 3 : 5);
      p.line(x + ca * r0, y + sa * r0, x + ca * r1, y + sa * r1, (u) => (u < 0.5 ? pal.ray : pal.rayTip || pal.ray));
    }
  }
}

// 달 문장(초승달): 반지름 rm 원판에서 (off, 0)·rot 만큼 밀린 원판을 뺀 초승달. 먹 테 + 흰 몸 + 안쪽 그늘 1px.
// pal = { OUT, body, shade, back? } — back 이 있으면 빠진 쪽(달의 어두운 몸)을 그 색으로 채운다.
export function moon(p, x, y, rm, rot, pal, offK = 0.55, rcK = 0.86) {
  const off = rm * offK, ox = x + Math.cos(rot) * off, oy = y + Math.sin(rot) * off;
  const rc = rm * rcK;
  p.shade(x - rm - 2, y - rm - 2, x + rm + 2, y + rm + 2, (px, py) => {
    const d = Math.hypot(px - x, py - y);
    if (d > rm + 1) return;
    const dc = Math.hypot(px - ox, py - oy);
    if (d > rm) return dc < rc - 1 && !pal.back ? undefined : pal.OUT;
    if (dc < rc) {
      if (!pal.back) return dc > rc - 1 ? pal.OUT : undefined;
      return dc > rc - 1 ? pal.OUT : pal.back;
    }
    if (dc < rc + 1.2) return pal.shade;
    return pal.body;
  });
}
