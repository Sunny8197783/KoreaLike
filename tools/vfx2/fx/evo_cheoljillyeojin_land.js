// 철질려진 착지(진화, M7, 원샷 0.35초): 뿌린(또는 진형으로 깔린) 진의 마름쇠가 땅에 꽂힌다. 원점 = 판정 중심(땅), o.r = 실제 판정 반경.
// 바탕(철질려 착지)과 같은 박자에 한 겹 더:
//  f0   : 마름쇠가 황백·금으로 달아 땅을 치고, 판정 원 전체가 두 겹 — 바깥 적 밝음 실선(먹 받침) + 안쪽 금 한 줄 — 으로 번쩍 + 금 별.
//  f1   : 마름쇠가 한 번 튀고, 테는 금 점선 + 네 방위 금 매듭 표(진의 마디)가 판정 테 위에 선다. 불티(황백 → 금 → 적)가 테로 긁고 나간다.
//  f2   : 테가 검붉은 진 테 네 마디로 접히고 매듭 표만 금으로 남는다.
//  f3~6 : 마름쇠가 날끝만 달군 채 자리 잡고 진 테가 바닥 루프의 진 테로 이어진다.
import { C, ROT, caltropEvoL, caltropGeom, drawCaltropEvo, ring, wardRing, groundSparks, star, knotMark } from "./evo_cheoljillyeojin_lib.js";

const FPS = 20, N = 7;

export const meta = {
  name: "Cheoljillyeojin caltrop landing (evolution, M7)",
  desc: "An evolved caltrop strikes the ground gold-white, the bite radius flashes as a double ring (red rim, gold inner line) with a gold star, bounces once while four gold knot marks stand on the rim and sparks scrape out, then the rim folds into the four-segment ward ring and the caltrop settles.",
  tags: ["nk2", "weapon_red", "evolution", "ground", "one-shot"], size: [44, 44], origin: [22, 22], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 12, seed: 5 },
};

export function frame(o) {
  const L = caltropEvoL(o.r);
  const R = Math.ceil(Math.max(o.r + 4, L * 1.35 + 7));
  return { size: [R * 2 + 1, R * 2 + 1], origin: [R, R] };
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const r = o.r, L = caltropEvoL(r);
  const f = Math.floor(t * FPS + 1e-6);
  const lift = [1, 3, 1, 0, 0, 0, 0][f];
  const a0 = 0.35;
  if (f === 0) {
    ring(p, r, C.H, "solid", true, C.G);
  } else if (f === 1) {
    ring(p, r, C.G, "dots", false);
  } else {
    if (f === 2) wardRing(p, r, a0, 1.25, C.J, C.G);   // 접힌 테 + 마디 끝 금 못
    else if (f <= 4) wardRing(p, r, a0, f === 3 ? 0.8 : 0.4, C.J);   // → 꺾쇠가 짧아지며 사라진다(바닥 루프엔 테 없음)
  }
  // 네 방위 매듭 표: f1~2 진의 마디가 테 위에 선다(마디 경계 = 바닥 루프 진 테의 금 못 자리)
  if (f >= 1 && f <= 2) {
    for (let k = 0; k < 4; k++) {
      const a = a0 + (k * Math.PI) / 2;
      knotMark(p, Math.cos(a) * r, Math.sin(a) * r, f === 1 ? C.G : C.H, f === 1 ? C.Y : C.G);
    }
  }
  if (f >= 1 && f <= 2) groundSparks(p, t - 0.03, 4, r * 0.85, 0.13, o.seed, 0.9, L + 1);
  const g = caltropGeom(L, ROT, lift);
  drawCaltropEvo(p, 0, 0, g, { heat: f <= 2 ? 1 : 0.8, hot: f === 0, knot: f <= 2 ? 1 : 0 });
  if (f === 0) star(p, 0, Math.round(g.hy) - 1, 4, C.Y, C.G);
}
