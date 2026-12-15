// 부채 돌풍(M7 재제작): 판정 부채꼴(반경 o.r = 실제 판정 반경, 전체각 o.deg)만 한 접부채가 펼쳐졌다가
// 그 부채살이 바람 줄기가 되어 바깥으로 불어 나간다.
//   f0  부채 펼침(영웅 프레임): 바깥 호(판정 끝) 2px 흰 + 먹 받침, 부채살·접힌 주름·안쪽 지면 호 — 어디까지 닿는지 한눈에
//   f1~3 부채살이 바깥으로 달리는 바람 줄기로 풀리고, 바람결 곡선 3줄(앞 물결)이 판정 끝까지 밀려 나간다. 양 끝은 안으로 말린다
//   f4~5 앞 물결이 판정 끝에서 부서져 작은 바람 갈고리(소용돌이)로 흩어지며 식는다
// 6색: 먹 #1a1a1a · 한지 #857154 #b29d76 #d2c19c #e9dcc0 · 예약 백 #f2ece0(흰 무구 bk 바람).
// 오른쪽(+x)을 본다. 원점 = 부채꼴 꼭짓점 = 판정 중심(무당 발). 16 방향은 내보내기가 o.angle 로 줄마다 다시 그린다(1배 래스터).
import { hex, clamp, rand, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), D: hex("#857154"), M: hex("#b29d76"), L: hex("#d2c19c"), H: hex("#e9dcc0"), W: hex("#f2ece0"),
};
const FPS = 18, N = 6;

export const meta = {
  name: "Buchae gust (M7)",
  desc: "A folding fan as big as the hit cone snaps open, then its ribs blow outward as wind streams while three wind lines push to the true range and curl apart.",
  tags: ["nk2", "melee", "weapon_white", "cone", "wind", "one-shot"], size: [240, 240], origin: [120, 120],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 118, deg: 90, seed: 7 },
};

export function frame(o) {
  const R = Math.round(o.r) + 3;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

// 부채꼴 둘레 띠: 반지름 rad(바깥) 에서 안으로 w(u) px, 각 a0..a1. col(u, e, ww) — e = 바깥에서 잰 px 깊이(0 = 바깥 테).
function band(p, rad, w, a0, a1, col) {
  const wf = typeof w === "function";
  const wMax = wf ? 12 : w;
  const ri = Math.max(0, rad - wMax - 1);
  let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
  const pts = [a0, a1];
  if (a0 < 0 && a1 > 0) pts.push(0);
  if (a0 < Math.PI / 2 && a1 > Math.PI / 2) pts.push(Math.PI / 2);
  if (a0 < -Math.PI / 2 && a1 > -Math.PI / 2) pts.push(-Math.PI / 2);
  for (const a of pts) for (const r of [ri, rad]) {
    const x = Math.cos(a) * r, y = Math.sin(a) * r;
    x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y);
  }
  const span = a1 - a0;
  p.shade(x0 - 1, y0 - 1, x1 + 1, y1 + 1, (x, y) => {
    const d = Math.hypot(x, y);
    if (d > rad || d < ri) return;
    const g = Math.atan2(y, x);
    if (g < a0 || g > a1) return;
    const u = (g - a0) / span, ww = wf ? w(u) : w;
    const e = rad - d;
    if (ww <= 0 || e >= ww) return;
    return col(u, e, ww);
  });
}

