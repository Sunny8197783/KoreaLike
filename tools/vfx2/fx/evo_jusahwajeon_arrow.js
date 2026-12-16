// 주사화전(진화, M7): 각궁 화살(gakgung_arrow)의 같은 집안 — 붉은 옻 살 · 한지 깃 · 금 촉 · 금 꼬리 — 을 더 크게, 그리고
// 촉 뒤에 묶은 화약통이 타올라 '경면주사 불화살'이 된다. 16 방향을 1배로 따로 그린다(회전 그리기 금지).
// 화살 좌표 u(길이, 촉 끝 +11 · 오늬 −24), v(옆). 피벗 = 투사체 중심(판정 원 중심, 반경 ≈ 11px).
//   ① 불덩이: 촉 둘레 흰-금 심(판정 원 앞쪽 절반을 채운다) → 금 → 주홍 → 적, 뒤로 흔들리며 가늘어지는 불꼬리(살을 따라 15px)
//   ② 금 촉(미늘 ±3, 흰 등줄)이 불덩이 앞으로 2px 삐져나온다 — '날카로운 화살'이 먼저 읽히게
//   ③ 한지 깃 세 줄(바깥 줄은 주사 물든 주홍) + 금실 감개, ④ 오늬 뒤 금 혜성 꼬리 20px(바탕 각궁의 강조를 키움)
//   ⑤ 불티 셋이 불덩이 옆에서 떨어져 뒤로 흐르며 식는다(4프레임 루프, 외톨이 점 없이 2px 획)
// 6색: 외곽 hk #1a1a1a · 적 #c8322d · 주홍 #e4604f · 황 #e8b931 · 황백 #fff1b8 · 한지 #e9dcc0.
import { hex } from "../../vendor/pixelfx/src/core/index.js";
import { F, axis, side, dirOf, dirInfo, xf, uvOf, xyOf, put, toScreen, rim, despeckle } from "./evo_jusahwajeon_dirs.js";
const xf2 = (info, xy) => xf(info, xy[0], xy[1]);

const C = {
  OUT: hex("#1a1a1a"), R: hex("#c8322d"), RH: hex("#e4604f"), Y: hex("#e8b931"), W: hex("#fff1b8"), H: hex("#e9dcc0"),
};
const FPS = 20, N = 4;
const HALF = 48;

export const meta = {
  name: "Jusahwajeon fire arrow (M7 evolution)",
  desc: "Evolved horn-bow arrow: a cinnabar fire bomb blazes around the gold head (white-gold core filling the front of the hit circle), a flickering fire tongue streams back along the red shaft, triple hanji fletching with cinnabar outer vanes, a longer gold comet tail and peeling embers; 16 hand-built directions, 4-frame loop.",
  tags: ["nk2", "projectile", "weapon_red", "arrow", "fire", "evolution", "loop"], size: [HALF * 2, HALF * 2], origin: [HALF, HALF],
  duration: N / FPS, loop: true, fps: FPS, bg: "dark", options: { seed: 1 },
};

/** 화살 몸(축 칸 규칙) — 촉(따로 먹 테) · 화약통(한지에 주사 부적 획) · 살 · 깃 · 오늬 */
function body(b, f) {
  const cells = new Map(), head = new Map(), shaft = new Map();
  const P = (xy, c) => put(cells, xy[0], xy[1], c);
  const Sh = (xy, c) => put(shaft, xy[0], xy[1], c);
  const H = (xy, c) => put(head, xy[0], xy[1], c);
  const fx = F[b];
  const i0 = Math.round(-27.4 * fx), i1 = Math.round(11.2 * fx);
  for (let i = i0; i <= i1; i++) {
    const u = i / fx;
    if (u >= 3.6) {
      // 촉: 뒤가 넓은 세모(미늘 ±3), 등줄 황백, 반짝임이 미늘에서 끝으로 지나간다
      const hw = u < 5.6 ? 3 : u < 7.6 ? 2 : u < 9.6 ? 1 : 0;
      H(axis(b, i), u >= 5.6 ? C.W : C.Y);
      for (let k = 1; k <= hw; k++) for (const s of [-1, 1]) {
        const glint = s === -1 && k === 1 && Math.abs(u - (4.2 + f * 1.4)) < 0.6;
        H(side(b, i, s, k), glint ? C.W : C.Y);
      }
      continue;
    }
    if (u >= 2.6) { P(axis(b, i), C.R); continue; }                    // 촉 목
    if (u >= -4.4) {
      // 화약통(신기전 약통): 폭 5(±2) 한지 통, 가운데 주사 부적 띠 한 줄, 앞 끝은 주홍 마개(뒤 끝은 불을 뿜는 분구)
      // 주사 칠한 붉은 통 + 윗면 주홍 빛, 금 부적 띠 한 줄, 앞 끝 한지 마개
      const cap = u >= 1.6;
      const band = Math.abs(u + 1.4) < 0.6;
      P(axis(b, i), cap ? C.H : band ? C.Y : C.R);
      for (const s of [-1, 1]) {
        P(side(b, i, s, 1), cap ? C.H : band ? C.Y : s < 0 ? C.RH : C.R);
        if (!cap) P(side(b, i, s, 2), band ? C.Y : s < 0 ? C.RH : C.R);
      }
      continue;
    }
    if (u <= -27.1) { P(axis(b, i), C.RH); continue; }                 // 오늬(주홍)
    if (u > -18.4 && u <= -17.2) { P(axis(b, i), C.Y); continue; }    // 깃 감은 금실
    Sh(axis(b, i), C.R);                                               // 붉게 옻칠한 살(불줄기 아래)
    // 깃 두 줄(바탕 각궁처럼 뒤로 끌리는 바깥 줄이 떤다), 바깥 줄 끝 한 칸은 주사 물든 주홍
    for (const s of [-1, 1]) {
      const fl = (f + (s > 0 ? 1 : 0)) % 2 === 1 ? 1 : 0;
      if (u <= -18.4 && u >= -26.4) P(side(b, i, s, 1), C.H);
      if (u <= -20.4 - fl && u >= -27.2 - fl) P(side(b, i, s, 2), u <= -25.9 - fl ? C.RH : C.H);
    }
  }
  return { cells, head, shaft };
}

