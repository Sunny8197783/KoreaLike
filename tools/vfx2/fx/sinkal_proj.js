// 신칼 투사체(M7 재제작): 돌며 날아가는 무구칼 + 자루 끝 한지 술 두 가닥이 진행 반대쪽으로 휘날린다.
// 줄(16 방향) = 진행 방향, 프레임 k = 날이 진행 방향에서 시계로 k×45° 돈 그림(옛 dir8 계약과 같은 뜻: 동쪽 줄의 k 번 = k×45°).
// 날 끝이 그리는 붉은 호(끝은 금)가 판정 원(o.r = 판정 반경 px) 위를 돈다 — 칼이 어디까지 베는지 원으로 보인다.
// 6색: 먹 외곽 · 적 · 황 · 황백 · 한지 · 한지 그늘. 원점 = 탄 중심(회전 중심 = 판정 중심).
import { clamp, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, flat, dirv, knife, strand } from "./sinkal_lib.js";

const FPS = 24, N = 8;

export const meta = {
  name: "Sinkal projectile (M7)", desc: "Spinning shaman knife with two hanji tassels streaming behind its flight; the blade tip smears a red arc on the true hit radius.",
  tags: ["nk2", "projectile", "weapon_red", "spin", "loop"], size: [72, 72], origin: [36, 36], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 13, seed: 1, angle: 0 },
};

const tasselLen = (r) => Math.round(clamp(r * 1.4, 16, 28));
const handleLen = (r) => clamp(Math.round(r * 0.42), 4, 8);

export function frame(o) {
  const r = o.r;
  const H = Math.ceil(Math.max(r + 2, handleLen(r) + tasselLen(r) + 4.5));
  return { size: [H * 2, H * 2], origin: [H, H] };
}

export function draw(p, t, o) {
  flat(p);
  const r = o.r, a = o.angle || 0;
  const f = Math.floor(t * FPS + 1e-6) % N;
  const F = dirv(a), S = [-F[1], F[0]], back = [-F[0], -F[1]];
  const beta = a + (f * TAU) / N;
  const g = new Grid();
  // ① 날 끝 호(잔상): 날 뒤로 ~110°, 판정 반경 r 위. 앞(날 쪽) 굵고 금 테, 꼬리는 1px 로 가늘어진다.
  const span = TAU * 0.3;
  const smear = new Grid();
  const WL = clamp(r * 0.19, 2.4, 4.4), R0 = r - 0.6 - WL, R1 = r + 0.5;
  for (let y = -Math.ceil(R1) - 1; y <= Math.ceil(R1); y++)
    for (let x = -Math.ceil(R1) - 1; x <= Math.ceil(R1); x++) {
      const cx = x + 0.5, cy = y + 0.5, d = Math.hypot(cx, cy);
      if (d > R1 || d < R0) continue;
      let da = beta - Math.atan2(cy, cx);
      da -= Math.floor(da / TAU) * TAU;            // 날에서 뒤로 몇 라디안
      if (da > span) continue;
      const u = 1 - da / span;                      // 1 = 날 바로 뒤, 0 = 꼬리
      const w = 0.8 + WL * Math.pow(u, 1.3);        // 호 두께(앞이 굵다)
      if (d < R1 - w) continue;
      const outer = d > R1 - 1.05;
      smear.set(x, y, outer && u > 0.55 ? C.Y : C.R, false);
    }
  // ② 한지 술 두 가닥(칼 뒤에 깔림)
  const Lt = tasselLen(r);
  const kn = new Grid();
  const k = knife(kn, 0, 0, r, beta, { glint: f % 4 === 0 ? 0.55 : -1 });
  const ph = (f / N) * TAU;
  strand(g, k.root, k.out, back, S, Lt, 1.8, 2.2, ph, { waves: 1.1 });
  strand(g, k.root, k.out, back, S, Lt - 3, -1.6, 1.8, ph + 1.4, { waves: 1.25 });
  // 칼을 술 위에
  for (const e of kn.m.values()) g.set(e.x, e.y, e.c, true);
  g.outline(C.OUT);
  // 호는 칼·술·외곽 아래에
  for (const e of smear.m.values()) g.under(e.x, e.y, e.c, false);
  g.despeckle();
  g.flush(p);
}
