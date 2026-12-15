// 삼지창 M7 시트 공용 래스터(화면 축 정렬 1배 격자). 회전은 painter 에 맡기지 않고(비스듬한 1px 선이 끊기거나 겹친다)
// 방향 벡터로 직접 픽셀을 고른다. 좌표 = 피벗 픽셀(0,0)의 중심 기준 정수 픽셀.
// 쓰는 곳: samjichang_thrust.js · samjichang_mark.js (효과 모듈 아님 — 작업 목록에 넣지 않는다).
import { hex } from "../../vendor/pixelfx/src/core/index.js";

export const COL = {
  OUT: hex("#1a1a1a"),
  RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"),
  YD: hex("#a97c1b"), Y: hex("#e8b931"), YL: hex("#f5d66b"), YH: hex("#fff1b8"),
};

export class Grid {
  constructor(r) {
    this.r = r; this.n = r * 2 + 1; this.c = new Uint32Array(this.n * this.n); this.k = new Uint8Array(this.n * this.n);
  }
  idx(x, y) {
    x = Math.round(x); y = Math.round(y);
    if (x < -this.r || y < -this.r || x > this.r || y > this.r) return -1;
    return (y + this.r) * this.n + (x + this.r);
  }
  set(x, y, c, keep = false) { const i = this.idx(x, y); if (i >= 0 && c && !(keep && this.c[i])) { this.c[i] = c; this.k[i] = 1; } }
  get(x, y) { const i = this.idx(x, y); return i >= 0 ? this.c[i] : 0; }
  /** Bresenham 1px 선(끝점 반올림). c 는 색 또는 (i, n) => 색. */
  line(x0, y0, x1, y1, c, keep = false) {
    x0 = Math.round(x0); y0 = Math.round(y0); x1 = Math.round(x1); y1 = Math.round(y1);
    const dx = Math.abs(x1 - x0), dy = -Math.abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1;
    const n = Math.max(dx, -dy);
    let e = dx + dy, i = 0;
    for (;;) {
      const cc = typeof c === "function" ? c(i, n) : c;
      if (cc) this.set(x0, y0, cc, keep);
      if (x0 === x1 && y0 === y1) break;
      const e2 = 2 * e;
      if (e2 >= dy) { e += dy; x0 += sx; }
      if (e2 <= dx) { e += dx; y0 += sy; }
      i++;
    }
  }
  /** 방향 프레임 셰이더: 원점 (ox,oy), 방향 (dx,dy) 에서 u(앞)·v(옆) 를 재어 fn(u, v) → 색|0. 범위 u0..u1, |v| ≤ vw. */
  field(ox, oy, dx, dy, u0, u1, vw, fn) {
    const pts = [[u0, -vw], [u0, vw], [u1, -vw], [u1, vw]].map(([u, v]) => [ox + dx * u - dy * v, oy + dy * u + dx * v]);
    const xs = pts.map((p) => p[0]), ys = pts.map((p) => p[1]);
    const xa = Math.floor(Math.min(...xs)) - 1, xb = Math.ceil(Math.max(...xs)) + 1, ya = Math.floor(Math.min(...ys)) - 1, yb = Math.ceil(Math.max(...ys)) + 1;
    for (let y = ya; y <= yb; y++) for (let x = xa; x <= xb; x++) {
      const rx = x - ox, ry = y - oy, u = rx * dx + ry * dy, v = -rx * dy + ry * dx;
      if (u < u0 - 0.5 || u > u1 + 0.5 || Math.abs(v) > vw + 0.5) continue;
      const c = fn(u, v, x, y);
      if (c) this.set(x, y, c);
    }
  }
  /** 4-이웃 외곽선: 빈 칸 중 칠한 칸 옆이면 c. */
  outline(c) {
    const n = this.n, C = this.c, add = [];
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
      const i = y * n + x;
      if (C[i]) continue;
      if ((x > 0 && C[i - 1]) || (x < n - 1 && C[i + 1]) || (y > 0 && C[i - n]) || (y < n - 1 && C[i + n])) add.push(i);
    }
    for (const i of add) C[i] = c;
  }
  /** 외톨이 점(4-이웃이 모두 비었거나 외곽선뿐) 지우기 — 반점 방지. */
  despeckle(out) {
    const n = this.n, C = this.c, kill = [];
    for (let y = 1; y < n - 1; y++) for (let x = 1; x < n - 1; x++) {
      const i = y * n + x;
      if (!C[i] || C[i] === out) continue;
      const nb = [C[i - 1], C[i + 1], C[i - n], C[i + n]].filter((v) => v && v !== out).length;
      if (nb === 0) kill.push(i);
    }
    for (const i of kill) C[i] = 0;
  }
  /** painter 로 내보내기(회전·반전 없이 화면 축으로). */
  emit(p) {
    p.place(p.tx, p.ty, false, 0);
    const n = this.n, r = this.r;
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
      const c = this.c[y * n + x];
      if (c) p.px(x - r, y - r, c);
    }
  }
}
