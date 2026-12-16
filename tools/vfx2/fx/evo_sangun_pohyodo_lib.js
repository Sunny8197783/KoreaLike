// 산군포효도(山君咆哮圖, 호작도 진화) 공용 도구. 호작도 파동(hojakdo_ring.js)의 범 가죽 줄무늬 표를 그대로 옮겨 와(원본은 고치지 않는다)
// 진화 쪽 띠 폭·발톱 자국·포효 빛살에 맞게 쓴다. 6색: 먹 · 적 어둠 · 황 4단(어둠·황·밝음·황백) — 호작도와 같은 집안, 흰색(bk) 없음.
import { hex, clamp, rand, TAU, lerp } from "../../vendor/pixelfx/src/core/index.js";

export const C = {
  INK: hex("#1a1a1a"), RD: hex("#8c1f22"), YD: hex("#a97c1b"), Y: hex("#e8b931"), YL: hex("#f5d66b"), YH: hex("#fff1b8"),
};

/** 줄무늬 표(반경마다 같은 씨앗 → 같은 무늬). 칸 간격 ≈ 9~12px, 바깥/안쪽에서 번갈아 파고드는 쐐기 + 갈고리 굽음 + 일부 두 갈래. */
export function stripes(r, W, seed) {
  const P = clamp(r * 0.05, 9, 12.5);
  const n = Math.max(24, Math.round((TAU * (r - W * 0.5)) / P));
  const list = [];
  for (let i = 0; i < n; i++) {
    const out = i % 2 === 0 ? rand(seed, i, 1) < 0.82 : rand(seed, i, 1) < 0.28;
    list.push({
      out,
      L: rand(seed, i, 2) < 0.3 ? 1.05 : lerp(0.48, 0.82, rand(seed, i, 3)),
      w0: lerp(2.4, 3.6, rand(seed, i, 4)) * clamp(W / 12, 0.9, 1.7),
      hook: (rand(seed, i, 5) < 0.5 ? -1 : 1) * lerp(0.35, 0.9, rand(seed, i, 6)),
      j: (rand(seed, i, 7) - 0.5) * 0.35,
      fork: rand(seed, i, 8) < 0.24,
      cut: rand(seed, i, 9),
      tuft: rand(seed, i, 10),
    });
  }
  return { n, step: TAU / n, list };
}

/** (각, 거리) 가 줄무늬 먹 안인가. q = 띠 바깥 끝에서 안쪽으로 잰 깊이(px), w = 띠 폭. */
export function inStripe(S, an, d, q, w) {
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

/**
 * 범 발톱 자국 한 벌(세 줄 할퀸 자국). 중심 (cx, cy), 진행 방향 각 dir, 줄 사이 sp, 길이 L, 최대 폭 wmax.
 * reveal(0..1) = 할퀴어 나간 만큼, col(v, u) → v 0 가운데 ~ 1 가장자리 색(0 이면 비움), rim = 바깥 1px 먹 테.
 * 세 줄은 가운데가 길고 굵다. 살짝 휜 획(bow)이라 손톱으로 긁은 모양.
 */
export function claw(p, cx, cy, dir, sp, L, wmax, reveal, col, rim, breakK = 0, seed = 0) {
  const dx = Math.cos(dir), dy = Math.sin(dir), nx = -dy, ny = dx;
  const reach = L * 0.5 + sp + wmax + 2;
  p.shade(cx - reach, cy - reach, cx + reach, cy + reach, (x, y) => {
    const lx = x - cx, ly = y - cy;
    const s = lx * dx + ly * dy, q0 = lx * nx + ly * ny;
    let best = null;
    for (let k = -1; k <= 1; k++) {
      const Lk = k === 0 ? L : L * 0.82, wk = k === 0 ? wmax : wmax * 0.8;
      const sk = s + k * sp * 0.35;            // 바깥 두 줄은 살짝 어긋나게
      const u = sk / Lk + 0.5;
      if (u < 0 || u > 1) continue;
      if (u > reveal) continue;
      const bow = 1 - (2 * u - 1) ** 2;
      const q = q0 - k * sp - bow * Lk * 0.08;
      const hw = wk * 0.5 * Math.pow(Math.sin(Math.PI * clamp(u, 0, 1)), 0.55) + 0.25;
      const aq = Math.abs(q);
      if (breakK > 0) {
        const seg = Math.floor(u * 6);
        if (rand(seed, k + 2, seg) < breakK) continue;
      }
      if (aq < hw) { best = { v: aq / hw, u, rimOnly: false }; break; }
      if (rim && aq < hw + 1 && !best) best = { v: 1, u, rimOnly: true };
    }
    if (!best) return;
    if (best.rimOnly) return C.INK;
    return col(best.v, best.u) || undefined;
  });
}

/**
 * 포효 빛살 쐐기: 각 a, 반경 d0(밑동, 폭 w0) → d1(끝, 폭 w1). col(u, v) — u 0 밑동 ~ 1 끝, v 0 가운데 ~ 1 가장자리.
 * rim = 바깥 1px 먹 테(회색 잡귀 위에서도 빛살 선이 서게).
 */
export function wedge(p, a, d0, d1, w0, w1, col, rim) {
  const ca = Math.cos(a), sa = Math.sin(a), L = d1 - d0;
  if (L <= 1) return;
  const pad = Math.max(w0, w1) * 0.5 + 2;
  const xs = [ca * d0, ca * d1], ys = [sa * d0, sa * d1];
  p.shade(Math.min(...xs) - pad, Math.min(...ys) - pad, Math.max(...xs) + pad, Math.max(...ys) + pad, (x, y) => {
    const s = x * ca + y * sa, q = Math.abs(-x * sa + y * ca);
    const u = (s - d0) / L;
    if (u < -0.02 || u > 1.02) return;
    const hw = lerp(w0, w1, clamp(u)) * 0.5;
    if (q < hw) return col(clamp(u), q / Math.max(hw, 0.01)) || undefined;
    if (rim && q < hw + 1 && u > 0.04) return C.INK;
  });
}
