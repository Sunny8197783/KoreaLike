// 소금 결계 설치(M7, fx_cast): 무당이 굵은 소금 한 줌을 사방으로 뿌리면 판정 원(o.r, 크기 사다리) 위에 결정 울타리가 솟는다.
// 그림 중심 = 결계 중심(판정 중심). 끝 프레임은 지속 루프(sogeum_barrier)와 같은 자리·같은 결정이라 이어 붙는다.
//  f0   : 판정 원 전체가 흰 2px 테(안팎 먹)로 번쩍 + 가운데 손에서 흰 소금 터짐(어디까지 닿는지 첫 프레임에 보인다).
//  f1~3 : 소금 알갱이가 사방으로 곧게 날아가(속도 결) 둘레에 내려앉고, 원은 점선으로 남아 길을 잡는다.
//  f3~5 : 내려앉은 자리에서 결정이 톡 솟는다(조금 넘쳤다 자리 잡음). 솟는 순간 하얗게 달고 십자 반짝.
//  f5~7 : 결정 울타리가 서고 금빛 반짝임이 둘레를 따라 번진다. 바깥으로 튄 알갱이가 떨어진다.
import { clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, A0, pad, crystals, drawCrystal, glintOf, tipOf, xglint, star, saltLine } from "./sogeum_common.js";

const FPS = 16, N = 8, END = N / FPS;
const FLY = 0.12;           // 알갱이 비행 시간(전 둘레 도착)
const POP = 0.11;           // 결정이 솟기 시작하는 시각(+각자 지연)

export const meta = {
  name: "Sogeum barrier cast (M7)",
  desc: "A fist of coarse salt is thrown out in every direction: a hot white circle at the true barrier radius, grains streak out and land on it, and a fence of salt crystals pops up and glints, matching the barrier loop.",
  tags: ["nk2", "weapon_white", "barrier", "cast", "one-shot"], size: [180, 180], origin: [90, 90], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { r: 79, seed: 11 },
};

