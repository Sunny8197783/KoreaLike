// 신칼(M7) 공용 도구: 화면 격자(회전은 여기서 직접 — 화가 회전을 끄고 1배 격자에 바로 찍는다),
// 픽셀 퍼펙트 획(L 모서리 제거), 다각형 채우기, 먹 외곽, 외톨이 점 지우기, 신칼 한 자루 그리기.
// sinkal_proj / sinkal_windup / sinkal_cast / sinkal_turn / sinkal_hit 가 함께 쓴다.
import { hex, clamp, lerp, TAU } from "../../vendor/pixelfx/src/core/index.js";

// 시트당 6색: 먹 외곽 · 적 · 황 · 황백(날 끝·번쩍) · 한지 밝음(술·날) · 한지 그늘
export const C = {
  OUT: hex("#1a1a1a"), R: hex("#c8322d"), Y: hex("#e8b931"), YH: hex("#fff1b8"), H: hex("#e9dcc0"), HD: hex("#b29d76"),
};

/** 화면 격자: 원점 기준 정수 좌표 → {c, ink(외곽 대상)} */
export class Grid {
  constructor() { this.m = new Map(); }
  key(x, y) { return (x + 4096) * 8192 + (y + 4096); }
  set(x, y, c, ink = true) { x = Math.floor(x); y = Math.floor(y); this.m.set(this.key(x, y), { x, y, c, ink }); }
  under(x, y, c, ink = true) { x = Math.floor(x); y = Math.floor(y); const k = this.key(x, y); if (!this.m.has(k)) this.m.set(k, { x, y, c, ink }); }
  get(x, y) { return this.m.get(this.key(Math.floor(x), Math.floor(y))); }
  del(x, y) { this.m.delete(this.key(x, y)); }
  /** 다각형(화면 좌표) 채우기: 픽셀 중심 판정. col(x, y) → 색 또는 0 */
  poly(pts, col, ink = true, under = false) {
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (const [x, y] of pts) { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y); }
    const n = pts.length;
    for (let py = Math.floor(y0); py <= Math.ceil(y1); py++)
      for (let px = Math.floor(x0); px <= Math.ceil(x1); px++) {
        const x = px + 0.5, y = py + 0.5;
        let inside = false;
        for (let i = 0, j = n - 1; i < n; j = i++) {
          const [xi, yi] = pts[i], [xj, yj] = pts[j];
          if (yi > y !== yj > y && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) inside = !inside;
        }
        if (!inside) continue;
        const c = typeof col === "function" ? col(x, y) : col;
        if (c) (under ? this.under(px, py, c, ink) : this.set(px, py, c, ink));
      }
  }
  /** 픽셀 퍼펙트 획: 점 목록(실수) → 정수 칸, 사이를 잇고 L 모서리를 지운다. col(u 0..1) */
  stroke(pts, col, ink = true, under = false) {
    const cells = pathCells(pts);
    const n = cells.length;
    cells.forEach(([x, y], i) => {
      const c = typeof col === "function" ? col(n > 1 ? i / (n - 1) : 0, i) : col;
      if (c) (under ? this.under(x, y, c, ink) : this.set(x, y, c, ink));
    });
    return cells;
  }
  /** 먹 외곽: ink 칸의 4이웃 빈칸을 c 로(diag=true 면 8이웃) */
  outline(c = C.OUT, diag = false) {
    const add = [];
    for (const e of this.m.values()) {
      if (!e.ink) continue;
      const nb = diag ? N8 : N4;
      for (const [dx, dy] of nb) if (!this.m.has(this.key(e.x + dx, e.y + dy))) add.push([e.x + dx, e.y + dy]);
    }
    for (const [x, y] of add) this.m.set(this.key(x, y), { x, y, c, ink: false, out: true });
  }
  /** 외톨이 점 지우기: 같은 색 이웃(8) 없고 이웃이 하나도 없으면 지운다(외곽 제외) */
  despeckle() {
    const kill = [];
    for (const e of this.m.values()) {
      let any = 0;
      for (const [dx, dy] of N8) if (this.m.has(this.key(e.x + dx, e.y + dy))) any++;
      if (!any) kill.push(e);
    }
    for (const e of kill) this.del(e.x, e.y);
  }
  flush(p, clip) {
    for (const e of this.m.values()) {
      if (clip && (Math.abs(e.x + 0.5) > clip[0] || Math.abs(e.y + 0.5) > clip[1])) continue;
      p.px(e.x, e.y, e.c);
    }
  }
}
const N4 = [[1, 0], [-1, 0], [0, 1], [0, -1]];
const N8 = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]];

