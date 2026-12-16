// 베가르기 길 반짝임(M7, 6f): 길베 트레일(무당 고리 궤적)이 0.5초마다 피해를 줄 때 궤적 위 표본점마다 그린다.
// 원점 = 표본점(판정 원 중심). 피해 반경 = trail_width 0.8u × ½ = 12.8px — 그림 끝(별 팔·풀린 올 불티)이 반경 12 에서 멈춘다.
// 겹쳐 그려진 반짝임들이 궤적을 따라 폭 25px 띠를 이룬다(채운 원이 아니라 선과 빛만 — 겹쳐도 안쪽에 테두리 호가 생기지 않는다).
//  f0 : 번쩍 — 흰 심 3×3 + 네 갈래 별 팔이 판정 반경 끝까지(가로·세로 금, 대각 짧은 금) — 판정 폭 전체
//  f1 : 별 팔이 빛 마디로 끊기며 여덟 갈래 금실 불티가 반경 끝으로 튄다
//  f2~f5 : 심이 작아지고 불티가 짙은 금으로 식어 꺼진다(마지막 프레임은 흰 점 하나 — 루프로 돌아도 f0 이 번쩍인다)
import { hex, rand } from "../../vendor/pixelfx/src/core/index.js";

const FPS = 24, N = 6, R = 12;
const W = hex("#f2ece0"), L = hex("#fff1b8"), Y = hex("#e8b931"), A = hex("#a97c1b");
export const meta = {
  name: "Begareugi trail shimmer (M7 evo)",
  desc: "Gold-thread glint on the damaging gilbe trail: a white core with a four-point star reaching the hit radius, then eight gold thread sparks flick out and cool.",
  tags: ["nk2", "weapon_white", "evolution", "spark", "one-shot"],
  size: [27, 27], origin: [13, 13], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { seed: 7 },
};

export function draw(p, t, o) {
  const f = Math.round(t * FPS) % N;
  const px = (x, y, c) => p.px(x, y, c);
  // 심
  const core = [[3, W], [2, W], [1, W], [1, L], [0, L], [0, Y]][f];
  const [cr, cc] = core;
  for (let y = -cr + 1; y <= cr - 1 || (cr === 1 && y === 0); y++) {
    for (let x = -cr + 1; x <= cr - 1 || (cr === 1 && x === 0); x++) {
      if (Math.abs(x) + Math.abs(y) <= cr - 1 + (cr > 1 ? 1 : 0)) px(x, y, cc);
      if (cr === 1) break;
    }
    if (cr === 1) break;
  }
  if (cr === 0) px(0, 0, cc);
  // 별 팔(가로·세로): f0 은 반경 끝까지, 이후 짧아지고 빛 마디로 끊긴다
  const armLen = [R, 7, 5, 3, 2, 0][f];
  for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
    for (let k = 1; k <= armLen; k++) {
      if (f >= 2 && k % 3 === 0) continue;
      const c = k <= 2 ? (f === 0 ? W : L) : k <= armLen * 0.6 ? Y : A;
      px(dx * k, dy * k, c);
    }
  }
  // 대각 짧은 팔(f0·f1)
  const dl = [4, 0, 0, 0, 0, 0][f];
  for (const [dx, dy] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) {
    for (let k = 1; k <= dl; k++) px(dx * k, dy * k, k === 1 ? L : Y);
  }
  // 여덟 갈래 금실 불티: 각도 22.5° 엇갈림, 반경 r0 → 12 로 튀며 2px 획 → 1px → 꺼짐
  if (f >= 1) {
    for (let i = 0; i < 8; i++) {
      const a = (i + 0.5) * (Math.PI / 4) + (rand(o.seed, i, 1) - 0.5) * 0.3;
      const r0 = 7 + rand(o.seed, i, 2) * 1.5;
      const r = Math.min(R, r0 + (f - 1) * (1.4 + rand(o.seed, i, 3) * 0.6));
      const life = 2 + Math.floor(rand(o.seed, i, 4) * 2.99);   // f1..f(life+1)
      if (f > life + 1) continue;
      const hot = f <= 2;
      const x1 = Math.round(Math.cos(a) * r), y1 = Math.round(Math.sin(a) * r);
      const x0 = Math.round(Math.cos(a) * (r - (hot ? 2 : 1))), y0 = Math.round(Math.sin(a) * (r - (hot ? 2 : 1)));
      p.line(x0, y0, x1, y1, f >= life + 1 ? A : Y);
      if (hot) px(x1, y1, L);
    }
  }
}
