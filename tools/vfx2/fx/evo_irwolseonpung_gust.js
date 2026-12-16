// 일월선풍 돌풍(진화 M7): 부채 돌풍(buchae_gust)의 진화판. 같은 접부채 실루엣 + 금 살·금 테 + 지면에 그린 해(日)·달(月).
//   f0  부채 펼침(영웅 프레임): 판정 부채꼴 전체 — 판정 끝 흰 2px + 금 테 + 먹 받침, 금 부채살, 주름 지면(옅은 금/한지),
//       지면 왼쪽엔 금 해(빛살), 오른쪽엔 흰 초승달 — 부채가 '일월 부채'가 된 것을 한눈에
//   f1  부채 윤곽이 남고 바람결 3줄이 0.5r 에서 출발, 해·달이 지면에서 떠오른다
//   f2~3 부채살이 금 머리 바람 줄기로 풀리고, 해·달이 바람을 타고 판정 끝 쪽으로 날아가며 꼬리를 끈다(→ 공전 회오리가 된다)
//   f4~5 앞 물결이 판정 끝에서 바람 갈고리로 부서지고, 해·달은 금/흰 소용돌이로 말려 사라진다
// 6색: 먹 #1a1a1a · 한지 #857154 #d2c19c · 금 #e8b931 · 옅은 금 #fff1b8 · 예약 백 #f2ece0(흰 무구).
// 오른쪽(+x)을 본다. 원점 = 부채꼴 꼭짓점 = 판정 중심(무당 발). 16 방향은 내보내기가 o.angle 로 줄마다 다시 그린다(1배 래스터).
import { clamp, rand, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { CG as C, band, curl, sun, moon } from "./evo_irwolseonpung_lib.js";

const FPS = 18, N = 6;
const HOT = [C.W, C.P, C.L, C.D];          // 갈고리 식음 순서
const GOLD = [C.W, C.G, C.P, C.D];

export const meta = {
  name: "Irwolseonpung gust (M7 evo)",
  desc: "The evolved fan gust: a gilded folding fan the size of the hit cone snaps open with a sun and a crescent moon painted on its leaf, then its ribs blow outward as gold-headed wind streams while the sun and moon ride the wind to the range edge and curl away.",
  tags: ["nk2", "melee", "weapon_white", "evolution", "cone", "wind", "one-shot"], size: [420, 420], origin: [210, 210],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 196, deg: 130, seed: 13 },
};

