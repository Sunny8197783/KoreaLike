// 넋신칼(결합, M7 재제작) 공용 도구: 신칼 도구(sinkal_lib)를 그대로 쓰고, 결합 전용 그림만 더한다.
//   bigKnife: 신칼보다 크고 날이 넓은 금 칼(날 등 금 테 + 날 황백 + 두 줄 홈) — 결합 = 더 큰 무구
//   flower : 오린 한지 넋꽃(5칸 십자 / 9칸 꽃 / 기울어진 X) — 넋전·넋꽃비 쪽 상징(백)
//   ring   : 판정 원 둘레의 가는 호(u 0..1 → 색) — 1배 격자, 각도 범위만
// union_neoksinkal_proj / _petal / _hit / _turn / _cast 가 함께 쓴다. sinkal_lib.js 는 고치지 않는다(기본 무구 원본).
import { clamp, lerp, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, pathCells, flat, dirv, strand, star, chip } from "./sinkal_lib.js";

export { C, Grid, pathCells, flat, dirv, strand, star, chip };

/**
 * 결합 칼 한 자루(화면 좌표, 원점 = 회전 중심): 날 끝이 beta 방향. 신칼 knife 와 같은 구조(날·코등이·손잡이·고리)지만
 * 날이 넓고(반폭 +0.6), 칼등 1줄은 금(Y)·날 배 1줄은 황백(YH)으로 테를 두르고, 날 가운데 붉은 홈 한 줄(무구칼 문양)이 지난다.
 *   r: 날 끝까지 거리(판정 반경) · hot: 날 전체 번쩍 · glint: 날 위 빛 위치(0..1, <0 없음)
 * 반환: 술 고리 위치(화면)와 손잡이 바깥 방향
 */
export function bigKnife(g, cx, cy, r, beta, opts = {}) {
  const { glint = -1, hot = false } = opts;
  const B = dirv(beta), N = [-B[1], B[0]];
  const at = (u, v) => [cx + B[0] * u + N[0] * v, cy + B[1] * u + N[1] * v];
  const Lh = clamp(Math.round(r * 0.3), 5, 8);
  const tip = r - 0.6;
  const wb = clamp(r * 0.13 + 0.5, 2.6, 4.2);
  const pts = [];
  const NS = 14;
  for (let i = 0; i <= NS; i++) {
    const s = i / NS, u = lerp(0.6, tip, s);
    const belly = wb * (1 - Math.pow(s, 2.4)) + 0.7 * Math.sin(Math.PI * s) * (1 - s);
    pts.push(at(u, Math.max(0, belly)));
  }
  for (let i = NS; i >= 0; i--) {
    const s = i / NS, u = lerp(0.6, tip - 1.6, s);
    pts.push(at(u, -wb * 0.7 * (1 - Math.pow(s, 3))));
  }
  g.poly(pts, (x, y) => {
    const dx = x - cx, dy = y - cy, u = dx * B[0] + dy * B[1], v = dx * N[0] + dy * N[1];
    if (hot) return C.YH;
    const gu = (u - 0.6) / (tip - 0.6);
    if (glint >= 0 && Math.abs(gu - glint) < 0.1) return C.YH;
    if (gu > 0.88) return C.YH;                                   // 칼끝
    const edge = wb * (1 - Math.pow(gu, 2.4)) + 0.7 * Math.sin(Math.PI * gu) * (1 - gu);
    if (v > edge - 1.05) return C.YH;                             // 날(밝은 쇠) 1줄
    if (Math.abs(v - 0.2) < 0.55 && gu > 0.12 && gu < 0.7) return C.R;  // 가운데 붉은 홈
    return C.Y;                                                   // 칼 몸(놋쇠)
  });
  // 코등이: 넓은 금 고리 + 가운데 황백 점(결합 = 금 코등이)
  const gw = wb + 1.6;
  g.poly([at(1.1, gw), at(1.1, -gw * 0.95), at(-1.1, -gw * 0.95), at(-1.1, gw)], (x, y) => {
    const v = (x - cx) * N[0] + (y - cy) * N[1];
    return Math.abs(v) < 0.7 ? C.YH : C.Y;
  });
  // 손잡이(적) + 한지 띠 두 줄
  const hw = 1.25;
  g.poly([at(-1.0, hw), at(-1.0, -hw), at(-Lh, -hw), at(-Lh, hw)], (x, y) => {
    const u = (x - cx) * B[0] + (y - cy) * B[1];
    return Math.abs(u + Lh * 0.4) < 0.55 || Math.abs(u + Lh * 0.78) < 0.55 ? C.HD : C.R;
  });
  const [px, py] = at(-Lh - 0.9, 0);
  g.set(px, py, C.Y);
  return { root: at(-Lh - 1.6, 0), out: [-B[0], -B[1]] };
}

/**
 * 오린 한지 넋꽃(1배, 가운데 붉은 꽃술 = 적·백 결합):
 *   kind 0 = 3×3 십자(꽃잎 4, 아래 꽃잎 그늘) · 1 = 같은 꽃의 그늘이 위로(뒤집혀 펄럭임)
 *   kind 2 = 5×5 겹꽃(바깥 꽃잎 4 + 안쪽 그늘 고리 + 붉은 꽃술) · 3 = 같은 겹꽃의 빛·그늘이 바뀐 면
 * ink=true 면 먹 외곽이 둘러 반짝이(+)가 아니라 '오린 종이꽃' 덩어리로 읽힌다.
 */
export function flower(g, x, y, kind, opts = {}) {
  const { col = C.H, shade = C.HD, core = C.R, under = false, ink = true } = opts;
  x = Math.floor(x); y = Math.floor(y);
  const put = (a, b, c) => (under ? g.under(a, b, c, ink) : g.set(a, b, c, ink));
  if (kind <= 1) {
    const top = kind === 0 ? col : shade, bot = kind === 0 ? shade : col;
    put(x, y, core);
    put(x + 1, y, col); put(x - 1, y, col); put(x, y - 1, top); put(x, y + 1, bot);
  } else {
    const lit = kind === 2;
    put(x, y, core);
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) put(x + dx, y + dy, shade);
    for (const [dx, dy] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) put(x + dx, y + dy, (dy < 0) === lit ? col : shade);
    put(x + 2, y, col); put(x - 2, y, col); put(x, y - 2, col); put(x, y + 2, lit ? shade : col);
  }
}

/** 판정 원 위 호: 중심 (0,0), 반경 R, 각도 a0 → a0+span, 두께 w(안쪽으로). col(u, k) → 색(u = 0..1 호 위치, k = 안쪽 깊이 px) */
export function arc(g, R, a0, span, w, col, opts = {}) {
  const { under = false, ink = false } = opts;
  const M = Math.max(24, Math.ceil(Math.abs(span) * R * 1.6));
  for (let i = 0; i <= M; i++) {
    const u = i / M, ang = a0 + span * u;
    const ww = typeof w === "function" ? w(u) : w;
    for (let k = 0; k < ww; k += 0.5) {
      const rr = R - k, x = Math.cos(ang) * rr, y = Math.sin(ang) * rr;
      const c = col(u, k);
      if (!c) continue;
      under ? g.under(x, y, c, ink) : g.set(x, y, c, ink);
    }
  }
}
