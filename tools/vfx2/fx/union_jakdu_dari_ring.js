// 작두다리 충격파(결합 M7): 대작두로 내리찍은 발밑에서 땅이 갈라지며 금빛 머리의 붉은 충격파가 판정 원(o.r, 크기 사다리)까지 번지고,
// 테에 닿는 순간 판정 원을 따라 작두날 울타리가 '척' 솟고 그 밑으로 흰 길베가 네 갈래로 펼쳐져 원을 두른다(작두다리 = 원 안은 해원 자리).
// 바탕 작두 충격파(붉은 띠·달군 균열·돌조각)와 같은 집안 모양에 금빛 달굼 · 날 울타리 · 흰 길 · 원 안 넋빛을 더한 '큰' 판.
// f0: 판정 테 3겹 흰 불빛 + 날 자리 틈 + 발밑 큰 섬광 → f1~f4: 날 자리 틈이 달아오르고 띠가 판정 속도(0.25초 직선)로 퍼진다
// → f5: 테 충돌 — 날 울타리 흰 불빛으로 솟음 · 돌조각 · 불티 → f6~f12: 금 → 붉게 달군 날, 길베가 펼쳐져 두름, 원 안 넋빛이 오른다
// → f13~f15: 날이 가라앉고 길베가 점선으로 남았다 사라짐. 6색(lib C).
import { clamp, rand, TAU, lerp, ease } from "../../vendor/pixelfx/src/core/index.js";
import { C, heatCol, cracks, drawCrack, standBlade, clothRing } from "./union_jakdu_dari_lib.js";

const FPS = 20, N = 16, EXP = 0.25;     // EXP = 판정 확산 시간(arch_aura expand 기본 0.25초)
const ARR = Math.round(EXP * FPS);      // 5

export const meta = {
  name: "Union jakdu-dari shockwave (M7)",
  desc: "Jakdu-dari: gold-headed red shock wave with glowing cracks spreading to the hit radius, then a fence of jakdu blades bursts up along the whole rim while a white gilbe cloth road unrolls under it in four sweeps; soul motes rise inside, the blades sink and the cloth stays as a dashed ring before fading.",
  tags: ["nk2", "weapon_red", "union", "ground", "shockwave", "one-shot"], size: [320, 320], origin: [160, 160], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 144, seed: 11 },
};

