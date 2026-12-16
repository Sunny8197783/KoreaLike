// 소금살 폭발(결합 union_sogeumsal, 새 id vfx_union_sogeumsal_blast — feel fx_blast 로 가리킨다): 마지막 관통·사거리 끝에서 화살이 터지면
// 판정 원(o.r = blast_r px, 크기 사다리) 안이 굵은 소금 별꽃으로 정화된다. 부정가심의 소금 울타리·각궁 꽂힘과 다른 실루엣:
// '안에서 바깥 테로 뻗는 결정 왕관'(결정 끝 = 판정 끝) + 가운데 소금 별 + 사방 소금 물보라.
//  f0   : 판정 원 전체 흰 2px 테(안팎 먹) + 가운데 큰 별 번쩍 + 짧은 바큇살 16 줄(어디까지 닿는지 첫 프레임에).
//  f1~2 : 소금 충격 띠와 물보라 줄기가 테까지 달리고(f1), 테 안쪽에서 결정 가시가 한꺼번에 솟아 끝이 테에 닿는다(f2 달아오름, 등줄 황백).
//  f3~7 : 결정 왕관이 서 있고 금빛 반짝임이 둘레를 돈다. 원 안에서 살 알갱이가 정화되며 × 반짝, 테 밖으로 소금 알이 튀어 떨어진다.
//  f8~11: 결정이 바스러져(작아지고 알갱이로) 사라진다.
// 6색: 먹 #1a1a1a · 적 #c8322d(식는 테·튀는 알) · 황 #e8b931(결정 그늘면) · 황백 #fff1b8 · 회백 #d6cfc1 · 백 #f2ece0.
import { clamp, rand, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { K as K0, paintOutlined, putCell } from "./union_sogeumsal_lib.js";
// 통합 2회차(in-game 40귀신): 그늘 #544a6b 결정면이 무리 위에서 어두운 톱니 덩어리로 읽혔다 → 그늘은 적(#c8322d, 주사화전 붉은 살 = 결합의 붉은 반쪽),
// 결정 그늘면은 황. 가시는 더 작고 성기게.
const K = { ...K0, SH: K0.R };

const FPS = 16, N = 12, DUR = N / FPS;
const A0 = -Math.PI / 2;

export const meta = {
  name: "Sogeumsal salt blast (union, M7)",
  desc: "The salt arrow bursts: a hot white circle at the true blast radius, salt spray racing to the edge, a crown of faceted salt spikes whose tips touch the edge, a salt star at the center, purify glints inside, grains popping out and a crumbling decay.",
  tags: ["nk2", "union", "blast", "impact", "one-shot"], size: [160, 160], origin: [80, 80], duration: DUR, loop: false, fps: FPS, bg: "dark",
  options: { r: 58, seed: 21 },
};

export function frame(o) {
  const R = Math.round(o.r) + 12;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

/** 고른 1px 원 점들(중복 없음). */
function ringPts(r) {
  const n = Math.ceil(TAU * r * 1.7);
  const seen = new Set(), out = [];
  for (let k = 0; k < n; k++) {
    const a = A0 + (TAU * k) / n;
    const x = Math.round(Math.cos(a) * r), y = Math.round(Math.sin(a) * r);
    const key = x + "," + y;
    if (seen.has(key)) continue;
    seen.add(key);
    out.push([x, y, a]);
  }
  return out;
}

/** 직선 1px(반올림 표본, 중복 없음) — c(u) 가 0 이면 건너뛴다. */
function seg(p, x0, y0, x1, y1, c) {
  const L = Math.max(1, Math.ceil(Math.hypot(x1 - x0, y1 - y0) * 1.5));
  let last = "";
  for (let k = 0; k <= L; k++) {
    const u = k / L;
    const x = Math.round(x0 + (x1 - x0) * u), y = Math.round(y0 + (y1 - y0) * u);
    const key = x + "," + y;
    if (key === last) continue;
    last = key;
    const cc = c(u);
    if (cc) p.px(x, y, cc);
  }
}

/** 결정 가시(바깥을 향한 뾰족한 다면체): 각 a, 밑 r0 → 끝 r1, 밑 반폭 w. mode 2 달아오름 · 1 빛 받음 · 0 평소. */
function spike(p, a, r0, r1, w, mode) {
  if (r1 - r0 < 1.5) return;
  const ca = Math.cos(a), sa = Math.sin(a);
  const cells = new Map();
  const litPlus = sa - ca > 0;                 // across + 쪽이 왼쪽 위 빛을 받나
  const xs = [r0 * ca, r1 * ca, r0 * ca - w * sa, r0 * ca + w * sa], ys = [r0 * sa, r1 * sa, r0 * sa + w * ca, r0 * sa - w * ca];
  const x0 = Math.floor(Math.min(...xs)) - 1, x1 = Math.ceil(Math.max(...xs)) + 1;
  const y0 = Math.floor(Math.min(...ys)) - 1, y1 = Math.ceil(Math.max(...ys)) + 1;
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
    const al = x * ca + y * sa, ac = -x * sa + y * ca;
    if (al < r0 || al > r1 + 0.4) continue;
    const hw = w * (r1 - al) / (r1 - r0) + 0.45;
    if (Math.abs(ac) > hw) continue;
    const ridge = Math.abs(ac) < 0.55;
    const lit = ridge ? true : (ac > 0) === litPlus;
    let c;
    if (mode === 2) c = ridge ? K.GL : lit ? K.WH : K.LT;
    else if (mode === 1) c = ridge ? (al > r1 - 3 ? K.GL : K.WH) : lit ? K.WH : K.LT;
    else c = ridge ? K.WH : lit ? K.LT : K.Y;
    putCell(cells, x, y, c);
  }
  paintOutlined(p, cells);
}

function star(p, x, y, arm, c1, c2, core) {
  for (let k = 1; k <= arm; k++) {
    const c = k <= Math.ceil(arm / 2) ? c1 : c2;
    p.px(x + k, y, c); p.px(x - k, y, c); p.px(x, y + k, c); p.px(x, y - k, c);
  }
  p.px(x, y, core);
}
function xglint(p, x, y, big) {
  p.px(x + 1, y + 1, K.WH); p.px(x - 1, y - 1, K.WH); p.px(x + 1, y - 1, K.WH); p.px(x - 1, y + 1, K.WH);
  if (big) { p.px(x + 2, y, K.LT); p.px(x - 2, y, K.LT); p.px(x, y + 2, K.LT); p.px(x, y - 2, K.LT); }
  p.px(x, y, K.GL);
}

export function draw(p, t, o) {
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;

  // ── 1. 판정 테 ──────────────────────────────────────
  const pts = ringPts(r);
  if (f === 0) {
    for (const [, , a] of pts) {
      p.px(Math.round(Math.cos(a) * (r + 1)), Math.round(Math.sin(a) * (r + 1)), K.OUT);
      p.px(Math.round(Math.cos(a) * (r - 2)), Math.round(Math.sin(a) * (r - 2)), K.OUT);
    }
    for (const [, , a] of pts) p.px(Math.round(Math.cos(a) * (r - 1)), Math.round(Math.sin(a) * (r - 1)), K.WH);
    for (const [x, y] of pts) p.px(x, y, K.WH);
  } else if (f <= 8) {
    // 소금 테: 마디(5px) 점선, 바깥 먹 받침. 날이 갈수록 성기고 어두워진다.
    const segLen = 5, gapEvery = f <= 2 ? 99 : f <= 5 ? 3 : 2;
    for (const [x, y, a] of pts) {
      const s = Math.floor((((a - A0 + TAU) % TAU) * r) / segLen);
      if (s % gapEvery === gapEvery - 1) continue;
      p.px(Math.round(Math.cos(a) * (r + 1)), Math.round(Math.sin(a) * (r + 1)), K.OUT);
    }
    for (const [x, y, a] of pts) {
      const s = Math.floor((((a - A0 + TAU) % TAU) * r) / segLen);
      if (s % gapEvery === gapEvery - 1) continue;
      p.px(x, y, f === 1 ? K.WH : f <= 5 ? K.LT : K.SH);
    }
  }

  // ── 1b. 충격 띠(f1·f2): 안에서 테로 밀려 나가는 소금 물결 — 앞 백 1px, 뒤 회백 1px, 그 뒤 황 점선
  const shock = [0, 0.6, 0.87][f] || 0;
  if (shock > 0) {
    const R0 = r * shock;
    for (const [x, y, a] of ringPts(R0)) {
      p.px(x, y, K.WH);
      const k = Math.round(((a - A0 + TAU) % TAU) * R0);
      p.px(Math.round(Math.cos(a) * (R0 - 1)), Math.round(Math.sin(a) * (R0 - 1)), K.LT);
      if (k % 3 !== 2) p.px(Math.round(Math.cos(a) * (R0 - 3)), Math.round(Math.sin(a) * (R0 - 3)), f === 1 ? K.Y : K.SH);
    }
  }

  // ── 2. 물보라 줄기(바큇살): 머리 백 · 몸 황백 → 황, 테까지 달린다 ─────
  const NS = 16;
  const reach = [0.34, 0.72, 0.97, 1.0][f] ?? -1;
  if (reach > 0) {
    for (let k = 0; k < NS; k++) {
      const a = A0 + (TAU * (k + (rand(seed, k, 1) - 0.5) * 0.4)) / NS;
      const ca = Math.cos(a), sa = Math.sin(a);
      const lag = k % 2 ? 0.86 : 1;
      const h = r * reach * lag;
      const L = f === 0 ? h - 7 : f === 3 ? r * 0.22 : r * 0.42;
      const st = Math.max(5, h - L);
      if (f === 3) {
        // 끝난 줄기: 테 안쪽에 짧은 황 마디만 남는다
        seg(p, ca * (r * 0.7), sa * (r * 0.7), ca * (r * 0.84), sa * (r * 0.84), (u) => (u < 0.45 ? K.Y : 0));
        continue;
      }
      seg(p, ca * st, sa * st, ca * (h - 2), sa * (h - 2), (u) => (u > 0.72 ? K.GL : u > 0.3 ? K.Y : (Math.floor(u * 10) % 2 ? K.Y : 0)));
      seg(p, ca * (h - 2), sa * (h - 2), ca * h, sa * h, () => K.WH);
    }
  }

  // ── 3. 결정 왕관: 테 안쪽에서 솟아 끝이 테에 닿는다 ──────────────
  const M = Math.max(12, Math.round((TAU * r) / 17));
  const grow = [0, 0, 1.12, 1.0, 1, 1, 1, 1, 0.72, 0.42, 0, 0][f];
  const mode = f <= 2 ? 2 : f <= 3 ? 1 : 0;
  // 금빛 반짝임 머리(시계 방향, f3~8)
  const head = A0 + TAU * clamp((f - 3) / 6, 0, 1);
  if (grow > 0) {
    // 위쪽(먼 것)부터
    const list = [];
    for (let i = 0; i < M; i++) {
      const a = A0 + (TAU * (i + (rand(seed, i, 3) - 0.5) * 0.3)) / M;
      list.push({ i, a, y: Math.sin(a) });
    }
    list.sort((u, v) => u.y - v.y);
    for (const s of list) {
      const big = s.i % 2 === 0;
      const H = (big ? clamp(r * 0.19, 10, 16) : clamp(r * 0.1, 5, 8)) * (0.85 + rand(seed, s.i, 4) * 0.3);
      const w = big ? clamp(r * 0.042, 2.5, 3.5) : 1.5;
      // 끝은 테 바로 안(r − 1), 밑은 안쪽으로 H. 솟는 중(f1)엔 끝이 테보다 안쪽, 바스러질 때(f8~9)는 밑에서부터 짧아진다.
      const g1 = Math.min(grow, 1);
      const tip = f <= 2 ? r - 1 - (1 - g1) * H * 0.6 : r - 1 - (1 - g1) * 3;
      const base = tip - H * g1;
      const da = Math.abs(((s.a - head + Math.PI * 3) % TAU) - Math.PI);
      const m2 = f >= 3 && f <= 8 && da < 0.22 ? 1 : mode;
      spike(p, s.a, base, tip, w, m2);
      if (f >= 3 && f <= 8 && da < 0.12 && big) {
        const tx = Math.round(Math.cos(s.a) * (tip - 2)), ty = Math.round(Math.sin(s.a) * (tip - 2));
        star(p, tx, ty - 3, 2, K.GL, K.WH, K.GL);
      }
    }
  } else if (f >= 10) {
    // 바스러진 결정: 테 안쪽에 내려앉은 소금 마디(2~3px, 회백 → 그늘)가 성기게 남았다 사라진다
    const R2 = r - 3;
    for (const [x, y, a] of ringPts(R2)) {
      const k = Math.floor((((a - A0 + TAU) % TAU) * R2) / 3);
      if (rand(seed, k, 7) < (f === 10 ? 0.55 : 0.8)) continue;
      p.px(x, y, f === 10 ? K.LT : K.SH);
    }
  }

  // ── 4. 가운데 소금 별(초점): f0 큰 별 · f1 중간 · f2~6 네 갈래 결정 핵 ──────
  if (f === 0) {
    star(p, 0, 0, 7, K.WH, K.GL, K.GL);
    xglint(p, 0, 0, true);
    for (let k = 0; k < 8; k++) {
      const a = A0 + (TAU * (k + 0.5)) / 8;
      seg(p, Math.cos(a) * 4, Math.sin(a) * 4, Math.cos(a) * 7, Math.sin(a) * 7, () => K.LT);
    }
  } else if (f === 1) {
    star(p, 0, 0, 4, K.WH, K.LT, K.GL);
  }
  if (f >= 2 && f <= 7) {
    const g = f <= 2 ? 1.15 : f >= 7 ? 0.6 : 1;
    for (let k = 0; k < 4; k++) spike(p, A0 + (TAU * k) / 4, 1, 1 + 6 * g, 2, f <= 3 ? 1 : 0);
    if (f <= 4) p.px(0, 0, K.GL);
  }

  // ── 5. 정화 반짝임: 원 안 살 알갱이가 풀리며 × 반짝(각자 2프레임) ──────
  const NP = Math.round(clamp(r / 7, 6, 16));
  for (let i = 0; i < NP; i++) {
    const t0 = 2 + Math.floor(rand(seed, i, 11) * 5);
    const q = f - t0;
    if (q < 0 || q > 1) continue;
    const a = A0 + TAU * ((i + rand(seed, i, 12) * 0.7) / NP);
    const d = r * (0.3 + rand(seed, i, 13) * 0.42);
    const x = Math.round(Math.cos(a) * d), y = Math.round(Math.sin(a) * d);
    if (q === 0) xglint(p, x, y, rand(seed, i, 14) < 0.4);
    else { p.px(x, y, K.WH); p.px(x, y - 1, K.LT); }
  }

  // ── 6. 테 밖으로 튀는 소금 알(2px 결정): 바깥으로 날며 떨어진다 ─────────
  const NG = Math.round(clamp(r / 4.5, 10, 24));
  if (f >= 2 && f <= 9) {
    for (let i = 0; i < NG; i++) {
      const q = f - 2 - Math.floor(rand(seed, i, 21) * 2);
      if (q < 0 || q > 5) continue;
      const a = A0 + TAU * ((i + rand(seed, i, 22) * 0.8) / NG);
      const v = 1.6 + rand(seed, i, 23) * 1.3;
      const d = r + 1 + q * v;
      const drop = Math.round(q * q * 0.35 - q * 0.8);
      const x = Math.round(Math.cos(a) * d), y = Math.round(Math.sin(a) * d) + drop;
      if (d > r + 11) continue;
      const c = q <= 1 ? K.WH : q <= 3 ? K.LT : K.SH;
      p.px(x, y, c);
      if (q <= 3) p.px(x, y + 1, K.OUT);
    }
  }
}
