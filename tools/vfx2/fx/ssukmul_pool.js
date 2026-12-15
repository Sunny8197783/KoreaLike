// 쑥물 웅덩이(M7 재제작): 끼얹은 쑥물이 판정 원 크기 그대로 고인다. 반경 o.r = 실제 판정 반경(크기 사다리), 지속 루프.
// 읽는 법: 어두운 쑥빛 물 + 판정 끝에 밝은 청록 물가(1px) → 물가를 따라 도는 반짝임 두 개 → 가운데서 물가까지 퍼지는 물결 두 겹(범위 맥동)
// → 떠 있는 쑥잎 · 물가 거품 · 올라와 터지는 거품. 6색: 쑥 먹물 · 청록 어둠 · 쑥잎 · 청록 · 물빛 · 한지 거품.
import { hex, clamp, TAU, tileNoise, cycle, rand } from "../../vendor/pixelfx/src/core/index.js";

// o.tone: "ssuk"(쑥물, 기본) · "clear"(삼물씻김 맑은물) · "hyang"(삼물씻김 향물). 셋 다 같은 물 그림(물가 = 판정 끝, 물결 맥동, 거품),
// 색과 바탕만 다르다 — 삼물 세 웅덩이가 나란히 떨어져도 색으로 갈린다.
const TONES = {
  ssuk: {
    BODY: hex("#262b20"),   // gr0 쑥 우린 물(어두운 바탕)
    DEEP: hex("#1d5a58"),   // cr1 물결·물가 안쪽 그늘
    LEAF: hex("#727f5f"),   // gr3 쑥잎
    RIM: hex("#55b8aa"),    // cr3 물가
    GLINT: hex("#9fe0d4"),  // cr4 반짝임
    FOAM: hex("#e9dcc0"),   // hj4 거품(백 무구 강조)
  },
  // 맑은물: 바탕을 비운다(바닥이 그대로 비친다 = 맑다). 한지 흰 물가 2px + 물결·물비늘만. 잎 대신 떠 있는 꽃잎(연한 한지).
  clear: {
    BODY: 0,
    DEEP: hex("#b29d76"),   // hj2 물결·물비늘·물가 안쪽
    LEAF: hex("#d2c19c"),   // hj3 꽃잎
    RIM: hex("#e9dcc0"),    // hj4 물가
    GLINT: hex("#f2ece0"),  // bk 반짝임(흰 무구 예약 백)
    FOAM: hex("#f2ece0"),
    VEIN: hex("#857154"),   // hj1 꽃잎 결
  },
  // 향물: 향을 우린 어두운 금빛 물 + 금 물가. 잎 대신 떠 있는 향 재(어두운 한지).
  hyang: {
    BODY: hex("#6a4a12"),   // hw0 향 우린 물
    DEEP: hex("#a97c1b"),   // hw1 물결·물가 안쪽
    LEAF: hex("#5a4a37"),   // hj0 향 재
    RIM: hex("#e8b931"),    // hw2 물가
    GLINT: hex("#fff1b8"),  // hw4 반짝임
    FOAM: hex("#f5d66b"),   // hw3 거품
  },
};
let C = TONES.ssuk;
const FPS = 10, N = 16, D = N / FPS;

export const meta = {
  name: "Ssukmul pool (M7)",
  desc: "Mugwort water pooled at the true hit radius: dark herb water, a bright teal lip exactly on the hit edge with two glints running round it, ripples pulsing from the centre out to the edge, floating mugwort leaves, foam on the lip and bubbles that rise and pop.",
  tags: ["nk2", "zone", "weapon_white", "water", "loop"], size: [128, 128], origin: [64, 64], duration: D, loop: true, fps: FPS, bg: "dark",
  options: { r: 61, seed: 7, tone: "ssuk" },
};

