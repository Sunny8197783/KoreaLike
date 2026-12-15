// 작두 충격파(M7 재제작): 작두를 내리찍은 발밑에서 땅이 갈라지며 붉은 충격파가 판정 원(o.r = 실제 판정 반경, 크기 사다리)까지 번진다.
// f0: 판정 원 전체가 흰 불빛 2px 로 번쩍(어디까지 닿는지) + 발밑 섬광 → f1~f5: 붉은 충격 띠가 판정 확산(0.25초, 직선)과 같은 속도로
// 퍼지고, 그 뒤로 먹빛 균열이 달궈진 채 따라 뻗는다 → f5: 띠가 판정 테에 부딪혀 돌조각·불티가 튄다 → f6~f11: 테가 식으며 점선으로,
// 균열은 붉음 → 먹으로 식어 끝에서부터 닫힌다. 6색: 먹 #221c2e · 적 3단 · 적 밝음 · 황백.
import { hex, clamp, rand, TAU, lerp, ease } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  INK: hex("#221c2e"), RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"), RP: hex("#f4a183"), YH: hex("#fff1b8"),
};
const FPS = 20, N = 12, EXP = 0.25;     // EXP = 판정 확산 시간(arch_aura expand 기본 0.25초)

export const meta = {
  name: "Jakdu shockwave (M7)",
  desc: "Jakdu slam: white-hot flash of the full hit circle, a lumpy red shock band spreading at the judge speed with glowing ink cracks splitting the ground behind it, rim impact with rock chips and sparks, then the rim cools to a dashed ring and the cracks close from the tips.",
  tags: ["nk2", "weapon_red", "ground", "shockwave", "one-shot"], size: [200, 200], origin: [100, 100], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 96, seed: 7 },
};

