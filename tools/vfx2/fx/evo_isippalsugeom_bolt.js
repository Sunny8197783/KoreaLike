// 이십팔수검 낙뢰(M7, feel.fx_bolt = vfx_isippalsu_bolt): 별 표식 자리에 하늘의 별 하나가 번쩍이며 금빛 번개가 내리꽂히고,
// 발밑에서 판정 원(o.r = 실제 낙뢰 반경 px, 크기 사다리)까지 별빛 충격 고리가 퍼진다. 고리 위에 28수의 별 28개가 차례로 켜졌다
// 하나씩 꺼진다. 사인참사검 검기의 금 앞날·북두 별과 같은 집안(같은 6색), 진화라서 더 크고 뜨겁게.
//   f0  판정 원 전체 2px 황백 테(어디까지 닿는지) + 하늘 별 → 땅까지 4px 금 번개 + 발밑 8줄기 섬광
//   f1  번개 3px, 갈래 둘, 별빛 충격 띠가 퍼지기 시작
//   f2  번개 꺼짐(잔광 점선) — f3 한 번 더 번쩍(가는 번개) — f4~ 끊어진 잔광
//   f2~f4 충격 띠가 판정 테에 닿는다 → 테 위 28 별이 띠를 따라 켜짐 → f6~f12 반짝이다 하나씩 꺼지고 테는 점선으로 식는다
//   불티가 판정 안쪽으로 튀고, 발밑 별 낙인이 붉게 식는다.
// 기점 = 낙뢰 중심(땅). 6색: 먹 · 적 3단 · 황 · 황백.
import { clamp, lerp, rand, TAU, ease } from "../../vendor/pixelfx/src/core/index.js";
import { C, star, boltPath, drawPath, MANSIONS, mansionAng, isHead } from "./evo_isippalsugeom_lib.js";

const FPS = 20, N = 13, EXP = 0.18;   // EXP: 충격 띠가 판정 테에 닿는 시간

const boltH = (r) => Math.round(58 + r * 0.35);

export const meta = {
  name: "Isippalsu star bolt (M7)",
  desc: "A star flashes overhead and a gold-hot bolt drops onto the mark; a star-lit shock ring runs out to the true hit radius, lighting the 28 mansion stars around it one by one, then they twinkle out as the rim cools.",
  tags: ["nk2", "weapon_red", "evolution", "lightning", "one-shot"], size: [120, 150], origin: [60, 100], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 48, seed: 28 },
};

export function frame(o) {
  const R = Math.round(o.r) + 3, H = boltH(o.r) + 7;
  return { size: [R * 2 + 1, H + R + 1], origin: [R, H] };
}

