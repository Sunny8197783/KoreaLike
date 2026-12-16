// 신장칼(evo_sinjangkal, M7) 공용 도구: 신칼(sinkal_lib)의 화면 격자·획·술을 그대로 빌리고,
// 진화 무구 '신장칼'(이북식 1m 대신칼) 한 자루만 새로 그린다 — 신칼보다 넓고 긴 놋쇠 날, 날 가운데 붉은 홈(신장의 피 줄),
// 넓은 붉은 코등이 + 금 끝마개, 한지 감은 붉은 자루, 금 고리 자루끝. 신칼 원본(sinkal_lib.js)은 고치지 않는다.
// evo_sinjangkal_proj / evo_sinjangkal_catch 가 함께 쓴다.
import { clamp, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, dirv } from "./sinkal_lib.js";

export { C, Grid, flat, dirv, strand, star, chip, pathCells } from "./sinkal_lib.js";

export const handleLen = (r) => clamp(Math.round(r * 0.36), 7, 11);

/**
 * 신장칼 한 자루(화면 좌표, 원점 = 회전 중심): 날 끝이 beta 방향, 끝까지 거리 r.
 *   edgeSign: 날(밝은 쪽)이 +N(1) 또는 -N(-1) · glint: 날 위 빛 위치(0..1, <0 없음) · hot: 날 전체 황백
 * 반환: 술 뿌리(자루 끝 고리 바로 바깥)와 자루 바깥 방향
 */
export function greatKnife(g, cx, cy, r, beta, opts = {}) {
  const { edgeSign = 1, glint = -1, hot = false } = opts;
  const B = dirv(beta), N = [-B[1] * edgeSign, B[0] * edgeSign];
  const at = (u, v) => [cx + B[0] * u + N[0] * v, cy + B[1] * u + N[1] * v];
  const Lh = handleLen(r);
  const tip = r - 0.6;
  const wb = clamp(r * 0.14, 3, 4.3);                       // 날 밑동 반폭(신칼 1.7~2.9 보다 넓다)
  const pts = [];
  const NS = 14;
  for (let i = 0; i <= NS; i++) {
    const s = i / NS, u = lerp(1.0, tip, s);
    const belly = wb * (1 - Math.pow(s, 2.4)) + 0.7 * Math.sin(Math.PI * s) * (1 - s);
    pts.push(at(u, Math.max(0, belly)));
  }
  for (let i = NS; i >= 0; i--) {
    const s = i / NS, u = lerp(1.0, tip - 1.6, s);
    pts.push(at(u, -wb * 0.7 * (1 - Math.pow(s, 3.2))));
  }
  g.poly(pts, (x, y) => {
    const dx = x - cx, dy = y - cy, u = dx * B[0] + dy * B[1], v = dx * N[0] + dy * N[1];
    if (hot) return C.YH;
    const gu = (u - 1.0) / (tip - 1.0);
    if (glint >= 0 && Math.abs(gu - glint) < 0.09) return C.YH;
    if (gu > 0.9) return C.YH;                                 // 칼끝
    const sc = clamp(gu, 0, 1);
    const belly = wb * (1 - Math.pow(sc, 2.4)) + 0.7 * Math.sin(Math.PI * sc) * (1 - sc);
    if (v > belly - 1.15 && v > 0.3) return C.YH;              // 벼린 날(바깥 1px)
    if (gu > 0.08 && gu < 0.66 && v > -wb * 0.32 && v <= -wb * 0.32 + 1.05) return C.R;   // 붉은 홈
    return C.Y;
  });
  // 코등이: 넓은 붉은 판 + 양 끝 금 마개
  const gw = wb + 2.2;
  g.poly([at(1.1, gw), at(1.1, -gw * 0.92), at(-1.1, -gw * 0.92), at(-1.1, gw)], (x, y) => {
    const v = (x - cx) * N[0] + (y - cy) * N[1];
    return v > gw - 1.15 || v < -gw * 0.92 + 1.15 ? C.Y : C.R;
  });
  // 자루: 붉은 바탕에 한지 감은 띠 두 줄
  const hw = 1.5;
  g.poly([at(-1.0, hw), at(-1.0, -hw), at(-Lh, -hw), at(-Lh, hw)], (x, y) => {
    const u = (x - cx) * B[0] + (y - cy) * B[1];
    const k = -u - 1.0;
    return (k > Lh * 0.3 && k < Lh * 0.3 + 1.05) || (k > Lh * 0.62 && k < Lh * 0.62 + 1.05) ? C.HD : C.R;
  });
  // 자루끝 금 고리(2×2 덩이 + 황백 한 점)
  const [px, py] = at(-Lh - 1.0, 0);
  g.set(px, py, C.Y);
  const [qx, qy] = at(-Lh - 1.0, 0.9);
  g.set(qx, qy, C.Y);
  const [sx, sy] = at(-Lh - 1.9, 0.4);
  g.set(sx, sy, C.YH);
  return { root: at(-Lh - 2.4, 0), out: [-B[0], -B[1]], tip: at(r + 0.4, 0) };
}
