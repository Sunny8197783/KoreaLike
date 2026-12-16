// 신장칼 투사체(evo_sinjangkal fx, M7): 신칼의 진화 — 더 크고 무거운 대신칼이 돌며 날아가고, 자루 끝에서 한지 술 세 가닥이
// 진행 반대쪽으로 길게 휘날린다. 날 끝이 판정 원(o.r = 판정 반경 px) 위에 신칼보다 두껍고 긴 초승달 호를 긋는다:
// 앞머리 황백 → 금 테 → 붉은 몸, 먹 테두리. 날 끝에는 반 바퀴마다 금 별.
// 줄(16 방향) = 진행 방향, 프레임 k = 날이 진행 방향에서 시계로 k×30° 돈 그림(12프레임 24fps = 초당 2바퀴, 신칼 3바퀴보다 묵직).
// 6색: 먹 외곽 · 적 · 황 · 황백 · 한지 · 한지 그늘(신칼과 같은 가족색). 원점 = 탄 중심(회전 중심 = 판정 중심).
import { clamp, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, flat, dirv, strand, star, greatKnife, handleLen } from "./evo_sinjangkal_lib.js";

const FPS = 24, N = 12;

export const meta = {
  name: "Sinjangkal projectile (evo, M7)",
  desc: "Evolved sinkal: a heavy brass great-knife with a red fuller spins in flight, three hanji tassels and a red ribbon streaming behind; its tip carves a thick gold-rimmed red crescent on the true hit radius.",
  tags: ["nk2", "projectile", "weapon_red", "evolution", "spin", "loop"], size: [104, 104], origin: [52, 52], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 27, seed: 1, angle: 0 },
};

const tasselLen = (r) => Math.round(clamp(r * 1.22, 26, 38));

export function frame(o) {
  const r = o.r;
  const H = Math.ceil(Math.max(r + 4, handleLen(r) + tasselLen(r) + 6));
  return { size: [H * 2, H * 2], origin: [H, H] };
}

export function draw(p, t, o) {
  flat(p);
  const r = o.r, a = o.angle || 0;
  const f = Math.floor(t * FPS + 1e-6) % N;
  const F = dirv(a), S = [-F[1], F[0]], back = [-F[0], -F[1]];
  const beta = a + (f * TAU) / N;
  const g = new Grid();

  // ① 초승달 호: 날 뒤로 ~150°, 판정 반경 r 위(바깥 테 = r). 앞머리 굵고 황백, 꼬리 1px.
  const span = TAU * 0.38;
  const WL = clamp(r * 0.2, 4.4, 6.2), R1 = r + 0.5;
  const smear = new Grid();
  for (let y = -Math.ceil(R1) - 1; y <= Math.ceil(R1); y++)
    for (let x = -Math.ceil(R1) - 1; x <= Math.ceil(R1); x++) {
      const cx = x + 0.5, cy = y + 0.5, d = Math.hypot(cx, cy);
      if (d > R1 || d < R1 - WL - 1.2) continue;
      let da = beta - Math.atan2(cy, cx);
      da -= Math.floor(da / TAU) * TAU;
      if (da > span) continue;
      const u = 1 - da / span;                                   // 1 = 날 바로 뒤, 0 = 꼬리
      const w = 0.9 + WL * Math.pow(u, 1.15);
      const e = R1 - d;                                          // 바깥 테에서 안으로
      if (e > w) continue;
      let c;
      if (e < 1.05) c = u > 0.72 ? C.YH : u > 0.25 ? C.Y : C.R;  // 바깥 테: 앞 황백 → 금 → 꼬리 적
      else if (u > 0.86 && e < 2.6) c = C.Y;                     // 앞머리 금 덩이
      else c = C.R;
      smear.set(x, y, c, true);
    }

  // ② 술: 한지 세 가닥(칼 아래에 깔림) — 붉은 댕기는 한지 묶음 속에서 붉은 점 얼룩이 돼 뺐다
  const Lt = tasselLen(r);
  const kn = new Grid();
  const k = greatKnife(kn, 0, 0, r, beta, { glint: f % 6 === 0 ? 0.5 : f % 6 === 3 ? 0.25 : -1 });
  const ph = (f / N) * TAU;
  strand(g, k.root, k.out, back, S, Lt, 2.6, 2.4, ph, { waves: 1.1, wide: 0.85 });
  strand(g, k.root, k.out, back, S, Lt - 5, -2.3, 2.0, ph + 1.6, { waves: 1.3, wide: 0.8 });
  strand(g, k.root, k.out, back, S, Lt - 11, 0.3, 1.4, ph + 3.1, { waves: 1.5, wide: 0.6 });

  for (const e of kn.m.values()) g.set(e.x, e.y, e.c, true);
  // 호는 칼·술 아래
  for (const e of smear.m.values()) g.under(e.x, e.y, e.c, true);
  g.outline(C.OUT);
  // ③ 날 끝 금 별(반 바퀴마다): 외곽 위에, 먹 테 없이
  if (f % 6 === 0) star(g, k.tip[0], k.tip[1], 3, C.YH, C.Y);
  else if (f % 6 === 1) star(g, k.tip[0], k.tip[1], 1, C.YH, C.Y);
  g.despeckle();
  g.flush(p);
}