// 바람 갈고리(구름무늬 끝): (x, y) 에서 접선 (tx, ty) 로 나가 side(+1 왼쪽 / −1 오른쪽)로 말리는 나선.
// 앞 40% 는 2px(안쪽으로 한 겹 더), 끝으로 갈수록 가늘고 어두워진다. k = 0..1 식음.
function curl(p, x, y, tx, ty, side, rr, turns, k) {
  const nx = -ty * side, ny = tx * side;
  const cx = x + nx * rr, cy = y + ny * rr;
  const a0 = Math.atan2(y - cy, x - cx);
  const steps = Math.max(12, Math.round(rr * 7 * turns));
  let px = x, py = y;
  for (let i = 1; i <= steps; i++) {
    const s = i / steps, a = a0 + side * s * turns * Math.PI * 2;
    const r = rr * (1 - 0.45 * s);
    const qx = cx + Math.cos(a) * r, qy = cy + Math.sin(a) * r;
    const c = s < 0.3 ? (k < 0.35 ? C.W : k < 0.7 ? C.H : C.L) : s < 0.7 ? (k < 0.5 ? C.H : C.L) : k < 0.5 ? C.L : C.M;
    if (s < 0.4 && rr >= 4) {
      const ix = (cx - qx) / r, iy = (cy - qy) / r;
      p.line(px + ix, py + iy, qx + ix, qy + iy, k < 0.5 ? C.L : C.M);
    }
    p.line(px, py, qx, qy, c);
    px = qx; py = qy;
  }
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const R = o.r, H = (o.deg * Math.PI) / 360, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const s = clamp(R / 118, 0.8, 2.2);                 // 크기 비(굵기·갈고리 크기)
  const rIn = clamp(Math.round(R * 0.12), 9, 20);      // 사북(부채 손잡이) 쪽 빈자리
  const leaf = R - clamp(Math.round(R * 0.3), 16, 60); // 지면(부채 종이) 안쪽 호
  const nRib = Math.max(5, Math.round(o.deg / 15) + 1); // 부채살 수(15° 간격)
  const ribA = (i) => -H + (2 * H * i) / (nRib - 1);
  const panel = (2 * H) / (nRib - 1);

  // ① f0 부채 펼침 — 판정 부채꼴 전체를 한 번에: 주름진 종이 지면 + 살 + 판정 끝 흰 테 ───────────
  if (f === 0) {
    band(p, R + 1, R + 1 - leaf + 1, -H, H, (u, e) => {
      if (e < 1) return C.OUT;                         // 판정 끝 바깥 1px 먹(회색 무리 위 경계)
      if (e < 2) return C.W;                           // 판정 끝 = 흰 테
      const g = -H + u * 2 * H, q = (g + H) / panel, fq = q - Math.floor(q);
      const dRib = Math.min(fq, 1 - fq) * panel * (R + 1 - e);   // 가까운 살까지 px
      if (dRib < 0.62) return C.OUT;                    // 살(지면 위) — 먹 1px 로 주름 경계
      if (e >= R + 1 - leaf - 1) return C.OUT;          // 지면 안쪽 가장자리
      if (e < 3.2) return C.H;                          // 종이 윗단 밝은 테
      return fq < 0.5 ? C.H : C.L;                      // 접힌 주름: 반은 빛, 반은 그늘
    });
    // 살(사북 → 지면): 흰 1px, 가장자리 살은 2px(바깥 먹)
    for (let i = 0; i < nRib; i++) {
      const a = ribA(i), ca = Math.cos(a), sa = Math.sin(a);
      const edge = i === 0 || i === nRib - 1;
      if (edge) {
        const side = i === 0 ? -1 : 1, nx = -sa * side, ny = ca * side;
        p.line(ca * rIn + nx, sa * rIn + ny, ca * R + nx, sa * R + ny, C.OUT);
      }
      p.line(ca * rIn, sa * rIn, ca * (leaf - 1), sa * (leaf - 1), (u) => (u < 0.5 ? C.L : C.H));
    }
    band(p, rIn + 1, 2, -H - 0.2, H + 0.2, (u, e) => (e < 1 ? C.W : C.L));   // 사북 고리
    return;
  }

  const T = (f - 1) / (N - 2);                          // f1 → 0, f5 → 1
  const hot = f <= 2;
  const front = R * lerp(0.5, 0.985, ease.outCubic(clamp(T * 1.35)));
  const gap = clamp(Math.round(R * 0.06), 5, 12);

  // ② 판정 끝 호: f1 실선 2px → f2 긴 점선 → f3 점(앞 물결이 닿기 전까지 범위를 남긴다)
  if (f <= 3) {
    const per = f === 1 ? 0 : f === 2 ? 8 : 5, on = f === 2 ? 5 : 2;
    band(p, R + (f === 1 ? 1 : 0), f === 1 ? 2 : 1, -H, H, (u, e) => {
      if (per) { const k = Math.floor(u * 2 * H * R) % per; if (k >= on) return; }
      return f === 1 ? (e < 1 ? C.OUT : C.H) : f === 2 ? C.L : C.M;
    });
  }

  // ②' f1 지면 잔상: 접힌 주름 가운데 줄(한지 어둠)과 지면 안쪽 호 점선 — 펼친 부채에서 바람으로 넘어가는 다리
  if (f === 1) {
    for (let i = 0; i < nRib - 1; i++) {
      const a = ribA(i) + panel * 0.5, ca = Math.cos(a), sa = Math.sin(a);
      p.line(ca * (leaf + 2), sa * (leaf + 2), ca * (R - 3), sa * (R - 3), (u) => (u > 0.6 ? C.M : C.D), (u) => (u < 0.3 ? 0 : 1));
    }
    band(p, leaf, 1, -H, H, (u) => (Math.floor(u * 2 * H * leaf) % 4 < 2 ? C.M : 0));
  }

  // ③ 가장자리 살: 부채꼴 옆 경계를 f1~2 동안 남긴다(안쪽부터 걷힘)
  if (f <= 2) {
    for (const side of [-1, 1]) {
      const a = side * H, ca = Math.cos(a), sa = Math.sin(a), nx = -sa * side, ny = ca * side;
      const r0 = f === 1 ? leaf : lerp(leaf, R, 0.55), r1 = R - 1;
      p.line(ca * r0 + nx, sa * r0 + ny, ca * r1 + nx, sa * r1 + ny, C.OUT);
      p.line(ca * r0, sa * r0, ca * r1, sa * r1, (u) => (f === 1 ? (u > 0.5 ? C.H : C.L) : C.L), (u) => (u < 0.15 ? 0 : 1));
    }
  }

  // ⑤ 바람결 곡선 3줄: 앞 물결이 판정 끝까지 밀려 나간다. 줄마다 각 범위가 다르고, 끝이 가늘다
  const strands = [
    // [반경 뒤처짐(gap 배), a0(H 배), a1(H 배), 굵기, 언제 끝나나(T)]
    [0, -0.94, 0.94, clamp(Math.round(3.4 * s), 3, 6), 1.0],
    [1, -0.8, -0.06, clamp(Math.round(2.4 * s), 2, 5), 0.8],
    [1, 0.08, 0.8, clamp(Math.round(2.4 * s), 2, 5), 0.8],
    [2, -0.42, 0.38, clamp(Math.round(1.8 * s), 2, 4), 0.62],
  ];
  // 큰 부채(도량·단계로 판정이 커졌을 때)는 바람결을 더 촘촘히 — 크기가 커진 만큼 줄도 는다
  if (s >= 1.35) strands.push([2.6, -0.88, -0.5, clamp(Math.round(1.6 * s), 2, 4), 0.7], [2.6, 0.48, 0.86, clamp(Math.round(1.6 * s), 2, 4), 0.7]);
  if (s >= 1.8) strands.push([3.4, -0.25, 0.2, 2, 0.55]);
  // 줄기 머리는 지금 살아 있는 가장 안쪽 바람결보다 안에서 멈춘다(줄기와 물결이 겹쳐 '+' 모양이 되지 않게)
  let lagMax = 0;
  for (const st of strands) if (T <= st[4] + 1e-6) lagMax = Math.max(lagMax, st[0]);

  // ④ 부채살 → 바람 줄기: 앞 물결 뒤를 따라 달리는 살 모양 줄기(머리는 물결 바로 뒤, 꼬리는 길게 식는다)
  for (let i = 1; i < nRib - 1; i++) {
    const a = ribA(i) + (rand(seed, i, 6) - 0.5) * panel * 0.25, ca = Math.cos(a), sa = Math.sin(a);
    const lag = (3 + rand(seed, i, 1) * 5) * s;
    const head = Math.min(R - 2, front - lagMax * gap * (1 + T * 0.5) - lag - 3);
    const len = R * lerp(0.4, 0.12, T) * (0.8 + rand(seed, i, 7) * 0.4);
    const tail = Math.max(rIn + 2, head - len);
    if (head - tail < 3 || f >= 5) continue;
    if (f <= 3) {
      const nx = -sa, ny = ca;
      p.line(ca * (tail + (head - tail) * 0.4) + nx, sa * (tail + (head - tail) * 0.4) + ny, ca * head + nx, sa * head + ny, C.OUT);
    }
    if (s >= 1.6 && f <= 3) {
      const nx = sa, ny = -ca;                          // 큰 부채: 줄기 머리쪽 2px(반대편 한 겹)
      p.line(ca * (tail + (head - tail) * 0.55) + nx, sa * (tail + (head - tail) * 0.55) + ny, ca * head + nx, sa * head + ny, f <= 2 ? C.L : C.M);
    }
    p.line(ca * tail, sa * tail, ca * head, sa * head, (u) => {
      if (u > 0.8) return hot ? C.W : C.H;
      if (u > 0.4) return f <= 3 ? C.L : C.M;
      return f <= 2 ? C.M : C.D;
    }, (u) => (u < 0.25 ? u / 0.25 : 1));
  }

  for (let k = 0; k < strands.length; k++) {
    const [lag, b0, b1, w0, endT] = strands[k];
    if (T > endT + 1e-6) continue;
    const life = T / endT;
    const rad = Math.min(R, front - lag * gap * (1 + T * 0.5));
    if (rad < rIn + 6) continue;
    // 식으면서 가운데 몇 군데가 끊긴다(f4~5)
    const cuts = f >= 4 ? (k === 0 ? 3 : 1) : 0, cw = lerp(0.05, 0.16, clamp((life - 0.6) / 0.4));
    const ww = (u) => {
      for (let c = 0; c < cuts; c++) {
        const cu = (c + 0.5 + (rand(seed, k, c, 9) - 0.5) * 0.5) / cuts;
        if (Math.abs(u - cu) < cw) return 0;
      }
      const taper = Math.pow(Math.sin(Math.PI * u), 0.5);
      const thin = lerp(1, 0.5, ease.inQuad(life));
      return Math.max(0, Math.round(w0 * taper * thin));
    };
    band(p, rad, ww, b0 * H, b1 * H, (u, e, wu) => {
      if (wu <= 1) return f <= 3 ? C.L : C.M;
      if (e < 1) return hot ? C.W : f <= 3 ? C.H : C.L;
      if (e >= wu - 1 && wu >= 3 && f <= 4) return C.OUT;
      if (e < 2) return f <= 3 ? C.H : C.L;
      return f <= 2 ? C.L : C.M;
    });
    // 앞줄 양 끝은 안쪽(꼭짓점 쪽)으로 말린다(f2~4)
    if (k === 0 && f >= 2 && f <= 4) {
      for (const side of [-1, 1]) {
        const a = (side < 0 ? b0 : b1) * H, ca = Math.cos(a), sa = Math.sin(a);
        const tx = -sa * side, ty = ca * side;       // 각이 커지는 쪽 접선
        const rr = clamp(5 * s, 4, 10) * lerp(0.9, 1.15, life);
        // 끝에서 바깥으로 말리면 판정 끝을 넘으니 안쪽으로 말린다: 접선 기준 바깥 법선 반대쪽
        curl(p, ca * (rad - 1), sa * (rad - 1), tx, ty, -side, rr, 0.62, (f - 2) / 2);
      }
    }
  }

  // ⑥ 판정 끝에서 부서진 앞 물결 조각: 판정 끝 호를 따라 짧은 호 + 끝 갈고리, 바깥으로 1~2px 밀리며 식는다(f4~5)
  if (f >= 4) {
    const age = f - 4;
    const nW = Math.max(3, Math.round((o.deg / 30) * Math.sqrt(s)));
    for (let i = 0; i < nW; i++) {
      const c0 = lerp(-H * 0.86, H * 0.86, (i + 0.5 + (rand(seed, i, 3) - 0.5) * 0.4) / nW);
      const rad = Math.min(R, R - 1 - rand(seed, i, 4) * gap * 1.2 + age);
      const len = (clamp(9 * s, 7, 18) * (1 - age * 0.35)) / rad;   // 조각 길이(rad)
      const side = i % 2 ? -1 : 1;
      const a0 = side > 0 ? c0 - len : c0, a1 = side > 0 ? c0 : c0 + len;
      band(p, rad, (u) => (age ? 1 : side > 0 ? (u > 0.35 ? 2 : 1) : u < 0.65 ? 2 : 1), a0, a1, (u, e) =>
        age ? (side > 0 ? (u > 0.5 ? C.L : C.M) : u < 0.5 ? C.L : C.M) : e < 1 ? C.H : C.L);
      const ea = side > 0 ? a1 : a0, ca = Math.cos(ea), sa = Math.sin(ea);
      const tx = -sa * side, ty = ca * side;
      curl(p, ca * (rad - 0.5), sa * (rad - 0.5), tx, ty, -side, clamp(3.4 * s, 3, 7) * (1 - age * 0.2), 0.6, 0.4 + age * 0.6);
    }
  }
}
