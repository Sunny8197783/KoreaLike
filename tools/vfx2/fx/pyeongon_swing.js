// 편곤 후려치기(M7 재제작): 붉은 칠 자루 끝에 사슬로 이은 쇠도리깨가 판정 부채꼴을 한쪽 끝에서 다른 쪽 끝까지 쓸고,
// 끝에서 땅을 내리쳐 먼지·쇳불꽃·충격 고리가 인다. 반경 o.r = 실제 판정 반경(크기 사다리), o.deg = 부채꼴 전체각.
// 0f: 부채꼴 테 전체(한지 백 2px)와 양쪽 가장자리 점선이 번쩍 = 어디까지 닿는지. 쓸린 자리 테 바로 안쪽에 바깥을 향한
// 밀침 꺾쇠(넉백). 꼭짓점(0,0) = 무당 발(판정 중심), 오른쪽(+x)이 치는 방향. 16 방향은 내보내기가 angle 로 돌려 그린다.
// 6색: 외곽 #1a1a1a · 적 3단(#8c1f22 #c8322d #e4604f) · 쇠 #544a6b(먹) · 한지 백 #e9dcc0.
import { hex, clamp, rand, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"), FE: hex("#544a6b"), HI: hex("#e9dcc0"),
};
const FPS = 20, N = 7;
const SWEEP = 0.13;          // 쓸기 시간(초) — 0f 에 이미 절반 넘게 쓸려 있다(빠른 타격)
const LEAD = 0.035;          // 0f 시점의 쓸기 진행 앞당김

export const meta = {
  name: "Pyeongon sweep (M7)",
  desc: "Iron flail on a red lacquered staff whips across the true hit fan: full fan rim flash, thick red rim smear with inner speed lines, outward knockback chevrons, iron slam at the far edge with dust, sparks and a shock ring.",
  tags: ["nk2", "melee", "weapon_red", "cone", "one-shot"], size: [200, 200], origin: [100, 100], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 90, deg: 150, seed: 7 },
};

