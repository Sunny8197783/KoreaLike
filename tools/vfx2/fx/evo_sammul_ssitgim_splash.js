// 삼물씻김 끼얹음(진화, M7): 맑은물 · 쑥물 · 향물 바가지가 0.3초 차로 차례차례 땅에 철썩(o.tone).
// 쑥물 끼얹음(무구)보다 한 겹 더: 0f 판정 원 전체 2px 뜨거운 고리 + 가운데 흰/금 물덩이와 물줄기 열여섯(영웅 프레임)
// → 가운데서 물기둥이 솟았다가 왕관처럼 부서져 내림 → 물살 고리가 판정 끝까지 밀려가 하얗게 부서짐
// → 물방울이 판정 끝 언저리까지 튀어 물자국 · 물마다 뜬 것(꽃잎 · 쑥잎 · 향 재)이 흩어진다.
// 반경 o.r = 실제 판정 반경(크기 사다리). 웅덩이 루프(vfx_sammul_<tone>) 위에 착지 순간 한 번 겹쳐 그린다.
import { clamp, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { SPLASH, leaf, flower, petal5, tileNoise, rand } from "./evo_sammul_ssitgim_lib.js";

const FPS = 20, N = 14, D = N / FPS;
const WAVE0 = 0.28;

export const meta = {
  name: "Sammul splash (evo, M7)",
  desc: "A dipper of washing water slapping the ground: a hot 2px ring on the whole hit circle and a white-hot burst with sixteen jets, a water column shooting up and breaking into a crown, a surge ring racing to the true edge and breaking white, droplets and the water's floating things flung out.",
  tags: ["nk2", "zone", "weapon_white", "water", "impact", "one-shot", "evolution"], size: [182, 182], origin: [91, 91], duration: D, loop: false, fps: FPS, bg: "dark",
  options: { r: 83, seed: 5, tone: "ssuk" },
};

export function frame(o) {
  const R = Math.round(o.r) + 8;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  if (t >= D - 1e-6) return;
  const tone = SPLASH[o.tone] ? o.tone : "ssuk", C = SPLASH[tone];
  const r = o.r, seed = o.seed + (tone === "malgeun" ? 100 : tone === "hyang" ? 200 : 0), f = Math.floor(t * FPS + 1e-6);
  const WAVE = clamp(WAVE0 * Math.sqrt(r / 83), 0.22, 0.36);
  // ① 0~1f: 판정 원 전체 2px 뜨거운 고리(어디까지 젖는지) + 바깥 1px 그늘, 2~3f: 점선으로 잦아듦
  if (f <= 3) {
    p.ring(0, 0, r - 0.5, f <= 1 ? 2 : 1, f === 0 ? C.FOAM : C.GLINT, (v, ang) => {
      if (f <= 1) return 1;
      const k = Math.floor(((ang + Math.PI) / TAU) * r * 0.8);
      return k % (f === 2 ? 3 : 2) === 0 ? 1 : 0;
    });
    if (f <= 1) p.ring(0, 0, r - 2.5, 1, f === 0 ? C.RIM : C.MID);
  }
  // ② 가운데 철썩: 흰/금 물덩이 + 사방 물줄기 열여섯(영웅 프레임)
  const B = clamp(r * 0.2, 9, 22);
  const NJ = 16;
  if (f <= 2) {
    for (let i = 0; i < NJ; i++) {
      const a = (i / NJ) * TAU + (rand(seed, i, 3) - 0.5) * 0.3;
      const L = (f === 0 ? 0.55 : f === 1 ? 0.68 : 0.76) * r * lerp(0.6, 1, rand(seed, i, 4)) * (i % 2 ? 0.8 : 1);
      const r0 = f === 0 ? B * 0.6 : B + f * 3;
      const x0 = Math.cos(a) * r0, y0 = Math.sin(a) * r0, x1 = Math.cos(a) * L, y1 = Math.sin(a) * L;
      if (f < 2) p.beam(x0, y0, x1, y1, f === 0 ? 1.6 : 1.1, (u) => (u > 0.78 ? C.FOAM : u > 0.35 ? C.GLINT : C.RIM));
      else { p.px(x1, y1, C.GLINT); p.px(x1 - Math.cos(a), y1 - Math.sin(a), C.RIM); }
    }
  }
  if (f === 0) {
    p.shade(-B - 2, -B - 2, B + 2, B + 2, (x, y) => {
      const d = Math.hypot(x, y), a = Math.atan2(y, x), e = B * (1 + 0.16 * Math.sin(a * 6 + seed));
      return d < e - 2 ? C.FOAM : d < e - 0.8 ? C.GLINT : d < e ? C.RIM : 0;
    });
  } else if (f <= 5) {
    const rr = B + f * 3;
    p.ring(0, 0, rr, f <= 2 ? 2 : 1, f <= 2 ? C.GLINT : C.RIM);
    p.ring(0, 0, rr - (f <= 2 ? 2 : 1), 1, f <= 3 ? C.MID : C.DEEP);
  }
  // ③ 물기둥: 1~5f 솟음(밑 5px → 위 3px, 빛 받는 왼쪽 반짝 · 흰 심 · 오른쪽 그늘, 밑동에 봉긋한 물) → 6~12f 꼭대기 왕관이
  //    갈래갈래 물방울로 부서져 떨어지고, 떨어진 자리마다 작은 물자국. 기둥은 위에서부터 짧아진다.
  const H = Math.round(clamp(r * 0.36, 22, 44));
  const colH = f < 1 ? 0 : f <= 5 ? Math.round(H * ease.outCubic(clamp(f / 3))) : Math.round(H * (1 - clamp((f - 5) / 4)));
  if (colH > 0) {
    for (let yy = 0; yy < colH; yy++) {
      const v = yy / Math.max(1, H);
      const w = lerp(3.2, 1, Math.pow(v, 0.6)) + 0.6 * Math.sin(yy * 0.7 + f * 1.3);   // 밑 7px → 위 3px, 출렁이는 가장자리
      const x0 = -Math.round(w), x1 = Math.round(w * 0.8);
      for (let xx = x0; xx <= x1; xx++) {
        let c;
        if (xx === x0) c = C.GLINT;
        else if (xx === x1) c = yy < 3 ? C.MID : C.RIM;
        else if (yy > colH - 4 || xx <= x0 + 1 || (xx === x0 + 2 && yy % 5 < 2)) c = C.FOAM;
        else c = C.GLINT;
        p.px(xx, -yy, c);
      }
    }
    if (f <= 5) {
      // 꼭대기 물꽃(왕관): 다섯 갈래 물보라
      const ty = -colH;
      for (const [dx, dy, c] of [[0, -2, C.FOAM], [-1, -1, C.FOAM], [1, -1, C.FOAM], [-3, -1, C.GLINT], [3, -1, C.GLINT], [-4, 0, C.RIM], [4, 0, C.RIM], [-2, 0, C.GLINT], [2, 0, C.GLINT]]) p.px(dx, ty + dy, c);
      if (f >= 3) for (const [dx, dy] of [[-6, 1], [6, 1], [-5, -3], [5, -3]]) p.px(dx, ty + dy, C.GLINT);
    }
    // 밑동 봉긋한 물
    const bx = Math.max(5, Math.round(B * 0.5)), by = Math.max(2, Math.round(bx * 0.4));
    if (f >= 1) p.shade(-bx - 1, -by - 1, bx + 1, by + 1, (x, y) => {
      const e = (x / bx) ** 2 + (y / by) ** 2;
      if (e > 1) return 0;
      return e > 0.6 ? (y > 0 ? C.MID : C.RIM) : y < 0 && x < 0 ? C.FOAM : C.GLINT;
    });
  }
  if (f >= 5) {
    // 왕관 물방울 열둘: 꼭대기에서 사방으로 떨어진다(앞뒤 깊이 = y 흩음)
    const tt = (t - 5 / FPS);
    for (let i = 0; i < 12; i++) {
      const a = (i / 12) * TAU + rand(seed, i, 80) * 0.4, sp = 50 + rand(seed, i, 81) * 50;
      const vx = Math.cos(a) * sp, vz = Math.sin(a) * sp * 0.45;
      const y0 = -H, vy = -30 - rand(seed, i, 82) * 30;
      const x = Math.round(vx * tt), yh = y0 + vy * tt + 600 * tt * tt, yg = Math.round(vz * tt);
      if (yh + yg < yg) {
        const y = Math.round(yh) + yg;
        p.px(x, y, tt < 0.12 ? C.FOAM : C.GLINT); p.px(x, y - 1, C.RIM);
        if (rand(seed, i, 83) < 0.5) p.px(x + 1, y, C.RIM);
      } else {
        // 떨어진 자리 물자국(0.12초)
        const tl = (-vy + Math.sqrt(vy * vy + 4 * 600 * -y0)) / (2 * 600);
        const age = tt - tl;
        if (age >= 0 && age < 0.12) {
          const gx = Math.round(vx * tl), gy = Math.round(vz * tl);
          p.px(gx - 1, gy, C.RIM); p.px(gx + 1, gy, C.RIM); p.px(gx, gy, age < 0.05 ? C.FOAM : C.GLINT);
        }
      }
    }
  }
  // ④ 물살 고리: 가운데서 판정 끝까지(앞 거품 → 반짝 → 물가색 → 1px 띈 꼬리), 끝에 닿으면 부서지며 걷힘
  const u = ease.outCubic(clamp(t / WAVE));
  if (t > 0.02 && t < WAVE + 0.2) {
    const rr = lerp(8, r - 1, u), fade = clamp((t - WAVE) / 0.2);
    const W = clamp(r * 0.1, 4, 10) * (1 - 0.5 * fade);
    const K = Math.max(8, Math.round(rr / 4));
    p.shade(-rr - 2, -rr - 2, rr + 2, rr + 2, (x, y) => {
      const d = Math.hypot(x, y), a = Math.atan2(y, x);
      const wob = 0.8 * tileNoise(((a + Math.PI) / TAU) * K, 0.5, K, 0, seed);
      const s = rr + wob - d;
      if (s < 0 || s > W) return 0;
      if (fade > 0) {
        const sg = Math.floor(((a + Math.PI) * rr) / 3);
        if (rand(seed, sg, 17) < fade * 1.1) return 0;
      }
      if (s < 1) return fade > 0.2 ? C.GLINT : C.FOAM;
      if (s < 2) return C.GLINT;
      if (s < W * 0.6) return C.RIM;
      return Math.floor(s) % 2 === 0 ? C.MID : 0;
    });
  }
  // ⑤ 물가 거품 볏
  if (t >= WAVE - 0.03) {
    const k = clamp((t - WAVE + 0.03) / (D - WAVE));
    const NC = Math.max(10, Math.round(r / 4));
    for (let i = 0; i < NC; i++) {
      if (rand(seed, i, 21) < k * 1.1) continue;
      const a = ((i + rand(seed, i, 22) * 0.6) / NC) * TAU, h = Math.round((1 - k) * (1 + rand(seed, i, 23) * 2));
      const x = Math.cos(a) * (r - 1), y = Math.sin(a) * (r - 1);
      p.px(x, y, C.FOAM);
      for (let j = 1; j <= h; j++) p.px(x + Math.cos(a) * j, y + Math.sin(a) * j, j === h ? C.GLINT : C.FOAM);
    }
  }
  // ⑥ 물방울: 판정 끝 언저리(0.55~1.0r)까지 포물선 → 물자국
  const ND = Math.round(clamp(r / 3.5, 16, 36));
  for (let i = 0; i < ND; i++) {
    const a = ((i + rand(seed, i, 31) * 0.8) / ND) * TAU, dist = lerp(0.55, 1.0, Math.sqrt(rand(seed, i, 32))) * r;
    const T0 = 0.02 + rand(seed, i, 33) * 0.06, T = lerp(0.2, 0.34, rand(seed, i, 34)) * Math.sqrt(r / 83);
    const q = (t - T0) / T;
    if (q < 0) continue;
    const ex = Math.round(Math.cos(a) * dist), ey = Math.round(Math.sin(a) * dist);
    const Hd = lerp(8, 20, rand(seed, i, 35)) * Math.sqrt(r / 83);
    const at = (qq) => [ex * ease.outQuad(qq), ey * ease.outQuad(qq) - 4 * Hd * qq * (1 - qq)];
    if (q < 1) {
      const [x, y] = at(q), [px0, py0] = at(Math.max(0, q - 0.12));
      p.line(px0, py0, x, y, C.RIM);
      const big = rand(seed, i, 36) < 0.5;
      p.px(x, y, q < 0.6 ? C.FOAM : C.GLINT);
      if (big) { p.px(x + 1, y, C.GLINT); p.px(x, y + 1, C.RIM); p.px(x + 1, y + 1, C.MID); }
    } else {
      const age = t - T0 - T;
      if (age < 0.06) { p.px(ex - 1, ey, C.GLINT); p.px(ex + 1, ey, C.GLINT); p.px(ex, ey, C.FOAM); p.px(ex - 2, ey + 1, C.RIM); p.px(ex + 2, ey + 1, C.RIM); }
      else if (age < 0.18) { p.px(ex - 1, ey, C.RIM); p.px(ex + 1, ey, C.RIM); p.px(ex, ey, C.GLINT); }
    }
  }
  // ⑦ 물마다 뜬 것: 가운데서 튀어 나가 미끄러져 멈춤(맑은물 꽃잎 · 쑥물 쑥잎 · 향물 재 조각)
  for (let i = 0; i < 4; i++) {
    const a = ((i + rand(seed, i, 51) * 0.7) / 4) * TAU, dist = lerp(0.3, 0.62, rand(seed, i, 52)) * r;
    const q = ease.outCubic(clamp((t - 0.02) / 0.32));
    if (t < 0.03) continue;
    const x = Math.round(Math.cos(a) * dist * q), y = Math.round(Math.sin(a) * dist * q - 7 * Math.sin(Math.PI * clamp(q * 1.4)));
    if (t > D - 0.12) { p.ring(x, y, 3, 1, C.DEEP); continue; }
    const th = Math.floor(rand(seed, i, 53) * 8 + q * 7) * (Math.PI / 4);
    if (tone === "ssuk") leaf(p, x, y, th, Math.round(clamp(r / 8, 8, 12)), { LEAF: C.MOTIF, VEIN: C.DEEP, GLINT: C.GLINT });
    else if (tone === "malgeun") {
      const fl = Math.floor(q * 6 + i) % 2 === 0;                  // 날며 뒤집힌다
      if (i % 2 === 0) flower(p, x, y, fl, { MOTIF: C.GLINT, GLINT: C.FOAM, VEIN: C.DEEP });
      else petal5(p, x, y, fl, { MOTIF: C.MOTIF, GLINT: C.FOAM, VEIN: C.DEEP });
    }
    else { p.px(x - 1, y, C.MOTIF); p.px(x, y, C.MOTIF); p.px(x + 1, y, C.DEEP); p.px(x, y - 1, C.GLINT); }
  }
}