export function draw(p, t, o) {
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const r = Math.round(o.r), seed = o.seed;
  const H = boltH(r);
  const path = boltPath(H, seed, 0);
  const off = rand(seed, 77) * TAU;

  // ① 판정 테(바닥 원): f0 2px 황백 실선 + 먹 받침 → 충격 띠가 닿은 뒤 적 1px → 점선으로 식음
  const rf = r * ease.outQuad(clamp(t / EXP));
  p.shade(-r - 2, -r - 2, r + 2, r + 2, (x, y) => {
    const d = Math.hypot(x, y);
    if (d > r + 1 || d < r - 3) return;
    const a = Math.atan2(y, x);
    const g = Math.floor(((a + Math.PI) / TAU) * Math.round(r * 1.6));
    if (f === 0) return d >= r ? C.OUT : d >= r - 1 ? C.YH : d >= r - 2 ? C.Y : 0;
    if (f === 1) { if (d >= r) return C.OUT; return d >= r - 1 ? (g % 3 === 2 ? 0 : C.Y) : 0; }
    if (d < r - 1 || d >= r) return;
    const L = Math.floor(((a + Math.PI) / TAU) * Math.round(r * 2 * Math.PI));   // 테 위 px 순번(긴 토막 점선)
    if (f <= 4) return rf >= r - 1 ? C.RH : L % 6 < 3 ? C.R : 0;
    if (f <= 7) return L % 7 < 5 ? C.R : 0;
    if (f <= 10) return L % 8 < 3 ? C.RD : 0;
    return;
  });

  // ② 별빛 충격 띠: 중심에서 판정 테까지(f1~f4). 앞 1px 황백/황, 뒤 1px 적 밝음, 그 뒤 토막 난 적.
  if (f >= 1 && f <= 4 && rf > 4) {
    const lead = f <= 2 ? C.YH : C.Y, mid = f <= 2 ? C.Y : C.RH, tail = f <= 2 ? C.RH : C.R;
    p.shade(-rf - 1, -rf - 1, rf + 1, rf + 1, (x, y) => {
      const d = Math.hypot(x, y);
      if (d > rf || d < rf - 4) return;
      const a = Math.atan2(y, x);
      const e = rf - d;
      if (e < 0) return;
      if (e < 1) return lead;
      if (e < 2) return mid;
      if (e < 3) return (Math.floor(((a + Math.PI) / TAU) * rf * 2 * Math.PI) % 6 < 4) ? tail : 0;
    });
  }

  // ③ 28수 별: 판정 테 안쪽 2px. 띠가 지나가면 켜지고(첫 프레임 큰 별), 반짝이다 하나씩 꺼진다.
  const rs = r - 4;
  for (let k = 0; k < MANSIONS; k++) {
    const a = mansionAng(k, off);
    const X = Math.round(Math.cos(a) * rs), Y = Math.round(Math.sin(a) * rs);
    const on = Math.min(4, Math.floor(EXP * FPS) + (k % 2));           // 테에 닿을 때(f3~f4)
    const out = 7 + Math.floor(rand(seed, k, 5) * 4);                   // f7~f10 사이 하나씩 꺼짐
    if (f < on || f > out) continue;
    const age = f - on, head = isHead(k);
    if (f === out) { star(p, X, Y, 1, C.R, C.RD); continue; }
    if (age === 0) { star(p, X, Y, head ? 3 : 1, C.YH, C.Y, head ? 1 : 0); continue; }
    const tw = (f + k * 3) % 4 === 0;
    if (head) star(p, X, Y, tw ? 2 : 1, C.YH, tw ? C.Y : C.RH);
    else star(p, X, Y, 1, tw ? C.YH : C.Y, tw ? C.Y : f >= out - 1 ? C.RD : C.R);
  }

  // ④ 불티: 발밑에서 바깥으로 튀어 판정 안에서 식는다(f1~f8). 속도로 늘어난 2px 줄.
  for (let i = 0; i < 12; i++) {
    const t0 = 0.05 + rand(seed, i, 11) * 0.06;
    const life = lerp(0.2, 0.34, rand(seed, i, 12));
    const q = (t - t0) / life;
    if (q < 0 || q >= 0.82) continue;
    const a = (i / 12) * TAU + (rand(seed, i, 13) - 0.5) * 0.5;
    const D = (r - 6) * lerp(0.55, 0.95, rand(seed, i, 14));
    const d1 = 3 + D * ease.outCubic(q), d0 = 3 + D * ease.outCubic(Math.max(0, q - 0.12));
    const c = q < 0.3 ? C.YH : q < 0.55 ? C.Y : q < 0.8 ? C.RH : C.R;
    p.line(Math.cos(a) * d0, Math.sin(a) * d0 * 0.9, Math.cos(a) * d1, Math.sin(a) * d1 * 0.9, c);
  }

  // ⑤ 발밑 별 낙인: 8줄기 섬광(f0~f1) → 작은 별 무늬가 황 → 적 → 짙은 적으로 식음(f2~f11)
  if (f === 0) {
    const L = Math.round(clamp(r * 0.42, 14, 28)), Ld = Math.round(L * 0.45);
    for (let d = -L; d <= L; d++) {
      const c = Math.abs(d) < L * 0.5 ? C.YH : C.Y;
      p.px(d, 0, c);
      if (Math.abs(d) <= Math.round(L * 0.55)) p.px(0, d, c);
      if (Math.abs(d) < L * 0.3) { p.px(d, -1, C.Y); p.px(d, 1, C.Y); }
    }
    for (let d = 1; d <= Ld; d++) for (const [sx, sy] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) p.px(sx * d, sy * d, d < Ld * 0.6 ? C.Y : C.RH);
    p.circle(0, 0, 3.2, C.YH);
  } else if (f === 1) {
    const L = Math.round(clamp(r * 0.26, 9, 18));
    for (let d = -L; d <= L; d++) { const c = Math.abs(d) < 3 ? C.YH : Math.abs(d) < L * 0.6 ? C.Y : C.RH; p.px(d, 0, c); if (Math.abs(d) < L * 0.6) p.px(0, d, c); }
    for (let d = 1; d <= 4; d++) for (const [sx, sy] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) p.px(sx * d, sy * d, d < 3 ? C.Y : C.RH);
    p.circle(0, 0, 2.2, C.YH);
  } else if (f <= 11) {
    // 땅에 남은 여덟 갈래 별 낙인(먹 테 + 식는 심)
    const c0 = f <= 3 ? C.Y : f <= 5 ? C.RH : f <= 8 ? C.R : C.RD;
    const arm = f <= 6 ? 4 : f <= 9 ? 3 : 2;
    for (let d = 1; d <= arm; d++) {
      p.px(d, 0, c0); p.px(-d, 0, c0); p.px(0, d, c0); p.px(0, -d, c0);
      if (d <= arm - 2) { p.px(d, d, c0); p.px(-d, d, c0); p.px(d, -d, c0); p.px(-d, -d, c0); }
    }
    p.px(0, 0, f <= 5 ? C.YH : c0);
    for (const [dx, dy] of [[arm + 1, 0], [-arm - 1, 0], [0, arm + 1], [0, -arm - 1]]) p.px(dx, dy, C.OUT);
  }

  // ⑥ 번개: 하늘 별 → 땅. f0 4px(황·황백·황백·황) · f1 3px + 갈래 · f2 잔광 점선 · f3 가는 재번쩍 · f4~f5 끊어진 적 잔광
  if (f === 0) {
    drawPath(p, path, -2, C.OUT); drawPath(p, path, 3, C.OUT);
    drawPath(p, path, -1, C.Y); drawPath(p, path, 2, C.Y);
    drawPath(p, path, 0, C.YH); drawPath(p, path, 1, C.YH);
  } else if (f === 1) {
    drawPath(p, path, -1, C.RH); drawPath(p, path, 1, C.Y);
    drawPath(p, path, 0, C.YH);
  } else if (f === 2) {
    drawPath(p, path, 0, C.R, (j) => j % 2 === 0);
  } else if (f === 3) {
    drawPath(p, path, -1, C.RH, (j) => j > path.length * 0.3); drawPath(p, path, 0, C.Y);
  } else if (f <= 5) {
    drawPath(p, path, 0, f === 4 ? C.R : C.RD, (j) => (j + f) % 3 !== 0 && j > (f - 3) * 2);
  }
  // 갈래(f0~f1, f3): 번개 중간에서 비스듬히 아래로
  if (f <= 1 || f === 3) {
    for (let b = 0; b < 2; b++) {
      const j = Math.floor(path.length * (0.35 + 0.25 * b));
      if (j < 1 || j >= path.length - 1) continue;
      const [x0, y0] = path[j];
      const sd = b ? 1 : -1, L = lerp(7, 12, rand(seed, b, 21));
      const xm = x0 + sd * L * 0.5, ym = y0 + L * 0.45, x1 = x0 + sd * L, y1 = y0 + L * 0.7 + 3;
      const c = f === 0 ? C.YH : f === 1 ? C.Y : C.RH;
      if (f === 3 && b === 0) continue;
      p.line(x0, y0, xm, ym, c); p.line(xm, ym, x1, y1, f === 0 ? C.Y : C.RH);
    }
  }
  // 하늘 별(번개가 떨어지는 별자리 별): f0 큰 8각 → 작아지며 반짝 → f6 사라짐
  const sArm = [5, 4, 3, 3, 2, 1][f] ?? 0;
  if (sArm > 0) star(p, 0, -H, sArm, C.YH, f <= 1 ? C.Y : C.RH, f <= 1 ? 2 : f <= 3 ? 1 : 0, f <= 1 ? C.Y : C.RH);

  // ⑦ 위로 오르는 금 불씨(f3~f13): 발밑에서 천천히 떠올라 식는다
  for (let i = 0; i < 5; i++) {
    const t0 = 0.14 + i * 0.04, q = (t - t0) / 0.36;
    if (q < 0 || q >= 1) continue;
    const x = Math.round((rand(seed, i, 41) - 0.5) * r * 0.7 + Math.sin(q * 5 + i) * 1.5);
    const y = Math.round(-2 - q * lerp(14, 26, rand(seed, i, 42)) + (rand(seed, i, 43) - 0.5) * r * 0.4);
    p.px(x, y, q < 0.35 ? C.YH : q < 0.65 ? C.Y : C.RH);
    p.px(x, y + 1, q < 0.35 ? C.Y : q < 0.65 ? C.RH : C.R);
  }
}
