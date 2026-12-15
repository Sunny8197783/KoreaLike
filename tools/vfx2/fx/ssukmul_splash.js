// 쑥물 끼얹음(M7 재제작): 바가지 물이 땅에 철썩 — 착지 순간 판정 원 전체가 물빛으로 번쩍하고, 물살 고리가 가운데서 판정 끝까지
// 밀려가 물가에 부딪혀 하얗게 부서진다. 물방울은 판정 끝 언저리까지 튀어 떨어지며 작은 물자국을 남기고, 쑥잎 몇 장이 흩어진다.
// 반경 o.r = 실제 판정 반경(크기 사다리). 웅덩이 루프(vfx_ssukmul_pool) 위에 한 번 겹쳐 그린다.
// 6색: 청록 어둠 · 청록 중간 · 청록 · 물빛 · 한지 거품 · 쑥잎.
import { hex, clamp, TAU, ease, lerp, rand, tileNoise } from "../../vendor/pixelfx/src/core/index.js";
import { leaf } from "./ssukmul_pool.js";

const C = {
  DEEP: hex("#1d5a58"),   // cr1
  MID: hex("#2f8c86"),    // cr2
  RIM: hex("#55b8aa"),    // cr3
  GLINT: hex("#9fe0d4"),  // cr4
  FOAM: hex("#e9dcc0"),   // hj4
  LEAF: hex("#727f5f"),   // gr3
};
const FPS = 20, N = 13, D = N / FPS;
const WAVE0 = 0.26;      // 물살 고리가 판정 끝에 닿는 시각(r=61 기준, 큰 웅덩이는 조금 늦게)

export const meta = {
  name: "Ssukmul splash (M7)",
  desc: "Mugwort water slapping the ground: a flash of the whole hit circle, a surge ring racing from the centre to the true edge and breaking white there, droplets arcing out to the edge and leaving splat marks, mugwort leaves flung aside.",
  tags: ["nk2", "zone", "weapon_white", "water", "impact", "one-shot"], size: [140, 140], origin: [70, 70], duration: D, loop: false, fps: FPS, bg: "dark",
  options: { r: 61, seed: 5 },
};

