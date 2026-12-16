// 각궁 꽂힘(M7 재제작): 화살이 맞은 자리의 짧은 파편 — 16 방향(화살이 날아온 방향으로 앞쪽이 열린다).
// f0: 먹 테를 두른 황백 십자 섬광(화살 축으로 길게) = 맞은 순간이 한 프레임에 확 보인다.
// f1~: 섬광이 작은 별로 줄고, 금·적 나뭇조각이 진행 방향 부채꼴(±55°)로 튀어 식으며 떨어지고,
//      한지 깃 부스러기 몇 점이 뒤쪽으로 흩어져 천천히 내려앉는다. 끊긴 금 고리가 맞은 자리를 한 번 짚는다.
// 최종 감사(M7): 붙어 오는 무리에 쏘면 화살 몸이 0~1프레임이라 '화살이 꽂혔다'가 안 읽혔다(별 반짝이만 남았다) →
//   맞은 자리에 화살이 실제로 꽂혀 남는다: 촉은 몸 속, 붉은 살 + 한지 깃이 날아온 쪽으로 19px 튀어나와 f1~f3 부르르 떨고
//   f6 깃이 떨어져 살만, f7 살 끝만, f8 빈다(0.375초). 화살 몸 = gakgung_arrow.js 와 같은 1배 픽셀 규칙·16방향.
// 피벗 = 맞은 점(적 몸 가운데). 6색: hk #1a1a1a · 적 #8c1f22 · 적 #c8322d · 황 #e8b931 · 황백 #fff1b8 · 한지 #e9dcc0.
import { hex, clamp, rand, lerp, ease, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { axis, side, F, dirInfo, xf, body } from "./gakgung_arrow.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), Y: hex("#e8b931"), W: hex("#fff1b8"), H: hex("#e9dcc0"),
};
const FPS = 24, N = 9, DIRS = 16;

export const meta = {
  name: "Gakgung hit (M7)", desc: "Arrow strike: the arrow stays stuck and quivers (shaft + hanji fletching), ink-rimmed gold cross flash along the arrow axis, splinters fanning forward and cooling, hanji feather bits drifting back, a broken gold ring.",
  tags: ["nk2", "impact", "weapon_red", "arrow", "one-shot"], size: [52, 52], origin: [26, 26],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark", options: { seed: 5 },
};

