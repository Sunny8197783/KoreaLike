// 부정가심 정화 폭발(M7, feel.fx_blast = vfx_bujeong_gasim_blast): 결계가 살 알갱이를 씻을 때마다 가까운 귀신 자리에서 터지는 흰 소금 폭발.
// o.r = 실제 폭발 판정 반경(burst_r 1.2u × 도량 = 38px 바탕, 크기 사다리). 중심 = 폭발 중심.
// 바탕 소금의 '정화 톡'(sogeum_pop: 흰 마름모 결정 + 알갱이)을 판정 크기로 키우고 진화 금빛을 더했다.
//  f0   : 판정 원 전체에 흰·금 2px 고리(안팎 먹) + 가운데 큰 소금 결정 별(8 갈래 빛살)이 번쩍 — 어디까지 닿는지 첫 프레임에 보인다.
//  f1~2 : 결정이 깨져 소금 촉(결정 조각)이 사방으로 날아가고, 가운데에서 먹빛 부정(살)이 연기로 빠져나가며 흩어진다.
//  f2~5 : 촉이 판정 원 둘레에 꽂혀 작은 결정 울타리로 솟는다(결계와 같은 말) — 하얗게 달았다가 금빛 → 식는다.
//  f5~8 : 결정이 줄어들며 알갱이가 튀어 내려앉고 꺼진다.
import { clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, A0, star, xstar, drawCrystal } from "./evo_bujeong_gasim_lib.js";

const FPS = 16, N = 8, END = N / FPS;

export const meta = {
  name: "Bujeong-gasim purify blast (M7 evolution)",
  desc: "A white salt blast at the true burst radius: a hot white-gold ring and an eight-ray salt crystal star, crystal shards fly out and stick on the rim as a tiny fence, dark impurity smoke escapes from the centre, then the crystals crumble into hopping grains.",
  tags: ["nk2", "weapon_white", "evolution", "purify", "blast", "one-shot"], size: [100, 100], origin: [50, 50], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { r: 38, seed: 7 },
};