/** 실수 점 목록 → 이어진 정수 칸(브레즌햄) → L 모서리 제거 */
export function pathCells(pts) {
  const raw = [];
  const push = (x, y) => { const l = raw[raw.length - 1]; if (!l || l[0] !== x || l[1] !== y) raw.push([x, y]); };
  for (let i = 0; i < pts.length; i++) {
    const x1 = Math.floor(pts[i][0]), y1 = Math.floor(pts[i][1]);
    if (!raw.length) { push(x1, y1); continue; }
    let [x0, y0] = raw[raw.length - 1];
    const dx = Math.abs(x1 - x0), dy = -Math.abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1;
    let err = dx + dy;
    while (x0 !== x1 || y0 !== y1) {
      const e2 = 2 * err;
      if (e2 >= dy) { err += dy; x0 += sx; }
      if (e2 <= dx) { err += dx; y0 += sy; }
      push(x0, y0);
    }
  }
  // L 모서리: 앞뒤 칸이 대각으로 닿으면 가운데를 뺀다
  const out = [];
  for (let i = 0; i < raw.length; i++) {
    const a = out[out.length - 1], b = raw[i], c = raw[i + 1];
    if (a && c && Math.abs(a[0] - c[0]) === 1 && Math.abs(a[1] - c[1]) === 1 && (a[0] === b[0] || a[1] === b[1])) continue;
    out.push(b);
  }
  return out;
}

/** 화가의 회전·뒤집기를 끄고 원점만 남긴다(회전은 각 효과가 좌표로 직접) */
export function flat(p) { p.place(p.tx, p.ty, false, 0); }

export const dirv = (a) => [Math.cos(a), Math.sin(a)];

/**
 * 신칼 한 자루(화면 좌표, 원점 = 회전 중심): 날 끝이 B 방향. g 에 그린다.
 *   r: 날 끝까지 거리(판정 반경) · beta: 날 각도 · edgeSign: 날(밝은 쪽)이 +N(1) 또는 -N(-1)
 *   glint: 날 위 빛 위치(0..1, <0 없음) · hot: 날 전체를 황백으로(번쩍)
 * 반환: 술이 매달린 고리 위치(화면)와 손잡이 바깥 방향
 */
export function knife(g, cx, cy, r, beta, opts = {}) {
  const { edgeSign = 1, glint = -1, hot = false, handle = null } = opts;
  const B = dirv(beta), N = [-B[1] * edgeSign, B[0] * edgeSign];
  const at = (u, v) => [cx + B[0] * u + N[0] * v, cy + B[1] * u + N[1] * v];
  const Lh = handle ?? clamp(Math.round(r * 0.42), 4, 8);     // 손잡이 길이
  const tip = r - 0.6;
  const wb = clamp(r * 0.135, 1.7, 2.9);                    // 날 밑동 반폭
  // 날: 등(−N)은 곧고, 날(+N)은 배가 불룩했다가 끝으로 모인다
  const pts = [];
  const NS = 10;
  for (let i = 0; i <= NS; i++) {
    const s = i / NS, u = lerp(0.6, tip, s);
    const belly = wb * (1 - Math.pow(s, 2.2)) + 0.5 * Math.sin(Math.PI * s) * (1 - s);
    pts.push(at(u, Math.max(0, belly)));
  }
  for (let i = NS; i >= 0; i--) {
    const s = i / NS, u = lerp(0.6, tip - 1.2, s);
    pts.push(at(u, -wb * 0.62 * (1 - Math.pow(s, 3))));
  }
  g.poly(pts, (x, y) => {
    const dx = x - cx, dy = y - cy, u = dx * B[0] + dy * B[1], v = dx * N[0] + dy * N[1];
    if (hot) return C.YH;
    const gu = (u - 0.6) / (tip - 0.6);
    if (glint >= 0 && Math.abs(gu - glint) < 0.13) return C.YH;
    if (v > wb * 0.3 || gu > 0.86) return C.YH;          // 날(밝은 쇠) + 칼끝
    return C.Y;                                         // 칼 몸(놋쇠)
  });
  // 코등이(황 고리)
  const gw = wb + 1.1;
  g.poly([at(0.9, gw), at(0.9, -gw * 0.9), at(-0.9, -gw * 0.9), at(-0.9, gw)], C.R);
  // 손잡이(적) + 황 띠
  const hw = r >= 17 ? 1.25 : 1.0;
  g.poly([at(-0.6, hw), at(-0.6, -hw), at(-Lh, -hw), at(-Lh, hw)], (x, y) => {
    const u = (x - cx) * B[0] + (y - cy) * B[1];
    return Math.abs(u + Lh * 0.55) < 0.55 ? C.HD : C.R;
  });
  // 자루 끝 고리(황)
  const [px, py] = at(-Lh - 0.9, 0);
  g.set(px, py, C.Y);
  return { root: at(-Lh - 1.6, 0), out: [-B[0], -B[1]] };
}

/**
 * 한지 술 한 가닥: root 에서 나와 손잡이 바깥(out)으로 잠깐 → 뒤(back)로 길게, 물결은 위상 ph 로 흐른다.
 *   L: 길이 · side: 옆 벌어짐(px) · amp: 물결 폭 · ph: 위상(라디안) · S: 옆 방향
 */
