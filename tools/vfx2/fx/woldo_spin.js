// 월도 회전(M7 재제작 2판): 언월도(偃月刀) 한 자루가 무당 둘레를 한 바퀴 넘게 휘돈다. 반경 o.r = 실제 판정 반경(크기 사다리).
// 그림 중심 = 판정 중심(발). 날 끝이 정확히 r 을 긋는다(그림 끝 = 판정 끝).
//  f0   : 판정 원 전체가 황백 1px(바깥 먹 받침)로 번쩍 + 금빛 날이 하얗게 달아 나타난다.
//  f1~4 : 붉은 자루 끝 금 초승달 날이 시계 방향으로 쓸고, 날 뒤로 '초승달' 잔상(머리 굵고 꼬리 뾰족, 금 테 + 적 몸 + 속도 결)
//         이 최대 220° 만 따라온다 — 고리 띠가 아니라 달 모양. 날 끝에서 금 불꽃이 바깥으로 튄다.
//  f5~9 : 날이 조금 더 밀려가며 사라지고, 잔상은 꼬리부터 걷히며 가늘어져 금빛 초승달(月)로 남았다가 꺼진다. 원 위에 반짝임.
// 6색: 먹 #1a1a1a · 적 #8c1f22 #c8322d · 황 #a97c1b #e8b931 #fff1b8.
import { hex, clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"),
  GD: hex("#a97c1b"), Y: hex("#e8b931"), YH: hex("#fff1b8"),
};
const FPS = 20, N = 10, END = N / FPS;
const SWEEP = 0.24;          // 한 바퀴(+) 쓸기 시간
const TURN = 1.1;            // 쓰는 바퀴 수
const DRIFT = 0.22;          // 쓸고 난 뒤 날이 더 밀려가는 각(rad)
const SPAN_MAX = TAU * 0.6;  // 잔상 최대 길이: 초승달로 보이게(고리 띠 금지)
const A0 = -Math.PI / 2;     // 12시에서 시작

export const meta = {
  name: "Woldo spin (M7)",
  desc: "Crescent-moon glaive (eonwoldo) whirls once around the player at the true hit radius: hot full-circle flash, gold blade on a red pole, a red crescent smear with a gold rim that resolves into a thin gold moon, gold sparks flung off the edge.",
  tags: ["nk2", "melee", "weapon_red", "spin", "one-shot"], size: [200, 200], origin: [100, 100], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { r: 79, seed: 7 },
};