export function frame(o) {
  const R = Math.round(o.r) + 14;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

function circle(r, fn) {
  const n = Math.ceil(TAU * r * 1.6);
  const done = new Set();
  for (let k = 0; k < n; k++) {
    const a = A0 + (TAU * k) / n;
    const x = Math.round(Math.cos(a) * r), y = Math.round(Math.sin(a) * r);
    const key = x + "," + y;
    if (done.has(key)) continue;
    done.add(key);
    fn(x, y, a, k / n);
  }
}

/** 픽셀 지도(Map "x,y" → 색) 먹 테 두르고 칠하기. */
function paintMap(p, m) {
  for (const key of m.keys()) {
    const [x, y] = key.split(",").map(Number);
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (!m.has(x + dx + "," + (y + dy))) p.px(x + dx, y + dy, C.OUT);
  }
  for (const [key, c] of m) {
    const [x, y] = key.split(",").map(Number);
    p.px(x, y, c);
  }
}

/** 8 갈래 빛살 결정 별: 십자 팔 L(안쪽 60% 3px 폭), 대각 팔 0.6L(안쪽 2px), 가운데 금 마름모 결정. */
function crystalStar(p, L, hot) {
  const m = new Map();
  const rank = (c) => (c === C.GL ? 3 : c === C.WH ? 2 : c === C.LT ? 1 : 0);
  const put = (x, y, c) => { const k = x + "," + y; if (!m.has(k) || rank(c) > rank(m.get(k))) m.set(k, c); };
  for (let q = 0; q < 4; q++) {
    const [ux, uy] = [[1, 0], [0, 1], [-1, 0], [0, -1]][q];
    for (let i = 0; i <= L; i++) {
      const c = i <= 3 ? C.GL : i < L * 0.6 ? (hot ? C.GL : C.WH) : i < L * 0.85 ? C.WH : C.LT;
      put(ux * i, uy * i, c);
      if (i < L * 0.6) { put(ux * i + uy, uy * i + ux, i <= 4 ? C.GL : C.WH); put(ux * i - uy, uy * i - ux, i <= 4 ? C.WH : C.LT); }
    }
  }
  const D = Math.round(L * 0.6);
  for (let q = 0; q < 4; q++) {
    const [ux, uy] = [[1, 1], [-1, 1], [-1, -1], [1, -1]][q];
    for (let i = 1; i <= D; i++) {
      put(ux * i, uy * i, i <= 2 ? C.GL : i < D * 0.6 ? C.WH : C.LT);
      if (i < D * 0.5) put(ux * i + ux, uy * i, C.WH);
    }
  }
  const K = L >= 14 ? 5 : 3;
  for (let y = -K; y <= K; y++) for (let x = -K; x <= K; x++) {
    const d = Math.abs(x) + Math.abs(y);
    if (d <= K) put(x, y, d <= 2 ? C.GL : d === K ? C.WH : x + y < 0 ? C.GL : C.WH);
  }
  paintMap(p, m);
}

/** 바깥을 향한 소금 촉(날아가는 결정 조각): 길이 len · 폭 2 결정 + 꼬리 결. */
function shard(p, x, y, a, len, tail) {
  const ca = Math.cos(a), sa = Math.sin(a);
  const nx = -sa, ny = ca;
  const m = new Map();
  for (let i = 0; i < len; i++) {
    const cx = x - ca * i, cy = y - sa * i;
    const k = Math.round(cx) + "," + Math.round(cy);
    if (!m.has(k)) m.set(k, i === 0 ? C.GL : i <= 1 ? C.WH : C.LT);
    if (i >= 1 && i < len - 1) {
      const k2 = Math.round(cx + nx) + "," + Math.round(cy + ny);
      if (!m.has(k2)) m.set(k2, i === 1 ? C.WH : C.SH);
    }
  }
  for (let i = len; i < len + tail; i++) {
    const tx = Math.round(x - ca * i), ty = Math.round(y - sa * i);
    if (!m.has(tx + "," + ty)) p.px(tx, ty, i < len + tail * 0.4 ? C.WH : C.LT);
  }
  paintMap(p, m);
}

/** 2px 소금 알(먹 테). */
function grain(p, x, y, c0, c1) {
  p.px(x - 1, y, C.OUT); p.px(x + 2, y, C.OUT); p.px(x, y - 1, C.OUT); p.px(x + 1, y - 1, C.OUT);
  p.px(x, y + 1, C.OUT); p.px(x + 1, y + 1, C.OUT);
  p.px(x, y, c0); p.px(x + 1, y, c1);
}

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const NS = r >= 58 ? 12 : r >= 46 ? 10 : 8;
  const shards = [];
  for (let i = 0; i < NS; i++) {
    const a = A0 + (TAU * (i + (rand(seed, i, 1) - 0.5) * 0.35)) / NS;
    shards.push({ i, a, h: 5 + Math.floor(rand(seed, i, 2) * 3) + (r >= 50 ? 1 : 0), lean: Math.round(Math.cos(a) * 2.2), land: 2 + (rand(seed, i, 3) < 0.4 ? 1 : 0) });
  }

  // ── 판정 고리 ──
  if (f === 0) {
    circle(r + 1, (x, y) => p.px(x, y, C.OUT));
    circle(r - 2, (x, y) => p.px(x, y, C.OUT));
    circle(r - 1, (x, y, a, u) => p.px(x, y, Math.floor(u * r * 0.9) % 5 === 0 ? C.WH : C.GL));
    circle(r, (x, y) => p.px(x, y, C.WH));
  } else if (f === 1) {
    circle(r + 1, (x, y, a, u) => { if (Math.floor(u * r * 1.4) % 4 !== 3) p.px(x, y, C.OUT); });
    circle(r, (x, y, a, u) => { const s = Math.floor(u * r * 1.4) % 4; if (s !== 3) p.px(x, y, s === 0 ? C.Y : s === 1 ? C.GL : C.WH); });
  } else if (f === 2) {
    circle(r, (x, y, a, u) => { const s = Math.floor(u * r * 1.4) % 6; if (s < 3) p.px(x, y, s === 0 ? C.WH : s === 1 ? C.Y : C.LT); });
  } else if (f <= 5) {
    // 꽂힌 결정 사이를 잇는 흩은 소금 줄(판정 끝이 결정 울타리로 남는다) — 점점 성기게
    const keep = f === 3 ? 3 : f === 4 ? 2 : 1;
    circle(r - 1, (x, y, a, u) => { const s = Math.floor(u * r * 2.2) % 7; if (s < keep) p.px(x, y, s === 0 ? C.LT : C.SH); });
  }

  // ── 부정이 빠져나가는 먹빛 김(f1~5): 가운데에서 꼬불꼬불 솟아 흩어진다(먹 테 + 그늘빛 머리) ──
  if (f >= 1 && f <= 5) {
    for (let k = 0; k < 3; k++) {
      const bx = (k - 1) * 7 + Math.round((rand(seed, k, 21) - 0.5) * 2);
      const rise = Math.round(lerp(3, r * 0.5, ease.outQuad((f - 1) / 4)));
      const len = f <= 2 ? 6 : f <= 4 ? 4 : 2;
      const ph = rand(seed, k, 22) * 6;
      for (let j = 0; j < len; j++) {
        const y = -4 - rise - j;
        const x = bx + Math.round(Math.sin((y + ph) * 0.55) * 1.6);
        p.px(x - 1, y, C.OUT); p.px(x + 1, y, C.OUT);
        p.px(x, y, j === len - 1 ? C.LT : C.SH);
      }
    }
  }

  // ── 가운데 결정 별 ──
  const L = Math.round(clamp(r * 0.42, 12, 28));
  if (f === 0) crystalStar(p, L, true);
  else if (f === 1) crystalStar(p, Math.round(L * 0.55), false);
  else if (f === 2) star(p, 0, 0, 3, C.WH, C.LT, C.GL);
  else if (f === 3) xstar(p, 0, 0, 1, C.WH, C.LT);

  // ── 소금 촉이 날아가 둘레에 꽂혀 결정으로 솟는다 ──
  for (const s of shards) {
    const ca = Math.cos(s.a), sa = Math.sin(s.a);
    if (f >= 1 && f < s.land) {
      const q = (t - 1 / FPS) / ((s.land - 1) / FPS);
      const d = lerp(r * 0.3, r - 2, ease.outCubic(clamp(q + 0.45)));
      shard(p, Math.round(ca * d), Math.round(sa * d), s.a, 4, Math.round(clamp(r * 0.25, 4, 12)));
      continue;
    }
    if (f < s.land) continue;
    const age = f - s.land;
    const x = Math.round(ca * (r - 1)), y = Math.round(sa * (r - 1));
    if (age <= 3) {
      const g = age === 0 ? 1.2 : age === 3 ? 0.55 : 1;
      drawCrystal(p, { kind: "prism", i: s.i, a: s.a, x, y, hw: 2, h: s.h, lean: s.lean, twin: s.i % 2 === 0, great: false }, age === 0 ? 2 : age === 1 ? 1 : 0, g);
      const h = Math.round(s.h * g);
      if (age === 0 || (age === 2 && s.i % 3 === 0)) star(p, x + s.lean + 2, y - h - 1, age === 0 ? 2 : 1, C.WH, C.LT, C.GL);
    }
    if (age >= 3 && age <= 4) {
      // 부서짐: 알갱이 둘이 바깥으로 튀어 내려앉음
      const q = (age - 2) / 3;
      for (let k = 0; k < 2; k++) {
        if (f >= N) continue;
        const ak = s.a + (k ? 0.2 : -0.2);
        const d = r - 1 + lerp(1, 4 + k * 2, q);
        const hop = -Math.round(4 * Math.sin(Math.PI * q) * (k ? 1.2 : 0.8));
        grain(p, Math.round(Math.cos(ak) * d), Math.round(Math.sin(ak) * d) + hop, age <= 4 ? C.WH : C.LT, age <= 4 ? C.LT : C.SH);
      }
    }
  }
}
