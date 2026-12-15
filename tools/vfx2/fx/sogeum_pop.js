// 소금 정화 톡(M7, vfx_sogeum_purify_pop): 소금이 닿아 부정한 것을 씻을 때 한 점에서 터지는 작은 소금 별.
// 고정 크기(판정과 무관한 표시용), 중심 = 터지는 점.
//  f0 : 먹 테 두른 흰 마름모 결정이 번쩍.
//  f1 : 금빛 십자 별 + 결정 알 6개가 사방으로 튐.
//  f2~5 : 알갱이가 느려지며 내려앉고(위로 살짝 튀었다 떨어짐) 색이 식어 사라진다. 가운데에 작은 결정 하나가 남았다 꺼짐.
import { clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, star } from "./sogeum_common.js";

const FPS = 16, N = 6, END = N / FPS;

export const meta = {
  name: "Sogeum purify pop (M7)",
  desc: "A small burst of salt: a white diamond crystal flashes, a gold cross glints and six salt grains hop outward and settle.",
  tags: ["nk2", "weapon_white", "purify", "pop", "one-shot"], size: [28, 28], origin: [14, 15], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { seed: 5 },
};

function diamond(p, R, body, rim) {
  for (let y = -R - 1; y <= R + 1; y++) for (let x = -R - 1; x <= R + 1; x++) {
    const d = Math.abs(x) + Math.abs(y);
    if (d === R + 1) p.px(x, y, C.OUT);
  }
  for (let y = -R; y <= R; y++) for (let x = -R; x <= R; x++) {
    const d = Math.abs(x) + Math.abs(y);
    if (d > R) continue;
    p.px(x, y, d === R ? rim : x + y < 0 ? C.GL : body);
  }
}

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6), seed = o.seed;
  if (f === 0) diamond(p, 3, C.WH, C.LT);
  else if (f === 1) {
    star(p, 0, 0, 3, C.WH, C.LT, C.GL);
    p.px(1, 1, C.WH); p.px(-1, -1, C.WH); p.px(1, -1, C.WH); p.px(-1, 1, C.WH);
  }
  else if (f === 2) { star(p, 0, 0, 2, C.WH, C.LT, C.GL); }
  else if (f <= 4) { diamond(p, f === 3 ? 1 : 0, C.LT, f === 3 ? C.LT : C.WH); }

  if (f >= 1) {
    for (let i = 0; i < 6; i++) {
      const a = (TAU * i) / 6 + 0.26 + (rand(seed, i, 1) - 0.5) * 0.5;
      const q = clamp((t - 1 / FPS) / (END - 1 / FPS));
      const d = lerp(5, lerp(9, 12, rand(seed, i, 2)), ease.outCubic(q));
      const hop = -Math.round(3 * Math.sin(Math.PI * q));
      const x = Math.round(Math.cos(a) * d), y = Math.round(Math.sin(a) * d * 0.8) + hop;
      const c = f <= 2 ? C.WH : f <= 3 ? C.LT : C.MD;
      p.px(x, y + 1, C.OUT);
      p.px(x, y, c);
      if (f <= 2 && i % 2 === 0) { p.px(x + 1, y, C.LT); p.px(x + 1, y + 1, C.OUT); }
    }
  }
}