const pad = (r) => Math.round(clamp(r * 0.2, 12, 30));
export function frame(o) {
  const R = Math.round(o.r) + pad(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const headAt = (t) => A0 + TAU * TURN * ease.outQuad(clamp((t + 0.01) / SWEEP)) + DRIFT * ease.outQuad(clamp((t - SWEEP) / (END - SWEEP)));

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const head = headAt(t);
  const swept = head - A0;
  const fade = clamp((t - SWEEP) / (END - SWEEP - 0.04));          // 0 쓰는 중 → 1 끝
  const hot = f === 0;

  // ── 크기(반경 비례) ──
  const L = clamp(r * 0.42, 22, 56);          // 날 길이(반지름 방향)
  const bw = clamp(r * 0.15, 7, 18);          // 날 폭(진행 방향)
  const curl = bw * 0.55;                     // 날 끝이 뒤로 휘는 정도(초승달 날)
  const Wmax = clamp(r * 0.2, 10, 22);        // 잔상 최대 두께
  const shaft0 = r * 0.3;                     // 자루 시작 반경(몸 가까이는 비움)

  // 잔상 각도 범위: [head - span, head]
  let span = Math.min(swept, SPAN_MAX);
  span *= 1 - ease.inQuad(fade) * 0.97;
  const thin = 1 - 0.72 * ease.outQuad(fade);   // 걷힐수록 가늘게
  const showBlade = t < SWEEP + 0.11;

  const nx = Math.cos(head), ny = Math.sin(head);   // 바깥
  const tx = -ny, ty = nx;                          // 진행 방향(각도 +)
  const gR = r - L;                                 // 날 밑(코등이) 반경

  // 속도 결: 잔상 안쪽 고정 반경 줄(밝은 결) — 줄마다 길이가 다르다
  const lines = [];
  for (let k = 0; k < 3; k++) lines.push({ e: Wmax * [0.55, 0.72, 0.86][k], len: lerp(0.2, 0.55, rand(seed, k, 11)) });

  const ye = (s) => bw * Math.sin(Math.PI * Math.pow(s, 0.8)) - curl * Math.pow(s, 2.6);
  const ys = (s) => -1 - curl * Math.pow(s, 2.6);
  const spike = (s) => Math.max(0, 1 - Math.abs(s - 0.24) / 0.09) * clamp(bw * 0.4, 3, 6);   // 등 가시(언월도 뒤 갈고리)

  const RR = r + pad(r);
  p.shade(-RR, -RR, RR, RR, (x, y) => {
    const d = Math.hypot(x, y);
    // ── 날 + 코등이 + 자루 (맨 위) ──
    if (showBlade) {
      const bx = x * nx + y * ny - gR;           // 날 밑에서 바깥쪽 거리
      const by = x * tx + y * ty;                // 진행 방향 거리
      if (bx > -1.3 && bx < L + 1.5 && Math.abs(by) < bw + curl + 5) {
        const s = bx / L;
        const sc = clamp(s, 0, 1);
        const e1 = ye(sc), s0 = ys(sc), s1 = s0 - spike(sc);
        const inB = s >= 0 && s <= 1 && by >= s1 && by <= e1;
        if (inB) {
          const de = e1 - by, ds = by - s0;
          if (hot) return ds < 1.1 ? C.Y : C.YH;
          if (de < 1.05) return C.YH;                                 // 날 끝 번쩍
          if (ds < 1.1) return C.GD;                                  // 등·가시
          if (sc < 0.3 && ds < (e1 - s0) * 0.45) return C.GD;          // 코등이 쪽 그늘
          return C.Y;
        }
        // 날 외곽선
        if (bx >= -1.3 && bx <= L + 1.4 && by >= s1 - 1.25 && by <= e1 + 1.25 && !(bx < 0 && by > -bw * 0.4 - 2.2 && by < bw * 0.5 + 1.2)) return C.OUT;
      }
      // 코등이(가로대): bx ∈ [-2.6, 0)
      if (bx >= -2.6 && bx < 0 && by > -bw * 0.4 - 1 && by < bw * 0.5) return hot ? C.YH : by > bw * 0.15 ? C.Y : C.GD;
      if (bx >= -3.8 && bx < 1 && by > -bw * 0.4 - 2.2 && by < bw * 0.5 + 1.2 && bx < 0) return C.OUT;
      // 자루
      const sx = x * nx + y * ny;
      if (sx > shaft0 && sx < gR - 2.6 && Math.abs(by) < 2.1) {
        if (Math.abs(by) >= 1.05) return C.OUT;
        if (sx > gR - 6.6 && sx < gR - 4.6) return C.GD;                 // 쇠고리(물미)
        return by >= 0 ? C.R : C.RD;
      }
    }
    // ── 초승달 잔상 ──
    if (d <= r + 1.6 && span > 0.03) {
      let back = head - Math.atan2(y, x);
      back -= Math.floor(back / TAU) * TAU;              // 0..2π 머리 뒤로
      if (back <= span) {
        const u = back / span;                           // 0 머리 → 1 꼬리
        const w = Math.max(1, Wmax * thin * Math.pow(1 - u, 1.25));
        const e = r - d;                                  // 바깥 테에서 안쪽 거리
        if (e < 0) return u < 0.85 && d <= r + 1.05 ? C.OUT : undefined;   // 바깥 먹 받침
        if (e <= w) {
          if (e < 1) return fade > 0.9 ? C.GD : u < 0.22 && fade < 0.3 ? C.YH : u < 0.7 || fade > 0.25 ? C.Y : C.R;
          if (e < 2.1 && w > 2.5) return u < 0.75 || fade > 0.4 ? C.Y : C.R;
          if (w - e < 1 && w > 4.5) return C.OUT;                         // 안쪽 먹 테
          const v = (w - e) / w;                                          // 0 안 → 1 밖
          let zone = v > 0.5 ? C.R : C.RD;
          for (const ln of lines) if (Math.abs(e - ln.e) < 0.5 && u < ln.len && e < w - 2) {
            zone = zone === C.RD ? C.R : C.RD;
            break;
          }
          if (fade > 0.55 && zone === C.RD) return;                       // 끝에는 몸이 비고 테만
          return zone;
        }
      }
    }
    // ── 판정 원 번쩍(f0 실선, f1 점선, f2 성긴 점선) ──
    if (f <= 2) {
      const dd = d - r;
      if (f === 0 && dd > -1.5 && dd <= -0.5) return C.Y;
      if (dd > -0.5 && dd <= 0.5) {
        if (f === 0) return C.YH;
        const k = Math.floor(((Math.atan2(y, x) + Math.PI) / TAU) * r * 2.2);
        if (f === 1 ? k % 3 !== 2 : k % 4 === 0) return C.Y;
      } else if (f === 0 && dd > 0.5 && dd <= 1.5) return C.OUT;
    }
  });

  // ── 불꽃: 날 끝에서 바깥·앞으로 튀는 획 ──
  const NS = Math.round(clamp(r / 3.5, 12, 40)), ks = Math.sqrt(r / 80);
  for (let i = 0; i < NS; i++) {
    const t0 = rand(seed, i, 1) * SWEEP * 0.95, life = 0.08 + rand(seed, i, 2) * 0.1, q = (t - t0) / life;
    if (q < 0 || q > 1) continue;
    const a = headAt(t0) - 0.05 - rand(seed, i, 5) * 0.2;
    const ca = Math.cos(a), sa = Math.sin(a);
    const sp = lerp(0.6, 1.2, rand(seed, i, 3));
    const dx = ca * 0.8 - sa * 0.6 * sp, dy = sa * 0.8 + ca * 0.6 * sp, dn = Math.hypot(dx, dy);
    const ux = dx / dn, uy = dy / dn;
    const r0 = r - rand(seed, i, 4) * 3;
    const dist = ease.outQuad(q) * lerp(12, 30, rand(seed, i, 6)) * ks;
    const x0 = ca * r0 + ux * (dist + 2), y0 = sa * r0 + uy * (dist + 2);
    const len = 1 + lerp(3, 6, rand(seed, i, 7)) * (1 - q);
    p.line(x0 - ux * len, y0 - uy * len, x0, y0, q < 0.45 ? C.Y : q < 0.8 ? C.GD : C.R);
    if (q < 0.4) p.px(x0, y0, C.YH);
  }
  // ── 날 끝 번쩍(쓰는 동안): 칼끝에 금 별 ──
  if (f >= 1 && t < SWEEP + 0.06) {
    const kx = nx * (r + 1) - tx * curl, ky = ny * (r + 1) - ty * curl;
    const arm = f <= 2 ? 3 : 2;
    for (let k = 1; k <= arm; k++) {
      const c = k === 1 ? C.YH : C.Y;
      p.px(kx + k, ky, c); p.px(kx - k, ky, c); p.px(kx, ky + k, c); p.px(kx, ky - k, c);
    }
    p.px(kx, ky, C.YH);
  }
  // ── 반짝임: 쓸고 난 원 위에 남는 금 십자 ──
  const NT = Math.round(clamp(r / 22, 3, 7));
  for (let i = 0; i < NT; i++) {
    const t0 = SWEEP - 0.04 + rand(seed, i, 21) * 0.14, q = (t - t0) / 0.1;
    if (q < 0 || q > 1) continue;
    const a = A0 + TAU * rand(seed, i, 22);
    const x0 = Math.round(Math.cos(a) * (r + 2)), y0 = Math.round(Math.sin(a) * (r + 2));
    const arm = q < 0.5 ? 2 : 1;
    p.px(x0, y0, C.YH);
    for (let k = 1; k <= arm; k++) {
      const c = k === 1 ? C.Y : C.GD;
      p.px(x0 + k, y0, c); p.px(x0 - k, y0, c); p.px(x0, y0 + k, c); p.px(x0, y0 - k, c);
    }
  }
}