export function draw(p, t, o) {
  p.place(p.tx, p.ty, false, 0);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const ang = o.angle || 0;
  const d = ((Math.round(ang / (TAU / DIRS)) % DIRS) + DIRS) % DIRS;
  const a = (d * TAU) / DIRS, dx = Math.cos(a), dy = Math.sin(a), nx = -dy, ny = dx;
  const seed = o.seed;
  const R = (x) => Math.round(x);

  // ⓪ 꽂힌 화살: 촉(u ≥ 2.6)은 몸 속이라 빼고, u = +2 가 피벗에 오게 민다. 뒤쪽(u < −6)이 f1~f3 옆으로 1px 떤다.
  if (f <= 7) {
    const info = dirInfo(d), b = info.b, fx = F[b];
    const [sx, sy] = axis(b, Math.round(2 * fx));
    const qs = f === 1 ? -1 : f === 2 ? 1 : f === 3 ? -1 : 0;           // 떨림 방향
    const qu = f === 3 ? -11 : -6;                                     // 이 u 보다 뒤가 떤다
    const scr = new Map();
    for (const v of body(b, f % 2).values()) {
      const u = v.x / fx;
      if (u >= 2.4) continue;                                          // 촉은 몸 속
      if (f >= 6 && v.c === C.H) continue;                             // f6~ 깃이 떨어진다
      if (f === 7 && u < -9) continue;                                 // f7 살 앞쪽만 남는다
      let x = v.x - sx, y = v.y - sy;
      if (qs && u < qu) {
        const [ax, ay] = axis(b, v.x);                                 // 옆 한 칸 = side(b, i, s, 1) − axis(b, i)
        const [ox, oy] = side(b, v.x, qs, 1);
        x += ox - ax; y += oy - ay;
      }
      const [X, Y] = xf(info, x, y);
      scr.set(X + "," + Y, { x: X, y: Y, c: f === 7 ? C.RD : v.c });
    }
    if (f <= 6) {
      for (const v of scr.values()) for (const [ex, ey] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const k = v.x + ex + "," + (v.y + ey);
        if (!scr.has(k)) p.px(v.x + ex, v.y + ey, C.OUT);
      }
    }
    for (const v of scr.values()) p.px(v.x, v.y, v.c);
  }

  // ① 섬광: f0 큰 십자(축 방향 7px · 옆 4px) + 먹 테, f1 작은 별, f2 한 점
  const cross = (la, lb, ln, c0, c1) => {
    const pts = new Map();
    const add = (x, y, c) => pts.set(R(x) + "," + R(y), [R(x), R(y), c]);
    for (let k = -lb; k <= la; k++) add(dx * k, dy * k, Math.abs(k) <= 1 ? c0 : c1);
    for (let k = -ln; k <= ln; k++) add(nx * k, ny * k, Math.abs(k) <= 1 ? c0 : c1);
    return pts;
  };
  if (f <= 2) {
    const pts = f === 0 ? cross(8, 5, 5, C.W, C.W) : f === 1 ? cross(4, 3, 3, C.W, C.Y) : cross(1, 1, 1, C.Y, C.Y);
    if (f === 0) {
      // 가운데 3x3 심
      for (let y = -1; y <= 1; y++) for (let x = -1; x <= 1; x++) if (!pts.has(x + "," + y)) pts.set(x + "," + y, [x, y, C.W]);
      // 팔 끝 두 칸은 황
      for (const k of [6, 7, 8]) pts.set(R(dx * k) + "," + R(dy * k), [R(dx * k), R(dy * k), C.Y]);
      for (const k of [4, 5]) pts.set(R(-dx * k) + "," + R(-dy * k), [R(-dx * k), R(-dy * k), C.Y]);
      for (const s of [-1, 1]) for (const k of [4, 5]) pts.set(R(nx * k * s) + "," + R(ny * k * s), [R(nx * k * s), R(ny * k * s), C.Y]);
    }
    if (f <= 1) {
      for (const [x, y] of pts.values()) for (const [ex, ey] of [[1, 0], [-1, 0], [0, 1], [0, -1]])
        if (!pts.has(x + ex + "," + (y + ey))) p.px(x + ex, y + ey, C.OUT);
    }
    for (const [x, y, c] of pts.values()) p.px(x, y, c);
  }

  // ①' 햇살 테: f1 여덟 갈래 짧은 금 획(r 5→8, 대각은 짧게), f2 한 칸 더 밖에서 적으로 식은 넷만
  if (f === 1 || f === 2) {
    for (let k = 0; k < 8; k++) {
      if (f === 2 && k % 2) continue;
      const ra = a + Math.PI / 8 + (k * TAU) / 8, c0 = Math.cos(ra), s0 = Math.sin(ra);
      const r0 = f === 1 ? 5 : 8, r1 = (f === 1 ? (k % 2 ? 7 : 8) : 10);
      p.line(c0 * r0, s0 * r0, c0 * r1, s0 * r1, f === 1 ? C.Y : C.R);
    }
  }

  // ② 나뭇조각: 진행 방향 부채꼴(±50°)로 튀는 2~3px 획 다섯. 프레임마다 정해진 걸음(외톨이 점 없이 획인 채로 사라진다).
  //    가운데 조각이 가장 멀리(화살이 꿰뚫고 나간 쪽), 머리 W→Y→R→RD 로 식으며 조금 떨어진다.
  const NS = 5;
  for (let i = 0; i < NS; i++) {
    const last = i === 2 ? 5 : 4;                 // 마지막으로 보이는 프레임
    if (f < 2 || f > last) continue;
    const k = (f - 2) / (last - 2);                    // 0..1
    const off = lerp(-0.88, 0.88, i / (NS - 1)) + (rand(seed, i, 2) - 0.5) * 0.18;
    const sa = a + off;
    const far = (i === 2 ? 18 : lerp(12, 15, rand(seed, i, 3))) * (1 - Math.abs(off) * 0.15);
    const dist = lerp(6, far, ease.outQuad(k));
    const drop = 4 * k * k;
    const hx = Math.cos(sa) * dist, hy = Math.sin(sa) * dist + drop;
    const len = k < 0.5 ? 3 : 2;
    const tx = hx - Math.cos(sa) * (len - 0.4), ty = hy - Math.sin(sa) * (len - 0.4) - (k > 0.5 ? 0.6 : 0);
    const head = f <= 2 ? C.W : f <= 3 ? C.Y : C.R;
    const tailc = f <= 2 ? C.Y : f <= 3 ? C.R : C.RD;
    p.line(tx, ty, hx, hy, tailc);
    p.px(hx, hy, head);
  }

  // ③ 한지 깃 부스러기 둘: 뒤쪽 양옆으로 흩어져 흔들리며 내려앉는 2px 조각(f2~f6)
  for (let i = 0; i < 2; i++) {
    if (f < 2 || f > 5) continue;
    const k = (f - 2) / 3;
    const sa = a + Math.PI + (i ? 0.75 : -0.75);
    const dist = lerp(4, 9, ease.outQuad(k));
    const x = Math.round(Math.cos(sa) * dist + (f % 2 ? 1 : 0) * (i ? 1 : -1)), y = Math.round(Math.sin(sa) * dist + 5 * k * k);
    p.px(x, y, C.H);
    p.px(x + ((f + i) % 2 ? 1 : 0), y + ((f + i) % 2 ? 0 : 1), C.H);
  }
}