/** 불줄기(바탕 화면 좌표, 칸 사전): 화약통 뒤 분구(u −4.5)에서 흰 심으로 뿜어 ±4.5 로 부풀었다가 흔들리는 혀로 가늘어진다. */
function fire(b, f) {
  const cells = new Map();
  const ph = (f * Math.PI) / 2;
  const U0 = -4.4, L = 19;
  for (let y = -14; y <= 14; y++) for (let x = -30; x <= 4; x++) {
    const [u, v] = uvOf(b, x, y);
    if (u > U0 + 0.6) continue;
    const s = (U0 - u) / L;                                       // 0 분구 → 1 혀 끝
    if (s >= 1) continue;
    const swell = s < 0.14 ? 2.3 + (s / 0.14) * 2.0 : 4.3 * Math.pow((1 - s) / 0.86, 0.9);
    const wv = Math.sin(u * 0.55 + ph) * 3.2 * s * s;              // 꼬리 쪽일수록 흔들린다
    // 불 혀: |sin| 마디가 프레임마다 2.5px 씩 뒤로 흐른다(주기 5px → 4프레임에 두 마디, 이음매 없는 루프)
    const lick = s < 0.16 ? 1 : 0.62 + 0.5 * Math.abs(Math.sin(0.6283 * (u + 2.5 * f)));
    const hw = swell * lick + 0.3;
    const dn = Math.abs(v - wv) / hw;
    if (dn >= 1) continue;
    const q = (1 - dn) * (1 - 0.8 * s) + (s < 0.13 ? 0.3 : 0);         // 분구는 흰 불
    const c = q > 0.6 ? C.W : q > 0.34 ? C.Y : q > 0.15 ? C.RH : C.R;
    put(cells, x, y, c);
  }
  return despeckle(cells);
}

/** 오늬 뒤 금 혜성 꼬리 20px: 앞 5px 황백 심 + 황 옆, 다음 황 심 + 주홍 옆, 그 뒤 황 → 적 마디가 뒤로 흐른다 */
function tail(b, f) {
  const out = [];
  const fx = F[b];
  const iN = Math.round(-27.4 * fx);
  const len = Math.round(15 * fx);
  for (let j = 1; j <= len; j++) {
    const i = iN - j, dist = j / fx;
    let c = 0;
    if (dist <= 3.2) c = C.W;
    else if (dist <= 8.5) c = C.Y;
    else {
      const ph = (j + f) % 3;
      c = ph === 0 || (j === len && ph === 1) ? 0 : dist <= 11.5 ? C.Y : dist <= 13.5 ? C.RH : C.R;
    }
    if (c) out.push({ xy: axis(b, i), c });
    if (dist <= 2.2) for (const s of [-1, 1]) out.push({ xy: side(b, i, s, 1), c: C.Y });
    else if (dist <= 5.2) for (const s of [-1, 1]) out.push({ xy: side(b, i, s, 1), c: C.RH });
  }
  return out;
}

/** 불티 셋: 불덩이 옆에서 떨어져 뒤로 흐르며 식는다(화살에 대한 상대 운동). 2px 획(머리 + 앞쪽 꼬리). */
function embers(b, f) {
  const out = [];
  for (let k = 0; k < 3; k++) {
    const p = (((f + (k * 4) / 3) % N) + N) % N / N;            // 0..1(4프레임 주기)
    const sd = k === 1 ? 1 : -1;
    const u = -8 - p * 16, v = sd * (5.6 + p * 2.6) + (k === 2 ? 1 : 0);
    const head = p < 0.3 ? C.W : p < 0.55 ? C.Y : p < 0.8 ? C.RH : C.R;
    const tl = p < 0.3 ? C.Y : p < 0.55 ? C.RH : C.R;
    out.push({ xy: xyOf(b, u, v), c: head });
    if (p < 0.8) out.push({ xy: xyOf(b, u + 1.4, v - sd * 0.3), c: tl });
  }
  return out;
}

export function draw(p, t, o) {
  p.place(p.tx, p.ty, false, 0);                     // 회전은 우리가 픽셀 규칙으로 한다
  const d = dirOf(o.angle || 0);
  const f = Math.floor(t * FPS + 1e-6) % N;
  const info = dirInfo(d);
  const { cells, head, shaft } = body(info.b, f);
  const fc = fire(info.b, f);
  // 합성(바탕 좌표): 불 → 통·살·깃(위) → 외곽 먹 → 촉(제 먹 테를 따로 둘러 불 앞에서 날카롭게 읽힌다)
  const all = new Map(shaft);
  for (const [k, v] of fc) all.set(k, v);
  for (const [k, v] of cells) all.set(k, v);
  const scr = toScreen(info, all), hs = toScreen(info, head);
  const both = new Map([...scr, ...hs]);
  for (const [x, y] of rim(both).values()) p.px(x, y, C.OUT);
  for (const tc of [...tail(info.b, f), ...embers(info.b, f)]) {
    const [x, y] = xf2(info, tc.xy);
    if (!both.has(x + "," + y)) p.px(x, y, tc.c);
  }
  for (const v of scr.values()) p.px(v.x, v.y, v.c);
  for (const [x, y] of rim(hs).values()) p.px(x, y, C.OUT);
  for (const v of hs.values()) p.px(v.x, v.y, v.c);
}
