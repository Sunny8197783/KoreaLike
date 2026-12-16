// 일월선풍 끌어오기(진화 M7 신규, 4초마다): 가장 큰 '풀릴 기색' 무리를 판정 원(pull_r = 3u = 96px)째 감아 무당 쪽(+x)으로 끈다.
//   f0  영웅 프레임: 판정 원 전체 2px 흰·금 테(먹 받침) + 위엔 해, 아래엔 달 고리 — '이 무리가 잡혔다'
//   f1~3 원 안을 가로지르는 바람결 다섯 줄이 뒤(−x)에서 앞(+x)으로 깔때기처럼 모여 달리고, 원 뒤쪽이 앞으로 당겨져
//        그물 주머니처럼 오므라든다(무당 쪽으로 끌려가는 방향이 보인다). 앞 끝에 '>' 바람 갈고리
//   f4~7 테가 끊겨 앞으로 흘러가고, 줄은 가늘어지며 갈고리로 말려 사라진다
// 6색: 먹 · 한지 그늘 · 한지 · 금 · 옅은 금 · 예약 백(흰 무구).
// 원점 = 무리 중심(판정 원 중심). +x = 무당 쪽(16 방향은 내보내기가 o.angle 로 다시 그린다).
import { clamp, lerp, ease, rand } from "../../vendor/pixelfx/src/core/index.js";
import { CG as C, sun, moon } from "./evo_irwolseonpung_lib.js";

const FPS = 18, N = 8;

export const meta = {
  name: "Irwolseonpung gather (M7 evo)",
  desc: "Every 4 s the evolved fan lassos the biggest group of ghosts: a gold-and-white ring the size of the pull radius with a sun and moon clasp flashes, then funnel wind lines run through it toward the shaman while the ring's back is drawn forward like a purse string.",
  tags: ["nk2", "weapon_white", "evolution", "pull", "wind", "one-shot"], size: [252, 252], origin: [126, 126],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 96, seed: 5 },
};

