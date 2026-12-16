// 삼물씻김 웅덩이(진화, M7): 맑은물 · 쑥물 · 향물 세 웅덩이 중 하나(o.tone). 반경 o.r = 실제 판정 반경(크기 사다리), 지속 루프.
// 쑥물 웅덩이(무구)의 뼈대 + 한 겹 더: 2px 물가(판정 끝) · 세 갈래 씻김 물살이 가운데를 한 루프에 1/3 바퀴 돈다
// · 가운데 솟는 물(뜨거운 심) · 물가를 도는 반짝 셋 · 물결 두 겹(범위 맥동) · 물마다 뜬 것(맑은물 꽃잎 · 쑥물 쑥잎 · 향물 연기와 재).
import { clamp, TAU, cycle } from "../../vendor/pixelfx/src/core/index.js";
import { POOL, angDist, leaf, petal5, flower, wisp, swirlAt, fountain, sparkle, tileNoise, rand } from "./evo_sammul_ssitgim_lib.js";

const FPS = 10, N = 16, D = N / FPS;

export const meta = {
  name: "Sammul pool (evo, M7)",
  desc: "One of the three washing waters pooled at the true hit radius: a 2px lip on the hit edge, a three-armed washing current turning in the middle, a small fountain at the hot core, three glints running round the lip, ripples pulsing to the edge, and the water's own floating things (petals, mugwort leaves, incense smoke).",
  tags: ["nk2", "zone", "weapon_white", "water", "loop", "evolution"], size: [172, 172], origin: [86, 86], duration: D, loop: true, fps: FPS, bg: "dark",
  options: { r: 83, seed: 11, tone: "ssuk" },
};

