// 호작도 경악 파동(M7 재제작): 범 가죽 무늬(금 바탕 + 먹 줄무늬) 띠가 무당 발밑에서 판정 반경까지 퍼진다. o.r = 실제 판정 반경(크기 사다리).
// 0f: 판정 원 전체가 줄무늬 금 고리로 번쩍(어디까지 겁주는지) → 1~5f: 범 무늬 띠가 판정과 같은 속도(0.25초 직선)로 퍼짐,
// 앞머리 황백 + 바깥 털끝, 안쪽엔 붉은 꼬리 → 5f 판정 끝에 닿는 순간 번쩍 + 금 털 조각이 바깥으로 튐 → 7~11f 금 바탕이
// 마디마디 떨어져 나가며(6~9f) 먹 줄무늬만 잠깐 남고 사라진다. 0.5초 — 지금 호출부(age ≤ expand+recovery = 0.45초)와 거의 같은 길이. 6색: 먹 #1a1a1a · 적 어둠 · 황 4단.
// 중심 = 판정 중심(무당 발). 무당 몸 상자 안은 draw_sheet 가 비우므로 가운데엔 그리지 않는다.
import { hex, clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  INK: hex("#1a1a1a"), RD: hex("#8c1f22"), YD: hex("#a97c1b"), Y: hex("#e8b931"), YL: hex("#f5d66b"), YH: hex("#fff1b8"),
};
const FPS = 20, N = 10, EXP = 0.25, HOLD = 0.3, END = N / FPS;

export const meta = {
  name: "Hojakdo fear wave (M7)",
  desc: "Tiger-pelt shockwave: striped gold range flash, a gold band with ink tiger stripes expanding at the true hit speed to the hit radius, flash and fur flecks on arrival, then the gold flakes away segment by segment leaving the stripes.",
  tags: ["nk2", "weapon_red", "pulse", "fear", "one-shot"], size: [340, 340], origin: [170, 170], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { r: 151, seed: 11 },
};