export function frame(o) {
  const R = Math.round(o.r) + pad(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

// 결정마다 솟는 시각: 둘레를 한 바퀴 도는 짧은 물결(0.06s) + 작은 흔들림
const popAt = (cr, seed) => POP + (((cr.a - A0 + TAU) % TAU) / TAU) * 0.07 + rand(seed, cr.i, 61) * 0.02;

function ringBand(p, r, f) {
  // f0: 흰 2px 테 + 안팎 먹. f1: 흰 점선. f2: 성긴 점선
  const n = Math.ceil(TAU * (r + 2) * 1.6);
  for (let k = 0; k < n; k++) {
    const a = (TAU * k) / n, ca = Math.cos(a), sa = Math.sin(a);
    const pa = Math.floor(((a + Math.PI) / TAU) * r * 2.2);
    if (f === 0) {
      p.px(Math.round(ca * (r + 1)), Math.round(sa * (r + 1)), C.OUT);
      p.px(Math.round(ca * (r - 2)), Math.round(sa * (r - 2)), C.OUT);
    }
  }
  for (let k = 0; k < n; k++) {
    const a = (TAU * k) / n, ca = Math.cos(a), sa = Math.sin(a);
    const pa = Math.floor(((a + Math.PI) / TAU) * r * 2.2);
    if (f === 0) {
      p.px(Math.round(ca * r), Math.round(sa * r), C.WH);
      p.px(Math.round(ca * (r - 1)), Math.round(sa * (r - 1)), pa % 7 === 0 ? C.GL : C.LT);
    } else if (f === 1 ? pa % 3 !== 2 : pa % 4 === 0) p.px(Math.round(ca * r), Math.round(sa * r), f === 1 ? C.LT : C.MD);
  }
}

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const list = crystals(r, seed);

  // ── 판정 원 번쩍(f0~2) ──
  if (f <= 2) ringBand(p, r, f);

  // ── 가운데 손: 소금 터짐(f0 흰 별, f1 작은 별) ──
  if (f === 0) {
    star(p, 0, -14, 3, C.WH, C.LT, C.GL);
    for (let k = 0; k < 8; k++) {
      const a = (TAU * k) / 8 + 0.2;
      p.px(Math.round(Math.cos(a) * 5), Math.round(-14 + Math.sin(a) * 5), k % 2 ? C.LT : C.WH);
    }
  } else if (f === 1) star(p, 0, -14, 1, C.LT, C.MD, C.WH);

  // ── 내려앉은 소금 줄: 알갱이가 닿은 각만 ──
  if (f >= 2) {
    const land = clamp((t - 0.06) / FLY);
    saltLine(p, r, seed, (a) => (f <= 3 ? 1 : 0), (a) => rand(seed, Math.floor(((a - A0 + TAU) % TAU) * r / 3), 71) < land * 1.6);
  }

  // ── 날아가는 알갱이: 가운데(손 높이)에서 둘레로 곧게, 속도 결(꼬리) ──
  const NG = Math.round(clamp(r * 0.55, 14, 80));
  for (let i = 0; i < NG; i++) {
    const a = A0 + (TAU * (i + rand(seed, i, 81) * 0.8)) / NG;
    const dl = rand(seed, i, 82) * 0.03;
    const q = (t - dl) / FLY;
    if (q <= 0 || q >= 1.05) continue;
    const e = ease.outCubic(clamp(q));
    const d0 = 7, d = lerp(d0, r - 1, e);
    const lift = -14 * (1 - e);                    // 손 높이에서 바닥으로
    const ca = Math.cos(a), sa = Math.sin(a);
    const x = ca * d, y = sa * d + lift;
    const tail = clamp((1 - e) * r * 0.22, 1, 14);
    const xb = ca * (d - tail), yb = sa * (d - tail) - 14 * (1 - ease.outCubic(clamp((t - dl - 0.02) / FLY)));
    if (q < 1) {
      p.line(xb, yb, x, y, rand(seed, i, 83) < 0.5 ? C.MD : C.LT);
      p.px(Math.round(x), Math.round(y), C.WH);
    }
  }

  // ── 결정이 솟는다 ──
  for (const cr of list) {
    const t0 = popAt(cr, seed);
    if (t < t0) continue;
    const q = (t - t0) / 0.1;
    const grow = q >= 1 ? 1 : q < 0.5 ? lerp(0.35, 1.25, q / 0.5) : lerp(1.25, 1, (q - 0.5) / 0.5);
    const hot = t - t0 < 1 / FPS;
    // 금빛 번짐: 솟은 직후 0.12s 동안 밝게
    const lit = t - t0 < 0.13 ? 1 : 0;
    drawCrystal(p, cr, hot ? 2 : lit, grow);
  }

  // ── 반짝임: 솟는 순간 십자, 뒤로 갈수록 듬성 ──
  for (const cr of list) {
    const t0 = popAt(cr, seed);
    const dt = t - t0;
    const [gx, gy] = glintOf(cr);
    const [tx, ty] = tipOf(cr);
    if (dt >= 0 && dt < 1 / FPS && cr.kind === "prism" && (r >= 40 || cr.i % 4 === 0)) star(p, tx + 2, ty - 2, r >= 40 ? 2 : 1, C.WH, C.LT, C.GL);
    else if (f >= 6 && rand(seed, cr.i, 91) < 0.25 && (f + cr.i) % 2 === 0) star(p, tx + 2, ty - 1, 1, C.WH, C.LT, C.GL);
  }

  // ── 튄 알갱이: 결정이 솟을 때 바깥으로 1~4px 튀었다 떨어짐 ──
  for (const cr of list) {
    const dt = t - popAt(cr, seed);
    if (dt < 0 || dt > 0.22 || rand(seed, cr.i, 95) < 0.5) continue;
    const q = dt / 0.22;
    const ca = Math.cos(cr.a), sa = Math.sin(cr.a);
    const d = r + 2 + q * lerp(2, 5, rand(seed, cr.i, 96));
    const hop = -Math.round(4 * q * (1 - q) * 4);
    p.px(Math.round(ca * d), Math.round(sa * d) + hop, q < 0.4 ? C.WH : q < 0.75 ? C.LT : C.MD);
  }
}