export function frame(o) {
  const R = Math.round(o.r) + 8;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  if (t >= D - 1e-6) return;
  const r = o.r, seed = o.seed, f = Math.floor(t * FPS + 1e-6);
  const WAVE = clamp(WAVE0 * Math.sqrt(r / 61), 0.22, 0.34);
  // ① 0~1f: 판정 원 전체를 물빛 2px 로 번쩍(어디까지 젖는지), 2~3f: 점선으로 잦아듦
  if (f <= 3) {
    p.ring(0, 0, r - 0.5, f <= 1 ? 2 : 1, f === 0 ? C.FOAM : C.GLINT, (v, ang) => {
      if (f <= 1) return 1;
      const k = Math.floor(((ang + Math.PI) / TAU) * r * 0.8);
      return k % (f === 2 ? 3 : 2) === 0 ? 1 : 0;
    });
  }
  // ② 가운데 철썩: 첫 프레임 흰 물덩이 + 사방으로 뻗는 물줄기(영웅 프레임) → 왕관처럼 벌어지는 물 테
  const B = clamp(r * 0.2, 7, 18);
  const NJ = 12;
  if (f <= 2) {
    for (let i = 0; i < NJ; i++) {
      const a = (i / NJ) * TAU + (rand(seed, i, 3) - 0.5) * 0.35;
      const L = (f === 0 ? 0.5 : f === 1 ? 0.62 : 0.7) * r * lerp(0.65, 1, rand(seed, i, 4));
      const r0 = f === 0 ? B * 0.6 : B + f * 3;
      const x0 = Math.cos(a) * r0, y0 = Math.sin(a) * r0, x1 = Math.cos(a) * L, y1 = Math.sin(a) * L;
      if (f < 2) p.beam(x0, y0, x1, y1, f === 0 ? 1.6 : 1.1, (u) => (u > 0.75 ? C.FOAM : u > 0.3 ? C.GLINT : C.RIM));
      else { p.px(x1, y1, C.GLINT); p.px(x1 - Math.cos(a), y1 - Math.sin(a), C.RIM); }
    }
  }
  if (f === 0) {
    p.shade(-B - 2, -B - 2, B + 2, B + 2, (x, y) => {
      const d = Math.hypot(x, y), a = Math.atan2(y, x), e = B * (1 + 0.18 * Math.sin(a * 5 + seed));
      return d < e - 1.5 ? C.FOAM : d < e ? C.GLINT : 0;
    });
  } else if (f <= 4) {
    const rr = B + f * 3;
    p.ring(0, 0, rr, f <= 2 ? 2 : 1, f <= 2 ? C.GLINT : C.RIM);
    p.ring(0, 0, rr - (f <= 2 ? 2 : 1), 1, C.MID);
  }
  // ③ 물살 고리: 가운데서 판정 끝까지(앞가장자리 거품 → 물빛 → 청록 꼬리), 끝에 닿으면 하얗게 부서지며 걷힘
  const u = ease.outCubic(clamp(t / WAVE));
  if (t > 0.02 && t < WAVE + 0.2) {
    const rr = lerp(6, r - 1, u), fade = clamp((t - WAVE) / 0.2);
    const W = clamp(r * 0.09, 3, 8) * (1 - 0.5 * fade);
    const K = Math.max(8, Math.round(rr / 4));
    p.shade(-rr - 2, -rr - 2, rr + 2, rr + 2, (x, y) => {
      const d = Math.hypot(x, y), a = Math.atan2(y, x);
      const wob = 0.8 * tileNoise(((a + Math.PI) / TAU) * K, 0.5, K, 0, seed);
      const s = rr + wob - d;                 // 0 = 앞가장자리
      if (s < 0 || s > W) return 0;
      if (fade > 0) {                         // 부서지는 단계: 마디가 끊긴다
        const sg = Math.floor(((a + Math.PI) * rr) / 3);
        if (rand(seed, sg, 17) < fade * 1.1) return 0;
      }
      if (s < 1) return fade > 0.2 ? C.GLINT : C.FOAM;
      if (s < 2) return C.GLINT;
      if (s < W * 0.6) return C.RIM;
      return Math.floor(s) % 2 === 0 ? C.MID : 0;          // 꼬리는 1px 띄운 물결 줄
    });
  }
  // ④ 물가에 부딪힌 거품 볏: 고리가 닿은 뒤 테 둘레에 흰 거품 덩어리가 솟았다 가라앉음
  if (t >= WAVE - 0.03 && t < D) {
    const k = clamp((t - WAVE + 0.03) / (D - WAVE));
    const NC = Math.max(8, Math.round(r / 4));
    for (let i = 0; i < NC; i++) {
      if (rand(seed, i, 21) < k * 1.1) continue;    // 하나씩 꺼진다
      const a = ((i + rand(seed, i, 22) * 0.6) / NC) * TAU, h = Math.round((1 - k) * (1 + rand(seed, i, 23) * 2));
      const x = Math.cos(a) * (r - 1), y = Math.sin(a) * (r - 1);
      p.px(x, y, C.FOAM);
      for (let j = 1; j <= h; j++) p.px(x + Math.cos(a) * j, y + Math.sin(a) * j, j === h ? C.GLINT : C.FOAM);
    }
  }
  // ⑤ 물방울: 가운데서 판정 끝 언저리(0.55~1.0 r)까지 포물선으로 튀어 떨어지고 물자국
  const ND = Math.round(clamp(r / 4, 12, 30));
  for (let i = 0; i < ND; i++) {
    const a = ((i + rand(seed, i, 31) * 0.8) / ND) * TAU, dist = lerp(0.6, 1.0, Math.sqrt(rand(seed, i, 32))) * r;
    const T0 = 0.02 + rand(seed, i, 33) * 0.06, T = lerp(0.2, 0.34, rand(seed, i, 34)) * Math.sqrt(r / 61);
    const q = (t - T0) / T;
    if (q < 0) continue;
    const ex = Math.round(Math.cos(a) * dist), ey = Math.round(Math.sin(a) * dist);
    const H = lerp(8, 18, rand(seed, i, 35)) * Math.sqrt(r / 61);
    const at = (qq) => [ex * ease.outQuad(qq), ey * ease.outQuad(qq) - 4 * H * qq * (1 - qq)];
    if (q < 1) {
      const [x, y] = at(q), [px0, py0] = at(Math.max(0, q - 0.12));
      p.line(px0, py0, x, y, C.RIM);
      const big = rand(seed, i, 36) < 0.5;
      p.px(x, y, q < 0.6 ? C.FOAM : C.GLINT);
      if (big) { p.px(x + 1, y, C.GLINT); p.px(x, y + 1, C.RIM); p.px(x + 1, y + 1, C.MID); }
    } else {
      const age = t - T0 - T;
      if (age < 0.06) { p.px(ex - 1, ey, C.GLINT); p.px(ex + 1, ey, C.GLINT); p.px(ex, ey, C.FOAM); p.px(ex - 2, ey + 1, C.RIM); p.px(ex + 2, ey + 1, C.RIM); }
      else if (age < 0.16) { p.px(ex - 1, ey, C.RIM); p.px(ex + 1, ey, C.RIM); p.px(ex, ey, C.GLINT); }
    }
  }
  // ⑥ 쑥잎: 가운데서 튀어 나가 살짝 미끄러져 멈춤
  for (let i = 0; i < 3; i++) {
    const a = rand(seed, i, 51) * TAU, dist = lerp(0.3, 0.6, rand(seed, i, 52)) * r;
    const q = ease.outCubic(clamp((t - 0.02) / 0.3));
    const x = Math.round(Math.cos(a) * dist * q), y = Math.round(Math.sin(a) * dist * q - 6 * Math.sin(Math.PI * clamp(q * 1.4)));
    if (t < 0.03) continue;
    if (t > D - 0.12) { p.ring(x, y, 3, 1, C.DEEP); continue; }   // 물에 가라앉으며 작은 물결
    leaf(p, x, y, Math.floor(rand(seed, i, 53) * 8 + q * 7) * (Math.PI / 4), Math.round(clamp(r / 8, 7, 12)), { LEAF: C.LEAF, VEIN: C.DEEP, GLINT: C.GLINT });
  }
}