export function frame(o) {
  const R = Math.round(o.r * 1.4) + 4;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const R = o.r, f = Math.floor(t * FPS + 1e-6), seed = o.seed;
  const pull = ease.inOutQuad(clamp((f - 1) / 4));     // 0 → 1 (f1 → f5): 원 뒤쪽이 앞으로 당겨진다
  const tipX = R + Math.round(R * 0.25);               // 깔때기 끝(무당 쪽)

  // 당겨진 테 위의 점: 각 a(0 = 앞 +x). 뒤쪽일수록 앞으로 밀리고, 세로로 살짝 오므라든다.
  const ringPt = (a, rr = R) => {
    const back = (1 - Math.cos(a)) * 0.5;              // 0 앞 → 1 뒤
    const x = Math.cos(a) * rr + back * pull * R * 0.62;
    const y = Math.sin(a) * rr * (1 - pull * 0.28 * back);
    return [x, y];
  };

  // ① 테 ─────────────────────────────────────────────
  const segs = 160;
  const brk = f >= 4 ? f - 3 : 0;                      // 끊김 정도(f4~7)
  for (let i = 0; i < segs; i++) {
    const a0 = (i / segs) * Math.PI * 2, a1 = ((i + 1) / segs) * Math.PI * 2;
    if (brk) {                                         // 조각 12개, 점점 짧아지며 앞으로 흐른다
      const u = ((i / segs) * 12 + 0.25 * brk) % 1;
      if (u > 1 - brk * 0.2) continue;
    }
    const drift = brk * 3;
    const [x0, y0] = ringPt(a0), [x1, y1] = ringPt(a1);
    const [ox0, oy0] = ringPt(a0, R + 1), [ox1, oy1] = ringPt(a1, R + 1);
    const [ix0, iy0] = ringPt(a0, R - 1), [ix1, iy1] = ringPt(a1, R - 1);
    const [jx0, jy0] = ringPt(a0, R - 2), [jx1, jy1] = ringPt(a1, R - 2);
    if (f <= 4) p.line(ox0 + drift, oy0, ox1 + drift, oy1, C.OUT);
    if (f === 0) {
      const [kx0, ky0] = ringPt(a0, R - 3), [kx1, ky1] = ringPt(a1, R - 3);
      p.line(kx0, ky0, kx1, ky1, C.OUT);
      p.line(jx0, jy0, jx1, jy1, C.G);
      p.line(ix0, iy0, ix1, iy1, C.P);
      p.line(x0, y0, x1, y1, C.W);
    } else if (f <= 3) {
      const front = Math.cos(a0) > 0.2;
      if (front) p.line(jx0, jy0, jx1, jy1, C.OUT);
      p.line(ix0, iy0, ix1, iy1, front ? C.G : C.D);
      p.line(x0, y0, x1, y1, front ? C.W : f <= 2 ? C.P : C.L);
    } else {
      p.line(x0 + drift, y0, x1 + drift, y1, f <= 5 ? C.L : C.D);
    }
  }

  // ② 바람결 다섯 줄: 뒤 테에서 앞 깔때기 끝으로(이차 곡선). 머리가 f1 40% → f3 끝, 꼬리가 뒤따라 걷힌다.
  const NL = 5;
  for (let k = 0; k < NL; k++) {
    const yy = lerp(-0.72, 0.72, k / (NL - 1)) * R;
    const [sx, sy] = ringPt(Math.PI - Math.asin(clamp(yy / R, -0.99, 0.99)));
    const ex = tipX - Math.abs(k - 2) * 6, ey = yy * 0.12;
    const cx = R * 0.25, cy = yy * 0.78;
    const at = (u) => [(1 - u) * (1 - u) * sx + 2 * (1 - u) * u * cx + u * u * ex, (1 - u) * (1 - u) * sy + 2 * (1 - u) * u * cy + u * u * ey];
    const lagK = (rand(seed, k, 1) - 0.5) * 0.12 + (k === 2 ? -0.06 : 0);
    const head = clamp([0, 0.42, 0.78, 1, 1, 1, 1, 1][f] + lagK, 0, 1);
    const tail = clamp([0, 0, 0.05, 0.25, 0.5, 0.7, 0.85, 1][f] + lagK, 0, 1);
    if (f === 0 || head - tail < 0.04) continue;
    const steps = 48;
    let prev = at(tail);
    for (let i = 1; i <= steps; i++) {
      const u = lerp(tail, head, i / steps), q = at(u);
      const v = i / steps;                              // 0 꼬리 → 1 머리
      const col = f <= 3 ? (v > 0.9 ? C.W : v > 0.65 ? C.G : v > 0.3 ? C.L : C.D) : v > 0.7 ? C.L : C.D;
      const thick = f <= 4 && v > 0.3;
      if (f <= 4 && v > 0.25) p.line(prev[0], prev[1] + (thick ? 2 : 1), q[0], q[1] + (thick ? 2 : 1), C.OUT);   // 아래 먹 받침(무리 위에서 떠 보이게)
      if (thick) p.line(prev[0], prev[1] + 1, q[0], q[1] + 1, f <= 3 ? (v > 0.75 ? C.G : C.L) : C.D);           // 2px 몸
      p.line(prev[0], prev[1], q[0], q[1], col);
      if (f <= 4 && v > 0.25) p.line(prev[0], prev[1] - 1, q[0], q[1] - 1, C.OUT);
      prev = q;
    }
  }

  // ③ 깔때기 끝 '>>' 두 겹(무당 쪽을 가리킨다): f2~6, 앞으로 미끄러지며 작아진다
  if (f >= 2 && f <= 6) {
    const k = clamp((f - 2) / 4);
    for (let c = 0; c < 2; c++) {
      if (c === 1 && f >= 6) continue;
      const x = tipX + 4 + Math.round(k * 12) - c * 8, arm = Math.round(lerp(10, 6, k)) - c * 2;
      const hi = c === 0 && f <= 3;
      for (const sd of [-1, 1]) {
        p.line(x - arm + 1, sd * arm, x + 1, 0, C.OUT);
        p.line(x - arm - 1, sd * arm, x - 1, 0, f <= 4 ? (c ? C.D : C.G) : C.D);
        p.line(x - arm, sd * arm, x, 0, (u) => (u > 0.55 ? (hi ? C.W : C.P) : hi ? C.P : C.L));
      }
    }
  }

  // ④ 해·달 고리(테 위·아래 쇠고리처럼): f0~4, 테와 함께 당겨진다
  if (f <= 4) {
    const rs = Math.round(clamp(R * 0.08, 6, 9)) - (f >= 3 ? 1 : 0);
    const [ux, uy] = ringPt(-Math.PI / 2), [dx, dy] = ringPt(Math.PI / 2);
    sun(p, ux + (f >= 4 ? 3 : 0), uy, rs, f * 0.35, { OUT: C.OUT, G: C.G, P: C.P, W: C.W, ray: C.G, rayTip: C.P }, 8);
    moon(p, dx + (f >= 4 ? 3 : 0), dy, rs + 1, Math.PI * 0.8, { OUT: C.OUT, body: C.W, shade: C.P });
  }
}
