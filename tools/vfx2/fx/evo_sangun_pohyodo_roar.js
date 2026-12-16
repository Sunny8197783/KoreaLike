// 산군포효도(山君咆哮圖, 호작도 진화) 포효 파동(M7, fx_cast vfx_sangun_roar): 호작도 범 가죽 띠의 큰 판.
// o.r = 실제 판정 반경(크기 사다리, 그림 끝 = 판정 끝). 중심 = 무당 발밑 = 판정 중심.
// 0f: 판정 원 전체가 4px 황백·황 줄무늬 고리(먹 테 안팎) + 안쪽 붉은 점선 겹테로 번쩍(어디까지 겁주는지),
//     가운데선 포효가 터진다 — 무당 둘레에서 굵은 황백 빛살 32 줄이 사방으로.
// 1~4f: 호작도보다 넓은 범 가죽 띠(바깥 황백 앞머리 · 금 · 안쪽 붉은 털)가 판정과 같은 속도(0.25초 직선)로 퍼지고,
//       앞머리엔 금 털 뭉치, 뒤로는 포효 빛살과 붉은 울림 호 두 겹이 따라온다.
// 5f: 판정 끝에 닿는 순간 번쩍 + 둘레 12 곳에 범 발톱 세 줄이 할퀴어 나가고(6f 황백) 금 털 조각이 튐
// → 7~13f: 발톱 자국이 금 → 붉은 상처 → 먹으로 식고, 금 바탕이 마디마디 떨어져 나가며 줄무늬만 남았다 사라진다. 0.7초.
import { clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, stripes, inStripe, claw, wedge } from "./evo_sangun_pohyodo_lib.js";

const FPS = 20, N = 14, EXP = 0.25, HIT = 5, HOLD = 0.3, END = N / FPS;
const PAD = 26;

export const meta = {
  name: "Sangun pohyodo roar (evo, M7)",
  desc: "Evolved tiger-painting fear wave: a 4px striped gold range flash with a red inner rim and a burst of roar rays from the shaman, a wide tiger-pelt band (hot front, gold, red fur) with fur tufts racing out at true hit speed behind roar rays and red echo arcs, twelve three-line tiger claw rakes slashing across the edge on arrival, then the claws cool to red and ink while the gold flakes away.",
  tags: ["nk2", "weapon_red", "evolution", "pulse", "fear", "one-shot"], size: [512, 512], origin: [256, 256], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { r: 230, seed: 17 },
};