export function frame(o) {
  const R = Math.round(o.r) + 3;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  const tone = POOL[o.tone] ? o.tone : "ssuk", C = POOL[tone];
  const r = o.r, seed = o.seed + (tone === "malgeun" ? 100 : tone === "hyang" ? 200 : 0), ph = (t / D) % 1;
  const clear = tone === "malgeun";
  const K = Math.max(6, Math.round((TAU * r) / 14));
  const edge = (a) => r - 0.7 + 0.8 * tileNoise(((a + Math.PI) / TAU) * K, ph * 2, K, 2, seed);
  // 물가를 도는 반짝 셋(한 루프에 1/3 바퀴 — 세 갈래 물살과 같은 쪽으로)
  const g0 = -Math.PI * 0.75 + (ph * TAU) / 3, glen = clamp(15 / r, 0.08, 0.22);
  const gl = [0, 1, 2].map((k) => g0 + (k * TAU) / 3);
  const nearG = (a, m) => gl.some((g) => angDist(a, g) < glen * m);
  const rip = [0, 0.5].map((k) => (ph + k) % 1);
  const NF = Math.max(6, Math.round(r / 6));
  const foam = [];
  for (let i = 0; i < NF; i++) foam.push({ a: rand(seed, i, 41) * TAU, w: (2 + rand(seed, i, 42) * 4) / r, ph: rand(seed, i, 43) });
  const rot = (ph * TAU) / 3 + rand(seed, 5) * TAU;
  const R = Math.round(r) + 2;
  p.shade(-R, -R, R, R, (x, y) => {
    const d = Math.hypot(x, y), a = Math.atan2(y, x), e = edge(a);
    if (d > e) return 0;
    const s = e - d, lit = Math.cos(a + Math.PI * 0.75);
    // ① 물가 2px(판정 끝): 바깥 줄은 빛 받는 위 왼쪽이 반짝, 안 줄은 물가색
    if (s < 1) return nearG(a, 1) || lit > 0.55 ? C.GLINT : C.RIM;
    if (s < 2) return nearG(a, 1.4) ? C.GLINT : C.RIM;
    // ② 물가 안 그늘 1px(거품 자리면 거품)
    if (s < 3) {
      for (const f of foam) if (angDist(a, f.a) < f.w * (0.7 + 0.3 * Math.sin(TAU * (ph + f.ph)))) return C.FOAM;
      return C.DEEP;
    }
    if (s < 4) {
      for (const f of foam) if (angDist(a, f.a) < f.w * 0.35 && Math.sin(TAU * (ph + f.ph)) > 0) return C.FOAM;
      if (!clear && lit < -0.2) return C.DEEP;        // 아래 오른쪽 물가는 그늘 2px
    }
    // ③ 세 갈래 씻김 물살(한 루프 1/3 바퀴 — 3겹 대칭이라 이음매 없음)
    const sw = swirlAt(d, a, r, rot);
    if (sw) return sw === "DEEP" ? (clear ? C.SHEEN : C.DEEP) : C[sw];
    // ③' 물결 두 겹: 가운데서 물가까지(끊긴 호), 위 왼쪽은 빛
    const inner = e - 4;
    for (const u of rip) {
      const rr = 6 + u * (inner - 6);
      if (Math.abs(d - rr) < 0.55) {
        const kk = Math.max(4, Math.round(rr / 5));
        const gap = tileNoise(((a + Math.PI) / TAU) * kk, u * 3 + 7, kk, 0, seed + 3);
        if (gap < (u > 0.85 ? 0.25 : -0.2)) break;
        return lit > 0.5 && u < 0.85 ? C.RIM : clear ? C.SHEEN : C.DEEP;
      }
    }
    // ④ 물 겉면 결: 가로 물비늘(줄마다 간격·길이가 다르고 좌우로 살랑임)
    const yi = Math.floor(y + 0.5 + R), j = Math.floor(yi / 4);
    if (yi % 4 === Math.floor(rand(seed, j, 71) * 4)) {
      const S = 12 + Math.floor(rand(seed, j, 72) * 22), off = rand(seed, j, 73) * S;
      const sway = Math.round(Math.sin(TAU * (ph + rand(seed, j, 74))) * 1.2);
      const xx = x + R + off + sway, k = Math.floor(xx / S), q = xx - k * S;
      if (rand(seed, j, k, 75) > (clear ? 0.66 : 0.55) && q < 2 + Math.floor(rand(seed, j, k, 76) ** 1.5 * 7)) {
        if (clear) return lit > 0.5 && d > r * 0.4 && rand(seed, j, k, 77) < 0.35 ? C.RIM : C.SHEEN;
        return lit > 0.6 && d > r * 0.45 && rand(seed, j, k, 77) < 0.4 ? C.RIM : C.SHEEN;
      }
    }
    return C.BODY;
  });
  // ⑥ 뜬 것: 물마다 다르다(해바라기 배치, 가운데 솟는 물과 겹치지 않게 0.3r 바깥)
  const NL = clamp(Math.round(r / 14), 4, 9);
  for (let i = 0; i < NL; i++) {
    const a = i * 2.39996 + rand(seed, 61) * TAU, rad = (0.3 + 0.55 * Math.sqrt((i + 0.5) / NL)) * r;
    const x = Math.round(Math.cos(a) * rad), y = Math.round(Math.sin(a) * rad);
    const bob = Math.round(Math.sin(TAU * (ph + rand(seed, i, 63))) * 0.6);
    const th = Math.floor(rand(seed, i, 64) * 8) * (Math.PI / 4);
    if (tone === "ssuk") {
      leaf(p, x, y + bob, th, Math.round(clamp(r / 8, 8, 13)) - (i % 3 === 2 ? 2 : 0), { LEAF: C.MOTIF, VEIN: C.VEIN, GLINT: C.GLINT });
    } else if (tone === "malgeun") {
      // 맑은물: 띄운 지화(흰 종이꽃) 한 송이씩 걸러 꽃잎 한 장
      if (i % 2 === 0) flower(p, x, y + bob, i % 4 === 2, { MOTIF: C.RIM, GLINT: C.GLINT, VEIN: C.DEEP });
      else petal5(p, x, y + bob, rand(seed, i, 67) < 0.5, { MOTIF: C.MOTIF, GLINT: C.GLINT, VEIN: C.DEEP });
    } else {
      // 향물: 떠 있는 향 재(2~3px 어두운 조각) + 그 위로 오르는 연기 한 가닥(한 루프에 한 번, 저마다 다른 때)
      const L = 2 + (i % 2);
      for (let k = 0; k < L; k++) p.px(x + k - 1, y + bob, C.DEEP);
      p.px(x, y + bob - 1, C.SHEEN);
      const k = (ph + rand(seed, i, 65)) % 1;
      wisp(p, x, y + bob - 2, Math.round(clamp(r / 5, 13, 24)), k, rand(seed, i, 66) * TAU, { SHEEN: C.SHEEN, FOAM: C.FOAM });
    }
  }
  // ⑦ 가운데 솟는 물(뜨거운 심)
  fountain(p, ph, Math.round(clamp(r / 6, 11, 18)), { DEEP: clear ? C.SHEEN : C.DEEP, RIM: C.RIM, GLINT: C.GLINT, FOAM: C.FOAM });
  // ⑧ 물가 반짝 머리 셋
  for (const ga of gl) {
    const x = Math.round(Math.cos(ga) * (r - 1.5)), y = Math.round(Math.sin(ga) * (r - 1.5));
    sparkle(p, x, y, Math.sin(TAU * ph * 3), C);
  }
  // ⑨ 올라와 터지는 거품
  const NB = Math.max(3, Math.round(r / 14));
  cycle(t, D, NB, seed + 9, 0.7, (age, life, g) => {
    const a = g.next() * TAU, rad = (0.25 + 0.65 * Math.sqrt(g.next())) * (r - 8);
    const x = Math.round(Math.cos(a) * rad), y = Math.round(Math.sin(a) * rad);
    if (age < 0.4) {
      p.px(x, y - 1, C.FOAM); p.px(x - 1, y, C.FOAM); p.px(x + 1, y, C.RIM); p.px(x, y + 1, clear ? C.SHEEN : C.DEEP);
    } else if (age < 0.5) {
      p.px(x - 1, y - 1, C.FOAM); p.px(x + 1, y - 1, C.FOAM); p.px(x - 1, y + 1, C.RIM); p.px(x + 1, y + 1, C.RIM);
    } else {
      const c2 = clear ? C.SHEEN : C.DEEP;
      p.px(x - 2, y, c2); p.px(x + 2, y, c2); p.px(x, y - 2, c2); p.px(x, y + 2, c2);
    }
  });
}
