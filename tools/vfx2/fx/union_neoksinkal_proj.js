// 넋신칼 투사체(결합, M7 재제작): 신칼의 큰 형 — 금 테 두른 넓은 무구칼이 돌며 날고, 날 끝이 판정 원(o.r) 위에
// 3/4 바퀴 '바퀴'를 그린다. 바퀴 앞머리는 황백·금 두 겹 테의 붉은 날빛, 뒤로 갈수록 한지빛으로 풀려(원한이 풀린다)
// 꼬리 끝에서 오린 한지 넋꽃이 떨어져 뒤로 흩날린다. 자루 끝 한지 술 세 가닥(붉은 매듭)이 진행 반대쪽으로.
// 줄(16 방향) = 진행 방향, 프레임 k = 날이 진행 방향에서 시계로 k×45° 돈 그림(신칼과 같은 계약). 8프레임 24fps 루프.
// 6색(신칼과 같은 집안): 먹 외곽 · 적 · 황 · 황백 · 한지 · 한지 그늘. 원점 = 탄 중심 = 판정 중심.
import { clamp, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, flat, dirv, strand, bigKnife, flower, arc } from "./union_neoksinkal_lib.js";

const FPS = 24, N = 8;

export const meta = {
  name: "Neoksinkal union projectile (M7)",
  desc: "Big gilded shaman knife spinning inside a three-quarter wheel on the true hit radius: hot gold double rim at the blade, red body cooling to hanji at the tail, cut-paper soul flowers shed behind, three hanji tassels streaming.",
  tags: ["nk2", "projectile", "union", "spin", "loop"], size: [96, 96], origin: [48, 48], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 23, seed: 3, angle: 0 },
};

const tasselLen = (r) => Math.round(clamp(r * 0.95, 18, 27));
const handleLen = (r) => clamp(Math.round(r * 0.3), 5, 8);

export function frame(o) {
  const r = o.r;
  const H = Math.ceil(Math.max(r + 4, handleLen(r) + tasselLen(r) + 5));
  return { size: [H * 2, H * 2], origin: [H, H] };
}

export function draw(p, t, o) {
  flat(p);
  const r = o.r, a = o.angle || 0;
  const f = Math.floor(t * FPS + 1e-6) % N;
  const F = dirv(a), S = [-F[1], F[0]], back = [-F[0], -F[1]];
  const beta = a + (f * TAU) / N;
  const g = new Grid();
  // ① 바퀴(날 끝 잔상): 날 뒤로 0.62 바퀴, 판정 반경 r 위. 앞 = 굵고 금·황백 두 겹 테, 뒤 = 가늘고 한지빛.
  const span = TAU * 0.62;
  const WL = clamp(r * 0.25, 4.5, 7.5);
  const R1 = r + 0.5;
  const wheel = new Grid();
  arc(wheel, R1, beta, -span, (u) => 0.8 + WL * Math.pow(1 - u, 1.15), (u, k) => {
    const v = 1 - u;                                 // 1 = 날 바로 뒤, 0 = 꼬리
    const w = 0.8 + WL * Math.pow(v, 1.15);
    const rim = k < 1.0;
    if (rim) return v > 0.86 ? C.YH : v > 0.5 ? C.Y : v > 0.24 ? C.R : C.H;
    return v > 0.3 ? C.R : C.HD;
  });
  // 안쪽 금 테(두 겹 테 = 결합): 바퀴 앞쪽에서 중심 쪽 이웃이 빈 붉은 칸만 금으로 — 계단 없이 이어진 1px 테
  const inner = [];
  for (const e of wheel.m.values()) {
    if (e.c !== C.R) continue;
    const cx = e.x + 0.5, cy = e.y + 0.5, d = Math.hypot(cx, cy);
    let v = (Math.atan2(cy, cx) - (beta - span));
    v -= Math.floor(v / TAU) * TAU;
    v /= span;                                       // 1 = 날 바로 뒤
    if (v < 0.6 || v > 1) continue;
    const ix = Math.floor(cx - (cx / d) * 1.0), iy = Math.floor(cy - (cy / d) * 1.0);
    if (!wheel.get(ix, iy)) inner.push(e);
  }
  for (const e of inner) e.c = C.Y;
  // ② 넋꽃: 바퀴 꼬리 너머로 떨어진 꽃 셋 — 뒤로 갈수록 판정 원 안쪽으로, 진행 반대쪽으로 밀린다
  const tailA = beta - span;
  for (let i = 0; i < 3; i++) {
    const ang = tailA - 0.3 - i * 0.36;
    const rr = r - 1.5 - i * 2.2;
    const drift = 1.5 + i * 2.5;
    const x = Math.cos(ang) * rr + back[0] * drift, y = Math.sin(ang) * rr + back[1] * drift;
    flower(g, x, y, i === 0 ? 2 + (f % 2) : (f + i) % 2);   // 먹 외곽을 둘러 반짝이(+)가 아니라 '오린 종이꽃'으로 읽힌다
  }
  // ③ 한지 술 세 가닥(칼 뒤에 깔림)
  const Lt = tasselLen(r);
  const kn = new Grid();
  const k = bigKnife(kn, 0, 0, r, beta, { glint: f % 4 === 0 ? 0.5 : f % 4 === 2 ? 0.25 : -1 });
  const ph = (f / N) * TAU;
  strand(g, k.root, k.out, back, S, Lt, 2.4, 2.4, ph, { waves: 1.1 });
  strand(g, k.root, k.out, back, S, Lt - 4, -2.2, 2.0, ph + 1.6, { waves: 1.3 });
  strand(g, k.root, k.out, back, S, Lt - 8, 0.2, 1.4, ph + 3.0, { waves: 1.5, wide: 0, fringe: false, col: C.R, shade: C.R });   // 붉은 실 한 가닥(적+백 결합)
  for (const e of kn.m.values()) g.set(e.x, e.y, e.c, true);
  g.outline(C.OUT);
  for (const e of wheel.m.values()) g.under(e.x, e.y, e.c, false);
  g.despeckle();
  g.flush(p);
}