export function frame(o) {
  const R = Math.round(o.r) + 18;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

/** 날 울타리 자리(결정적): 테 둘레 약 26px 마다. */
function bladeSpots(r, seed) {
  const NB = Math.round(clamp((r * TAU) / 26, 18, 64)), out = [];
  const k0 = rand(seed, 77) * TAU;
  for (let i = 0; i < NB; i++) {
    const a = k0 + (i / NB) * TAU;
    out.push({ a, ca: Math.cos(a), sa: Math.sin(a), j: rand(seed, i, 78), k: rand(seed, i, 79) });
  }
  return out;
}

export function draw(p, t, o) {
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const rf = r * clamp(t / EXP);
  const W = Math.round(clamp(r * 0.075, 7, 15));
  const arrived = f >= ARR;
  const fa = f - ARR;
  const CR = cracks(r, seed);
  const BL = bladeSpots(r, seed);
  const rb = r - 3;                                      // 날이 박히는 줄(테 안쪽 길베 위)

  // ① 균열(먹 틈 → 달군 심): 앞면을 따라 뻗고 t ≥ 0.5 부터 끝에서부터 닫힌다
  const close = clamp((t - 0.5) / (N / FPS - 0.5 - 0.02));
  const reach = (cr) => Math.min(cr.L, rf + 1) * (1 - ease.inQuad(close));
  const ageAt = (d) => t - (d / r) * EXP;
  for (const cr of CR) {
    const dm = reach(cr);
    if (dm <= 6) continue;
    drawCrack(p, cr.pts, dm, null, cr.main ? cr.L * 0.6 : cr.L * 0.35);
    if (cr.br) drawCrack(p, cr.br, dm, null, 1);
  }
  for (const cr of CR) {
    const dm = reach(cr);
    if (dm <= 6) continue;
    const colAt = (d) => heatCol(ageAt(d) + (cr.main ? 0 : 0.05)) || C.INK;
    drawCrack(p, cr.pts, dm, colAt, false);
    if (cr.main) {
      const thick = cr.pts.filter((q) => q[2] <= r * 0.5).map(([x, y, d]) => {
        const n = Math.hypot(x, y) || 1;
        return [x - (y / n), y + (x / n), d];
      });
      if (thick.length > 1) drawCrack(p, thick, Math.min(dm, r * 0.5), (d) => heatCol(ageAt(d) + 0.08) || C.INK, false);
    }
    if (cr.br) drawCrack(p, cr.br, dm, (d) => heatCol(ageAt(d) + 0.09) || C.INK, false);
  }

  // ② 판정 원 미리 보이기(앞면이 오기 전): f0 3겹 흰 불빛 실선(먹 받침) → f1 금 긴 점선 → f2~f4 적 짧은 점선
  if (!arrived) {
    const per = Math.max(24, Math.round(r * 0.9));
    p.shade(-r - 2, -r - 2, r + 2, r + 2, (x, y) => {
      const d = Math.hypot(x, y);
      if (d > r + 1 || d < r - 3) return;
      if (d < rf + 2) return;
      const g = Math.floor(((Math.atan2(y, x) + Math.PI) / TAU) * per * 2);
      if (f === 0) return d >= r ? C.INK : d >= r - 1 ? C.W : d >= r - 2 ? C.LG : C.G;
      if (f === 1) { if (g % 4 === 3) return; return d >= r ? C.INK : d >= r - 1 ? C.G : 0; }
      if (g % 4 >= 2) return;
      return d >= r ? C.INK : d >= r - 1 ? C.R : 0;
    });
    // 날 자리 틈: 땅에 박힌 작두틀이 달아오른다(f0 흰 → f1 금 → f2~ 적·금 번갈아)
    for (const b of BL) {
      const bx = Math.round(b.ca * rb), by = Math.round(b.sa * rb);
      if (Math.hypot(bx, by) < rf + 3) continue;
      const c = f === 0 ? C.W : f === 1 ? C.LG : (f + (b.j < 0.5 ? 0 : 1)) % 2 ? C.G : C.R;
      standBlade(p, bx, by, 0, 1, "slit", c);
    }
  }

  // ③ 충격 띠: 앞면 먹 1px → 백/옅은 금 머리 → 금 → 적 → 짙은 적(토막) → 먹. 들린 흙덩이. 도착 뒤 3프레임 안에 식어 길베에 자리를 넘긴다.
  if (rf > 4 && (!arrived || fa <= 3)) {
    const Wf = arrived ? [W, W * 0.6, 3.2, 2.2][fa] : W * clamp(rf / (W * 3), 0.45, 1);
    const hot = arrived ? [0, 1, 2, 3][fa] : 0;
    const lead = f <= 1 ? C.W : hot === 0 ? C.LG : hot === 1 ? C.G : hot === 2 ? C.R : C.RD;
    const mid = hot <= 1 ? C.G : hot === 2 ? C.R : C.RD;
    const segN = Math.max(16, Math.round(rf * 0.9));
    const R1 = rf + 2;
    p.shade(-R1, -R1, R1, R1, (x, y) => {
      const d = Math.hypot(x, y);
      const ang = Math.atan2(y, x);
      const wob = Math.round(Math.sin(ang * 7 + seed) * 0.8 + Math.sin(ang * 13 + seed * 2) * 0.6);
      const s = rf + wob - d;
      if (s < -1 || s > Wf + 1) return;
      const lump = 0.7 + 0.3 * (0.5 + 0.5 * Math.sin(ang * 5 + seed * 3)) + 0.15 * Math.sin(ang * 11 + seed);
      const wl = Math.max(1.5, Wf * lump);
      const seg = Math.floor(((ang + Math.PI) / TAU) * segN);
      const gap = rand(seed, seg, 11) < (arrived ? 0.25 + fa * 0.12 : 0.16);
      if (s < 0) return C.INK;
      if (s < 1) return lead;
      if (s < 2 && !arrived && f <= 4) return C.LG;
      if (!arrived || fa <= 1) {
        const cl = Math.floor(((ang + Math.PI) / TAU) * segN * 0.5);
        if (rand(seed, cl, 41) < 0.35) {
          const cs = 3 + rand(seed, cl, 42) * Math.max(0, wl - 4);
          if (s >= cs && s < cs + 1.4) return C.LG;
          if (s >= cs + 1.4 && s < cs + 2.4) return C.INK;
        }
      }
      if (s < 2.2) return wl < 2.2 ? C.INK : mid;
      if (s < wl * 0.55) return hot >= 2 ? (gap ? 0 : C.RD) : C.R;
      if (s < wl) return gap ? 0 : C.RD;
      if (s < wl + 1) return gap ? 0 : C.INK;
    });
  }

  // ④ 길베(흰 천 길): 도착 순간 네 곳에서 동시에 펼쳐져(0.15초) 테를 두른다 → f13 부터 점선(범위 기억) → f15 성긴 점선
  if (arrived) {
    const unf = ease.outQuad(clamp((t - EXP + 0.02) / 0.15));
    const Q = TAU / 4, a0 = rand(seed, 91) * TAU;
    const per = Math.max(20, Math.round((r * TAU) / 9));
    const vis = (ang) => {
      const q = (((ang - a0) % Q) + Q) % Q;
      if (q > unf * Q + 0.001) return false;
      if (f >= 13) {
        const g = Math.floor(((ang + Math.PI) / TAU) * per);
        if (f === 13 && g % 4 === 3) return false;
        if (f === 14 && g % 4 >= 2) return false;
        if (f === 15 && g % 4 !== 0) return false;
      }
      return true;
    };
    const rollAt = unf < 1 ? (ang) => {
      const q = (((ang - a0) % Q) + Q) % Q;
      return q > unf * Q - 3 / r;
    } : null;
    clothRing(p, r, f, vis, rollAt);
  }

  // ⑤ 발밑 내리침 섬광(f0~f2): 8 빛살 + 원판(대부분 무당 몸 구멍에 가린다)
  if (f <= 2) {
    const L = [22, 15, 8][f], c = [C.W, C.LG, C.G][f];
    for (let k = 0; k < 8; k++) {
      const a = (k / 8) * TAU + 0.2, l = k % 2 ? L * 0.6 : L;
      p.line(Math.cos(a) * 4, Math.sin(a) * 4, Math.cos(a) * l, Math.sin(a) * l, c);
    }
    if (f === 0) { p.circle(0, 0, 4.5, C.W); }
  }

  // ⑥ 날 울타리: 앞면이 테에 닿는 f5 에 흰 불빛으로 솟고(1.3배 튐) → 금 → 붉게 달군 날 → 날마다 조금씩 다른 때 식어 가라앉는다.
  //    먼 쪽(위 반원)은 짙게, 가까운 쪽(아래 반원)은 밝게. 날 폭은 테 접선의 가로 성분(위·아래 넓게, 양옆은 끝에서 본 날).
  if (arrived) {
    const H = Math.round(clamp(r / 11, 12, 18));
    const order = BL.slice().sort((u, v) => u.sa - v.sa);    // 먼 쪽부터
    for (const b of order) {
      const sink0 = 8 + Math.floor(b.k * 3);                  // 가라앉기 시작 f(도착 뒤)
      let rise, look;
      if (fa === 0) { rise = 1.3; look = "white"; }
      else if (fa === 1) { rise = 1.1; look = "gold"; }
      else if (fa < sink0) { rise = 1; look = b.sa < -0.35 ? "far" : "hot"; }
      else {
        const k = fa - sink0;
        rise = [0.7, 0.4, 0.15][k] ?? 0;
        look = "cool";
      }
      const bx = Math.round(b.ca * rb), by = Math.round(b.sa * rb);
      const depth = lerp(0.82, 1, (b.sa + 1) / 2);            // 먼 쪽 날은 조금 낮게
      const h = Math.round(H * rise * depth * lerp(0.9, 1.05, b.j));
      if (h <= 0) continue;
      const dir = b.ca >= 0 ? 1 : -1;
      standBlade(p, bx, by, h, dir, look, null);
      // 달군 날 위 반짝임이 날 울타리를 따라 한 바퀴 달린다(f7~f12)
      if (fa >= 2 && fa < sink0) {
        const run = ((fa - 2) / 6) * TAU + rand(seed, 93) * TAU;
        let da = Math.abs(((b.a - run) % TAU + TAU) % TAU);
        da = Math.min(da, TAU - da);
        if (da < TAU / BL.length * 1.5) {
          const gx = bx, gy = by - h - 1;
          p.px(gx, gy, C.W); p.px(gx, gy - 1, C.LG); p.px(gx - 1, gy, C.LG); p.px(gx + 1, gy, C.LG);
        }
      }
    }
  }

  // ⑦ 균열 끝이 테에 닿은 자리: 땅이 들려 V 자 파편이 바깥으로 솟는다(f5~f7)
  if (arrived && fa <= 2) {
    for (const cr of CR) {
      if (!cr.main) continue;
      const [ex, ey] = cr.pts[cr.pts.length - 1];
      const a = Math.atan2(ey, ex), ca = Math.cos(a), sa = Math.sin(a), nx = -sa, ny = ca;
      const L = [9, 12, 9][fa], c = [C.W, C.LG, C.G][fa];
      for (const sd of [-1, 1]) {
        const x0 = ex + ca * 4 + nx * sd * 1.5, y0 = ey + sa * 4 + ny * sd * 1.5;
        const x1 = x0 + (ca + nx * sd * 0.55) * L, y1 = y0 + (sa + ny * sd * 0.55) * L - fa;
        p.line(x0 + 1, y0 + 1, x1 + 1, y1 + 1, C.INK);
        p.line(x0, y0, x1, y1, c);
      }
    }
  }

  // ⑧ 테 충돌: 바깥으로 튀는 돌조각(3×2·2×2, 위로 포물선) + 불티 획
  if (t >= EXP - 0.05) {
    const NK = Math.round(clamp(r / 4.5, 24, 64));
    for (let i = 0; i < NK; i++) {
      const t0 = EXP - 0.03 + rand(seed, i, 31) * 0.06, life = lerp(0.2, 0.34, rand(seed, i, 32));
      const u = (t - t0) / life;
      if (u < 0 || u >= 1) continue;
      const a = (i / NK) * TAU + rand(seed, i, 33) * (TAU / NK);
      const dist = r + 3 + ease.outQuad(u) * lerp(5, 14, rand(seed, i, 34));
      const hop = Math.sin(Math.PI * u) * lerp(3, 8, rand(seed, i, 35));
      const x = Math.round(Math.cos(a) * dist), y = Math.round(Math.sin(a) * dist - hop);
      if (i % 3 === 1 && u < 0.7) {
        p.px(x - 1, y, u < 0.3 ? C.LG : C.G); p.px(x, y, u < 0.3 ? C.G : C.R); p.px(x + 1, y, C.INK);
        p.px(x - 1, y + 1, C.INK); p.px(x, y + 1, C.INK); p.px(x + 1, y + 1, C.INK);
        continue;
      }
      if (i % 3 === 0) {
        if (u > 0.6) continue;
        const l = lerp(5, 2, u / 0.6);
        p.line(x - Math.cos(a) * l, y - Math.sin(a) * l, x, y, u < 0.25 ? C.LG : C.G);
        p.px(x, y, u < 0.3 ? C.W : C.LG);
      } else {
        if (u < 0.65) {
          p.px(x, y, u < 0.3 ? C.G : C.R); p.px(x + 1, y, C.INK);
          p.px(x, y + 1, C.INK); p.px(x + 1, y + 1, C.INK);
        } else p.px(x, y, C.INK);
      }
    }
  }

  // ⑨ 원 안 넋빛(해원 자리): 도착 뒤 원 안쪽(0.35r~0.85r)에서 흰 넋빛이 작은 별로 반짝이고 위로 떠오르며 금 → 적으로 식는다
  if (arrived && fa >= 1) {
    const NM = Math.round(clamp(r / 10, 10, 26));
    for (let i = 0; i < NM; i++) {
      const born = 1 + Math.floor(rand(seed, i, 51) * 6), age = fa - born;
      if (age < 0 || age > 5) continue;
      const a = rand(seed, i, 52) * TAU, dd = r * lerp(0.35, 0.82, rand(seed, i, 53));
      const x = Math.round(Math.cos(a) * dd), y = Math.round(Math.sin(a) * dd) - age * 2;
      if (age === 0) {
        p.px(x, y, C.W); p.px(x - 1, y, C.LG); p.px(x + 1, y, C.LG); p.px(x, y - 1, C.LG); p.px(x, y + 1, C.LG);
        p.px(x - 2, y, C.G); p.px(x + 2, y, C.G); p.px(x, y - 2, C.G); p.px(x, y + 2, C.G);
      } else if (age <= 2) {
        p.px(x, y, C.W); p.px(x, y + 1, C.LG); p.px(x, y + 2, C.G);
      } else if (age <= 4) {
        p.px(x, y, C.LG); p.px(x, y + 1, C.G);
      } else p.px(x, y, C.G);
    }
  }
}