export function frame(o) {
  const R = Math.round(o.r) + PAD;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const NCLAW = 12;

export function draw(p, t, o) {
  const r = Math.round(o.r), seed = o.seed;
  if (t >= END - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6);
  const W = clamp(Math.round(r * 0.09), 16, 30);

  // 띠 바깥 반경·폭
  let outer, w, g = 0;
  if (t < EXP - 1e-6) {
    outer = r * (t / EXP);
    w = Math.min(W, Math.max(4, outer * 0.4));
  } else if (t < HOLD - 1e-6) {
    outer = r; w = W;
  } else {
    g = clamp((t - HOLD) / (END - HOLD));
    outer = r + Math.round(ease.outQuad(g) * 3);
    w = Math.max(4, Math.round(W * (1 - 0.5 * g)));
  }
  outer = Math.round(outer);
  // 줄무늬 표는 지금 띠 반경으로 — 작은 띠에서도 칸 간격이 9px 아래로 뭉개지지 않는다(닿은 뒤엔 판정 반경 그대로)
  const S = stripes(t >= EXP - 1e-6 ? r : Math.max(outer, 60), W, seed);
  const impact = f === HIT || f === HIT + 1;
  const breakG = g > 0 ? ease.inQuad(g) * 0.95 + g * 0.12 : 0;

  // ① 판정 원 번쩍: 0f 4px(황백·밝음·황 + 먹 줄무늬 눈금, 먹 테 안팎) + 안쪽 붉은 점선 겹테, 1f 3px, 2~4f 점선 안내
  if (f <= 4) {
    const th = f === 0 ? 4 : f === 1 ? 3 : f === 2 ? 2 : 1;
    p.ring(0, 0, r + 0.5, th, (v, ang) => {
      const an = ang < 0 ? ang + TAU : ang, s = an * r;
      const m = ((s % 11) + 11) % 11;
      if (f === 0) return m < 8 ? (v > 0.45 ? C.YH : v > 0.2 ? C.YL : C.Y) : C.INK;
      if (f === 1) return m < 8 ? (v > 0.5 ? C.YL : C.Y) : C.INK;
      return m < 6 ? (f <= 3 ? C.Y : C.YD) : 0;
    });
    if (f <= 1) {
      p.ring(0, 0, r + 1.5, 1, C.INK);
      p.ring(0, 0, r + 0.5 - th, 1, C.INK);
      // 겹테: 안쪽 3px 떨어져 붉은 2px 점선(진화 표지 — 호작도는 한 겹)
      const ri = r - th - 2.5;
      p.ring(0, 0, ri + 0.5, 2, (v, ang) => {
        const an = ang < 0 ? ang + TAU : ang, m = (((an * ri) % 16) + 16) % 16;
        return m < 10 ? C.RD : 0;
      });
      p.ring(0, 0, ri - 1.5, 1, (v, ang) => {
        const an = ang < 0 ? ang + TAU : ang, m = (((an * ri) % 16) + 16) % 16;
        return m < 10 ? C.INK : 0;
      });
    }
  }

  // ② 포효 빛살: 0f 무당 둘레에서 굵은 쐐기 32 줄이 터짐(밑동 황백) → 1~6f 띠 뒤를 따라 바깥으로 달리며 식는다(머리 밝게, 먹 테)
  if (f <= HIT + 1) {
    const NR = 32;
    for (let i = 0; i < NR; i++) {
      const a = (i + (rand(seed, i, 61) - 0.5) * 0.45) / NR * TAU;
      const big = i % 4 === 0, mid = i % 2 === 0;
      let d1, d0, w0, w1;
      if (f === 0) {
        d0 = 20 + rand(seed, i, 62) * 3;
        d1 = d0 + (big ? 54 : mid ? 34 : 20) + rand(seed, i, 63) * 8;
        w0 = big ? 5 : mid ? 3 : 2; w1 = 1;
      } else {
        const lim = outer - w - 5;
        const lead = lerp(0.6, 0.92, rand(seed, i, 64));
        d1 = Math.min(lim, outer * lead);
        const len = clamp(outer * (big ? 0.34 : mid ? 0.24 : 0.15), 12, big ? 96 : 64) * (f >= HIT ? 0.75 : 1);
        d0 = Math.max(24, d1 - len);
        if (f >= HIT) d0 += (f - HIT + 1) * 12;
        w0 = 1; w1 = big ? (f <= 3 ? 4 : 3) : mid ? 2 : 1;
      }
      if (d1 - d0 < 5) continue;
      const hot = f === 0;
      const head = hot ? C.YH : f <= 2 ? C.YL : f <= 4 ? C.Y : C.YD;
      const body = hot ? C.YL : f <= 2 ? C.Y : f <= 4 ? C.YD : C.RD;
      const tail = f <= 2 ? C.YD : C.RD;
      const col = hot
        ? (u, v) => (u < 0.45 ? (v < 0.5 ? C.YH : C.YL) : u < 0.8 ? (v < 0.5 ? C.YL : C.Y) : C.Y)
        : (u, v) => (u > 0.78 ? (v < 0.6 ? head : body) : u > 0.35 ? body : tail);
      wedge(p, a, d0, d1, w0, w1, col, big || mid || hot);
    }
  }

  // ③ 붉은 울림 호 두 겹(2~7f): 띠 뒤 5px·13px — 포효가 울리며 따라온다. 2px 적 + 안쪽 1px 먹.
  if (f >= 2 && f <= 7) {
    const inner = outer - w;
    const echoes = [[inner - 5, 22, 9, 0], [inner - 13, 14, 16, 9]];
    echoes.forEach(([e, on, off, ph], k) => {
      if (e < 30 || (k === 1 && f >= 6)) return;
      const per = on + off;
      const fn = (v, ang) => {
        const an = ang < 0 ? ang + TAU : ang, m = (((an * e + ph) % per) + per) % per;
        return m < on ? 1 : 0;
      };
      p.ring(0, 0, e + 0.5, 2, (v, ang) => (fn(v, ang) ? C.RD : 0));
      p.ring(0, 0, e - 1.5, 1, (v, ang) => (fn(v, ang) ? C.INK : 0));
    });
  }

  // ④ 범 가죽 띠: 바깥 황백 앞머리 → 밝음 → 금 → 황 어둠 → 안쪽 붉은 털, 먹 줄무늬, 먹 테 안팎
  if (outer >= 8) {
    const inner = outer - w;
    const R2 = outer + 1.6;
    p.shade(-R2, -R2, R2, R2, (x, y) => {
      const d = Math.hypot(x, y);
      if (d > outer + 1 || d < inner - 1) return;
      let an = Math.atan2(y, x);
      if (an < 0) an += TAU;
      const q = outer - d;
      const seg = S.list[Math.floor(an / S.step) % S.n];
      const gone = breakG > 0 && seg.cut < breakG;
      if (q < 0 || q >= w) {
        if (gone) return;
        if (q < 0 && q >= -1) return C.INK;
        if (q >= w && q < w + 1) return C.INK;
        return;
      }
      const v = q / w;
      // 퍼지기 시작한 작은 띠(판정 0.4 안)는 줄무늬가 뭉개지므로 뜨거운 금 고리로만(먹 테 그대로)
      if (f <= 1) return q < 1.2 ? C.YH : v < 0.45 ? C.YL : v < 0.75 ? C.Y : C.RD;
      if (inStripe(S, an, d, q, w)) return gone && seg.cut < breakG - 0.3 ? undefined : C.INK;
      if (gone) return;
      if (t < HOLD - 1e-6) {
        const hot = f <= 1 || impact;
        if (q < 1) return C.YH;
        if (q < 2.2) return hot ? C.YH : C.YL;
        if (q < 3.4) return hot ? C.YL : C.Y;
        if (v < 0.5) return C.Y;
        if (v < 0.68) return C.YD;
        return C.RD;
      }
      if (q < 1) return g < 0.35 ? C.YL : C.Y;
      if (v < 0.48 - g * 0.3) return C.Y;
      if (v < 0.68) return C.YD;
      return C.RD;
    });
  }

  // ⑤ 금 털 뭉치: 줄무늬 칸마다 바깥으로 삐친 3~5px 털끝(밑동 2px → 끝 1px). 퍼지는 동안·닿는 순간.
  if (t < HOLD - 1e-6 && f >= 2) {
    for (let i = 0; i < S.n; i++) {
      const st = S.list[i];
      if (st.tuft < 0.25) continue;
      const a = (i + 0.5 + (rand(seed, i, 21) - 0.5) * 0.3) * S.step;
      const tilt = (rand(seed, i, 22) - 0.5) * 0.5;
      const len = (st.tuft > 0.75 ? 5 : st.tuft > 0.5 ? 4 : 3) + (impact ? 1 : 0);
      const ca = Math.cos(a), sa = Math.sin(a), nx = -sa, ny = ca;
      const tip = impact || f <= 1 ? C.YH : C.YL, base = impact || f <= 1 ? C.YL : C.Y;
      for (let k = 0; k < len; k++) {
        const d = outer + 0.5 + k, off = tilt * k;
        const x = ca * d + nx * off, y = sa * d + ny * off;
        p.px(x, y, k === len - 1 ? tip : base);
        if (k < len - 2) p.px(x + nx, y + ny, base);
      }
    }
  }

  // ⑥ 범 발톱: 닿는 순간(5f) 둘레 12 곳을 세 줄로 할퀴어 나감 → 6f 황백 → 7f 밝음 → 8~9f 붉은 상처 → 10~12f 먹 자국이 끊기며 사라짐
  if (f >= HIT && f <= 12) {
    const L = clamp(r * 0.17, 32, 54), sp = clamp(L * 0.2, 6, 9), wm = clamp(L * 0.14, 4.5, 7);
    for (let i = 0; i < NCLAW; i++) {
      const a = (i + 0.5) / NCLAW * TAU + (rand(seed, i, 81) - 0.5) * 0.06;
      const side = i % 2 === 0 ? 1 : -1;
      const dir = a + side * (0.7 + rand(seed, i, 82) * 0.15);
      const rc = r - W * 0.4;
      const cx = Math.cos(a) * rc, cy = Math.sin(a) * rc;
      const big = i % 3 === 0 ? 1.15 : 1;
      const k = f - HIT;
      const reveal = k === 0 ? 0.62 : 1;
      let col, rim = true, br = 0, wmul = 1;
      if (k <= 1) col = (v) => (v < 0.55 ? C.YH : C.YL);
      else if (k === 2) col = (v) => (v < 0.5 ? C.YL : C.Y);
      else if (k === 3) col = (v) => (v < 0.5 ? C.Y : C.RD);
      else if (k === 4) col = (v) => (v < 0.6 ? C.RD : C.INK);
      else { col = (v) => (v < 0.5 ? C.RD : C.INK); wmul = k === 5 ? 0.85 : k === 6 ? 0.7 : 0.55; br = k === 5 ? 0.15 : k === 6 ? 0.35 : 0.55; rim = false; }
      if (k >= 6) col = () => C.INK;
      claw(p, cx, cy, dir, sp * big, L * big, wm * big * wmul, reveal, col, rim, br, seed + i);
    }
  }

  // ⑦ 닿는 순간 금 털 조각이 판정 끝 바깥으로 튐(5~9f): 3~6px 획, 머리 황백
  if (t >= EXP - 1e-6) {
    const NS = Math.round(clamp(r / 4, 30, 96));
    for (let i = 0; i < NS; i++) {
      const t0 = EXP + rand(seed, i, 41) * 0.05, life = lerp(0.16, 0.28, rand(seed, i, 42)), u = (t - t0) / life;
      if (u < 0 || u > 1) continue;
      const a = (i + rand(seed, i, 43)) / NS * TAU, sp = lerp(8, 18, rand(seed, i, 44)) * clamp(r / 200, 0.9, 1.4);
      const d0 = r + 3 + ease.outQuad(u) * sp, d1 = d0 - lerp(2, 5.5, 1 - u);
      const ca = Math.cos(a), sa = Math.sin(a);
      p.line(ca * d1, sa * d1, ca * d0, sa * d0, u < 0.4 ? C.YL : u < 0.75 ? C.Y : C.YD);
      if (u < 0.35) p.px(ca * d0, sa * d0, C.YH);
    }
  }
}
