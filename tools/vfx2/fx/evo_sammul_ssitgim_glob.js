// 삼물씻김 물덩이(진화, M7): 바가지에서 끼얹어 포물선으로 날아가는 세 물 한 덩이 — 맑은물(흰) · 쑥물(청록) · 향물(금)이
// 삼태극처럼 감겨 돈다(쑥물 물덩이의 출렁이는 테 + 한 겹 더). 둘레를 세 물방울(제 물빛)이 맴돈다. 방향 없음, 중심 = 물덩이 가운데. 루프.
// 6색: 청록 어둠(테) · 청록 · 금 · 금 빛 · 백 그늘 · 백(예약 — 흰 무구).
import { hex, TAU } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1d5a58"), TEAL: hex("#55b8aa"), GOLD: hex("#e8b931"), GOLDH: hex("#fff1b8"), WSH: hex("#d6cfc1"), W: hex("#f2ece0"),
};
const FPS = 12, N = 6, D = N / FPS;

export const meta = {
  name: "Sammul glob (evo, M7)",
  desc: "A sloshing ball of three washing waters in flight: white, teal and gold coiled like a three-part taegeuk and turning, a wobbling dark-teal lip, a hot highlight, and three droplets of the three waters circling it.",
  tags: ["nk2", "projectile", "weapon_white", "water", "loop", "evolution"], size: [24, 22], origin: [12, 11], duration: D, loop: true, fps: FPS, bg: "dark",
  options: { seed: 3 },
};

export function draw(p, t) {
  const ph = (t / D) % 1, w = TAU * ph;
  const RX = 6.4 + 0.8 * Math.sin(w), RY = 5.6 - 0.7 * Math.sin(w);
  const inside = (x, y) => (x / RX) ** 2 + (y / RY) ** 2 <= 1 + 0.06 * Math.sin(Math.atan2(y, x) * 2 + w);
  const rot = w / 3;                                   // 한 루프 1/3 바퀴(세 갈래 대칭)
  const part = (x, y) => {
    const d = Math.hypot(x / RX, y / RY), a = Math.atan2(y, x);
    return ((Math.floor(((a - rot + d * 2.6) / TAU) * 3) % 3) + 3) % 3;
  };
  p.shade(-9, -9, 9, 9, (x, y) => {
    if (!inside(x, y)) return 0;
    const edge = !inside(x - 1, y) || !inside(x + 1, y) || !inside(x, y - 1) || !inside(x, y + 1);
    if (edge) return y < -1 && x < 1 ? C.TEAL : C.OUT;
    const lx = x + RX * 0.35, ly = y + RY * 0.42, k = Math.hypot(lx / RX, ly / RY);
    if (k < 0.2) return C.W;                         // 뜨거운 빛
    const pt = part(x, y);
    // 갈래 경계 1px: 갈래 사이 물결 줄
    const pn = part(x + 1, y), pd = part(x, y + 1);
    if (pn !== pt || pd !== pt) return pt === 0 ? C.WSH : pt === 1 ? C.OUT : C.GOLD;
    if (pt === 0) return k < 0.55 ? C.W : C.WSH;     // 맑은물
    if (pt === 1) return C.TEAL;                     // 쑥물
    return k < 0.5 ? C.GOLDH : C.GOLD;               // 향물
  });
  // 둘레를 도는 세 물방울(맑은물 · 쑥물 · 향물)
  const cols = [[C.W, C.WSH], [C.TEAL, C.OUT], [C.GOLDH, C.GOLD]];
  for (let i = 0; i < 3; i++) {
    const a = w + (i * TAU) / 3, rr = 9 + (i === 1 ? 0.6 : 0);
    const x = Math.round(Math.cos(a) * rr), y = Math.round(Math.sin(a) * rr * 0.8);
    p.px(x, y, cols[i][0]);
    p.px(x - (Math.cos(a + 0.6) >= 0 ? 1 : -1), y, cols[i][1]);       // 꼬리 1px(도는 반대쪽)
  }
}
