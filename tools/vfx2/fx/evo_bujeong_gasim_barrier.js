// 부정가심 결계 지속 루프(M7, 제안 feel.fx_zone = vfx_bujeong_gasim_barrier): 무당을 따라다니는 상시 결계(o.r = 실제 결계 반경, 크기 사다리).
// 바탕 소금 결계(sogeum_barrier)와 같은 판정 원 둘레 결정 울타리 — 진화라서 말뚝이 더 크고(큰 말뚝은 금 꼭대기),
// 말뚝 사이에 금줄(꼰 금빛 새끼)이 처져 걸리고 한지 오리·숯이 매달려 살랑인다. 금줄 = '부정이 못 넘어오는 줄'.
//  · 흩은 소금 1px 줄 + 바깥 먹 받침 = 판정 끝(그 안이 모두 피해·밀어내기 범위).
//  · 빛 물결 두 개(반경 크면 세 개)가 시계 방향으로 돌며 결정·금줄을 차례로 하얗게 → 금빛으로 달군다.
//  · 한지 오리가 박자에 맞춰 흔들리고, 줄에서 소금 가루가 안쪽으로 흩날리며 내려앉는다. 울타리 밖으로 소금 알이 튄다(밀어내기).
import { clamp, rand, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, A0, PAD, angDist, drawFence, tipOf, star, xstar, saltLine } from "./evo_bujeong_gasim_lib.js";

const FPS = 10, N = 12, DUR = N / FPS;

export const meta = {
  name: "Bujeong-gasim barrier loop (M7 evolution)",
  desc: "The evolved salt barrier: a taller salt-crystal fence on the true radius with gold-tipped great posts, a twisted gold sacred rope (geumjul) sagging between the posts with folded hanji strips and charcoal, light waves running around, strips swaying and salt dust drifting inward.",
  tags: ["nk2", "weapon_white", "evolution", "barrier", "zone", "loop"], size: [280, 280], origin: [140, 140], duration: DUR, loop: true, fps: FPS, bg: "dark",
  options: { r: 115, seed: 23 },
};

export function frame(o) {
  const R = Math.round(o.r) + PAD;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6) % N;
  const u = f / N;
  const waves = r >= 150 ? 3 : 2;
  const heads = [];
  for (let w = 0; w < waves; w++) heads.push(A0 + TAU * (u + w / waves));
  const litAt = (a) => {
    let best = 0;
    for (const h of heads) {
      const d = angDist(h, a);
      if (d >= -0.04 && d < 0.12) best = Math.max(best, 2);
      else if (d >= 0.12 && d < 0.6) best = Math.max(best, 1);
    }
    return best;
  };

  saltLine(p, r, seed, litAt);

  // 오리 흔들림: 4f 주기, 마디마다 위상
  const sway = (i) => [0, 1, 0, -1][(f + Math.floor(rand(seed, i, 71) * 4)) % 4];
  const { list } = drawFence(p, r, seed, { lit: litAt, sway });

  // 반짝임: 빛 물결 머리의 말뚝 꼭대기 십자, 그 밖은 제 박자 ×
  for (const cr of list) {
    if (cr.kind !== "prism") continue;
    const [tx, ty] = tipOf(cr);
    const d = Math.min(...heads.map((h) => Math.abs(angDist(h, cr.a))));
    if (d < 0.08) { star(p, tx + 2, ty - 2, cr.great ? 3 : 2, C.WH, C.LT, C.GL); continue; }
    const ph = Math.floor(rand(seed, cr.i, 41) * N);
    const on = (f - ph + N) % N;
    if (cr.great && on < 2) xstar(p, tx + 2, ty - 1, on === 0 ? 1 : 0, C.GL, C.WH);
    else if (rand(seed, cr.i, 42) < 0.25 && on === 0) star(p, tx + 2, ty - 1, 1, C.WH, C.LT, C.GL);
  }

  // 소금 가루: 금줄에서 안쪽으로 흩날려 내려앉음(3f 수명, 1px/f 아래로)
  const NS = Math.round(clamp(r / 8, 10, 28));
  for (let i = 0; i < NS; i++) {
    const ph = Math.floor(rand(seed, i, 61) * N);
    const q = (f - ph + N) % N;
    if (q > 3) continue;
    const a = A0 + TAU * ((i + rand(seed, i, 62)) / NS);
    const d = r - 8 - rand(seed, i, 63) * 6 - q * 1.5;
    const x = Math.round(Math.cos(a) * d) + (q === 2 ? 1 : 0), y = Math.round(Math.sin(a) * d) - 6 + q * 2;
    p.px(x, y, q === 0 ? C.GL : q < 3 ? C.WH : C.LT);
  }

  // 밀어내기: 울타리 바깥으로 소금 알이 튐
  const NG = Math.round(clamp(r / 8, 8, 26));
  for (let i = 0; i < NG; i++) {
    const ph = Math.floor(rand(seed, i, 51) * N);
    const q = (f - ph + N) % N;
    if (q > 3) continue;
    const a = A0 + TAU * ((i + rand(seed, i, 52) * 0.6) / NG);
    const d = r + 2 + q * 2;
    const hop = [0, -2, -2, -1][q];
    const x = Math.round(Math.cos(a) * d), y = Math.round(Math.sin(a) * d) + hop;
    p.px(x, y, q === 0 ? C.GL : q < 3 ? C.WH : C.LT);
    if (q < 2) p.px(x, y + 1, C.OUT);
  }
}
