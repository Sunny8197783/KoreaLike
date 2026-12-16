// 각궁 화살(M7 재제작): 깃이 보이는 붉은 화살 + 금 꼬리, 16 방향을 1배로 따로 그린다(회전 그리기 금지).
// 0° · 22.5° · 45° 세 바탕 그림을 정수 픽셀 규칙(축 따라 열 · 옆으로 1·2칸)으로 세우고, 나머지 13 방향은
// 픽셀 정확한 대칭(전치 · 90° 회전)으로 만든다 → 모든 방향이 같은 굵기·같은 계단. 그 뒤 먹 외곽 1px.
// 피벗 = 투사체 중심(판정 원 중심). 화살촉 끝은 +9px(판정 원 안), 오늬는 −17px, 금 꼬리는 그 뒤로 20px. 살은 2px(붉은 살 + 짙은 그늘).
// 4프레임 루프: 깃이 번갈아 떨리고, 꼬리의 끊긴 금 마디가 뒤로 흐르고, 촉 날에 반짝임이 지나간다.
// 6색: 외곽 hk #1a1a1a · 적 #8c1f22 · 적 #c8322d · 황 #e8b931 · 황백 #fff1b8 · 한지 #e9dcc0(깃 = 강조).
import { hex } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), Y: hex("#e8b931"), W: hex("#fff1b8"), H: hex("#e9dcc0"),
};
const FPS = 20, N = 4, DIRS = 16;
const HALF = 40;   // 감사(M7 최종): 꼬리 20px 이 잘리지 않게 64 → 80

export const meta = {
  name: "Gakgung arrow (M7)", desc: "Red horn-bow arrow with visible hanji fletching and a gold comet tail; 16 hand-built directions, 4-frame flutter loop.",
  tags: ["nk2", "projectile", "weapon_red", "arrow", "loop"], size: [HALF * 2, HALF * 2], origin: [HALF, HALF],
  duration: N / FPS, loop: true, fps: FPS, bg: "dark", options: { seed: 1 },
};

const TAN = Math.tan(Math.PI / 8);
// 바탕 각 b(0: 0°, 1: 22.5°, 2: 45°)에서 축을 따라 i 번째 픽셀(x 가 주축)
export const axis = (b, i) => (b === 0 ? [i, 0] : b === 1 ? [i, Math.round(i * TAN)] : [i, i]);
// 축 픽셀 i 의 옆(s = −1 위쪽 / +1 아래쪽) k 칸
export function side(b, i, s, k) {
  const [x, y] = axis(b, i);
  if (b < 2) return [x, y + s * k];
  if (k === 1) return s < 0 ? [x + 1, y] : [x, y + 1];
  if (k === 2) return s < 0 ? [x + 1, y - 1] : [x - 1, y + 1];
  return s < 0 ? [x + 2, y - 1] : [x - 1, y + 2];
}
export const F = [1, Math.cos(Math.PI / 8), Math.SQRT1_2];   // 축 픽셀 한 칸 = 화살 길이 몇 px

/** 방향 d(0..15, 0 = 동쪽, 시계) → 바탕 b · 전치 여부 · 90° 회전 수 */
export function dirInfo(d) {
  const q = Math.floor(d / 4), r = d % 4;
  return r === 3 ? { b: 1, tr: true, q } : { b: r, tr: false, q };
}
export function xf(info, x, y) {
  if (info.tr) [x, y] = [y, x];
  for (let k = 0; k < info.q; k++) [x, y] = [-y, x];
  return [x, y];
}

