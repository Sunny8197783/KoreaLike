// 파진창 창기 잔상(M7, 투사체): 달리며 찌를 때마다 앞으로 날아가는 '창날의 넋'. 16 방향, 1배, 피벗 = 탄 중심(판정 원 중심).
// 판정 반경 0.4u ≈ 13px: 앞쪽 2px 활(파진 물결)이 판정 원의 앞 가장자리, 금빛 창날 끝이 그 안.
// 뒤로는 붉은 창기 꼬리(가늘어지며 끊어짐)와 그것을 감아 도는 두 가닥 나선(금 앞 · 적 뒤)이 돈다 — 찌르기 시트와 같은 말.
// 4프레임 루프(나선이 한 파장의 1/4 씩 돌아 이음매 없음).
// 6색: 외곽 #1a1a1a · 적 3단 · 금 #e8b931 · 황백 #fff1b8.
import { C, spear, helix } from "./evo_pajinchang_lib.js";
import { ink } from "../../vendor/pixelfx/src/fx/korean/_g1.js";

const FPS = 24, N = 4;

export const meta = {
  name: "Pajinchang spear-qi wave (M7 evolution projectile)",
  desc: "Flying spear-qi afterimage: a gold spear head behind a 2px bow wave on the front edge of the hit circle, trailing a tapering red qi streak wound by two spiral ribbons that turn seamlessly.",
  tags: ["nk2", "projectile", "weapon_red", "spear", "evolution", "loop", "directional"],
  size: [64, 64], origin: [32, 32], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 13, seed: 5 },
};

export function draw(p, t, o) {
  const f = Math.floor(t * FPS + 1e-6) % N;
  const R = o.r, seed = o.seed;
  const tip = R - 4, HL = 17, BM = 2.9;
  const tail0 = tip - HL - 7, tail1 = -29;
  const lam = 24, ph = (f * Math.PI) / 2;
  ink(p, () => {
    // ② 창기 꼬리: 날 뿌리에서 뒤로 가늘어지는 3줄 → 1줄, 끝 마디는 프레임마다 끊어진다(흐름)
    p.shade(tail1, -3, tail0 + 1, 4, (x, y) => {
      const u = (tail0 - x) / (tail0 - tail1);         // 0 앞 → 1 끝
      if (u < 0 || u > 1) return;
      const r = Math.round(y - 0.5);
      const half = u < 0.45 ? 1 : 0;
      if (Math.abs(r) > half) return;
      if (u > 0.6) {
        const k = Math.floor((x - tail1 + f * 3) / 4);
        if ((k & 1) === 0 && u > 0.72) return;           // 끝은 마디로 끊김(흐르는 듯)
      }
      if (r < 0) return C.RH;
      if (r > 0) return C.RD;
      return u < 0.3 ? C.RH : C.R;
    });
    // ③ 창날(금빛) + 투겁 + 귀
    spear(p, tip, tip - HL - 8, HL, BM, "lit", 1, seed, { shaft: false, tassel: false });
  }, C.OUT);
  // ④ 나선 앞 조각(금 → 앞쪽 황백)
  helix(p, tail1 + 3, tip - HL - 4, 5, lam, ph, "front", (u) => (u > 0.6 ? C.YH : C.G));
  // ⑤ 파진 물결: 판정 원 앞 가장자리 2px 활(가운데 황백). 프레임마다 펄떡(2px ↔ 1px+점).
  const h = (46 * Math.PI) / 180;
  const w = f % 2 === 0 ? 2 : 1.4;
  p.arc(-1, 0.5, R + 0.5, w, -h, h, (u, v) => (v > 0.45 && Math.abs(u - 0.5) < 0.3 ? C.YH : C.G));
}