export function frame(o) {
  const R = Math.round(o.r) + 12;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

/** 줄무늬 표(반경마다 같은 씨앗 → 같은 무늬). 칸 간격 ≈ 9px, 바깥/안쪽에서 번갈아 파고드는 쐐기 + 갈고리 굽음 + 일부 두 갈래. */
function stripes(r, W, seed) {
  const P = clamp(r * 0.062, 7.5, 11);
  const n = Math.max(16, Math.round((TAU * (r - W * 0.5)) / P));
  const list = [];
  for (let i = 0; i < n; i++) {
    const out = i % 2 === 0 ? rand(seed, i, 1) < 0.8 : rand(seed, i, 1) < 0.25;
    list.push({
      out,
      L: rand(seed, i, 2) < 0.3 ? 1.05 : lerp(0.5, 0.85, rand(seed, i, 3)),
      w0: lerp(2.2, 3.4, rand(seed, i, 4)) * clamp(W / 12, 0.85, 1.55),
      hook: (rand(seed, i, 5) < 0.5 ? -1 : 1) * lerp(0.35, 0.9, rand(seed, i, 6)),
      j: (rand(seed, i, 7) - 0.5) * 0.35,
      fork: rand(seed, i, 8) < 0.22,
      cut: rand(seed, i, 9),            // 금 바탕이 떨어져 나가는 순서(뒤 칸)
    });
  }
  return { n, step: TAU / n, list };
}

/** (각, 거리) 가 줄무늬 먹 안인가. q = 띠 바깥 끝에서 안쪽으로 잰 깊이(px), w = 띠 폭. */
function inStripe(S, an, d, q, w) {
  const i0 = Math.round(an / S.step);
  for (let k = i0 - 1; k <= i0 + 1; k++) {
    const st = S.list[((k % S.n) + S.n) % S.n];
    const depth = st.out ? q : w - 1 - q;
    if (depth < -0.6) continue;
    const span = st.L * w, u = depth / span;
    if (u > 1) continue;
    const th = (k + st.j) * S.step;
    const ds = (an - th) * d - st.hook * u * u * w * 0.5;
    const hw = st.w0 * 0.5 * Math.pow(1 - u, 0.75) + 0.3;
    if (Math.abs(ds) < hw) return true;
    if (st.fork && u > 0.35) {
      const ds2 = ds + (u - 0.35) * w * 0.55 * (st.hook > 0 ? 1 : -1);
      if (Math.abs(ds2) < hw * 0.8) return true;
    }
  }
  return false;
}

export function draw(p, t, o) {
  const r = Math.round(o.r), seed = o.seed;
  if (t >= END - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6);
  const W = clamp(Math.round(r * 0.085), 8, 18);
  const S = stripes(r, W, seed);

  // 띠 바깥 반경·폭
  let outer, w, g = 0;
  if (t < EXP - 1e-6) {
    outer = r * (t / EXP);
    w = Math.min(W, Math.max(3, outer * 0.42));
  } else if (t < HOLD - 1e-6) {
    outer = r; w = W;
  } else {
    g = clamp((t - HOLD) / (END - HOLD));
    outer = r + Math.round(ease.outQuad(g) * 3);
    w = Math.max(3, Math.round(W * (1 - 0.45 * g)));
  }
  const impact = f === 5 || f === 6;
  const breakG = g > 0 ? ease.inQuad(g) * 0.9 + g * 0.15 : 0;

  // ① 판정 원 번쩍: 0f 3px 황백·황 띠 + 먹 줄무늬 눈금(범 가죽 고리), 1f 2px 황, 2~4f 황 어둠 점선(파동이 멈출 자리 안내)
  if (f <= 4) {
    const th = f === 0 ? 3 : f === 1 ? 2 : 1;
    p.ring(0, 0, r + 0.5, th, (v, ang) => {
      const an = ang < 0 ? ang + TAU : ang, s = an * r;
      const m = ((s % 9) + 9) % 9;
      if (f === 0) return m < 7 ? (v > 0.66 ? C.YH : v > 0.33 ? C.YL : C.Y) : C.INK;
      if (f === 1) return m < 7 ? (v > 0.5 ? C.YL : C.Y) : C.INK;
      return m < 3 ? C.YD : 0;
    });
    if (f <= 1) {
      // 먹 테(회색 무리 위에서 고리 선을 지킨다)
      p.ring(0, 0, r + 1.5, 1, C.INK);
      p.ring(0, 0, r + 0.5 - th, 1, C.INK);
    }
  }

  // ② 범 가죽 띠
  if (outer >= 6) {
    const inner = outer - w;
    const R2 = outer + 1.6;
    p.shade(-R2, -R2, R2, R2, (x, y) => {
      const d = Math.hypot(x, y);
      if (d > outer + 1 || d < inner - 1) return;
      let an = Math.atan2(y, x);
      if (an < 0) an += TAU;
      const q = outer - d;
      // 떨어져 나가는 마디(줄무늬 사이 칸)
      const seg = S.list[Math.floor(an / S.step) % S.n];
      const gone = breakG > 0 && seg.cut < breakG;
      if (q < 0 || q >= w) {
        // 먹 테: 바깥 1px · 안쪽 1px
        if (gone) return;
        if (q < 0 && q >= -1) return C.INK;
        if (q >= w && q < w + 1) return C.INK;
        return;
      }
      const v = q / w;
      const ink = inStripe(S, an, d, q, w);
      if (ink) return gone && seg.cut < breakG - 0.35 ? undefined : C.INK;
      if (gone) return;
      if (t < HOLD - 1e-6) {
        const hot = f <= 2 || impact;
        if (q < 1) return hot ? C.YH : C.YL;
        if (q < 2.2) return hot ? C.YL : C.Y;
        if (v < 0.62) return C.Y;
        if (q >= w - 1.2) return C.RD;
        return C.YD;
      }
      if (q < 1) return g < 0.4 ? C.YL : C.Y;
      if (v < 0.55 - g * 0.4) return C.Y;
      if (q >= w - 1.2) return C.RD;
      return C.YD;
    });
  }

  // ③ 바깥 털끝: 줄무늬 칸마다 2px 금 털 한 가닥이 파동 앞으로 삐친다(퍼지는 동안·닿는 순간). 외톨이 1px 은 두지 않는다.
  if (t < HOLD - 1e-6 && outer >= 14) {
    for (let i = 0; i < S.n; i++) {
      if (rand(seed, i, 23) < 0.3) continue;
      const a = (i + 0.5 + (rand(seed, i, 21) - 0.5) * 0.3) * S.step;
      const ca = Math.cos(a), sa = Math.sin(a), tilt = (rand(seed, i, 22) - 0.5) * 0.08;
      const c2 = Math.cos(a + tilt), s2 = Math.sin(a + tilt);
      p.px(ca * (outer + 0.5), sa * (outer + 0.5), impact || f <= 2 ? C.YL : C.Y);
      p.px(c2 * (outer + 1.5), s2 * (outer + 1.5), impact || f <= 2 ? C.YL : C.Y);
    }
  }

  // ④ 안쪽 메아리: 퍼지는 동안 띠 뒤 4px 에 붉은 끊긴 호 한 겹(뒤따르는 울림), 띠 뒤 9px 에 황 어둠 짧은 호
  if (f >= 2 && f <= 5) {
    const inner = outer - w;
    const e1 = inner - 3, e2 = inner - 8;
    if (e1 > 24) p.ring(0, 0, e1 + 0.5, 1, (v, ang) => {
      const an = ang < 0 ? ang + TAU : ang, m = (((an * e1) % 14) + 14) % 14;
      return m < 9 ? C.RD : 0;
    });
    if (e2 > 24 && f <= 4) p.ring(0, 0, e2 + 0.5, 1, (v, ang) => {
      const an = ang < 0 ? ang + TAU : ang, m = (((an * e2 + 7) % 14) + 14) % 14;
      return m < 4 ? C.RD : 0;
    });
  }

  // ⑤ 닿는 순간 금 털 조각이 판정 끝 바깥으로 튐(5~8f): 3~5px 획, 머리 황백
  if (t >= EXP - 1e-6) {
    const NS = Math.round(clamp(r / 5, 16, 52));
    for (let i = 0; i < NS; i++) {
      const t0 = EXP + rand(seed, i, 41) * 0.05, life = lerp(0.14, 0.24, rand(seed, i, 42)), u = (t - t0) / life;
      if (u < 0 || u > 1) continue;
      const a = (i + rand(seed, i, 43)) / NS * TAU, sp = lerp(6, 13, rand(seed, i, 44)) * clamp(r / 120, 0.8, 1.4);
      const d0 = r + 2 + ease.outQuad(u) * sp, d1 = d0 - lerp(1.5, 4.5, 1 - u);
      const ca = Math.cos(a), sa = Math.sin(a);
      p.line(ca * d1, sa * d1, ca * d0, sa * d0, u < 0.45 ? C.YL : C.Y);
      if (u < 0.35) p.px(ca * d0, sa * d0, C.YH);
    }
  }
}