export function frame(o) {
  const R = Math.round(o.r) + 3;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const R = o.r, H = (o.deg * Math.PI) / 360, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const s = clamp(R / 118, 0.8, 2.4);
  const rIn = clamp(Math.round(R * 0.12), 9, 24);
  const leafW = clamp(Math.round(R * 0.3), 16, 64);
  const leaf = R - leafW;                               // 지면 안쪽 호
  const nRib = Math.max(5, Math.round(o.deg / 13) + 1); // 부채살 수(진화: 더 촘촘히)
  const ribA = (i) => -H + (2 * H * i) / (nRib - 1);
  const panel = (2 * H) / (nRib - 1);
  // 해·달 문장 자리: 지면 가운데 반경, 부채꼴 양쪽 1/3 지점
  const re = Math.round(clamp(leafW * 0.3, 6, 17));
  const emA = [-H * 0.5, H * 0.5];
  const emR0 = leaf + leafW * 0.5;

  // 해·달 그리기(위치 x, y, 크기 k = 0..1, 회전 rot)
  const drawSun = (x, y, rr, rot, rays) => sun(p, x, y, rr, rot, { OUT: C.OUT, G: C.G, P: C.P, W: C.W, ray: rays ? C.G : 0, rayTip: C.P }, rr >= 10 ? 12 : 8);
  const drawMoon = (x, y, rr, rot) => moon(p, x, y, rr, rot, { OUT: C.OUT, body: C.W, shade: C.P });

  // ① f0 부채 펼침 ─────────────────────────────────────────────
  if (f === 0) {
    band(p, R + 1, R + 1 - leaf + 1, -H, H, (u, e) => {
      if (e < 1) return C.OUT;                         // 판정 끝 바깥 먹
      if (e < 2) return C.W;                           // 판정 끝 = 흰 테
      if (e < 3) return C.G;                           // 금 테(진화)
      if (e < 4) return C.OUT;                         // 금 테 안 먹 줄(테가 종이에서 떠 보이게)
      const g = -H + u * 2 * H, q = (g + H) / panel, fq = q - Math.floor(q);
      const dRib = Math.min(fq, 1 - fq) * panel * (R + 1 - e);
      if (dRib < 0.62) return C.OUT;                    // 살 자리 주름 경계
      if (e >= R + 1 - leaf - 1) return C.OUT;          // 지면 안쪽 가장자리
      if (e >= R - leaf - 2) return C.G;                // 지면 안쪽 금 띠
      if (e < 5.2) return C.P;
      return fq < 0.5 ? C.P : C.L;                      // 접힌 주름: 빛(옅은 금) / 그늘(한지)
    }, R + 4);
    // 살(사북 → 지면): 금 1px(가운데 줄은 옅은 금 머리), 가장자리 살은 2px(바깥 먹 + 흰)
    for (let i = 0; i < nRib; i++) {
      const a = ribA(i), ca = Math.cos(a), sa = Math.sin(a);
      const edge = i === 0 || i === nRib - 1;
      if (edge) {
        const side = i === 0 ? -1 : 1, nx = -sa * side, ny = ca * side;
        p.line(ca * rIn + nx, sa * rIn + ny, ca * R + nx, sa * R + ny, C.OUT);
        p.line(ca * rIn, sa * rIn, ca * (R - 1), sa * (R - 1), (u) => (u < 0.4 ? C.G : C.W));
      } else {
        const nx = -sa, ny = ca;
        p.line(ca * rIn + nx, sa * rIn + ny, ca * (leaf - 1) + nx, sa * (leaf - 1) + ny, C.OUT);
        p.line(ca * rIn, sa * rIn, ca * (leaf - 1), sa * (leaf - 1), (u) => (u < 0.55 ? C.G : C.P));
      }
    }
    band(p, rIn + 2, 3, -H - 0.25, H + 0.25, (u, e) => (e < 1 ? C.OUT : e < 2 ? C.W : C.G));   // 사북 고리(금)
    // 지면 위 해·달
    const [as, am] = emA;
    drawSun(Math.cos(as) * emR0, Math.sin(as) * emR0, re, 0, true);
    drawMoon(Math.cos(am) * emR0, Math.sin(am) * emR0, re + 1, am + Math.PI);
    return;
  }

  const T = (f - 1) / (N - 2);                          // f1 → 0, f5 → 1
  const hot = f <= 2;
  const front = R * lerp(0.5, 0.985, ease.outCubic(clamp(T * 1.35)));
  const gap = clamp(Math.round(R * 0.06), 5, 14);

  // ② 판정 끝 호: f1 흰+금 2px 실선 → f2 긴 점선(금 머리) → f3 점
  if (f <= 3) {
    const per = f === 1 ? 0 : f === 2 ? 9 : 5, on = f === 2 ? 6 : 2;
    band(p, R + 1, f === 1 ? 3 : 1, -H, H, (u, e) => {
      if (per) { const k = Math.floor(u * 2 * H * R) % per; if (k >= on) return; if (f === 2) return k === on - 1 ? C.G : C.L; return C.D; }
      return e < 1 ? C.OUT : e < 2 ? C.W : C.G;
    });
  }

  // ②' f1 지면 잔상: 주름 가운데 줄 + 지면 안쪽 금 점선
  if (f === 1) {
    for (let i = 0; i < nRib - 1; i++) {
      const a = ribA(i) + panel * 0.5, ca = Math.cos(a), sa = Math.sin(a);
      p.line(ca * (leaf + 2), sa * (leaf + 2), ca * (R - 4), sa * (R - 4), (u) => (u > 0.6 ? C.L : C.D), (u) => (u < 0.3 ? 0 : 1));
    }
    band(p, leaf, 1, -H, H, (u) => (Math.floor(u * 2 * H * leaf) % 5 < 2 ? C.G : 0));
  }

  // ③ 가장자리 살: f1~2 동안 남는다(안쪽부터 걷힘)
  if (f <= 2) {
    for (const side of [-1, 1]) {
      const a = side * H, ca = Math.cos(a), sa = Math.sin(a), nx = -sa * side, ny = ca * side;
      const r0 = f === 1 ? leaf : lerp(leaf, R, 0.55), r1 = R - 1;
      p.line(ca * r0 + nx, sa * r0 + ny, ca * r1 + nx, sa * r1 + ny, C.OUT);
      p.line(ca * r0, sa * r0, ca * r1, sa * r1, (u) => (f === 1 ? (u > 0.5 ? C.W : C.G) : C.L), (u) => (u < 0.15 ? 0 : 1));
    }
  }

  // ⑤ 바람결 곡선
  const strands = [
    [0, -0.95, 0.95, clamp(Math.round(3.6 * s), 3, 7), 1.0],
    [1, -0.82, -0.06, clamp(Math.round(2.6 * s), 2, 5), 0.8],
    [1, 0.08, 0.82, clamp(Math.round(2.6 * s), 2, 5), 0.8],
    [2, -0.42, 0.38, clamp(Math.round(2.0 * s), 2, 4), 0.62],
  ];
  if (s >= 1.35) strands.push([2.6, -0.9, -0.5, clamp(Math.round(1.7 * s), 2, 4), 0.7], [2.6, 0.48, 0.88, clamp(Math.round(1.7 * s), 2, 4), 0.7]);
  if (s >= 1.8) strands.push([3.4, -0.25, 0.2, 2, 0.55]);
  let lagMax = 0;
  for (const st of strands) if (T <= st[4] + 1e-6) lagMax = Math.max(lagMax, st[0]);

  // ④ 부채살 → 바람 줄기(금 머리)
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
      const nx = sa, ny = -ca;
      p.line(ca * (tail + (head - tail) * 0.55) + nx, sa * (tail + (head - tail) * 0.55) + ny, ca * head + nx, sa * head + ny, f <= 2 ? C.G : C.L);
    }
    p.line(ca * tail, sa * tail, ca * head, sa * head, (u) => {
      if (u > 0.88) return hot ? C.W : C.P;
      if (u > 0.7) return f <= 3 ? C.G : C.L;
      if (u > 0.4) return f <= 3 ? C.L : C.D;
      return C.D;
    }, (u) => (u < 0.25 ? u / 0.25 : 1));
  }

  for (let k = 0; k < strands.length; k++) {
    const [lag, b0, b1, w0, endT] = strands[k];
    if (T > endT + 1e-6) continue;
    const life = T / endT;
    const rad = Math.min(R, front - lag * gap * (1 + T * 0.5));
    if (rad < rIn + 6) continue;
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
    // 앞날 금 반짝(진화): 앞날을 따라 일정 간격으로 금 1px
    const glintPer = Math.max(10, Math.round(14 * s)), arcLen = (b1 - b0) * H * rad;
    band(p, rad, ww, b0 * H, b1 * H, (u, e, wu) => {
      if (wu <= 1) return f <= 3 ? C.L : C.D;
      if (e < 1) {
        if (f <= 3 && Math.floor(u * arcLen + k * 5) % glintPer === 0) return C.G;
        return hot ? C.W : f <= 3 ? C.P : C.L;
      }
      if (e >= wu - 1 && wu >= 3 && f <= 4) return C.OUT;
      if (e < 2) return f <= 3 ? C.G : C.L;
      return f <= 2 ? C.L : C.D;
    }, 8);
    if (k === 0 && f >= 2 && f <= 4) {
      for (const side of [-1, 1]) {
        const a = (side < 0 ? b0 : b1) * H, ca = Math.cos(a), sa = Math.sin(a);
        const tx = -sa * side, ty = ca * side;
        const rr = clamp(5 * s, 4, 11) * lerp(0.9, 1.15, life);
        curl(p, ca * (rad - 1), sa * (rad - 1), tx, ty, -side, rr, 0.62, (f - 2) / 2, GOLD);
      }
    }
  }

  // ⑥ 판정 끝에서 부서진 앞 물결 조각(f4~5)
  if (f >= 4) {
    const age = f - 4;
    const nW = Math.max(3, Math.round((o.deg / 30) * Math.sqrt(s)));
    for (let i = 0; i < nW; i++) {
      const c0 = lerp(-H * 0.86, H * 0.86, (i + 0.5 + (rand(seed, i, 3) - 0.5) * 0.4) / nW);
      const rad = Math.min(R, R - 1 - rand(seed, i, 4) * gap * 1.2 + age);
      const len = (clamp(9 * s, 7, 20) * (1 - age * 0.35)) / rad;
      const side = i % 2 ? -1 : 1;
      const a0 = side > 0 ? c0 - len : c0, a1 = side > 0 ? c0 : c0 + len;
      band(p, rad, (u) => (age ? 1 : side > 0 ? (u > 0.35 ? 2 : 1) : u < 0.65 ? 2 : 1), a0, a1, (u, e) =>
        age ? (side > 0 ? (u > 0.5 ? C.L : C.D) : u < 0.5 ? C.L : C.D) : e < 1 ? C.P : C.L, 3);
      const ea = side > 0 ? a1 : a0, ca = Math.cos(ea), sa = Math.sin(ea);
      const tx = -sa * side, ty = ca * side;
      curl(p, ca * (rad - 0.5), sa * (rad - 0.5), tx, ty, -side, clamp(3.4 * s, 3, 8) * (1 - age * 0.2), 0.6, 0.4 + age * 0.6, i % 3 === 0 ? GOLD : HOT);
    }
  }

  // ⑦ 해·달: 지면에서 떠올라(f1) 바람을 타고 판정 끝 쪽으로(f2~3, 꼬리) → 소용돌이로 말려 사라진다(f4~5)
  for (let m = 0; m < 2; m++) {
    const isSun = m === 0, a0 = emA[m], side = isSun ? -1 : 1;
    const prog = [0, 0, 0.45, 0.8, 1, 1][f];
    const a = a0 + side * H * 0.12 * prog;                       // 바깥 쪽으로 살짝 벌어지며
    const rr = lerp(emR0, R - re - 6, prog);
    const x = Math.cos(a) * rr, y = Math.sin(a) * rr;
    if (f <= 3) {
      const sz = f === 1 ? re : Math.max(4, Math.round(re * (f === 2 ? 0.85 : 0.7)));
      // 꼬리: 지나온 길(꼭짓점 쪽)로 2줄 바람 꼬리
      if (f >= 2) {
        const tl = clamp(R * 0.18, 18, 40);
        for (const off of [-0.45, 0.45]) {
          const nx = -Math.sin(a) * sz * off, ny = Math.cos(a) * sz * off;
          p.line(x - Math.cos(a) * tl + nx, y - Math.sin(a) * tl + ny, x - Math.cos(a) * (sz + 1) + nx, y - Math.sin(a) * (sz + 1) + ny,
            (u) => (u > 0.7 ? (isSun ? C.G : C.W) : u > 0.35 ? C.L : C.D), (u) => (u < 0.2 ? 0 : 1));
        }
      }
      if (isSun) drawSun(x, y, sz, f * 0.4, true);
      else drawMoon(x, y, sz + 1, a + Math.PI + f * 0.3);
    } else {
      const k = (f - 4) / 1;
      const tx = -Math.sin(a) * side, ty = Math.cos(a) * side;
      curl(p, x, y, tx, ty, side, clamp(re * 0.8, 5, 12) * (1 - k * 0.25), 0.85, 0.15 + k * 0.6, isSun ? GOLD : HOT);
      if (f === 4) p.px(x, y, isSun ? C.G : C.W);
    }
  }
}
