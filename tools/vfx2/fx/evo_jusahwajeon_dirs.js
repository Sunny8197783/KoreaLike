// 주사화전(진화) 공용: 16 방향 정수 픽셀 규칙 — 각궁 화살(gakgung_arrow.js)의 바탕 각 3개(0° · 22.5° · 45°) + 대칭(전치 · 90° 회전)
// 규칙을 옮겨 오고(바탕 무구 파일은 고치지 않는다), 옆 칸을 3칸 넘게 쓰도록 넓혔다. 효과 모듈이 아니다(작업 JSON 에 넣지 않는다).
export const DIRS = 16;
export const TAN = Math.tan(Math.PI / 8);
export const F = [1, Math.cos(Math.PI / 8), Math.SQRT1_2];   // 축 픽셀 한 칸 = 화살 길이 몇 px
export const BA = [0, Math.PI / 8, Math.PI / 4];             // 바탕 각

/** 바탕 각 b 에서 축을 따라 i 번째 픽셀(x 가 주축) */
export const axis = (b, i) => (b === 0 ? [i, 0] : b === 1 ? [i, Math.round(i * TAN)] : [i, i]);

/** 축 픽셀 i 의 옆(s = −1 위쪽 / +1 아래쪽) k 칸(k ≥ 1) */
export function side(b, i, s, k) {
  const [x, y] = axis(b, i);
  if (b < 2) return [x, y + s * k];
  const a = Math.ceil(k / 2), c = Math.floor(k / 2);
  return s < 0 ? [x + a, y - c] : [x - c, y + a];
}

/** 각도(라디안) → 방향 번호 0..15(0 = 동쪽, 시계) */
export const dirOf = (ang) => ((Math.round((ang || 0) / ((Math.PI * 2) / DIRS)) % DIRS) + DIRS) % DIRS;

/** 방향 d → 바탕 b · 전치 여부 · 90° 회전 수 */
export function dirInfo(d) {
  const q = Math.floor(d / 4), r = d % 4;
  return r === 3 ? { b: 1, tr: true, q } : { b: r, tr: false, q };
}
export function xf(info, x, y) {
  if (info.tr) [x, y] = [y, x];
  for (let k = 0; k < info.q; k++) [x, y] = [-y, x];
  return [x, y];
}

/** 바탕 각 b 의 화살 좌표(u 길이 · v 옆, px) ↔ 바탕 화면 좌표 */
export function uvOf(b, x, y) {
  const a = BA[b], c = Math.cos(a), s = Math.sin(a);
  return [x * c + y * s, -x * s + y * c];
}
export function xyOf(b, u, v) {
  const a = BA[b], c = Math.cos(a), s = Math.sin(a);
  return [Math.round(u * c - v * s), Math.round(u * s + v * c)];
}

/** 칸 사전(Map "x,y" → {x,y,c}) 에 넣기 */
export const put = (m, x, y, c) => m.set(x + "," + y, { x, y, c });

/** 바탕 칸 사전 → 방향 화면 칸 사전 */
export function toScreen(info, cells) {
  const out = new Map();
  for (const v of cells.values()) {
    const [x, y] = xf(info, v.x, v.y);
    out.set(x + "," + y, { x, y, c: v.c });
  }
  return out;
}

/** 칸 사전의 4이웃 바깥 테 */
export function rim(cells) {
  const out = new Map();
  for (const v of cells.values()) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
    const k = v.x + dx + "," + (v.y + dy);
    if (!cells.has(k)) out.set(k, [v.x + dx, v.y + dy]);
  }
  return out;
}

/** 외톨이 점 지우기: 4이웃에 같은 덩어리(아무 색) 칸이 하나도 없는 칸을 뺀다 */
export function despeckle(cells) {
  for (const [k, v] of [...cells.entries()]) {
    let n = 0;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (cells.has(v.x + dx + "," + (v.y + dy))) n++;
    if (n === 0) cells.delete(k);
  }
  return cells;
}
