// 철질려 착지(M7 재제작, 원샷): 뒤로 뿌린 마름쇠가 땅에 꽂히는 순간. 원점 = 판정 중심(땅), o.r = 실제 판정 반경(크기 사다리).
// f0: 마름쇠가 하얗게 달아 땅을 치고, 판정 원 전체가 붉은 1px 테(먹 받침)로 번쩍 — 이 가시가 어디까지 무는지.
// f1~f2: 마름쇠가 한 번 튀었다 내려앉고, 불티가 땅을 긁으며 판정 테까지 달려 나간다. 테는 점선으로 식는다.
// f2: 테가 검붉은 점선으로 식어 꺼진다. f3~f6: 마름쇠는 날끝만 달군 채 자리 잡는다(→ 바닥 루프 시트로 이어진다).
import { clamp } from "../../vendor/pixelfx/src/core/index.js";
import { C, ROT, caltropL, caltropGeom, drawCaltrop, ring, groundSparks, star } from "./cheoljillyeo_lib.js";

const FPS = 20, N = 7;

export const meta = {
  name: "Cheoljillyeo caltrop landing (M7)",
  desc: "A thrown caltrop strikes the ground white-hot, the full bite radius flashes as a red ring, the caltrop bounces once while sparks scrape out to the rim, then the ring shrinks into six inward thorn ticks and the caltrop settles with glowing tips.",
  tags: ["nk2", "weapon_red", "ground", "one-shot"], size: [40, 40], origin: [20, 20], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 11, seed: 5 },
};

export function frame(o) {
  const L = caltropL(o.r);
  const R = Math.ceil(Math.max(o.r + 3, L * 1.35 + 7));
  return { size: [R * 2 + 1, R * 2 + 1], origin: [R, R] };
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const r = o.r, L = caltropL(r);
  const f = Math.floor(t * FPS + 1e-6);
  const lift = [1, 3, 1, 0, 0, 0, 0][f];
  // 판정 테: f0 실선(먹 받침) → f1 점선 → f2 부터 안쪽을 향한 가시 눈금 여섯 개로 줄어든다
  if (f === 0) ring(p, r, C.H, "solid", true, C.J);
  else if (f === 1) ring(p, r, C.H, "dots", false);
  else if (f === 2) ring(p, r, C.J, "dots", false);
  // 불티 네 줄기: 닿은 자리에서 땅을 긁으며 테 쪽으로(짧게)
  if (f >= 1 && f <= 2) groundSparks(p, t - 0.03, 3, r * 0.85, 0.13, o.seed, 0.9, L + 1);
  const g = caltropGeom(L, ROT, lift);
  drawCaltrop(p, 0, 0, g, { heat: f <= 2 ? 1 : 0.8, hot: f === 0, shadow: true });
  if (f === 0) star(p, 0, Math.round(g.hy) - 1, 3, C.W, C.H);
}
