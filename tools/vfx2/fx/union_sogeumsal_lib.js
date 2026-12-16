// 소금살(결합: 주사화전 × 부정가심) 공용 도구 — 16 방향 정수 픽셀 축 · 마스크 외곽 · 결합 색.
// 각궁(gakgung_arrow.js)의 방향 규칙(0°·22.5°·45° 바탕 + 전치·90° 회전)을 이 결합 전용으로 옮겨 왔다(바탕 무구 파일은 건드리지 않는다).
// 45° 옆 칸은 임의 폭(k ≥ 3)까지 일반화했다(소금 결정 촉 폭 3).
import { hex } from "../../vendor/pixelfx/src/core/index.js";

export const K = {
  OUT: hex("#1a1a1a"), SH: hex("#544a6b"), RD: hex("#8c1f22"), R: hex("#c8322d"),
  Y: hex("#e8b931"), GL: hex("#fff1b8"), LT: hex("#d6cfc1"), WH: hex("#f2ece0"),
};

export const DIRS = 16;
export const TAN = Math.tan(Math.PI / 8);
/** 축 픽셀 한 칸 = 화살 길이 몇 px(바탕 b 별) */
export const F = [1, Math.cos(Math.PI / 8), Math.SQRT1_2];

/** 바탕 각 b(0: 0°, 1: 22.5°, 2: 45°)에서 축을 따라 i 번째 픽셀 */
export const axis = (b, i) => (b === 0 ? [i, 0] : b === 1 ? [i, Math.round(i * TAN)] : [i, i]);

/** 축 픽셀 i 의 옆(s = −1 위·왼쪽 / +1 아래·오른쪽) k 칸 */
export function side(b, i, s, k) {
  const [x, y] = axis(b, i);
  if (b < 2) return [x, y + s * k];
  const a = Math.ceil(k / 2), c = Math.floor(k / 2);
  return s < 0 ? [x + a, y - c] : [x - c, y + a];
}

/** 방향 d(0..15, 0 = 동쪽, 시계) → 바탕 b · 전치 · 90° 회전 수 */
export function dirInfo(d) {
  const q = Math.floor(d / 4), r = d % 4;
  return r === 3 ? { b: 1, tr: true, q } : { b: r, tr: false, q };
}
export function xf(info, x, y) {
  if (info.tr) [x, y] = [y, x];
  for (let k = 0; k < info.q; k++) [x, y] = [-y, x];
  return [x, y];
}
/** 전치(대각 거울)는 옆의 위·아래를 뒤집는다 → 빛(왼쪽 위)을 받는 옆을 방향마다 다시 고른다. */
export function dirOf(angle) {
  return ((Math.round((angle || 0) / ((Math.PI * 2) / DIRS)) % DIRS) + DIRS) % DIRS;
}

/** 칸 지도(Map "x,y" → {x,y,c})에 4이웃 먹 외곽을 그리고 칸을 그린다. */
export function paintOutlined(p, cells, out = K.OUT) {
  const seen = new Set();
  for (const v of cells.values()) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
    const k = v.x + dx + "," + (v.y + dy);
    if (!cells.has(k) && !seen.has(k)) { seen.add(k); p.px(v.x + dx, v.y + dy, out); }
  }
  for (const v of cells.values()) p.px(v.x, v.y, v.c);
}
export const putCell = (cells, x, y, c) => cells.set(x + "," + y, { x, y, c });