export function frame(o) {
  const R = Math.round(o.r) + 3;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

// 쑥잎 한 장: 각도 th 로 누운 갈래 잎(톱니 가장자리) + 잎자루 + 가운데 잎맥 + 젖은 끝 반짝임
export function leaf(p, x, y, th, L, c) {
  const ca = Math.cos(th), sa = Math.sin(th), W = L * 0.3;
  const hw = (u) => (u < 0 || u > L ? -1 : W * Math.pow(Math.sin((Math.PI * u) / L), 0.7) * (L >= 9 && Math.floor(u / 2.2) % 2 ? 0.6 : 1));
  const R = L + 2;
  p.shade(x - R, y - R, x + R, y + R, (px, py) => {
    const dx = px - x, dy = py - y, u = dx * ca + dy * sa + L * 0.45, v = -dx * sa + dy * ca;
    if (u < -2 || u > L) return 0;
    if (u < 0) return Math.abs(v) < 0.5 ? c.LEAF : 0;       // 잎자루
    const h = hw(u);
    if (Math.abs(v) > h + 0.2) return 0;
    if (u > L - 2 && v < 0) return c.GLINT;
    if (Math.abs(v) < 0.5 && u < L * 0.75) return c.VEIN;
    return c.LEAF;
  });
}

export function draw(p, t, o) {
  C = TONES[o.tone] || TONES.ssuk;
  const r = o.r, seed = o.seed, ph = (t / D) % 1;
  const K = Math.max(6, Math.round((TAU * r) / 14));   // 물가 출렁임 마디 수(둘레 14px 마다)
  const edge = (a) => r - 0.7 + 0.8 * tileNoise(((a + Math.PI) / TAU) * K, ph * 2, K, 2, seed);
  // 물가를 도는 반짝임 두 개(한 루프에 1/2 바퀴씩 — 서로 마주 본다)
  const g0 = -Math.PI * 0.75 + ph * Math.PI, glen = clamp(13 / r, 0.1, 0.26);
  const angDist = (a, b) => Math.abs(((a - b + Math.PI * 3) % TAU) - Math.PI);
  // 물결 두 겹: 가운데서 물가까지(범위 맥동)
  const rip = [0, 0.5].map((k) => ((ph + k) % 1));
  // 물가 거품 덩어리(고정 각도, 숨 쉬듯 1px 드나듦)
  const NF = Math.max(5, Math.round(r / 7));
  const foam = [];
  for (let i = 0; i < NF; i++) foam.push({ a: rand(seed, i, 41) * TAU, w: (2 + rand(seed, i, 42) * 4) / r, ph: rand(seed, i, 43) });
  const R = Math.round(r) + 2;
  p.shade(-R, -R, R, R, (x, y) => {
    const d = Math.hypot(x, y), a = Math.atan2(y, x), e = edge(a);
    if (d > e) return 0;
    const s = e - d;
    if (s < 1) {
      if (angDist(a, g0) < glen || angDist(a, g0 + Math.PI) < glen) return C.GLINT;
      return C.RIM;
    }
    // 물가 안쪽 1px: 그늘(거품 자리면 한지)
    if (s < 2) {
      for (const f of foam) if (angDist(a, f.a) < f.w * (0.7 + 0.3 * Math.sin(TAU * (ph + f.ph)))) return C.FOAM;
      if (angDist(a, g0) < glen * 1.6 || angDist(a, g0 + Math.PI) < glen * 1.6) return C.RIM;
      return C.DEEP;
    }
    if (s < 3) {
      for (const f of foam) if (angDist(a, f.a) < f.w * 0.35 && Math.sin(TAU * (ph + f.ph)) > 0) return C.FOAM;
    }
    // 물결: 위 왼쪽은 밝게 빛을 받고 나머지는 어두운 골
    const inner = e - 3;
    for (const u of rip) {
      const rr = 3 + u * inner;
      if (Math.abs(d - rr) < 0.55) {
        // 물결은 끊긴 호: 둘레 잡음으로 60% 만 남기고, 물가 닿을 즈음엔 더 잘게 끊어지며 잦아든다
        const gap = tileNoise(((a + Math.PI) / TAU) * Math.max(4, Math.round(rr / 5)), u * 3 + 7, Math.max(4, Math.round(rr / 5)), 0, seed + 3);
        if (gap < (u > 0.85 ? 0.25 : -0.2)) break;
        const lit = Math.cos(a + Math.PI * 0.75) > 0.5;                  // 위 왼쪽 호는 빛을 받는다
        return lit && u < 0.85 ? C.RIM : C.DEEP;
      }
    }
    // 물 겉면 결: 가로 1px 물비늘(줄마다 간격·길이가 다르고 좌우로 1px 살랑임)
    const yi = Math.floor(y + 0.5 + R), j = Math.floor(yi / 4);
    if (yi % 4 === Math.floor(rand(seed, j, 71) * 4)) {
      const S = 12 + Math.floor(rand(seed, j, 72) * 22), off = rand(seed, j, 73) * S;
      const sway = Math.round(Math.sin(TAU * (ph + rand(seed, j, 74))) * 1.2);
      const xx = x + R + off + sway, k = Math.floor(xx / S), q = xx - k * S;
      if (rand(seed, j, k, 75) > 0.4 && q < 2 + Math.floor(rand(seed, j, k, 76) ** 1.5 * 7)) return Math.cos(a + Math.PI * 0.75) > 0.6 && d > r * 0.45 && rand(seed, j, k, 77) < 0.4 ? C.RIM : C.DEEP;
    }
    return C.BODY;
  });
  // 쑥잎: 물 위에 떠서 1px 까딱임
  const NL = clamp(Math.round(r / 17), 3, 7);
  for (let i = 0; i < NL; i++) {
    const a = i * 2.39996 + rand(seed, 61) * TAU, rad = Math.sqrt((i + 0.6) / NL) * 0.72 * r;   // 해바라기 배치: 잎이 겹치지 않는다
    const x = Math.round(Math.cos(a) * rad), y = Math.round(Math.sin(a) * rad);
    const bob = Math.round(Math.sin(TAU * (ph + rand(seed, i, 63))) * 0.6);
    leaf(p, x, y + bob, Math.floor(rand(seed, i, 64) * 8) * (Math.PI / 4), Math.round(clamp(r / 8, 7, 12)) - (i % 3 === 2 ? 2 : 0), { LEAF: C.LEAF, VEIN: C.VEIN || C.BODY, GLINT: C.GLINT });
  }
  // 물가 반짝임 머리: 작은 십자 빛
  for (const ga of [g0, g0 + Math.PI]) {
    const x = Math.round(Math.cos(ga) * (r - 1)), y = Math.round(Math.sin(ga) * (r - 1));
    const k = Math.sin(TAU * ph * 2);
    p.px(x, y, C.FOAM);
    if (k > -0.3) { p.px(x - 1, y, C.GLINT); p.px(x + 1, y, C.GLINT); p.px(x, y - 1, C.GLINT); p.px(x, y + 1, C.GLINT); }
    if (k > 0.5) { p.px(x - 2, y, C.GLINT); p.px(x + 2, y, C.GLINT); p.px(x, y - 2, C.GLINT); p.px(x, y + 2, C.GLINT); }
  }
  // 올라와 터지는 거품: 동그라미 → 네 점으로 터짐 → 작은 물결
  const NB = Math.max(3, Math.round(r / 12));
  cycle(t, D, NB, seed + 9, 0.7, (age, life, g) => {
    const a = g.next() * TAU, rad = Math.sqrt(g.next()) * (r - 8);
    const x = Math.round(Math.cos(a) * rad), y = Math.round(Math.sin(a) * rad);
    if (age < 0.4) {
      p.px(x, y - 1, C.FOAM); p.px(x - 1, y, C.FOAM); p.px(x + 1, y, C.RIM); p.px(x, y + 1, C.DEEP);
    } else if (age < 0.5) {
      p.px(x - 1, y - 1, C.FOAM); p.px(x + 1, y - 1, C.FOAM); p.px(x - 1, y + 1, C.RIM); p.px(x + 1, y + 1, C.RIM);
    } else {
      p.px(x - 2, y, C.DEEP); p.px(x + 2, y, C.DEEP); p.px(x, y - 2, C.DEEP); p.px(x, y + 2, C.DEEP);
    }
  });
}
