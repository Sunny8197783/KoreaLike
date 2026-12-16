// 대작두 충격파(진화, M7): 작두 충격파(jakdu_shockwave)의 '큰 판'. 쌍 대작두가 내리찍힌 자리에서 판정 원(o.r = 실제 판정 반경, 크기 사다리)
// 끝에서 끝까지 두 줄 날 자국이 백열로 그어지고, 붉은 충격 띠(금 마루)가 판정 확산과 같은 속도로 퍼지며 땅이 쌍 홈으로 갈라진다.
// 띠가 테에 부딪히면 테를 따라 땅이 날카로운 바위 가시로 솟고(끝은 금·백열) 금 불꽃이 튄다 → 테는 금 점이 박힌 점선으로 식고 가시는 무너지며
// 균열·날 자국이 끝에서부터 닫힌다. 2파(0.4초 뒤 반경 ×1.3)도 같은 그림의 큰 칸이라 두 겹 충격파가 된다.
//  f0     판정 원 전체: 먹 받침 + 백열 2px + 금 1px, 안쪽 금 점선 둘째 고리 + 쌍 날 자국 전 길이 백열(어디까지 닿는지 · 쌍날)
//  f1~f4  금 긴 점선 → 적 짧은 점선 '여기까지' + 충격 띠(백열 앞면 · 금 마루 · 적 · 짙은 적 · 먹) + 달궈진 쌍 홈 균열
//  f5~f7  테 충돌: 바위 가시 솟음, 금 불꽃·돌조각, 균열 끝 V 파편
//  f8~f12 식음: 점선 테(금 점) · 가시 무너짐 · 균열·날 자국 닫힘
// 6색: 먹 #221c2e · 적 #8c1f22 #c8322d #e4604f · 황 #e8b931 · 황백 #fff1b8 (작두와 같은 적 가족 + 진화 금).
import { hex, clamp, rand, TAU, lerp, ease } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  INK: hex("#221c2e"), RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"), Y: hex("#e8b931"), YH: hex("#fff1b8"),
};
const FPS = 20, N = 13, EXP = 0.25, END = N / FPS;   // EXP = 판정 확산 시간(arch_aura expand 기본 0.25초)
const FA = Math.round(EXP * FPS);                      // 도착 프레임(5)

export const meta = {
  name: "Daejakdu shockwave (evolution, M7)",
  desc: "Evolved jakdu slam: the full hit circle and two blade gashes across its whole diameter flash white-hot, a red shock band with a gold crest spreads at the judge speed while the ground splits in glowing twin-groove cracks, the rim heaves up into a ring of jagged rock spikes with gold tips and sparks, then cools to a gold-studded dashed ring as the spikes crumble and the cracks close.",
  tags: ["nk2", "weapon_red", "evolution", "ground", "shockwave", "one-shot"], size: [360, 360], origin: [180, 180], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { r: 152, seed: 11 },
};

