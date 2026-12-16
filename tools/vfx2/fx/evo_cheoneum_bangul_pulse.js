// 천음방울 공명(진화 M7, fx_ring vfx_cheoneum_pulse): 2박마다 하늘 소리가 공명 반경(res_r, 오라보다 1.7배 바깥)까지 울리고,
// 풀릴 기색 귀신을 끌어온다. 반경 o.r = 실제 공명 판정 반경(크기 사다리), 원 중심 = 무당 발.
// f0 뜨거운 첫 프레임: 공명 원 전체 = 안팎 먹 테 + 백·백·황백 3px 로 번쩍(어디까지 울리는지) + 원 위 작은 방울 8개 +
//    그 사이 안쪽을 가리키는 갈고리 '<'(먹 테 두른 2px) 16~24개.
// f1~f3 소리 띠(먹 테 + 백·황백·금 3px, 뒤 금 점선 셋)가 오라 끈 바깥(0.66 r)에서 공명 원까지 퍼진다 — 공명 원 자리는 금 점선으로 계속.
// f4 띠가 공명 원에 닿아 금 3px 고리로 굳고, 방울이 울리며 갈고리가 다시 켜진다.
// f5~f8 고리는 금 점선으로 식고, 두 겹 갈고리 '《' 가 무당 쪽으로 미끄러지며(끌어옴) 작아진다.
// 화면 640×360(카메라 앞질러 보기 32px) 밖이 되는 위·아래는 캔버스를 잘라 텍스처를 줄인다(반높이 ≤ 222).
import { TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, band, dotted, onRing, drawSmall, drawBig } from "./evo_cheoneum_bangul_lib.js";

const FPS = 20, N = 9, HALF_H = 222;

export const meta = {
  name: "Cheoneum resonance (evo M7)", desc: "Resonance wave of the evolved bell aura: the whole resonance circle flashes white-gold with inward hooks, a doubled white sound band sweeps out to it and sets into a gold ring, then the hooks slide inward (pull) and the ring cools to gold dots.",
  tags: ["nk2", "weapon_white", "aura", "ring", "one-shot", "evolution"], size: [460, 444], origin: [230, 222], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 216, seed: 3 },
};

export function frame(o) {
  const R = Math.round(o.r) + 10, H = Math.min(R, HALF_H);
  return { size: [R * 2, H * 2], origin: [R, H] };
}

/** 갈고리 수(원 둘레 약 80px 마다, 8의 배수 — 방울 8개 사이에 고르게) */
const hookN = (r) => Math.max(16, Math.round((TAU * r) / 80 / 8) * 8);

/**
 * 안쪽을 가리키는 갈고리 '<'(꼭짓점이 무당 쪽, 팔 45°). rr = 꼭짓점 반경, a = 각, len = 팔 옆 길이 px,
 * cols = 꼭짓점 안쪽 가장자리부터 1px 씩 바깥으로의 색, out = 바깥 먹 테. 거리장으로 칠해 어느 각도에서도 같은 두께·같은 모양.
 */
function hook(p, rr, a, len, cols, out) {
  const ux = Math.cos(a), uy = Math.sin(a), tx = -uy, ty = ux;
  const w = cols.length + (out ? 1 : 0), R = len + w + 2;
  const cx = ux * rr, cy = uy * rr;
  for (let iy = Math.floor(cy - R); iy <= Math.ceil(cy + R); iy++)
    for (let ix = Math.floor(cx - R); ix <= Math.ceil(cx + R); ix++) {
      const dx = ix + 0.5 - cx, dy = iy + 0.5 - cy;
      const rho = dx * ux + dy * uy, tau = dx * tx + dy * ty;
      if (Math.abs(tau) > len + 0.5) continue;
      const d = rho - Math.abs(tau);        // 0 = 안쪽 가장자리
      if (d < 0) continue;
      const k = Math.floor(d / Math.SQRT1_2 / 1.0);
      if (k < cols.length) { if (cols[k]) p.px(ix, iy, cols[k]); }
      else if (out && k === cols.length) p.px(ix, iy, C.OUT);
    }
}

