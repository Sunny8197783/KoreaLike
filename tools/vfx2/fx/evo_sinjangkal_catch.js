// 신장칼 귀환 참격(evo_sinjangkal fx_cast = vfx_sinjangkal_return_arc, M7): 칼이 손에 돌아오는 순간 무당 둘레 반경 o.r(= 실제 catch_r 판정 px,
// 크기 사다리)을 두 자루의 신장칼이 마주 보며 한 바퀴 가까이 휘돌아 벤다. 월도(한 자루, 바깥으로 선 언월도 날)와 달리
// 칼이 원을 따라 '날아' 돌고(날 끝이 진행 방향), 자루 끝 한지 술이 원 안쪽으로 휘날린다 — 신칼 가족의 실루엣 그대로 더 크게.
//  f0   : 판정 원 전체 황백 1px(+금 안 테, 먹 받침)로 번쩍 — 여기까지 벤다. 두 칼은 하얗게 달아 12시·6시에.
//  f1~4 : 두 칼이 시계 방향으로 쓸고, 뒤로 붉은 초승달(금 테·황백 앞머리·먹 안 테)이 따라온다. 술은 초승달 안쪽에서 물결친다.
//  f5~7 : 칼은 빠지고(손으로 돌아감) 초승달은 꼬리부터 걷혀 금 실선으로 남았다 꺼지고, 오린 한지 조각이 원 밖으로 흩어진다.
// 원점 = 판정 중심(무당 발). 가운데(무당 몸)는 비운다. 8프레임 20fps = 0.4초(arch_projectile 귀환 참격 재생 창과 같다).
// 6색: 먹 · 적 · 황 · 황백 · 한지 · 한지 그늘.
import { clamp, lerp, rand, ease, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, flat, star, greatKnife, handleLen, pathCells } from "./evo_sinjangkal_lib.js";

const FPS = 20, N = 8, END = N / FPS;
const SWEEP = 0.24, TURN = 0.62, DRIFT = 0.12;
const SPAN_MAX = TAU * 0.36;
const A0 = -Math.PI / 2;

export const meta = {
  name: "Sinjangkal return slash (evo, M7)",
  desc: "On the catch, two great-knives fly around the player on the true catch radius: hot full-circle flash, twin gold-rimmed red crescents sweeping clockwise with hanji tassels rippling inside, then thin gold arcs and paper chips scattering outward.",
  tags: ["nk2", "melee", "weapon_red", "evolution", "one-shot"], size: [160, 160], origin: [80, 80], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { r: 60, seed: 5 },
};