export function frame(o) {
  const R = Math.round(o.r) + 8;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const rad = (d) => (d * Math.PI) / 180;
const pol = (a, d) => [Math.cos(a) * d, Math.sin(a) * d];

/** 진행 0..1 (쓸기). */
const sweepAt = (t) => ease.outCubic(clamp((t + LEAD) / (SWEEP + LEAD)));

// 무당 몸 상자(화면 기준, 발 = 0,0): 여기엔 자루·가장자리 선을 그리지 않는다(몸을 덮지 않게). 16 방향 회전각 o.angle 로 화면 좌표를 구한다.
let CA = 1, SA = 0;
const inBody = (x, y) => { const sx = x * CA - y * SA, sy = x * SA + y * CA; return Math.abs(sx) <= 8 && sy > -46 && sy < 3; };

/** 두께 w 의 막대(외곽 1px 포함). colFn(u 0..1 길이, s -1..1 가로, 부호 = 앞쪽(+)/뒤쪽(-)) → 색. */
function bar(p, ax, ay, bx, by, w, colFn, outline = true) {
  const dx = bx - ax, dy = by - ay, L = Math.hypot(dx, dy) || 1, ux = dx / L, uy = dy / L, nx = -uy, ny = ux;
  const hw = w / 2 + (outline ? 1 : 0);
  p.shade(Math.min(ax, bx) - hw - 1, Math.min(ay, by) - hw - 1, Math.max(ax, bx) + hw + 1, Math.max(ay, by) + hw + 1, (x, y) => {
    const rx = x - ax, ry = y - ay, along = rx * ux + ry * uy, side = rx * nx + ry * ny;
    if (along < -0.5 || along > L + 0.5 || Math.abs(side) > hw || inBody(x, y)) return;
    if (outline && (Math.abs(side) > w / 2 || along < 0 || along > L)) return C.OUT;
    return colFn(clamp(along / L), side / (w / 2 || 1));
  });
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  CA = Math.cos(o.angle || 0); SA = Math.sin(o.angle || 0);
  const r = o.r, seed = o.seed, H = rad(o.deg) / 2;
  const a0 = -H, a1 = H;                                    // 쓸기: 위쪽 가장자리 → 아래쪽 가장자리(시계 방향)
  const f = Math.floor(t * FPS + 1e-6);
  const k = Math.sqrt(r / 90);                               // 크기 따라 붙는 장식 배율
  const s = sweepAt(t);
  // 도리깨 끝 각: 끝에서 살짝 넘어갔다(채찍) 되돌아온다
  const over = rad(5) * Math.sin(Math.PI * clamp((t - SWEEP + 0.02) / 0.12)) * (t > SWEEP - 0.02 ? 1 : 0);
  const head = lerp(a0, a1, s) + over;
  const fade = clamp((t - SWEEP) / (N / FPS - SWEEP - 0.02));   // 0 → 1 식음

  // ① 판정 범위: 부채꼴 테 + 양쪽 가장자리. 0f 실선 2px(한지 백 위 적), 1f 1px 적, 2~3f 점선으로 사라짐
  if (f <= 3) {
    const dash = (ang, step) => (Math.floor(((ang - a0) * r) / 2.2) % step === 0 ? 1 : 0);
    // 리뷰(review_melee_pg_l1): 1배 잡귀 무리 위에서 0f 테 2px·가장자리 점선은 '어디까지'가 흐렸다 →
    // 0f = 테 4px(바깥 한지 백 1 · 적 2 · 안 먹 받침 1) + 가장자리 2px 실선(먹 테), 1f = 테 2px·가장자리 1px 실선, 2~3f 점선.
    if (f === 0) p.arc(0, 0, r + 1, 4, a0, a1, (u, v) => (v > 0.74 ? C.HI : v > 0.24 ? C.RH : C.OUT));
    else p.arc(0, 0, r + 1, f === 1 ? 2 : 1, a0, a1, f === 1 ? C.RH : f === 2 ? C.R : C.RD,
      (u) => (f <= 1 ? 1 : dash(lerp(a0, a1, u), f === 2 ? 2 : 3)));
    // 가장자리 선(꼭짓점 쪽 0.22r 부터 테까지)
    const r0 = Math.max(12, r * 0.22);
    for (const ea of [a0, a1]) {
      if (f <= 1) {
        const [ax, ay] = pol(ea, r0), [bx, by] = pol(ea, r - 1);
        bar(p, ax, ay, bx, by, f === 0 ? 2 : 1, (u) => (f === 0 && u > 0.82 ? C.HI : C.RH));
        continue;
      }
      const n = Math.floor(r - r0);
      for (let i = 0; i <= n; i++) {
        const d = r0 + i, on = f === 2 ? i % 3 === 0 : i % 4 === 0 && d > r * 0.6;
        if (!on) continue;
        const [x, y] = pol(ea, d);
        if (inBody(x, y)) continue;
        p.px(x, y, f === 2 ? C.R : C.RD);
      }
    }
  }

  // ② 테 쪽 채찍 자국: 칼날 초승달(월도)과 달리 둔기다 — 테에서 안쪽으로 겹친 줄무늬 띠(바깥이 가장 길고 뜨겁다).
  //    줄 사이 1px 먹 틈으로 밑의 잡귀가 비친다. 꼬리 a0 → 머리 head, 식을 때 꼬리부터 걷힌다.
  const q = Math.max(1, Math.round(r / 55));                      // 줄 두께 단위(리뷰: r/70 은 Lv1(r 83)에서 1px 줄이라 무리 속에 묻혔다)
  const W = clamp(Math.round(r * 0.15), 6, 22);
  const STR = [                                                    // [테에서 안쪽 거리, 두께, 길이 비, 색 함수(u, hot)]
    [0, 2 * q, 1.0, (u, hot) => (u > 0.7 && hot > 0.5 ? C.HI : u > 0.2 ? C.RH : C.R)],
    [2 * q + 1, 2 * q, 0.86, (u, hot) => (u > 0.8 && hot > 0.5 ? C.RH : u > 0.3 ? C.R : C.RD)],
    [4 * q + 2, q + 1, 0.68, (u, hot) => (u > 0.75 && hot > 0.4 ? C.R : C.RD)],
    [5 * q + 4, q, 0.5, (u, hot) => C.RD],
  ];
  for (let i = 0; i < STR.length; i++) {
    const [off, w, len, cf] = STR[i];
    if (off + w > W + 2) continue;
    const swept = head - a0;
    const tl0 = head - swept * len;
    const tl = lerp(tl0, head, ease.inQuad(clamp(fade * (1 + i * 0.25))));
    if (head - tl < 0.03) continue;
    const ww = (u) => Math.max(1, Math.round(w * Math.min(1, u * 4 + 0.25) * (1 - fade * 0.4)));
    // 먹 받침(줄 안쪽 1px) → 줄
    p.arc(0, 0, r - off - 0.01, (u) => ww(u) + 1, tl, head, (u, v) => (v < 1 / (ww(u) + 1) + 0.01 ? C.OUT : cf(u, 1 - fade)),
      (u) => (u < 0.14 ? (Math.floor(u * 100) % 2 ? 1 : 0) : 1));
  }
  // 안쪽 속도선 3줄: 테보다 짧고 늦게 따라온다
  const LINES = [[0.80, 0.78, 2], [0.64, 0.6, 1], [0.48, 0.42, 1]];
  for (let i = 0; i < LINES.length; i++) {
    const [rr, len, w] = LINES[i];
    const hd = lerp(a0, a1, clamp(s * (1 - i * 0.04))) + over * 0.5;
    const tl = lerp(hd - (hd - a0) * len, hd, ease.inQuad(clamp(fade * 1.4 + i * 0.12)));
    if (hd - tl < 0.05 || r * rr < 14) continue;
    p.arc(0, 0, Math.round(r * rr), w, tl, hd, (u) => (u > 0.8 && f <= 1 ? C.RH : u > 0.35 ? C.R : C.RD),
      (u) => (u < 0.3 ? (Math.floor(u * 60) % 2 ? 1 : 0) : 1));
  }

  // ③ 밀침 겹꺾쇠 '»': 쓸린 부채꼴 가운데(0.6r)에 바깥을 가리키는 두 겹 꺾쇠 — 머리가 지나간 뒤 바깥으로 밀려나며 식는다(넉백)
  const sz = Math.round(clamp(3 * k, 3, 5));
  {
    const rr0 = 0.6, span = rad(o.deg) - 0.3, NC = Math.max(2, Math.round((span * r * rr0) / (20 + 8 * k)));
    for (let i = 0; i < NC; i++) {
      const ang = lerp(a0 + 0.15, a1 - 0.15, (i + 0.5) / NC);
      if (ang > head - 0.04 || r * rr0 < 22) continue;
      let tp = SWEEP;
      for (let q = 0; q <= 26; q++) { const tq = (q / 26) * (SWEEP + LEAD) - LEAD; if (lerp(a0, a1, sweepAt(tq)) >= ang) { tp = tq; break; } }
      const age = t - tp;
      if (age > 0.21) continue;
      const push = ease.outQuad(clamp(age / 0.2)) * 6 * k;
      const ux = Math.cos(ang), uy = Math.sin(ang), nx = -uy, ny = ux;
      for (const [j, off] of [[0, 0], [1, -sz - 1]]) {
        if (j === 1 && age > 0.15) continue;
        const [cx, cy] = pol(ang, r * rr0 + push + off);
        const col = age < 0.06 ? (j ? C.RH : C.HI) : age < 0.13 ? C.RH : C.R;
        for (const sg of [-1, 1]) {
          const bx = cx - ux * sz + nx * sz * sg, by = cy - uy * sz + ny * sz * sg;
          p.line(bx - ux, by - uy, cx - ux, cy - uy, C.OUT);
          p.line(bx, by, cx, cy, col);
        }
      }
    }
  }

  // ④ 도리깨: 붉은 칠 자루(꼭짓점 쪽) → 사슬 고리 → 쇠테 두른 도리깨 + 가시 박힌 쇠 혹(테까지).
  // 자루가 조금 앞서고 도리깨는 뒤처져 오다가 끝에서 채찍처럼 넘어간 뒤 사라진다.
  if (t < SWEEP + 0.06) {
    const late = t > SWEEP + 0.01;                               // 넘어간 뒤 한 프레임: 식은 쇠(하이라이트 없음)
    const stA = lerp(a0, a1, s) + rad(9) * (1 - s) - over * 0.4;
    const rS0 = Math.max(14, r * 0.17), rH = r * 0.58;
    const [hx, hy] = pol(stA, rH);
    const [sx0, sy0] = pol(stA, rS0);
    const Lr = clamp(r * 0.27, 14, 56), bw = clamp(Math.round(6.5 * k), 6, 10);   // 리뷰: 5px 쇠는 1배 어두운 바닥에서 안 보였다
    const [tx, ty] = pol(head, r - bw * 0.5 - 1);
    const gx = hx - tx, gy = hy - ty, gl = Math.hypot(gx, gy) || 1;
    const bxp = tx + (gx / gl) * Lr, byp = ty + (gy / gl) * Lr;
    // 자루: 2px 칠(적, 앞쪽 가장자리 밝게) + 먹 외곽
    bar(p, sx0, sy0, hx, hy, 2, (u, sd) => (late ? C.RD : sd > 0 ? C.RH : C.R));
    // 사슬: 자루 끝 → 도리깨 밑동. 먹 2px 줄 위에 쇠고리(3px 타원)가 가로·세로로 번갈아
    {
      const cl = Math.hypot(bxp - hx, byp - hy), ux = (bxp - hx) / (cl || 1), uy = (byp - hy) / (cl || 1);
      bar(p, hx, hy, bxp, byp, 1, () => C.FE);
      const nl = Math.max(2, Math.round(cl / 4));
      for (let i = 0; i <= nl; i++) {
        const u = i / nl, cx = lerp(hx, bxp, u), cy = lerp(hy, byp, u);
        if (i % 2 === 0) {
          bar(p, cx - ux * 1.5, cy - uy * 1.5, cx + ux * 1.5, cy + uy * 1.5, 2, (uu, sd) => (sd > 0 && !late ? C.HI : C.FE));
        }
      }
    }
    // 쇠도리깨 몸: 쇠 + 앞쪽 한지 날빛 1줄 + 먹 쇠테 2개
    bar(p, bxp, byp, tx, ty, bw, (u, sd) => {
      if ([0.2, 0.55].some((b) => Math.abs(u - b) * Lr < 1)) return C.OUT;
      if (sd > 0.45) return late ? C.FE : C.HI;
      if (sd < -0.55) return C.OUT;
      return C.FE;
    });
    // 끝 쇠 혹 + 가시 4개(먹 가시, 앞쪽 혹 면은 한지로 번쩍)
    const [kx, ky] = pol(head, r - bw * 0.5 - 1);
    const kr = bw * 0.75;
    for (let i = 0; i < 4; i++) {
      const sa = head + (i / 4) * Math.PI * 2 + Math.PI / 4;
      bar(p, kx, ky, kx + Math.cos(sa) * (kr + 3), ky + Math.sin(sa) * (kr + 3), 1, () => C.FE);
    }
    p.circle(kx, ky, kr + 1, C.OUT);
    p.circle(kx, ky, kr, (d, ang) => (late ? C.FE : Math.cos(ang - head - Math.PI / 2) > 0.3 && d > 0.35 ? C.HI : C.FE));
  }

  // ⑤ 끝 내리침: 마지막 가장자리 테 안쪽 0.84r 에 충격 — 별 번쩍 → 충격 고리 → 먼지·쇳불꽃
  const T_HIT = SWEEP - 0.03;
  const ti = t - T_HIT;
  if (ti >= 0) {
    const k = Math.pow(r / 90, 0.75);                         // 충격은 반경 따라 더 크게
    const [ix, iy] = pol(a1 - rad(4), r * 0.84);
    // 별: 8줄기(맞은 순간 1프레임 한지, 다음 적)
    if (ti < 0.1) {
      const L = (ti < 0.05 ? 16 : 9) * k;
      for (let i = 0; i < 8; i++) {
        const ang = (i / 8) * Math.PI * 2 + 0.2, ll = i % 2 ? L * 0.55 : L;
        const [ex, ey] = [ix + Math.cos(ang) * ll, iy + Math.sin(ang) * ll];
        p.line(ix, iy, ex, ey, (u) => (u < 0.5 ? (ti < 0.05 ? C.HI : C.RH) : ti < 0.05 ? C.RH : C.R));
      }
      if (ti < 0.05) { p.circle(ix, iy, 5 * k + 1, C.OUT); p.circle(ix, iy, 5 * k, C.RH); p.circle(ix, iy, 3.6 * k, C.HI); } else p.circle(ix, iy, 1.8 * k, C.RH);
    }
    // 충격 고리: 커지며 점선으로 식는다
    if (ti > 0.02 && ti < 0.2) {
      const u = clamp((ti - 0.02) / 0.18), rr = lerp(6, 18, ease.outQuad(u)) * k;
      p.ring(ix, iy, rr, u < 0.4 ? 2 : 1, (v) => (u < 0.3 ? (v > 0.5 ? C.HI : C.RH) : u < 0.6 ? C.RH : C.R),
        (v, ang) => (u < 0.45 ? 1 : Math.floor(((ang + Math.PI) / (Math.PI * 2)) * rr * 3) % (u < 0.75 ? 2 : 3) === 0 ? 1 : 0));
    }
    // 땅 갈라짐: 짧은 붉은 금 4줄(먹 받침)
    if (ti < 0.26) {
      for (let i = 0; i < 4; i++) {
        let ang = rand(seed, i, 11) * Math.PI * 2, x = ix, y = iy;
        const segs = 3, len = (4 + rand(seed, i, 12) * 4) * k * (ti < 0.04 ? 0.6 : 1);
        for (let q = 0; q < segs; q++) {
          ang += (rand(seed, i, 13 + q) - 0.5) * 1.1;
          const nx2 = x + Math.cos(ang) * len / segs * 1.6, ny2 = y + Math.sin(ang) * len / segs * 1.6;
          p.line(x + 1, y + 1, nx2 + 1, ny2 + 1, C.OUT);
          p.line(x, y, nx2, ny2, ti < 0.15 ? C.RH : C.RD);
          x = nx2; y = ny2;
        }
      }
    }
    // 먼지: 땅을 친 자리에서 테를 따라 퍼지는 구름 5~10덩이(덩이마다 원 2~3개). 쇠빛 몸 + 화면 위쪽(빛)에 한지 테,
    //       부풀다가 속이 비어 테만 남고 사라진다. 화면 위로 조금 떠오른다(회전과 무관하게 화면 기준).
    const ND = Math.round(clamp(5 * k, 5, 10));
    const LX = -0.8 * CA - 0.8 * SA, LY = 0.8 * SA - 0.8 * CA;   // 화면 왼쪽 위 1px 를 지역 좌표로
    for (let i = 0; i < ND; i++) {
      const t0 = 0.0 + rand(seed, i, 21) * 0.05, u = (ti - t0) / (0.17 + rand(seed, i, 22) * 0.06);
      if (u < 0 || u > 1) continue;
      const side = i % 2 ? 1 : -1;                                   // 테 따라 양쪽으로
      const ang = a1 + Math.PI / 2 * side * (0.6 + rand(seed, i, 23) * 0.5) + (rand(seed, i, 26) - 0.5) * 0.8;
      const dist = (2 + ease.outQuad(u) * (7 + rand(seed, i, 24) * 9)) * k;
      const rise = u * 4;
      const cx = ix + Math.cos(ang) * dist - SA * rise, cy = iy + Math.sin(ang) * dist - CA * rise;
      const rr = (1.8 + rand(seed, i, 25) * 1.6) * k * (u < 0.4 ? lerp(0.7, 1.25, u / 0.4) : lerp(1.25, 0.8, (u - 0.4) / 0.6));
      const lobes = [[0, 0, 1], [Math.cos(ang + 1.6) * rr * 0.9, Math.sin(ang + 1.6) * rr * 0.9, 0.7], [Math.cos(ang - 1.4) * rr * 0.8, Math.sin(ang - 1.4) * rr * 0.8, 0.6]];
      const shrink = u < 0.55 ? 1 : lerp(1, 0.45, (u - 0.55) / 0.45);
      // 빛 쪽(화면 왼쪽 위)으로 1px 밀린 한지 덩이 → 그 위에 쇠빛 덩이: 덩이 무리의 빛 쪽 가장자리만 한지로 남는다(속 얼룩 없음)
      if (u < 0.45) for (const [ox, oy, sc] of lobes) {
        const R = rr * sc;
        if (R >= 1.2) p.circle(cx + ox + LX, cy + oy + LY, R, C.HI);
      }
      for (const [ox, oy, sc] of lobes) {
        const R = rr * sc * shrink;
        if (R >= 0.9) p.circle(cx + ox, cy + oy, R, C.FE);
      }
    }
    // 쇳불꽃: 짧은 획이 바깥으로 튀어 느려지며 식는다
    const NS = Math.round(clamp(7 * k, 6, 14));
    for (let i = 0; i < NS; i++) {
      const life = 0.1 + rand(seed, i, 31) * 0.12, u = ti / life;
      if (u > 1) continue;
      const ang = a1 - 0.3 + (rand(seed, i, 32) - 0.5) * 2.6, sp = (10 + rand(seed, i, 33) * 14) * k;
      const d0 = 2 + ease.outQuad(u) * sp, d1 = d0 - lerp(4, 1.5, u) * k;
      const x0 = ix + Math.cos(ang) * d0, y0 = iy + Math.sin(ang) * d0, x1 = ix + Math.cos(ang) * d1, y1 = iy + Math.sin(ang) * d1;
      p.line(x1, y1, x0, y0, u < 0.4 ? C.RH : C.R);
      p.px(x0, y0, u < 0.6 ? C.HI : C.RH);
    }
  }
}