/** 화살 몸(외곽 전) — u: 화살 길이 좌표(촉 끝 +7, 오늬 −17) */
// (각궁 꽂힘 gakgung_hit.js 가 꽂힌 화살 몸을 같은 픽셀 규칙으로 다시 쓴다 — 그래서 export)
export function body(b, f) {
  const cells = new Map();
  const put = (xy, c) => cells.set(xy[0] + "," + xy[1], { x: xy[0], y: xy[1], c });
  const fx = F[b];
  const i0 = Math.round(-17.4 * fx), i1 = Math.round(9.2 * fx);
  for (let i = i0; i <= i1; i++) {
    const u = i / fx;
    // 촉: 뒤가 넓은 세모(미늘 ±2), 등줄은 황백
    if (u >= 2.6) {
      // 감사(M7 최종): 촉을 한 칸 넓고 길게(미늘 ±3) — 무리 속 3프레임 동안에도 금 세모가 보이게
      // (45° 바탕은 옆 한 칸이 이미 1.4px 이라 ±2 로 둔다 — ±3 은 촉이 뭉툭한 덩어리가 됐다)
      const hw = u < 3.9 ? (b === 2 ? 2 : 3) : u < 5.6 ? 2 : u < 7.6 ? 1 : 0;
      put(axis(b, i), u >= 4.6 ? C.W : C.Y);
      for (let k = 1; k <= hw; k++) for (const s of [-1, 1]) {
        // 반짝임: 프레임마다 미늘에서 끝으로 한 칸씩 지나간다(한쪽 날만)
        const glint = s === -1 && k === 1 && Math.abs(u - (3 + f * 1.1)) < 0.6;
        put(side(b, i, s, k), glint ? C.W : C.Y);
      }
      continue;
    }
    if (u >= 1.4) { put(axis(b, i), C.RD); put(side(b, i, 1, 1), C.RD); continue; }          // 촉 감은 실
    if (u <= -16.6) { put(axis(b, i), C.RD); continue; }        // 오늬
    if (u > -10.6 && u <= -9.4) { put(axis(b, i), C.RD); continue; } // 깃 감은 실
    put(axis(b, i), C.R);                                       // 붉게 옻칠한 살
    if (u > -10.6) put(side(b, i, 1, 1), C.RD);                 // 감사(M7 최종): 살 2px(그늘 한 줄) — 1px 살은 먹 바닥에서 끊겨 보였다
    // 깃: 안쪽 줄(−15..−11) + 뒤로 끌리는 바깥 줄(−16.5..−13.5). 프레임마다 한쪽 바깥 줄이 한 칸 뒤로 떤다.
    for (const s of [-1, 1]) {
      const fl = (f + (s > 0 ? 1 : 0)) % 2 === 1 ? 1 : 0;
      if (u <= -10.6 && u >= -16.6) put(side(b, i, s, 1), C.H);
      if (u <= -12.9 - fl && u >= -17.1 - fl) put(side(b, i, s, 2), C.H);
    }
  }
  return cells;
}

/** 금 꼬리: 오늬 뒤 축을 따라 15px. 앞 4px 은 황백 심 + 황 옆(폭 3), 다음 3px 은 황 심 + 짙은 적 옆, 그 뒤 황 → 적 마디(2 켜고 1 끔)가
 *  프레임마다 뒤로 흐른다(외톨이 점 없음). */
function tail(b, f) {
  const out = [];
  const fx = F[b];
  const iN = Math.round(-17.4 * fx);
  const len = Math.round(20 * fx);
  for (let j = 1; j <= len; j++) {
    const i = iN - j, dist = j / fx;
    let c = 0;
    if (dist <= 5.2) c = C.W;
    else if (dist <= 11.5) c = C.Y;
    else {
      const ph = (j + f) % 3;
      c = ph === 0 || j === len && ph === 1 ? 0 : dist <= 15.5 ? C.Y : C.R;
    }
    if (c) out.push({ xy: axis(b, i), c });
    if (dist <= 4.2) for (const s of [-1, 1]) out.push({ xy: side(b, i, s, 1), c: C.Y });
    else if (dist <= 8.8) for (const s of [-1, 1]) out.push({ xy: side(b, i, s, 1), c: C.RD });
  }
  return out;
}
export function draw(p, t, o) {
  p.place(p.tx, p.ty, false, 0);                     // 회전은 우리가 픽셀 규칙으로 한다
  const ang = o.angle || 0;
  const d = ((Math.round(ang / ((Math.PI * 2) / DIRS)) % DIRS) + DIRS) % DIRS;
  const f = Math.floor(t * FPS + 1e-6) % N;
  const info = dirInfo(d);
  const cells = body(info.b, f);
  // 먹 외곽(4이웃) — 방향마다 화면 격자에서
  const scr = new Map();
  for (const v of cells.values()) {
    const [x, y] = xf(info, v.x, v.y);
    scr.set(x + "," + y, { x, y, c: v.c });
  }
  const outl = new Map();
  for (const v of scr.values()) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
    const k = v.x + dx + "," + (v.y + dy);
    if (!scr.has(k)) outl.set(k, [v.x + dx, v.y + dy]);
  }
  for (const [x, y] of outl.values()) p.px(x, y, C.OUT);
  for (const tcell of tail(info.b, f)) {
    const [x, y] = xf(info, tcell.xy[0], tcell.xy[1]);
    if (!scr.has(x + "," + y)) p.px(x, y, tcell.c);
  }
  for (const v of scr.values()) p.px(v.x, v.y, v.c);
}
