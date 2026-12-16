// 오방진 발동(진화, M7): 진이 짜이는 순간. 반경 o.r = 실제 판정 반경(크기 사다리), 원샷. 중심 = 진 가운데(무당 발).
// 바탕 오방기 꽂힘(판정 원 흰 섬광 → 금 톱니가 돋음)을 진 전체로 키운 것.
//  f0   : 판정 원 전체 흰 2px(바깥 먹 · 안쪽 금) + 안에 그린 마름모 진 · 십자가 흰빛으로 한 번에 + 네 방위 기둥 자리에 하늘에서 흰 빛기둥.
//  f1~2 : 테 금 실선, 띠가 흰빛으로 차고 빛기둥이 가늘어진다. 기둥 자리마다 땅 충격 고리.
//  f2~7 : 흰 앞머리(띠 · 톱니가 흰빛) + 금 꼬리가 동 → 남 → 서 → 북으로 테를 한 바퀴 돈다(진이 닫힌다). 밑에는 장판 루프가 이미 깔려 있다.
//         마름모 진 · 십자는 금 → 점선으로 식는다.
//  f3~13: 기둥 자리에서 금·흰 불티가 튀어 올랐다 떨어지고, 충격 고리가 퍼지며 걷힌다(장판 루프가 이어받는다).
// 6색: 먹 · 동 청록 · 남 적 · 황(금) · 서 백 · 북 먹 보라.
import { clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { NC, sector, SECT_COL, dims } from "./evo_obangjin_lib.js";

const FPS = 20, N = 14, END = N / FPS;

export const meta = {
  name: "Obangjin cast (evo, M7)",
  desc: "The formation snaps shut: a white full-circle flash at the true hit radius with the inscribed diamond and cross drawn in light, white light pillars striking the four direction spots, the compass band sweeping in east-south-west-north behind a white head, flame teeth sprouting, ground shock rings and gold sparks at each pillar spot.",
  tags: ["nk2", "impact", "weapon_white", "evolution", "flag", "one-shot"], size: [214, 214], origin: [107, 107], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { r: 104, seed: 11 },
};

export function frame(o) {
  const R = Math.round(o.r) + 4;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const r = Math.round(o.r), seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const { BW, TD, K, RIN } = dims(r);
  // 네 기둥 자리에서 흰 앞머리 넷이 동시에 시계 방향으로 다음 기둥까지 테를 달린다(f2 → f7, 1/4 바퀴씩) → 진이 닫힌다.
  // 장판 루프가 0.1초부터 밑에 깔리므로 띠를 새로 칠하지 않고, 앞머리(흰 띠 · 흰 톱니)와 지난 프레임부터 지금까지 지나온 금 꼬리만 얹는다.
  const hq = (ff) => (ff < 2 ? 0 : ease.outQuad(Math.min(1, (ff - 1) / 5)) * (Math.PI / 2));
  const run = f >= 2 && f <= 6;
  const hNow = hq(f), hPrev = hq(f - 1);
  const R = r + 3;

  p.shade(-R, -R, R, R, (x, y) => {
    const d = Math.hypot(x, y), a = Math.atan2(y, x), e = r - d;
    if (e < -1.5) return;
    const sc = SECT_COL[sector(a)];
    const aw = ((a % TAU) + TAU) % TAU;                 // 동 0 → 남 π/2 → … (시계 방향)
    // 가장 가까운 앞머리 뒤로 호 길이(라디안): 2 흰 앞머리(8px) · 1 금 꼬리(지난 프레임 자리까지)
    let hd = 0;
    if (run) {
      const bh = ((hNow - aw) % (Math.PI / 2) + Math.PI / 2) % (Math.PI / 2);
      if (bh * d < 8) hd = 2;
      else if (bh < hNow - hPrev + 4 / Math.max(d, 1)) hd = 1;
    }
    // ── 테 ──
    if (f === 0) {
      if (e < -0.5) return NC.OUT;
      if (e < 1.5) return NC.W;
      if (e < 2.5) return NC.C;
      if (e < 3.5 + BW) return;                         // 띠 자리는 비워 흰 고리가 홀로 또렷하게
    } else if (f <= 2) {
      if (e < -0.5) return NC.OUT;
      if (e < 0.5) return NC.W;
      if (e < 0.5 + BW) return f === 1 ? NC.W : (hd ? NC.W : NC.C);
      if (e < 1.5 + BW) return NC.C;
      if (e < 2.5 + BW) return NC.OUT;
    } else if (f <= 9) {
      if (e < -0.5) return;
      if (e < 1.5 + BW) {
        if (hd === 2) return NC.W;
        if (hd === 1) return e < 0.5 || e >= 0.5 + BW ? NC.W : NC.C;
        if (e < 0.5 && f <= 5) return NC.W;              // 판정 끝은 f5 까지 흰빛으로 남는다
        return;
      }
    }
    // ── 앞머리가 지나가는 톱니는 흰빛으로 돋는다 ──
    if (hd && f >= 2) {
      const eT = e - (2.5 + BW);
      const s = ((a + Math.PI) / TAU) * K, q = s - Math.floor(s);
      const gr = hd === 2 ? 1.25 : 1;
      const h = TD * gr * (1 - Math.abs(2 * q - 1));
      if (eT >= 0 && eT < h) return hd === 2 ? NC.W : NC.C;
      if (eT >= h && eT < h + 1 && h > 1) return NC.OUT;
    }
    // ── 진 마름모 · 십자(f0 흰 · f1~2 금 실선 · f3~6 금 점선으로 식음) ──
    if (f <= 6 && d <= RIN + (f === 0 ? TD + 2 : 0)) {
      const onD = Math.abs(Math.abs(x) + Math.abs(y) - r) < 0.5;
      const ax = Math.abs(x), ay = Math.abs(y);
      const onX = (ay < 0.6 || ax < 0.6) && d > r * 0.2;
      if (onD || onX) {
        if (f === 0) return NC.W;
        if (f <= 2) return onX ? (f === 1 ? NC.W : sc) : (f === 1 ? NC.W : NC.C);
        const k = Math.floor(onD ? (ax + 0.5) : d);
        const keep = f <= 4 ? k % 3 !== 2 : k % 5 === 0;
        if (keep) return onX ? sc : NC.C;
      } else if (f <= 2 && Math.abs(Math.abs(x) + Math.abs(y - 1) - r) < 0.5 && !(Math.abs(y - 1) < 0.6)) {
        return NC.OUT;                                  // 마름모 아래 먹 그림자(무리 위에서 선을 지킨다)
      }
    }
  });

  // ── 네 방위 기둥 자리: 하늘에서 내리꽂히는 빛기둥(f0~2) · 땅 충격 고리(f1~8) · 불티 ──
  for (let k = 0; k < 4; k++) {
    const ang = (k * Math.PI) / 2;
    const cx = Math.round(Math.cos(ang) * r), cy = Math.round(Math.sin(ang) * r);
    const col = SECT_COL[k];
    if (f <= 2) {
      const top = cy - [46, 30, 14][f];
      const hw = [1, 0, 0][f];
      for (let y = top; y <= cy; y++) {
        for (let x = -hw; x <= hw + 1; x++) p.px(cx + x, y, NC.W);
        p.px(cx - hw - 1, y, f === 0 ? NC.C : col); p.px(cx + hw + 2, y, f === 0 ? NC.C : col);
        if (f === 0) { p.px(cx - hw - 2, y, NC.OUT); p.px(cx + hw + 3, y, NC.OUT); }
      }
      // 땅에 닿은 별
      const arm = [8, 6, 3][f];
      for (let j = 1; j <= arm; j++) {
        const c = j <= 3 ? NC.W : j <= 5 ? NC.C : col;
        p.px(cx + 1 + j, cy, c); p.px(cx - j, cy, c);
        if (j <= arm / 2) { p.px(cx, cy - j, c); p.px(cx + 1, cy + Math.ceil(j / 2), c); }
      }
    }
    if (f >= 1 && f <= 9) {
      const q = (f - 1) / 8;
      const rx = lerp(6, 22, ease.outCubic(q)), ry = rx * 0.4;
      const c = q < 0.25 ? NC.W : q < 0.6 ? NC.C : col;
      p.shade(cx - rx - 1, cy - ry - 1, cx + rx + 1, cy + ry + 1, (x, y) => {
        const qq = Math.hypot((x - cx) / rx, (y - cy) / ry);
        if (Math.abs(qq - 1) * Math.min(rx, ry * 2.5) < 0.55) {
          if (q > 0.6 && (Math.floor((Math.atan2(y - cy, x - cx) + Math.PI) * 4) % 2 === 0)) return;
          return c;
        }
      });
    }
    // 불티: 위로 튀었다 떨어진다
    for (let i = 0; i < 7; i++) {
      const t0 = 0.05 + rand(seed, k, i, 1) * 0.08, life = 0.3 + rand(seed, k, i, 2) * 0.25;
      const q = (t - t0) / life;
      if (q < 0 || q > 1) continue;
      const dir = (rand(seed, k, i, 3) - 0.5) * 2;
      const vx = dir * lerp(10, 26, rand(seed, k, i, 4));
      const vy = -lerp(18, 34, rand(seed, k, i, 5));
      const tt = q * life;
      const sx = cx + vx * tt * 1.4, sy = cy + vy * tt + 70 * tt * tt;
      const c = q < 0.3 ? NC.W : q < 0.7 ? NC.C : col;
      p.px(Math.round(sx), Math.round(sy), c);
      if (q < 0.55) p.px(Math.round(sx - vx * 0.03), Math.round(sy - (vy + 140 * tt) * 0.03), q < 0.3 ? NC.C : col);
    }
  }
}