export function frame(o) {
  const R = Math.round(o.r) + 14;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const heatCol = (age) => (age < 0.05 ? C.YH : age < 0.12 ? C.RP : age < 0.22 ? C.RH : age < 0.32 ? C.R : age < 0.42 ? C.RD : 0);

/** 균열 모양(결정적): 갈래마다 꺾인 점 목록과 가지 하나. */
function cracks(r, seed) {
  const NC = Math.round(clamp(r / 12, 7, 11)), out = [];
  const ks = clamp(r / 100, 1, 1.8), ja = clamp(r / 100, 1, 1.6);
  const k0 = rand(seed, 1) * TAU;
  for (let i = 0; i < NC; i++) {
    const main = i % 2 === 0;
    const a = k0 + (i / NC) * TAU + (rand(seed, i, 2) - 0.5) * (TAU / NC) * 0.6;
    const L = main ? r - 1 : r * lerp(0.5, 0.78, rand(seed, i, 3));
    const r0 = 6;
    const ca = Math.cos(a), sa = Math.sin(a), px = -sa, py = ca;
    const pts = [[ca * r0, sa * r0, r0]];
    let d = r0, side = rand(seed, i, 4) < 0.5 ? -1 : 1;
    while (d < L) {
      d = Math.min(L, d + lerp(7, 12, rand(seed, i, d | 0, 5)) * ks);
      const j = d >= L ? 0 : side * lerp(1.5, 3.5, rand(seed, i, d | 0, 6)) * ja * clamp(d / 24, 0.4, 1);
      side = -side;
      pts.push([ca * d + px * j, sa * d + py * j, d]);
    }
    let br = null;
    if (pts.length > 3) {
      const bi = 1 + Math.floor(rand(seed, i, 7) * (pts.length - 2));
      const b = pts[bi], ba = a + (rand(seed, i, 8) < 0.5 ? -1 : 1) * lerp(0.35, 0.6, rand(seed, i, 9));
      const bl = Math.min(L - b[2], lerp(0.18, 0.3, rand(seed, i, 10)) * r);
      if (bl > 6) {
        // 가지도 꺾인 선(3~5 마디)
        br = [[b[0], b[1], b[2]]];
        const nb = Math.max(2, Math.round(bl / (8 * ks)));
        const bpx = -Math.sin(ba), bpy = Math.cos(ba);
        for (let q = 1; q <= nb; q++) {
          const u = q / nb, jj = q === nb ? 0 : (q % 2 ? 1 : -1) * lerp(1, 2.5, rand(seed, i, q, 12));
          br.push([b[0] + Math.cos(ba) * bl * u + bpx * jj, b[1] + Math.sin(ba) * bl * u + bpy * jj, b[2] + bl * u]);
        }
      }
    }
    out.push({ pts, br, main, L });
  }
  return out;
}

/** 꺾인 선을 d(중심에서 거리) ≤ dmax 까지, 마디마다 색 함수로. */
function drawCrack(p, pts, dmax, colAt, ink) {
  for (let k = 1; k < pts.length; k++) {
    const [x0, y0, d0] = pts[k - 1], [x1, y1, d1] = pts[k];
    if (d0 >= dmax) break;
    const u = d1 > dmax ? (dmax - d0) / (d1 - d0) : 1;
    const xe = lerp(x0, x1, u), ye = lerp(y0, y1, u);
    if (ink) {
      // 먹 갈라짐: 안쪽 60% 는 심 둘레 3px(땅이 벌어진 틈), 끝 쪽은 (+1,+1) 그림자만
      p.line(x0 + 1, y0 + 1, xe + 1, ye + 1, C.INK);
      if (d0 < ink) {
        p.line(x0 - 1, y0, xe - 1, ye, C.INK); p.line(x0, y0 - 1, xe, ye - 1, C.INK);
        p.line(x0 + 1, y0, xe + 1, ye, C.INK); p.line(x0, y0 + 1, xe, ye + 1, C.INK);
      }
    }
    else {
      const c = colAt((d0 + lerp(d0, d1, u)) * 0.5);
      if (c) p.line(x0, y0, xe, ye, c);
    }
  }
}

export function draw(p, t, o) {
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const rf = r * clamp(t / EXP);                            // 판정 앞면(직선 확산, arch_aura 와 같은 곡선)
  const W = Math.round(clamp(r * 0.085, 5, 13));            // 충격 띠 두께
  const arrived = t >= EXP - 1e-6;
  const cool = arrived ? clamp((t - EXP) / (N / FPS - EXP)) : 0;
  const CR = cracks(r, seed);

  // ① 균열(먹 그림자 → 달궈진 심): 앞면을 따라 뻗고, t ≥ 0.42 부터 끝에서부터 닫힌다
  const close = clamp((t - 0.42) / (N / FPS - 0.42 - 0.03));
  const reach = (cr) => Math.min(cr.L, rf + 1) * (1 - ease.inQuad(close));
  const ageAt = (d) => t - (d / r) * EXP;                  // 앞면이 d 를 지난 뒤 흐른 시간
  for (const cr of CR) {
    const dm = reach(cr);
    if (dm <= 6) continue;
    drawCrack(p, cr.pts, dm, null, cr.main ? cr.L * 0.6 : cr.L * 0.35);
    if (cr.br) drawCrack(p, cr.br, dm, null, 1);
  }
  for (const cr of CR) {
    const dm = reach(cr);
    if (dm <= 6) continue;
    const colAt = (d) => heatCol(ageAt(d) + (cr.main ? 0 : 0.06)) || C.INK;
    drawCrack(p, cr.pts, dm, colAt, false);
    if (cr.main) {
      const thick = cr.pts.filter((q) => q[2] <= r * 0.45).map(([x, y, d]) => {
        const n = Math.hypot(x, y) || 1;
        return [x - (y / n), y + (x / n), d];
      });
      if (thick.length > 1) drawCrack(p, thick, Math.min(dm, r * 0.45), (d) => heatCol(ageAt(d) + 0.1) || C.INK, false);
    }
    if (cr.br) drawCrack(p, cr.br, dm, (d) => heatCol(ageAt(d) + 0.1) || C.INK, false);
  }

  // ② 판정 원 미리 보이기: f0 흰 불빛 2px 실선(먹 받침) → f1 적 긴 점선 → f2~f4 짙은 적 짧은 점선(앞면이 오기 전 '여기까지')
  if (!arrived) {
    const per = Math.max(24, Math.round(r * 0.9));
    p.shade(-r - 2, -r - 2, r + 2, r + 2, (x, y) => {
      const d = Math.hypot(x, y);
      if (d > r + 1 || d < r - 2) return;
      if (d < rf + 2) return;                                // 앞면이 지난 자리는 띠가 그린다
      const g = Math.floor(((Math.atan2(y, x) + Math.PI) / TAU) * per * 2);
      if (f === 0) return d >= r ? C.INK : d >= r - 1 ? C.YH : C.RP;
      if (f === 1) { if (g % 4 === 3) return; return d >= r ? C.INK : d >= r - 1 ? C.RH : 0; }
      if (g % 4 >= 2) return;
      return d >= r ? C.INK : d >= r - 1 ? C.RD : 0;
    });
  }

  // ③ 충격 띠: 앞면(바깥) 먹 1px → 흰/분홍 심 → 적 밝음 → 적 → 짙은 적(안쪽은 토막) → 먹 1px. 울퉁불퉁한 흙 물결.
  if (rf > 4 && cool < 0.999) {
    const fa = f - Math.round(EXP * FPS);                     // 도착 뒤 프레임(0 = 테에 부딪힘)
    const Wf = arrived ? [W, W * 0.7, 3.2, 2.2, 1.2, 1.2, 1.2][Math.min(fa, 6)] : W * clamp(rf / (W * 3), 0.45, 1);
    const hot = arrived ? [0, 1, 1, 2, 3, 3, 4][Math.min(fa, 6)] : 0;   // 식는 단계 0..4
    const lead = f <= 2 ? C.YH : hot === 0 ? C.RP : hot === 1 ? C.RH : hot === 2 ? C.R : C.RD;
    const mid = hot <= 1 ? C.RH : hot === 2 ? C.R : C.RD;
    const segN = Math.max(16, Math.round(rf * 0.9));
    const R1 = rf + 2;
    p.shade(-R1, -R1, R1, R1, (x, y) => {
      const d = Math.hypot(x, y);
      const ang = Math.atan2(y, x);
      const wob = Math.round(Math.sin(ang * 7 + seed) * 0.8 + Math.sin(ang * 13 + seed * 2) * 0.6);
      const s = rf + wob - d;                                // 0 = 앞면, + 안쪽
      if (s < -1 || s > Wf + 1) return;
      const lump = 0.7 + 0.3 * (0.5 + 0.5 * Math.sin(ang * 5 + seed * 3)) + 0.15 * Math.sin(ang * 11 + seed);
      const wl = Math.max(1.5, Wf * lump);
      const seg = Math.floor(((ang + Math.PI) / TAU) * segN);
      const gap = rand(seed, seg, 11) < (arrived ? 0.2 + Math.max(0, fa - 2) * 0.12 : 0.18);
      if (arrived && fa >= 4 && (seg % 3 === 2 || gap)) return;           // 끝 무렵 테는 점선(범위 기억)
      if (s < 0) return C.INK;
      if (s < 1) return lead;
      if (s < 2 && !arrived && f <= 4) return C.RP;             // 퍼지는 동안 앞면 2px 밝음
      // 들린 흙덩이: 띠 안쪽에 먹 받침 2px 덩이(앞면 따라 같이 밀린다)
      if (!arrived || fa <= 1) {
        const cl = Math.floor(((ang + Math.PI) / TAU) * segN * 0.5);
        if (rand(seed, cl, 41) < 0.35) {
          const cs = 3 + rand(seed, cl, 42) * Math.max(0, wl - 4);
          if (s >= cs && s < cs + 1.4) return C.RP;
          if (s >= cs + 1.4 && s < cs + 2.4) return C.INK;
        }
      }
      if (s < 2.2) return wl < 2.2 ? C.INK : mid;
      if (s < wl * 0.55) return hot >= 2 ? (gap ? 0 : C.RD) : C.R;
      if (s < wl) return gap ? 0 : C.RD;
      if (s < wl + 1) return gap ? 0 : C.INK;
    });
  }

  // ⑤ 발밑 내리침 섬광(f0~f2): 십자 + 대각 짧은 빛살(게임에선 무당 몸 구멍에 대부분 가려진다)
  if (f <= 2) {
    const L = [14, 10, 6][f], c = [C.YH, C.RP, C.RH][f];
    for (let k = 0; k < 8; k++) {
      const a = (k / 8) * TAU, l = k % 2 ? L * 0.6 : L;
      p.line(Math.cos(a) * 3, Math.sin(a) * 3, Math.cos(a) * l, Math.sin(a) * l, c);
    }
    if (f === 0) { p.circle(0, 0, 3.5, C.YH); }
  }

  // ⑥' 균열이 테에 닿은 자리: 땅이 들려 V 자 파편이 바깥으로 솟는다(f5~f7)
  if (t >= EXP - 1e-6 && f <= Math.round(EXP * FPS) + 2) {
    const k = f - Math.round(EXP * FPS);
    for (const cr of CR) {
      if (!cr.main) continue;
      const [ex, ey] = cr.pts[cr.pts.length - 1];
      const a = Math.atan2(ey, ex), ca = Math.cos(a), sa = Math.sin(a), nx = -sa, ny = ca;
      const L = [7, 10, 8][k], c = [C.YH, C.RP, C.RH][k];
      for (const sd of [-1, 1]) {
        const x0 = ex + nx * sd * 1.5, y0 = ey + ny * sd * 1.5;
        const x1 = x0 + (ca + nx * sd * 0.55) * L, y1 = y0 + (sa + ny * sd * 0.55) * L - k;
        p.line(x0 + 1, y0 + 1, x1 + 1, y1 + 1, C.INK);
        p.line(x0, y0, x1, y1, c);
      }
    }
  }

  // ⑥ 테 충돌(앞면이 판정 테에 닿은 순간 뒤): 바깥으로 튀는 돌조각(2px, 위로 포물선) + 짧은 불티 획
  if (t >= EXP - 0.05) {
    const NK = Math.round(clamp(r / 5, 16, 40));
    for (let i = 0; i < NK; i++) {
      const t0 = EXP - 0.03 + rand(seed, i, 31) * 0.05, life = lerp(0.18, 0.3, rand(seed, i, 32));
      const u = (t - t0) / life;
      if (u < 0 || u >= 1) continue;
      const a = (i / NK) * TAU + rand(seed, i, 33) * (TAU / NK);
      const dist = r + 1 + ease.outQuad(u) * lerp(5, 13, rand(seed, i, 34));
      const hop = Math.sin(Math.PI * u) * lerp(3, 7, rand(seed, i, 35));
      const x = Math.round(Math.cos(a) * dist), y = Math.round(Math.sin(a) * dist - hop);
      if (i % 3 === 1 && u < 0.7) {
        // 큰 돌조각 3×2
        p.px(x - 1, y, u < 0.3 ? C.RP : C.RH); p.px(x, y, u < 0.3 ? C.RH : C.R); p.px(x + 1, y, C.INK);
        p.px(x - 1, y + 1, C.INK); p.px(x, y + 1, C.INK); p.px(x + 1, y + 1, C.INK);
        continue;
      }
      if (i % 3 === 0) {
        // 불티: 바깥 방향 짧은 획(머리 밝음)
        if (u > 0.6) continue;
        const l = lerp(4, 2, u / 0.6);
        p.line(x - Math.cos(a) * l, y - Math.sin(a) * l, x, y, u < 0.25 ? C.RP : C.RH);
        p.px(x, y, u < 0.3 ? C.YH : C.RP);
      } else {
        // 돌조각: 2px(윗줄 달궈짐 → 식음), 끝 무렵 1px
        if (u < 0.65) {
          p.px(x, y, u < 0.3 ? C.RH : C.R); p.px(x + 1, y, C.INK);
          p.px(x, y + 1, C.INK); p.px(x + 1, y + 1, C.INK);
        } else p.px(x, y, C.INK);
      }
    }
  }
}
