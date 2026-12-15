// 철질려 물기(M7 재제작, 원샷 0.3초): 귀신이 마름쇠를 밟은 순간. 원점 = 판정 중심(땅), o.r = 실제 판정 반경(크기 사다리).
// f0: 마름쇠가 하얗게 달아 번쩍 + 판정 원 전체가 붉은 테로, 테 위 여섯 쇠가시가 안쪽을 겨눈다(여기 들어오면 물린다).
// f1~f2: 여섯 가시가 덫처럼 가운데로 오므라들며(봉박 — 붙잡힘) 식고, 마름쇠가 부르르 떤다.
// f3~f5: 날끝 백열이 천천히 가라앉아 바닥 루프로 이어진다. 바닥 시트 대신 이 시트를 그린다(마름쇠 포함).
import { C, ROT, caltropL, caltropGeom, drawCaltrop, ring, thornWedges, star } from "./cheoljillyeo_lib.js";

const FPS = 20, N = 6;

export const meta = {
  name: "Cheoljillyeo caltrop bite (M7)",
  desc: "A ghost steps on the caltrop: it flashes white-hot, the bite radius rings red with six iron thorns aimed inward, the thorns snap shut toward the centre like a snare while the caltrop shudders, then the tips cool back to the idle glow.",
  tags: ["nk2", "weapon_red", "ground", "hit", "one-shot"], size: [40, 40], origin: [20, 20], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 11, seed: 9 },
};

export function frame(o) {
  const L = caltropL(o.r);
  const R = Math.ceil(Math.max(o.r + 3, L * 1.35 + 5));
  return { size: [R * 2 + 1, R * 2 + 1], origin: [R, R] };
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const r = o.r, L = caltropL(r);
  const f = Math.floor(t * FPS + 1e-6);
  const a0 = 0.3 + 0.52;               // 착지 눈금과 엇갈리게
  if (f === 0) ring(p, r, C.H, "solid", true, C.J);
  else if (f === 1) ring(p, r, C.J, "dots", false);
  // 오므라드는 가시 쐐기: 테 안쪽 → 0.66r → 0.42r (덫이 닫힌다)
  if (f <= 2) {
    const rr = r * [1, 0.68, 0.44][f] - 0.5;
    const len = Math.max(3, Math.min(6, Math.round(r * 0.3))) - (f === 2 ? 1 : 0);
    thornWedges(p, rr, r < 14 ? 5 : 6, len, f === 2 ? C.J : C.H, a0 + f * 0.1, f <= 1 ? C.W : null, f !== 0);
  }
  const jx = f === 1 ? 1 : f === 2 ? -1 : 0;
  const g = caltropGeom(L, ROT, f === 1 ? 1 : 0);
  drawCaltrop(p, jx, 0, g, { heat: [1, 1, 1, 0.8, 0.7, 0.55][f], hot: f === 0 });
  if (f === 0) star(p, Math.round(g.sp.find((s) => s.up).x1), Math.round(g.sp.find((s) => s.up).y1) - 1, 2, C.W, C.H);
}
