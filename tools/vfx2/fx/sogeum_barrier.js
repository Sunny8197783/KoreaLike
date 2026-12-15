// 소금 결계 지속 루프(M7): 판정 원(o.r = 실제 결계 반경, 크기 사다리) 둘레에 굵은 소금 결정 울타리가 서 있다.
// 결계가 살아 있는 내내 이 시트를 루프로 그린다 → 울타리 = 판정 경계(그 안으로 귀신이 못 들어온다).
//  · 흩은 소금 1px 줄 + 바깥 먹 받침 = 판정 끝.
//  · 결정 말뚝(각기둥)과 알갱이(정육면체)가 번갈아 둘레에 선다. 레벨이 올라 반경이 커지면 결정 수가 늘어난다.
//  · 빛 물결: 반짝임이 둘레를 시계 방향으로 한 바퀴 돌며 결정을 차례로 하얗게 비추고 머리의 말뚝이 1px 솟는다(반경이 크면 두 물결).
//  · 반짝임: 결정 밝은 면에 제 박자로 × 반짝이 잠깐 핀다(꼭대기 십자는 묘비로 읽혀 쓰지 않는다).
//  · 알갱이 튐: 울타리 바깥으로 소금 알이 톡 튀어 나갔다 사라진다(밀어내기).
import { clamp, rand, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, A0, pad, crystals, drawCrystal, glintOf, tipOf, xglint, star, saltLine } from "./sogeum_common.js";

const FPS = 10, N = 12, DUR = N / FPS;

export const meta = {
  name: "Sogeum barrier loop (M7)",
  desc: "A fence of coarse salt crystals standing on the true barrier circle for the barrier's whole life: a salt line with a dark underlay, prism posts and cube grains, a gold glint that runs around the fence, twinkles and grains popping outward.",
  tags: ["nk2", "weapon_white", "barrier", "zone", "loop"], size: [180, 180], origin: [90, 90], duration: DUR, loop: true, fps: FPS, bg: "dark",
  options: { r: 79, seed: 11 },
};

export function frame(o) {
  const R = Math.round(o.r) + pad(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const angDist = (a, b) => {
  let d = (a - b) % TAU;
  if (d < -Math.PI) d += TAU;
  if (d > Math.PI) d -= TAU;
  return d;
};

export function draw(p, t, o) {
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6) % N;
  const u = f / N;
  const waves = r >= 100 ? 2 : 1;
  // 빛 물결 머리 각(시계 방향). 꼬리는 뒤로 0.5rad
  const heads = [];
  for (let w = 0; w < waves; w++) heads.push(A0 + TAU * (u + w / waves));
  const litAt = (a) => {
    let best = 0;
    for (const h of heads) {
      const d = angDist(h, a);                // + 면 머리 뒤
      if (d >= -0.05 && d < 0.14) best = Math.max(best, 2);
      else if (d >= 0.14 && d < 0.85) best = Math.max(best, 1);
    }
    return best;
  };

  saltLine(p, r, seed, litAt);

  const list = crystals(r, seed);
  for (const cr of list) {
    const L = litAt(cr.a);
    // 빛 물결 머리의 말뚝은 1px 솟는다(물결이 눈에 보이게 도는 움직임)
    drawCrystal(p, cr, L, L === 2 && cr.kind === "prism" ? (cr.h + 1) / cr.h : 1);
  }

  // 반짝임: 결정마다 제 박자(12f 중 2f), 빛 물결 머리에서는 반드시
  for (const cr of list) {
    const [gx, gy] = glintOf(cr);
    const L = litAt(cr.a);
    if (L === 2) {
      const [tx, ty] = tipOf(cr);
      star(p, tx + 2, ty - 2, cr.kind === "prism" && r >= 40 ? 2 : 1, C.WH, C.LT, C.GL);
      continue;
    }
    const ph = Math.floor(rand(seed, cr.i, 41) * N);
    const on = (f - ph + N) % N;
    if (rand(seed, cr.i, 42) < 0.35 && on < 2) {
      const [tx, ty] = tipOf(cr);
      if (on === 0) star(p, tx + 2, ty - 1, 1, C.WH, C.LT, C.GL);
      else p.px(gx, gy, C.GL);
    }
  }

  // 알갱이 튐: 울타리 바깥으로 튀어 나가는 소금 알(주기 N, 각자 위상)
  const NG = Math.round(clamp(r / 9, 4, 18));
  for (let i = 0; i < NG; i++) {
    const ph = Math.floor(rand(seed, i, 51) * N);
    const q = (f - ph + N) % N;
    if (q > 3) continue;
    const a = A0 + TAU * ((i + rand(seed, i, 52) * 0.6) / NG);
    const d = r + 2 + q * 2;
    const hop = [0, -2, -2, -1][q];
    const x = Math.round(Math.cos(a) * d), y = Math.round(Math.sin(a) * d) + hop;
    const c = q === 0 ? C.WH : q < 3 ? C.LT : C.MD;
    p.px(x, y, c);
    if (q < 2) p.px(x, y + 1, C.OUT);
  }
}