/** 두꺼운 고리: band(rr, w) 바깥 줄부터 cols[L], 안팎 먹 테 */
function ringBand(p, rr, cols, outline) {
  if (outline) {
    for (const q of band(rr + 1, 1)) if (q.L === 0) p.px(q.x, q.y, C.OUT);
    for (const q of band(rr - cols.length, 1)) if (q.L === 0) p.px(q.x, q.y, C.OUT);
  }
  for (const q of band(rr, cols.length)) {
    const c = cols[q.L];
    if (c) p.px(q.x, q.y, c);
  }
}

/** 공명 원 위 방울 8개(방울 가족 표시 — 동서남북 큰 방울, 대각선 작은 방울): heat 0..2 */
function bells(p, r, heat, sw) {
  for (let i = 0; i < 8; i++) {
    const a = (i * TAU) / 8;
    const [ax, ay] = onRing(r, a);
    if (i % 2 === 0) drawBig(p, ax, ay, sw * (i % 4 ? 1 : -1), heat >= 2 ? 1 : 0, heat);
    else drawSmall(p, ax, ay, sw * (i % 4 === 1 ? 1 : -1), heat);
  }
}

// 소리 띠 앞머리(공명 반경 비) f1..f3
const LEAD = [0, 0.66, 0.84, 0.95];

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const r = Math.round(o.r), f = Math.floor(t * FPS + 1e-6);
  const nh = hookN(r), ha = (i) => ((i + 0.5) * TAU) / nh;
  if (f === 0) {
    // 번쩍: 공명 원 전체 = 먹 테 안팎 + 백·백·황백 3px, 안쪽 황백 점선, 갈고리 전부 백으로
    ringBand(p, r, [C.W, C.W, C.YH], true);
    dotted(p, r - 7, C.YH, (k) => k % 4 === 0);
    for (let i = 0; i < nh; i++) hook(p, r - 16, ha(i), 6, [C.W, C.YH], true);
    bells(p, r, 2, 0);
    return;
  }
  if (f <= 3) {
    // 소리 띠(먹 테 + 백·황백·금) + 뒤 금 점선 둘, 공명 원 자리는 금 점선으로 계속 보인다
    const lead = Math.round(r * LEAD[f]);
    ringBand(p, lead, f === 1 ? [C.W, C.W, C.YH] : [C.W, C.YH, C.Y], true);
    dotted(p, lead - 7, C.Y, (k) => k % 3 !== 2);
    dotted(p, lead - 12, C.YM, (k) => k % 3 === 0);
    if (f >= 2) dotted(p, lead - 17, C.YD, (k) => k % 4 === 0);
    dotted(p, r, f === 1 ? C.Y : C.YH, (k) => k % 4 < 2);
    bells(p, r, f === 3 ? 1 : 0, 0);
    return;
  }
  if (f === 4) {
    // 닿음: 공명 원이 금 띠로 굳고 방울이 울리며 갈고리가 켜진다
    ringBand(p, r, [C.YH, C.Y, C.YM], true);
    dotted(p, r - 6, C.Y, (k) => k % 3 !== 2);
    for (let i = 0; i < nh; i++) hook(p, r - 16, ha(i), 6, [C.W, C.YH, C.Y], true);
    bells(p, r, 2, 1);
    return;
  }
  // f5..f8: 고리가 식고 갈고리가 무당 쪽으로 미끄러진다(끌어옴), 두 겹 '《' 이 한 겹으로 줄어든다
  const k = f - 5;   // 0..3
  const ringC = [C.Y, C.YM, C.YM, C.YD][k];
  dotted(p, r, ringC, k === 0 ? (q) => q % 3 !== 2 : k === 1 ? (q) => q % 3 === 0 : (q) => q % 4 === 0);
  if (k === 0) dotted(p, r - 2, C.YM, (q) => q % 3 === 1);
  const pull = [7, 14, 20, 25][k], len = [6, 5, 4, 3][k];
  const c1 = [[C.W, C.YH, C.Y], [C.YH, C.Y], [C.Y, C.YM], [C.YM]][k];
  const c2 = [[C.Y, C.YM], [C.Y, C.YM], [C.YM], null][k];
  for (let i = 0; i < nh; i++) {
    hook(p, r - 16 - pull, ha(i), len, c1, k <= 1);
    if (c2) hook(p, r - 16 - pull + 6, ha(i), len - 1, c2, false);
  }
  if (k <= 1) bells(p, r, k === 0 ? 1 : 0, k === 0 ? -1 : 0);
}