export function frame(o) {
  const R = Math.round(o.r) + 24;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const heatCol = (age) => (age < 0.04 ? C.YH : age < 0.1 ? C.Y : age < 0.18 ? C.RH : age < 0.28 ? C.R : age < 0.4 ? C.RD : 0);

/** 균열(결정적): 갈래마다 꺾인 점 목록 + 가지. 큰 원이라 갈래가 작두보다 많다. */
function cracks(r, seed) {
  const NC = Math.round(clamp(r / 13, 10, 16)), out = [];
  const ks = clamp(r / 110, 1, 2), ja = clamp(r / 110, 1, 1.7);
  const k0 = rand(seed, 1) * TAU;
  for (let i = 0; i < NC; i++) {
    const main = i % 2 === 0;
    let a = k0 + (i / NC) * TAU + (rand(seed, i, 2) - 0.5) * (TAU / NC) * 0.5;
    // 날 자국(가로 두 줄)과 겹치지 않게: 거의 가로인 갈래는 비켜 간다
    const ha = Math.abs(Math.sin(a));
    if (ha < 0.22) a += (Math.sin(a) >= 0 ? 1 : -1) * 0.25;
    const L = main ? r - 1 : r * lerp(0.48, 0.76, rand(seed, i, 3));
    const r0 = 8;
    const ca = Math.cos(a), sa = Math.sin(a), px = -sa, py = ca;
    const pts = [[ca * r0, sa * r0, r0]];
    let d = r0, side = rand(seed, i, 4) < 0.5 ? -1 : 1;
    while (d < L) {
      d = Math.min(L, d + lerp(8, 13, rand(seed, i, d | 0, 5)) * ks);
      const j = d >= L ? 0 : side * lerp(1.5, 3.5, rand(seed, i, d | 0, 6)) * ja * clamp(d / 24, 0.4, 1);
      side = -side;
      pts.push([ca * d + px * j, sa * d + py * j, d]);
    }
    const brs = [];
    for (let b2 = 0; b2 < (main ? 2 : 1); b2++) {
      if (pts.length <= 3) break;
      const bi = 1 + Math.floor(rand(seed, i, 7, b2) * (pts.length - 2));
      const b = pts[bi], ba = a + (rand(seed, i, 8, b2) < 0.5 ? -1 : 1) * lerp(0.35, 0.6, rand(seed, i, 9, b2));
      const bl = Math.min(L - b[2], lerp(0.14, 0.26, rand(seed, i, 10, b2)) * r);
      if (bl <= 6) continue;
      const br = [[b[0], b[1], b[2]]];
      const nb = Math.max(2, Math.round(bl / (8 * ks)));
      const bpx = -Math.sin(ba), bpy = Math.cos(ba);
      for (let q = 1; q <= nb; q++) {
        const u = q / nb, jj = q === nb ? 0 : (q % 2 ? 1 : -1) * lerp(1, 2.5, rand(seed, i, q, 12, b2));
        br.push([b[0] + Math.cos(ba) * bl * u + bpx * jj, b[1] + Math.sin(ba) * bl * u + bpy * jj, b[2] + bl * u]);
      }
      brs.push(br);
    }
    out.push({ pts, brs, main, L, a });
  }
  return out;
}

/** 꺾인 선을 d ≤ dmax 까지. ink: 먹 그림자(+1,+1), ink 거리 안쪽은 둘레 3px 틈. 아니면 colAt(d) 색 심. off: 수직 평행 이동(쌍 홈). */
function drawCrack(p, pts, dmax, colAt, ink, off = 0) {
  for (let k = 1; k < pts.length; k++) {
    let [x0, y0, d0] = pts[k - 1], [x1, y1, d1] = pts[k];
    if (d0 >= dmax) break;
    if (off) {
      const dx = x1 - x0, dy = y1 - y0, n = Math.hypot(dx, dy) || 1;
      const ox = (-dy / n) * off, oy = (dx / n) * off;
      x0 += ox; y0 += oy; x1 += ox; y1 += oy;
    }
    const u = d1 > dmax ? (dmax - d0) / (d1 - d0) : 1;
    const xe = lerp(x0, x1, u), ye = lerp(y0, y1, u);
    if (ink) {
      p.line(x0 + 1, y0 + 1, xe + 1, ye + 1, C.INK);
      if (d0 < ink) {
        p.line(x0 - 1, y0, xe - 1, ye, C.INK); p.line(x0, y0 - 1, xe, ye - 1, C.INK);
        p.line(x0 + 1, y0, xe + 1, ye, C.INK); p.line(x0, y0 + 1, xe, ye + 1, C.INK);
      }
    } else {
      const c = colAt((d0 + lerp(d0, d1, u)) * 0.5);
      if (c) p.line(x0, y0, xe, ye, c);
    }
  }
}

export function draw(p, t, o) {
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const rf = r * clamp(t / EXP);                            // 판정 앞면(직선 확산)
  const W = Math.round(clamp(r * 0.075, 7, 16));            // 충격 띠 두께
  const arrived = t >= EXP - 1e-6;
  const fa = f - FA;                                        // 도착 뒤 프레임
  const CR = cracks(r, seed);
  const ageAt = (d) => t - (d / r) * EXP;
  const close = clamp((t - 0.42) / (END - 0.42 - 0.02));

  // ① 쌍 날 자국(가로 두 줄, y = ±G): 3px 벤 자국(가운데 심 + 양옆 한 단 어두운 날 + 먹 테). f0 전 길이 백열 → 앞면을 따라 식음
  //    → 끝에서부터 닫힘. 끝 12px 은 1px 날끝으로 가늘어진다.
  const G = Math.round(clamp(r * 0.045, 6, 12));
  // 리뷰 2차(첫 보기): 전 지름 두 줄이 0.4초 남아 '가로 광선' 공격처럼 읽혔다(판정은 원). 전 길이는 f0 백열 한 번(쌍날 표지)만,
  // f1 에 절반쯤으로 물러나 f2 부터 날 바깥의 짧은 벤 자국(0.38r, 최소 62px)으로 남고 끝에서 날 쪽으로 닫힌다.
  const gFull = r - 3, gStub = Math.max(62, r * 0.38);
  const gNow = f === 0 ? gFull : f === 1 ? lerp(gFull, gStub, 0.65) : gStub;
  const gashL = 45 + (gNow - 45) * (1 - ease.inQuad(clamp((t - 0.36) / (END - 0.36 - 0.02))));
  const dim = (c) => (c === C.YH ? C.Y : c === C.Y ? C.RH : c === C.RH ? C.R : c === C.R ? C.RD : C.INK);
  if (gashL > 48) {
    for (const sy of [-G, G]) {
      for (const sx of [-1, 1]) {
        for (let x = 45; x <= gashL; x++) {                 // 날 두 자루(발 ±33..43) 바깥에서 시작 — 날 몸을 가로지르지 않게
          const X = sx * x;
          const w = x > gashL - 3 ? 0 : x > gashL - 12 ? 1 : 2;
          let core;
          if (f === 0) core = C.YH;
          else {
            const age = ageAt(x) - 0.02;
            core = x > rf + 1 && !arrived ? (f <= 2 ? C.Y : null) : heatCol(age) || C.RD;
            if (close > 0.5 && core === C.RD) core = C.INK;
          }
          if (!core) continue;
          const sh = f === 0 ? C.Y : dim(core);
          p.px(X, sy, core);
          if (w >= 1) { p.px(X, sy - 1, sh); p.px(X, sy + 1, w >= 2 ? sh : C.INK); }
          if (w >= 2) { p.px(X, sy - 2, C.INK); p.px(X, sy + 2, C.INK); }
          else p.px(X, sy + (w >= 1 ? 2 : 1), C.INK);
        }
      }
    }
  }

  // ② 균열(먹 홈 → 달궈진 쌍 심): 앞면을 따라 뻗고 t ≥ 0.42 부터 끝에서 닫힌다
  const reach = (cr) => Math.min(cr.L, rf + 1) * (1 - ease.inQuad(close));
  for (const cr of CR) {
    const dm = reach(cr);
    if (dm <= 8) continue;
    drawCrack(p, cr.pts, dm, null, cr.main ? cr.L * 0.65 : cr.L * 0.35);
    if (cr.main) drawCrack(p, cr.pts, Math.min(dm, cr.L * 0.5), null, 1, 2);
    for (const br of cr.brs) drawCrack(p, br, dm, null, 1);
  }
  for (const cr of CR) {
    const dm = reach(cr);
    if (dm <= 8) continue;
    const colAt = (d) => heatCol(ageAt(d) + (cr.main ? 0 : 0.05)) || C.INK;
    drawCrack(p, cr.pts, dm, colAt, false);
    if (cr.main) drawCrack(p, cr.pts, Math.min(dm, cr.L * 0.5), (d) => heatCol(ageAt(d) + 0.06) || C.INK, false, 2);   // 쌍 홈
    for (const br of cr.brs) drawCrack(p, br, dm, (d) => heatCol(ageAt(d) + 0.1) || C.INK, false);
  }

  // ③ 판정 원 미리 보이기: f0 먹 + 백열 2px + 금, 안쪽 금 점선 고리 → f1 금 긴 점선 → f2~f4 적 짧은 점선
  if (!arrived) {
    const per = Math.max(28, Math.round(r * 0.9));
    p.shade(-r - 3, -r - 3, r + 3, r + 3, (x, y) => {
      const d = Math.hypot(x, y);
      if (d > r + 1.5 || d < r - 8) return;
      if (d < rf + 2) return;
      const g = Math.floor(((Math.atan2(y, x) + Math.PI) / TAU) * per * 2);
      if (f === 0) {
        if (d >= r + 0.5) return C.INK;
        if (d >= r - 1.5) return C.YH;
        if (d >= r - 2.5) return C.Y;
        if (d >= r - 6 && d < r - 5 && g % 3 !== 2) return C.Y;            // 둘째 고리(금 점선)
        return;
      }
      if (d < r - 2) return;
      if (f === 1) { if (g % 4 === 3) return; return d >= r ? C.INK : d >= r - 1 ? C.Y : 0; }
      if (g % 4 >= 2) return;
      return d >= r ? C.INK : d >= r - 1 ? (f === 2 ? C.RH : C.R) : 0;
    });
  }

  // ④ 충격 띠: 앞면 먹 → 백열/금 마루 → 적 밝음 → 적 → 짙은 적 → 먹. 울퉁불퉁한 흙 물결 + 들린 흙덩이.
  if (rf > 4 && fa < 7) {
    const Wf = arrived ? [W, W * 0.7, 3.4, 2.4, 1.4, 1.4, 1.2][Math.min(fa, 6)] : W * clamp(rf / (W * 3), 0.45, 1);
    const hot = arrived ? [0, 1, 1, 2, 3, 3, 4][Math.min(fa, 6)] : 0;
    const lead = f <= 2 ? C.YH : hot === 0 ? C.Y : hot === 1 ? C.RH : hot === 2 ? C.R : C.RD;
    const crest = hot === 0 ? C.Y : hot === 1 ? C.RH : hot === 2 ? C.R : C.RD;
    const mid = hot <= 1 ? C.RH : hot === 2 ? C.R : C.RD;
    const segN = Math.max(18, Math.round(rf * 0.9));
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
      const gap = rand(seed, seg, 11) < (arrived ? 0.2 + Math.max(0, fa - 2) * 0.12 : 0.16);
      if (arrived && fa >= 4 && (seg % 3 === 2 || gap)) return;
      if (s < 0) return C.INK;
      if (s < 1) return lead;
      if (s < 2 && !arrived) return crest;                 // 퍼지는 동안 금 마루 2px
      if (!arrived || fa <= 1) {
        const cl = Math.floor(((ang + Math.PI) / TAU) * segN * 0.5);
        if (rand(seed, cl, 41) < 0.35) {
          const cs = 3 + rand(seed, cl, 42) * Math.max(0, wl - 4);
          if (s >= cs && s < cs + 1.4) return C.RH;
          if (s >= cs + 1.4 && s < cs + 2.4) return C.INK;
        }
      }
      if (s < 2.2) return wl < 2.2 ? C.INK : mid;
      if (s < wl * 0.55) return hot >= 2 ? (gap ? 0 : C.RD) : C.R;
      if (s < wl) return gap ? 0 : C.RD;
      if (s < wl + 1) return gap ? 0 : C.INK;
    });
  }

  // ⑤ 식은 테(f9~): 점선(적 → 짙은 적) + 큰 균열 끝마다 금 점(범위 기억)
  if (arrived && fa >= 4) {
    const per = Math.max(28, Math.round(r * 0.9));
    const col = fa <= 5 ? C.R : C.RD;
    p.shade(-r - 2, -r - 2, r + 2, r + 2, (x, y) => {
      const d = Math.hypot(x, y);
      if (d > r + 0.5 || d < r - 1.5) return;
      const g = Math.floor(((Math.atan2(y, x) + Math.PI) / TAU) * per * 2);
      if (g % 4 >= 2 - (fa >= 7 ? 1 : 0)) return;
      return d >= r - 0.5 ? C.INK : col;
    });
    if (fa <= 6) for (const cr of CR) {
      if (!cr.main) continue;
      const x = Math.round(Math.cos(cr.a) * (r - 1)), y = Math.round(Math.sin(cr.a) * (r - 1));
      const c = (fa + (cr.a * 3 | 0)) % 2 ? C.Y : C.YH;
      p.px(x, y, c); p.px(x + 1, y, C.Y); p.px(x - 1, y, C.Y); p.px(x, y - 1, C.Y); p.px(x, y + 1, C.INK);
    }
  }

  // ⑥ 바위 가시(테 충돌, f5~f10): 테를 따라 땅이 날카롭게 솟는다(위로). 2~3개씩 무리, 비대칭 날 모양(왼 면 밝음·오른 면 그늘·
  //    가운데 능선), 끝 백열·금 → 식으며 낮아지고 무너져 조각이 굴러 떨어진다.
  if (arrived && fa <= 5) {
    const NG = Math.round(clamp(r / 11, 12, 30));          // 무리 수
    const grow = [0.6, 1, 1, 0.8, 0.5, 0.25][fa];
    const ks = clamp(r / 160, 0.85, 1.3);
    const list = [];
    for (let g = 0; g < NG; g++) {
      const ag = (g / NG) * TAU + (rand(seed, g, 51) - 0.5) * (TAU / NG) * 0.5;
      const n = 2 + (rand(seed, g, 52) < 0.45 ? 1 : 0);
      for (let j = 0; j < n; j++) {
        const lead = j === 0;
        const a = ag + (j === 0 ? 0 : (j === 1 ? -1 : 1) * lerp(5, 8, rand(seed, g, j, 53)) / r);
        const h = (lead ? lerp(16, 25, rand(seed, g, 54)) : lerp(7, 12, rand(seed, g, j, 55))) * ks * grow;
        list.push({ a, h: Math.round(h), wl: lead ? 4 : 2 + (j & 1), wr: lead ? 3 : 2, id: g * 4 + j, lead,
          dr: lead ? 0 : 1 + (j & 1) });               // 곁 가시는 조금 바깥(앞)에
      }
    }
    list.sort((u, v) => Math.sin(u.a) - Math.sin(v.a) || (u.lead ? -1 : 1));
    for (const S of list) {
      const { a, h, wl, wr } = S;
      if (h < 3) continue;
      const bx = Math.round(Math.cos(a) * (r + 1 + S.dr)), by = Math.round(Math.sin(a) * (r + 1 + S.dr));
      const lean = Math.cos(a) * 3 * (h / 18);             // 바깥으로 기울기
      const kink = Math.round(h * lerp(0.35, 0.6, rand(seed, S.id, 56)));   // 왼 면 꺾임(깨진 돌)
      for (let k = 0; k <= h; k++) {
        const u = k / h;
        const L = Math.round(wl * (1 - u) + (k === kink ? 1 : 0)), Rr = Math.round(wr * (1 - u) * (1 - u * 0.2));
        const cx = bx + Math.round(lean * u);
        const yy = by - k;
        for (let dx = -L - 1; dx <= Rr + 1; dx++) {
          let c;
          if (dx === -L - 1 || dx === Rr + 1) c = C.INK;
          else if (k >= h - 1) c = fa <= 1 ? C.YH : fa <= 2 ? C.Y : fa <= 3 ? C.RH : C.R;
          else if (k <= 1) c = C.RD;
          else if (dx === 0) c = fa <= 1 ? (u > 0.4 ? C.YH : C.Y) : fa <= 3 ? C.RH : C.R;
          else if (dx < 0) c = fa <= 2 ? (u > 0.5 ? C.Y : C.RH) : fa <= 3 ? C.RH : C.R;
          else c = fa <= 2 ? (dx === Rr && u < 0.7 ? C.RD : C.R) : C.RD;
          p.px(cx + dx, yy, c);
        }
      }
      for (let dx = -wl - 1; dx <= wr + 1; dx++) p.px(bx + dx, by + 1, C.INK);
      if (fa >= 3 && S.lead) {
        for (let q = 0; q < 2; q++) {
          const k = fa - 3, sd = q ? 1 : -1;
          const x = bx + sd * (wl + 2 + k * 2 + q), y = by - Math.round(h * (0.7 - q * 0.2)) + k * 3;
          p.px(x, y, k < 1 ? C.RH : C.R); p.px(x + 1, y, C.INK); p.px(x, y + 1, C.INK); p.px(x + 1, y + 1, C.INK);
        }
      }
    }
  }

  // ⑦ 균열 끝 V 파편(f5~f7)
  if (arrived && fa <= 2) {
    for (const cr of CR) {
      if (!cr.main) continue;
      const [ex, ey] = cr.pts[cr.pts.length - 1];
      const a = Math.atan2(ey, ex), ca = Math.cos(a), sa = Math.sin(a), nx = -sa, ny = ca;
      const L = [8, 12, 9][fa], c = [C.YH, C.Y, C.RH][fa];
      for (const sd of [-1, 1]) {
        const x0 = ex + nx * sd * 1.5, y0 = ey + ny * sd * 1.5;
        const x1 = x0 + (ca + nx * sd * 0.55) * L, y1 = y0 + (sa + ny * sd * 0.55) * L - fa;
        p.line(x0 + 1, y0 + 1, x1 + 1, y1 + 1, C.INK);
        p.line(x0, y0, x1, y1, c);
      }
    }
  }

  // ⑧ 테 불꽃·돌조각: 금 불티 획(머리 백열), 2px 돌조각(포물선)
  if (t >= EXP - 0.05) {
    const NK = Math.round(clamp(r / 4.5, 24, 64));
    for (let i = 0; i < NK; i++) {
      const t0 = EXP - 0.03 + rand(seed, i, 31) * 0.06, life = lerp(0.2, 0.34, rand(seed, i, 32));
      const u = (t - t0) / life;
      if (u < 0 || u >= 1) continue;
      const a = (i / NK) * TAU + rand(seed, i, 33) * (TAU / NK);
      const dist = r + 2 + ease.outQuad(u) * lerp(6, 17, rand(seed, i, 34));
      const hop = Math.sin(Math.PI * u) * lerp(4, 10, rand(seed, i, 35));
      const x = Math.round(Math.cos(a) * dist), y = Math.round(Math.sin(a) * dist - hop);
      if (i % 3 === 0) {
        if (u > 0.65) continue;
        const l = lerp(5, 2, u / 0.65);
        p.line(x - Math.cos(a) * l, y - Math.sin(a) * l + 1, x, y, u < 0.3 ? C.Y : C.RH);
        p.px(x, y, u < 0.35 ? C.YH : C.Y);
      } else if (i % 3 === 1 && u < 0.7) {
        p.px(x - 1, y, u < 0.3 ? C.Y : C.RH); p.px(x, y, u < 0.3 ? C.RH : C.R); p.px(x + 1, y, C.INK);
        p.px(x - 1, y + 1, C.INK); p.px(x, y + 1, C.INK); p.px(x + 1, y + 1, C.INK);
      } else {
        if (u < 0.65) { p.px(x, y, u < 0.3 ? C.RH : C.R); p.px(x + 1, y, C.INK); p.px(x, y + 1, C.INK); p.px(x + 1, y + 1, C.INK); }
        else p.px(x, y, C.INK);
      }
    }
  }

  // ⑨ 발밑 내리침 섬광(f0~f2): 십자 + 대각 빛살(게임에선 무당 몸 구멍에 대부분 가려진다)
  if (f <= 2) {
    const L = [20, 14, 8][f], c = [C.YH, C.Y, C.RH][f];
    for (let k = 0; k < 8; k++) {
      const a = (k / 8) * TAU, l = k % 2 ? L * 0.6 : L;
      p.line(Math.cos(a) * 3, Math.sin(a) * 3, Math.cos(a) * l, Math.sin(a) * l, c);
    }
    if (f === 0) p.circle(0, 0, 4.5, C.YH);
  }
}
