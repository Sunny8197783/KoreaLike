// 철질려진 마름쇠(진화, M7, 바닥 소품 루프): 철질려 마름쇠와 같은 네 가시 실루엣을 한 치 크게, 금 능선·황백 날끝·금 매듭 허브로.
// 발밑에 판정 반경의 검붉은 네 마디 진 테(陣界) 꺾쇠가 깔린다 — '진을 이룬 마름쇠, 여기까지 문다'.
// 날끝 넷이 숨쉬듯 맥동(황백 → 금 → 황백)하고, 한 번씩 선 가시를 타고 금 반짝임이 오르며 매듭이 황백으로 번쩍인다.
// 원점 = 판정 중심(땅). 크기 사다리 o.r = 실제 판정 반경(px).
import { C, caltropEvoL, caltropGeom, drawCaltropEvo } from "./evo_cheoljillyeojin_lib.js";

const FPS = 8, N = 8;

export const meta = {
  name: "Cheoljillyeojin caltrop (evolution, M7)",
  desc: "Evolved caltrop: the same four-spike iron caltrop, larger, with gold lit ridges, gold-white breathing tips and a gold knot hub, standing inside four short dark-red ward brackets on the bite radius.",
  tags: ["nk2", "weapon_red", "evolution", "prop", "loop"], size: [40, 40], origin: [20, 22], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 12, seed: 3 },
};

export function frame(o) {
  const L = caltropEvoL(o.r);
  const w = Math.ceil(Math.max(L + 4, o.r + 1)), up = Math.ceil(Math.max(L * 1.35 + 3, o.r + 1));
  return { size: [w * 2 + 1, up + Math.ceil(Math.max(L * 0.7 + 4, o.r + 2))], origin: [w, up] };
}

export function draw(p, t, o) {
  const r = o.r, L = caltropEvoL(r);
  const g = caltropGeom(L);
  const f = Math.floor(t * FPS + 1e-6) % N;
  // 진 테: 판정 반경에 네 마디 검붉은 꺾쇠(각 약 32°) — 가만히 깔린다. 돌리거나 금 못을 달면 마름쇠 90개가 깔린 무리 속에서
  // 붉은 그물·반짝이 잡음이 됐다(캡처 art_evo_cheoljillyeojin). 금 못은 착지·물림 순간에만.
  // (리뷰2) 바닥 루프에서는 진 테를 뺀다: 정적 꺾쇠도 마름쇠 60~90개가 깔리면 1px 검붉은 대시가 흩뿌려진 잡음이 됐다
  // (캡처 review2_misc_cj f149). 마름쇠 그림 자체가 판정 반경과 거의 같고, 진 테는 착지·물림 첫 프레임에 보여 준다.
  const heat = [1, 0.8, 0.55, 0.3, 0.2, 0.3, 0.55, 0.8][f];
  const glint = f >= 3 && f <= 5 ? [0.25, 0.55, 0.85][f - 3] : -1;
  drawCaltropEvo(p, 0, 0, g, { heat, glint, knot: f === 6 || f === 7 ? 1 : 0 });
}
