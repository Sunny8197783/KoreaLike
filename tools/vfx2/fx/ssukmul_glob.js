// 쑥물 물덩이(M7 재제작): 바가지에서 끼얹어 포물선으로 날아가는 쑥물 한 덩이. 출렁이며 모양이 바뀌고, 쑥잎 한 장이 붙어 돌고,
// 작은 물방울 셋이 둘레를 맴돈다(방향 없음 — 포물선 어느 쪽으로 가도 같다). 중심 = 물덩이 가운데. 루프.
// 6색: 청록 어둠(외곽) · 청록 중간 · 청록 · 물빛 · 한지 거품 · 쑥잎.
import { hex, TAU } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  DEEP: hex("#1d5a58"), MID: hex("#2f8c86"), RIM: hex("#55b8aa"), GLINT: hex("#9fe0d4"), FOAM: hex("#e9dcc0"), LEAF: hex("#727f5f"),
};
const FPS = 12, N = 6, D = N / FPS;

export const meta = {
  name: "Ssukmul glob (M7)",
  desc: "A sloshing ball of mugwort water in flight: wobbling outline, white-hot highlight, a mugwort leaf riding round it, three droplets circling.",
  tags: ["nk2", "projectile", "weapon_white", "water", "loop"], size: [20, 18], origin: [10, 9], duration: D, loop: true, fps: FPS, bg: "dark",
  options: { seed: 3 },
};

export function draw(p, t) {
  const ph = (t / D) % 1, w = TAU * ph;
  const RX = 5.2 + 0.9 * Math.sin(w), RY = 4.4 - 0.8 * Math.sin(w);
  const inside = (x, y) => (x / RX) ** 2 + (y / RY) ** 2 <= 1 + 0.07 * Math.sin(Math.atan2(y, x) * 2 + w);
  p.shade(-8, -8, 8, 8, (x, y) => {
    if (!inside(x, y)) return 0;
    const edge = !inside(x - 1, y) || !inside(x + 1, y) || !inside(x, y - 1) || !inside(x, y + 1);
    if (edge) return y < -1 && x < 1 ? C.RIM : C.DEEP;
    const lx = x + RX * 0.35, ly = y + RY * 0.4;         // 위 왼쪽 빛
    const k = Math.hypot(lx / RX, ly / RY);
    if (k < 0.22) return C.FOAM;
    if (k < 0.5) return C.GLINT;
    if (k < 0.95) return C.RIM;
    return C.MID;
  });
  // 붙어 도는 쑥잎(아래 오른쪽에서 왼쪽으로 반 바퀴씩 까딱)
  const la = 0.6 + Math.sin(w) * 0.5, lx = Math.round(Math.cos(la) * RX * 0.75), ly = Math.round(Math.sin(la) * RY * 0.75);
  p.px(lx - 1, ly, C.LEAF); p.px(lx, ly, C.LEAF); p.px(lx + 1, ly, C.LEAF); p.px(lx, ly - 1, C.LEAF); p.px(lx, ly + 1, C.DEEP);
  // 둘레를 도는 물방울 셋
  for (let i = 0; i < 3; i++) {
    const a = w + (i * TAU) / 3, rr = 7.5 + (i === 1 ? 1 : 0);
    const x = Math.round(Math.cos(a) * rr), y = Math.round(Math.sin(a) * rr * 0.8);
    p.px(x, y, i === 0 ? C.FOAM : C.GLINT);
    if (i === 0) p.px(x - Math.sign(Math.cos(a + 0.6)), y, C.RIM);
  }
}