export function strand(g, root, out, back, S, L, side, amp, ph, opts = {}) {
  const { col = C.H, shade = C.HD, waves = 1.15, under = true } = opts;
  const pts = [];
  const M = Math.max(8, Math.round(L * 1.5));
  // 자루 끝이 앞(진행 쪽)에 있으면 술이 칼 몸을 덮지 않게 칼 반대 옆으로 크게 휘돌아 뒤로 간다
  const fwd = Math.max(0, -(out[0] * back[0] + out[1] * back[1]));
  const bladeSide = -(out[0] * S[0] + out[1] * S[1]);
  const bs = (opts.bowSide ?? (bladeSide > 0.05 ? -1 : 1)) * fwd * (opts.bow ?? L * 0.5);
  const P0 = root;
  const Pa = [root[0] + out[0] * 3 + S[0] * bs, root[1] + out[1] * 3 + S[1] * bs];
  const P3 = [root[0] + back[0] * L + S[0] * side, root[1] + back[1] * L + S[1] * side];
  const Pb = [(root[0] + P3[0]) / 2 + S[0] * bs * 0.9, (root[1] + P3[1]) / 2 + S[1] * bs * 0.9];
  for (let i = 0; i <= M; i++) {
    const s = i / M, a = (1 - s) ** 3, b = 3 * s * (1 - s) ** 2, c = 3 * s * s * (1 - s), d = s ** 3;
    let x = a * P0[0] + b * Pa[0] + c * Pb[0] + d * P3[0], y = a * P0[1] + b * Pa[1] + c * Pb[1] + d * P3[1];
    const w = amp * Math.pow(s, 1.1) * Math.sin(TAU * waves * s - ph);
    x += S[0] * w; y += S[1] * w;
    pts.push([x, y]);
  }
  const cells = pathCells(pts);
  const n = cells.length;
  // 리본 폭: 옆(S) 쪽 한 칸을 더 — 화면 축으로 맞춘 이웃. 비틀림(물결 기울기 부호)에 따라 뒷면(그늘)이 보인다.
  const ox = Math.abs(S[0]) >= Math.abs(S[1]) ? Math.sign(S[0]) : 0, oy = ox ? 0 : Math.sign(S[1]);
  const wide = opts.wide ?? 0.72;
  const tie = opts.tie ?? C.R;
  const put = (x, y, c) => (under ? g.under(x, y, c) : g.set(x, y, c));
  cells.forEach(([x, y], i) => {
    const s = n > 1 ? i / (n - 1) : 0;
    const face = Math.cos(TAU * waves * s - ph);
    // 뿌리 묶음(붉은 실 2칸) → 한지 리본(비틀리면 뒷면 그늘) → 끝은 밝은 한지 그대로(어두운 혹 없이)
    const c = i < 2 && tie ? tie : col;
    put(x, y, c);
    if (s < wide && i > 0) {
      const c2 = i < 2 && tie ? tie : face < -0.2 ? shade : col;
      put(x + ox, y + oy, c2);
    }
  });
  // 끝 술: 오린 종이 끝이 두 가닥으로 갈라진다(뼈마디처럼 뭉툭한 끝 대신 '종이 술' 실루엣)
  if (n >= 4 && (opts.fringe ?? true)) {
    const [ex, ey] = cells[n - 1], [qx, qy] = cells[n - 3];
    const dx = Math.sign(ex - qx), dy = Math.sign(ey - qy);
    const sx = ox || (dy ? 1 : 0), sy = oy || (dx ? 1 : 0);
    put(ex + dx + sx, ey + dy + sy, shade);
    put(ex + dx - sx, ey + dy - sy, col);
  }
  return cells;
}

/** 4갈래 빛(번쩍): 가운데 + 팔(arm px). 팔 끝으로 갈수록 c2 */
export function star(g, x, y, arm, c1 = C.YH, c2 = C.Y, ink = false) {
  x = Math.floor(x); y = Math.floor(y);
  g.set(x, y, c1, ink);
  for (let k = 1; k <= arm; k++) {
    const c = k <= Math.ceil(arm / 2) ? c1 : c2;
    g.set(x + k, y, c, ink); g.set(x - k, y, c, ink); g.set(x, y + k, c, ink); g.set(x, y - k, c, ink);
  }
}

/** 오린 한지 조각(2px 또는 1px): 위치·각도에 따라 가로/세로 두 칸 */
export function chip(g, x, y, big, c = C.H, c2 = C.HD, flipped = false) {
  x = Math.floor(x); y = Math.floor(y);
  g.set(x, y, flipped ? c2 : c, false);
  if (big) flipped ? g.set(x, y + 1, c, false) : g.set(x + 1, y, c2, false);
}
