// 오방기 꽂힘(M7 재제작): 깃발이 하늘에서 내리꽂히는 순간. 반경 o.r = 실제 판정 반경(크기 사다리), 원샷.
// 그림 중심 = 판정 중심 = 깃대 발.
//  f0   : 판정 원 전체가 백 2px(바깥 먹 받침, 안쪽 금)로 번쩍 + 가운데로 내리꽂히는 빛 기둥 + 발에 흰 별.
//  f1~4 : 테 안쪽으로 금 화염각 톱니가 돋아나고(장판 루프와 같은 톱니) 테는 금 실선 → 점선으로 식는다.
//         발에서 금 빛살 여덟 줄이 땅을 따라 뻗고, 한지 흙먼지 뭉치가 둥글게 밀려나며 금 불티가 튄다.
//  f5~11: 톱니·빛살이 걷히고 먼지가 가라앉는다(장판 루프가 이어받는다).
// 6색(흰 무구): 먹 · 백 · 연황 · 황 · 한지 어둠 · 한지.
import { hex, clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), W: hex("#f2ece0"), YH: hex("#f5d66b"), Y: hex("#e8b931"), DK: hex("#857154"), DL: hex("#b29d76"),
};
const FPS = 20, N = 12, END = N / FPS;

export const meta = {
  name: "Obanggi plant (M7)",
  desc: "The banner stakes into the ground: a white full-circle flash at the true hit radius, a light pillar driving into the centre, gold flame teeth sprouting inside the rim, gold rays and sparks along the ground and a ring of paper-dust settling.",
  tags: ["nk2", "impact", "weapon_white", "flag", "one-shot"], size: [140, 140], origin: [70, 70], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { r: 66, seed: 9 },
};

