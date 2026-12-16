// 철질려진 물기(진화, M7, 원샷 0.3초): 귀신이 진의 마름쇠를 밟은 순간. 원점 = 판정 중심(땅), o.r = 실제 판정 반경.
// 바탕(철질려 물기)의 덫 가시 여섯을 여덟로, 금 날끝으로:
//  f0   : 마름쇠가 황백으로 번쩍 + 판정 원 두 겹(적 밝음 실선·먹 받침 + 안쪽 금 한 줄), 테 위 여덟 가시가 안쪽을 겨눈다(날끝 황백).
//  f1~2 : 여덟 가시가 덫처럼 가운데로 오므라들며(봉박 — 붙잡힘) 적 → 검붉게 식고, 테는 금 점선 → 진 테 마디로. 마름쇠가 부르르 떤다.
//  f3~5 : 날끝 황백이 가라앉아 바닥 루프로 이어진다. 바닥 시트 대신 이 시트를 그린다(마름쇠 포함).
import { C, ROT, caltropEvoL, caltropGeom, drawCaltropEvo, ring, wardRing, thornWedges, star } from "./evo_cheoljillyeojin_lib.js";

const FPS = 20, N = 6;

export const meta = {
  name: "Cheoljillyeojin caltrop bite (evolution, M7)",
  desc: "A ghost steps on the evolved caltrop: it flashes gold-white, the bite radius rings red with a gold inner line and eight thorns aimed inward with gold-white tips, the thorns snap shut like a snare while the caltrop shudders and the rim folds into the ward ring, then the glow settles.",
  tags: ["nk2", "weapon_red", "evolution", "ground", "hit", "one-shot"], size: [44, 44], origin: [22, 22], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 12, seed: 9 },
};

export function frame(o) {
  const L = caltropEvoL(o.r);
  const R = Math.ceil(Math.max(o.r + 4, L * 1.35 + 5));
  return { size: [R * 2 + 1, R * 2 + 1], origin: [R, R] };
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const r = o.r, L = caltropEvoL(r);
  const f = Math.floor(t * FPS + 1e-6);
  const a0 = 0.35 + Math.PI / 8;         // 진 테 금 못 사이(가시가 못과 엇갈린다)
  if (f === 0) ring(p, r, C.H, "solid", true, C.G);
  else if (f === 1) ring(p, r, C.G, "dots", false);
  else if (f === 2) wardRing(p, r, 0.35, 1.2, C.J, C.G);
  else if (f <= 4) wardRing(p, r, 0.35, f === 3 ? 0.8 : 0.4, C.J);   // f3~4: 꺾쇠가 짧아지며 사라진다(바닥 루프엔 테 없음)
  if (f <= 2) {
    const rr = r * [1, 0.68, 0.44][f] - 0.5;
    const len = Math.max(3, Math.min(6, Math.round(r * 0.3))) - (f === 2 ? 1 : 0);
    const n = r < 13 ? 6 : 8;
    thornWedges(p, rr, n, len, f === 2 ? C.J : C.H, a0 + f * 0.1, f <= 1 ? C.Y : null, f !== 0);
  }
  const jx = f === 1 ? 1 : f === 2 ? -1 : 0;
  const g = caltropGeom(L, ROT, f === 1 ? 1 : 0);
  drawCaltropEvo(p, jx, 0, g, { heat: [1, 1, 1, 0.8, 0.7, 0.55][f], hot: f === 0, knot: f <= 1 ? 1 : 0 });
  if (f === 0) {
    const up = g.sp.find((s) => s.up);
    star(p, Math.round(up.x1), Math.round(up.y1) - 1, 3, C.Y, C.G);
  }
}