const pad = (r) => Math.round(clamp(r * 0.12, 8, 12));
export function frame(o) {
  const R = Math.round(o.r) + pad(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const headAt = (t) => A0 + TAU * TURN * ease.outQuad(clamp((t + 0.02) / SWEEP)) + DRIFT * ease.outQuad(clamp((t - SWEEP) / (END - SWEEP)));

export function draw(p, t, o) {
  flat(p);
  if (t >= END - 1e-6) return;
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const head = headAt(t), swept = head - A0;
  const fade = clamp((t - SWEEP) / (END - SWEEP - 0.03));
  const hot = f === 0;
  const showKnife = f <= 4;
  const Wmax = clamp(r * 0.16, 9, 13);
  let span = Math.min(swept + 0.15, SPAN_MAX);
  span *= 1 - ease.inQuad(fade) * 0.9;
  const thin = 1 - 0.8 * ease.outQuad(fade);
  const rk = clamp(Math.round(r * 0.36), 21, 28);
  const back0 = (rk + handleLen(rk) + 1) / r;               // 칼 끝에서 자루 끝까지 각(초승달 앞머리는 자루 끝 뒤에서 시작)
  const kHeads = [head, head + Math.PI];                    // 칼 끝 각도
  const heads = kHeads.map((h) => h - back0);               // 초승달 앞머리 각도
  const g = new Grid();

  // ── 칼 두 자루: 원을 따라 날아간다(날 끝 = 진행 방향, 칼 몸 = 판정 원 바로 안쪽 현). 초승달보다 앞서 어두운 바닥 위에 홀로 ──
  const tas = [];
  if (showKnife) {
    for (const h of kHeads) {
      const T = [Math.cos(h) * (r - 1.2), Math.sin(h) * (r - 1.2)];
      const ho = h - rk / r, O = [Math.cos(ho) * (r - 3.6), Math.sin(ho) * (r - 3.6)];
      const beta = Math.atan2(T[1] - O[1], T[0] - O[0]);
      const rr = Math.hypot(T[0] - O[0], T[1] - O[1]);
      const k = greatKnife(g, O[0], O[1], rr, beta, { edgeSign: -1, hot, glint: f === 2 ? 0.45 : -1 });
      tas.push({ h: h - back0, root: k.root, tip: k.tip });
    }
  }
  // ── 한지 술: 자루 끝에서 나와 초승달 안쪽을 따라 물결치는 두 가닥 ──
  for (const T of tas) {
    const r0 = Math.hypot(T.root[0], T.root[1]);
    for (let s2 = 0; s2 < 2; s2++) {
      const pts = [T.root];
      const len = Math.min(span * 0.8, TAU * 0.15) * (s2 ? 0.72 : 1);
      const M = 28;
      const rIn = r - Wmax - 2.5 - s2 * 2.8;
      for (let i = 1; i <= M; i++) {
        const u = i / M;
        const a = T.h - len * u;
        const k = ease.outQuad(clamp(u / 0.35));
        const rad = lerp(r0, rIn, k) + Math.sin(u * TAU * 1.2 - f * 1.6 + s2 * 1.7) * 1.6 * u;
        pts.push([Math.cos(a) * rad, Math.sin(a) * rad]);
      }
      const cells = pathCells(pts);
      const nc = cells.length;
      cells.forEach(([x, y], i) => {
        const c = i < 2 ? C.R : (i >> 2) % 3 === 2 ? C.HD : C.H;
        g.under(x, y, c, true);
        if (i > 1 && i < nc * 0.8) {                       // 리본 폭: 원 중심 쪽 한 칸(화면 축)
          const ox = Math.abs(x) >= Math.abs(y) ? -Math.sign(x) : 0, oy = ox ? 0 : -Math.sign(y);
          g.under(x + ox, y + oy, (i >> 2) % 3 === 1 ? C.HD : C.H, true);
        }
      });
      const [ex, ey] = cells[cells.length - 1];
      g.under(ex + 1, ey, C.HD, true);
    }
  }

  // ── 초승달 두 개(칼·술 아래) ──
  const R1 = r + 0.5;
  for (let y = -Math.ceil(R1) - 1; y <= Math.ceil(R1); y++)
    for (let x = -Math.ceil(R1) - 1; x <= Math.ceil(R1); x++) {
      const cx = x + 0.5, cy = y + 0.5, d = Math.hypot(cx, cy);
      if (d > R1 || d < R1 - Wmax - 1.5) continue;
      const e = R1 - d;
      const ang = Math.atan2(cy, cx);
      let best = 9;
      for (const h of heads) {
        let back = h - ang;
        back -= Math.floor(back / TAU) * TAU;
        if (back <= span) best = Math.min(best, back / span);
      }
      if (best > 1) continue;
      const u = best;                                       // 0 앞머리 → 1 꼬리
      const taper = showKnife ? 1 : clamp(u / 0.32 + 0.1);   // 칼이 빠진 뒤 앞머리도 뾰족하게(뭉툭한 띠 끝 방지)
      const w = Math.max(1, Wmax * thin * Math.pow(1 - u, 1.2) * taper);
      if (e > w) continue;
      let c;
      if (e < 1.05) c = fade > 0.85 ? C.Y : u < 0.25 && fade < 0.3 ? C.YH : u < 0.75 || fade > 0.2 ? C.Y : C.R;
      else if (e < 2.1 && w > 3) c = u < 0.35 && fade < 0.3 ? C.Y : C.R;
      else c = C.R;
      if (fade > 0.6 && c === C.R && e > 2.1) continue;      // 끝에는 몸이 비고 테만
      g.under(x, y, c, true);
    }

  // ── 판정 원 번쩍(f0 실선, f1 점선) ──
  if (f <= 1) {
    for (let y = -Math.ceil(R1) - 2; y <= Math.ceil(R1) + 1; y++)
      for (let x = -Math.ceil(R1) - 2; x <= Math.ceil(R1) + 1; x++) {
        const d = Math.hypot(x + 0.5, y + 0.5), dd = d - r;
        if (dd > -0.5 && dd <= 0.5) {
          if (f === 0) g.under(x, y, C.YH, true);
          else {
            const k = Math.floor(((Math.atan2(y + 0.5, x + 0.5) + Math.PI) / TAU) * r * 1.6);
            if (k % 3 !== 2) g.under(x, y, C.Y, true);
          }
        } else if (f === 0 && dd > -1.5 && dd <= -0.5) g.under(x, y, C.Y, true);
      }
  }
  g.outline(C.OUT);

  // ── 칼끝 금 별(쓰는 동안) ──
  if (showKnife && !hot) for (const T of tas) star(g, T.tip[0], T.tip[1], f <= 2 ? 3 : 2, C.YH, C.Y);
  if (hot) for (const T of tas) star(g, T.tip[0], T.tip[1], 4, C.YH, C.Y);

  // ── 오린 한지 조각: 걷힐 때 원 밖으로 흩어지며 떨어진다 ──
  const NC = Math.round(clamp(r / 10, 6, 9));
  for (let i = 0; i < NC; i++) {
    const t0 = SWEEP - 0.05 + rand(seed, i, 1) * 0.08, q = (t - t0) / (END - t0);
    if (q < 0 || q >= 1) continue;
    const a = A0 + TAU * (i / NC) + rand(seed, i, 2) * 0.4;
    const dist = r + 2 + ease.outQuad(q) * lerp(5, 12, rand(seed, i, 3));
    const x = Math.cos(a) * dist, y = Math.sin(a) * dist + q * q * 6;
    if (q < 0.6) {                                           // 오린 한지 2×2(한 귀퉁이 그늘) — 1px 점 얼룩 대신
      const X = Math.floor(x), Y = Math.floor(y), fl = (f + i) % 2;
      g.set(X, Y, C.H, false); g.set(X + 1, Y, fl ? C.HD : C.H, false); g.set(X, Y + 1, fl ? C.H : C.HD, false); g.set(X + 1, Y + 1, C.H, false);
    }
  }
  // ── 반짝임: 쓸고 난 원 위 금 십자 ──
  const NT = Math.round(clamp(r / 20, 3, 5));
  for (let i = 0; i < NT; i++) {
    const t0 = SWEEP - 0.02 + rand(seed, i, 21) * 0.1, q = (t - t0) / 0.1;
    if (q < 0 || q > 1) continue;
    const a = A0 + TAU * rand(seed, i, 22);
    star(g, Math.cos(a) * (r + 1), Math.sin(a) * (r + 1), q < 0.5 ? 2 : 1, C.YH, C.Y);
  }
  g.flush(p);
}