export function frame(o) {
  const R = Math.round(o.r) + 3;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const K = Math.max(14, Math.round((TAU * r) / 12) & ~1);
  const TD = clamp(Math.round(r * 0.08), 4, 9);
  const BW = r >= 80 ? 3 : 2;
  const grow = f === 0 ? 0 : f <= 3 ? ease.outQuad(f / 3) : f <= 6 ? 1 : 1 - ease.inQuad((f - 6) / 4);
  const dustR = lerp(5, r * 0.45, ease.outCubic(clamp(t / 0.4)));
  const R = Math.round(r) + 2;

  p.shade(-R, -R, R, R, (x, y) => {
    const d = Math.hypot(x, y), a = Math.atan2(y, x), e = r - d;
    // ── 테 ──
    if (f <= 6) {
      if (f === 0) {
        if (e >= -1.5 && e < -0.5) return C.OUT;
        if (e >= -0.5 && e < 1.5) return C.W;
        if (e >= 1.5 && e < 2.5) return C.YH;
      } else if (e >= -0.5 && e < 0.5) {
        if (f <= 2) return f === 1 ? C.YH : C.Y;
        const kk = Math.floor(((a + Math.PI) / TAU) * r * 1.6);
        if (f <= 4 ? kk % 3 !== 2 : kk % 4 === 0) return C.Y;
      } else if (f <= 2 && e >= -1.5 && e < -0.5) return C.OUT;
    }
    // ── 돋아나는 화염각 톱니(금) ──
    if (grow > 0 && f <= 10) {
      const s = ((a + Math.PI) / TAU) * K, q = s - Math.floor(s);
      const h = TD * grow * (1 - Math.abs(2 * q - 1));
      const eT = e - 0.5;
      if (eT >= 0 && eT < BW * grow) return f <= 2 ? C.YH : C.Y;
      if (eT >= BW * grow && eT < BW * grow + h) return f <= 2 ? C.YH : q < 0.5 ? C.Y : C.DK;
    }
  });

  // ── 빛 기둥(f0~2): 하늘에서 발로 내리꽂힘 — f0 굵은 흰 기둥, f1 가늘어지며 위가 걷힘, f2 발에 남은 토막 ──
  if (f <= 2) {
    const top = -Math.min(r + 1, 72) * [1, 0.55, 0.22][f];
    const hw = [1, 1, 0][f];
    for (let y = Math.round(top); y <= 0; y++) {
      for (let x = -hw; x <= hw; x++) p.px(x, y, C.W);
      p.px(-hw - 1, y, f === 0 ? C.YH : C.Y); p.px(hw + 1, y, f === 0 ? C.YH : C.Y);
      p.px(-hw - 2, y, C.OUT); p.px(hw + 2, y, C.OUT);
    }
  }
  // ── 흙먼지 뭉치: 발에서 바깥으로 밀려나며 가라앉는다 ──
  if (f >= 1 && f <= 10) {
    const NP = Math.round(clamp(r / 6, 8, 18));
    for (let i = 0; i < NP; i++) {
      const a = (i / NP) * TAU + rand(seed, i, 31) * 0.4;
      const dd = dustR * lerp(0.75, 1.05, rand(seed, i, 32));
      const pr = Math.max(0, lerp(2.6, 3.6, rand(seed, i, 33)) * (1 - ease.inQuad(clamp((t - 0.05) / 0.5))));
      if (pr < 0.8) continue;
      const cx = Math.cos(a) * dd, cy = Math.sin(a) * dd - (f <= 4 ? 1 : 0);
      p.shade(cx - pr - 1, cy - pr - 1, cx + pr + 1, cy + pr + 1, (x, y) => {
        const q = Math.hypot(x - cx, (y - cy) * 1.25);
        if (q > pr) return;
        return y - cy < -pr * 0.25 ? C.DL : C.DK;
      });
    }
  }
  // ── 발 별(f0~2) ──
  if (f <= 2) {
    const arm = [7, 5, 3][f];
    for (let k = 1; k <= arm; k++) {
      const c = k <= 2 ? C.W : k <= 4 ? C.YH : C.Y;
      p.px(k, 0, c); p.px(-k, 0, c); p.px(0, Math.ceil(k / 2), c);
      if (k <= 3) { p.px(k * 0.7, k * 0.35, c); p.px(-k * 0.7, k * 0.35, c); p.px(k * 0.7, -k * 0.35, c); p.px(-k * 0.7, -k * 0.35, c); }
    }
    p.px(0, 0, C.W);
  }
  // ── 금 빛살 여덟 줄(땅을 따라) ──
  if (f >= 1 && f <= 7) {
    const q = (f - 1) / 6;
    for (let i = 0; i < 8; i++) {
      const a = (i * TAU) / 8 + 0.2;
      const L1 = r * lerp(0.22, 0.36, rand(seed, i, 2)) * ease.outQuad(Math.min(1, q * 2.2));
      const L0 = r * 0.06 + L1 * ease.inQuad(q);
      const ca = Math.cos(a), sa = Math.sin(a);
      p.line(ca * L0, sa * L0, ca * L1, sa * L1, (u) => (u > 0.7 ? C.YH : q > 0.6 ? C.DK : C.Y));
    }
  }
  // ── 금 불티 ──
  const NS = Math.round(clamp(r / 5, 8, 22));
  for (let i = 0; i < NS; i++) {
    const t0 = 0.03 + rand(seed, i, 1) * 0.08, life = 0.18 + rand(seed, i, 2) * 0.2, q = (t - t0) / life;
    if (q < 0 || q > 1) continue;
    const a = rand(seed, i, 3) * TAU;
    const dist = ease.outCubic(q) * r * lerp(0.3, 0.7, rand(seed, i, 4));
    const hop = -Math.sin(Math.PI * q) * lerp(4, 12, rand(seed, i, 5));
    const x0 = Math.cos(a) * dist, y0 = Math.sin(a) * dist + hop;
    p.px(x0, y0, q < 0.35 ? C.W : q < 0.7 ? C.YH : C.Y);
    if (q < 0.5) p.px(x0 - Math.cos(a) * 1.2, y0 - Math.sin(a) * 1.2, C.Y);
  }
}
