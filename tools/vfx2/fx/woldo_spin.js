// 월도 회전(M7 재제작): 언월도 날이 무당 둘레를 한 바퀴 넘게 휘돈다. 반경 o.r = 실제 판정 반경(크기 사다리).
// 1~2f: 판정 원 전체가 금빛 1px 로 번쩍(어디까지 베는지 한눈에) → 굵은 붉은 초승달 잔상이 날을 따라 돌며 꼬리부터 식는다
// → 날 끝 금 불꽃이 바깥으로 튄다. 6색: 외곽 #1a1a1a · 적 3단 · 황 · 황백.
import { hex, clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"), Y: hex("#e8b931"), YH: hex("#fff1b8"),
};
const FPS = 20, N = 8, SWEEP = 0.22;

export const meta = {
  name: "Woldo spin (M7)", desc: "Crescent glaive whirl around the player at the true hit radius: gold coverage flash, thick red crescent smear led by the blade, cooling from the tail, gold sparks flung outward.",
  tags: ["nk2", "melee", "weapon_red", "spin", "one-shot"], size: [160, 160], origin: [80, 80], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 72, seed: 3 },
};

export function frame(o) {
  const R = Math.round(o.r) + Math.round(clamp(o.r * 0.25, 12, 26));
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const A0 = -Math.PI / 2;
const headAt = (t) => A0 + TAU * 1.08 * ease.outCubic(clamp(t / SWEEP));

export function draw(p, t, o) {
  const r = o.r, seed = o.seed;
  if (t >= N / FPS - 1e-6) return;
  const W = clamp(Math.round(r * 0.2), 6, 17);            // 초승달 두께(반경에 비례)
  const head = headAt(t);
  // ① 판정 원: 첫 2프레임은 금빛 실선, 다음 2프레임은 점선으로 사라짐
  const f = Math.floor(t * FPS + 1e-6);
  if (f <= 3) {
    p.ring(0, 0, r + 0.5, f <= 1 ? 2 : 1, () => (f === 0 ? C.YH : C.Y), (v, ang) => {
      if (f <= 1) return 1;
      const k = Math.floor(((ang + Math.PI) / TAU) * r * 0.9);
      return k % (f === 2 ? 3 : 2) === 0 ? 1 : 0;
    });
  }
  // ② 초승달 잔상: 날(head) 뒤로 span 만큼. 쓸기가 끝나면 꼬리부터 머리 쪽으로 걷힌다.
  const swept = head - A0;
  const span = Math.min(swept, TAU * 0.92);
  const fade = clamp((t - SWEEP) / (N / FPS - SWEEP));
  const tailCut = ease.inQuad(fade);
  const a0 = head - span * (1 - tailCut), a1 = head;
  if (a1 - a0 > 0.05) {
    p.arc(0, 0, r, (u) => {
      const w = W * Math.pow(Math.sin(Math.PI * 0.5 * Math.pow(u, 1.6)), 0.8) * (1 - fade * 0.45);
      return Math.max(1, w);
    }, a0, a1, (u, v) => {
      const hot = 1 - fade;
      if (v > 0.84) return u > 0.7 && hot > 0.4 ? C.Y : u > 0.3 ? C.RH : C.R;
      if (v > 0.45) return u > 0.55 ? C.R : C.RD;
      if (v > 0.18) return u > 0.85 && hot > 0.6 ? C.R : C.RD;
      return C.OUT;
    }, (u) => (u < 0.18 ? (Math.floor(u * 90) % 2 ? 1 : 0) : 1));
  }
  // ③ 날(언월도): 머리 위치에 접선 방향으로 놓인 넓은 칼날 + 먹 외곽
  if (t < SWEEP + 0.12) {
    const L = clamp(r * 0.32, 12, 26), bw = clamp(r * 0.11, 4, 9);
    const cx = Math.cos(head) * (r - W * 0.35), cy = Math.sin(head) * (r - W * 0.35);
    const tx = -Math.sin(head), ty = Math.cos(head);
    const nx = Math.cos(head), ny = Math.sin(head);
    const pts = [];
    for (let i = 0; i <= 10; i++) {
      const s = i / 10, along = lerp(-L * 0.55, L * 0.45, s), bulge = bw * Math.sin(Math.PI * Math.pow(s, 0.8));
      pts.push([cx + tx * along + nx * bulge, cy + ty * along + ny * bulge]);
    }
    for (let i = 10; i >= 0; i--) {
      const s = i / 10, along = lerp(-L * 0.55, L * 0.45, s);
      pts.push([cx + tx * along - nx * 1.2, cy + ty * along - ny * 1.2]);
    }
    p.poly(pts.map(([x, y]) => [x + nx * 0.9, y + ny * 0.9]), C.OUT);
    p.poly(pts.map(([x, y]) => [x - nx * 0.9, y - ny * 0.9]), C.OUT);
    p.poly(pts, (x, y) => {
      const d = (x - cx) * nx + (y - cy) * ny;
      return d > bw * 0.55 ? (t < 0.1 ? C.YH : C.Y) : d > 0 ? C.RH : C.R;
    });
  }
  // ④ 불꽃: 쓸고 지나간 테에서 바깥으로 튀는 짧은 금·적 획
  const NS = Math.round(clamp(r / 5, 10, 26));
  for (let i = 0; i < NS; i++) {
    const t0 = 0.03 + rand(seed, i, 1) * SWEEP * 0.9, life = 0.1 + rand(seed, i, 2) * 0.14, u = (t - t0) / life;
    if (u < 0 || u > 1) continue;
    const a = headAt(t0) - 0.15, sp = lerp(10, 26, rand(seed, i, 3)) * (r / 72) ** 0.5;
    const d0 = r + 1 + ease.outQuad(u) * sp, d1 = d0 - lerp(2, 5, 1 - u);
    const x0 = Math.cos(a) * d0, y0 = Math.sin(a) * d0, x1 = Math.cos(a) * d1, y1 = Math.sin(a) * d1;
    p.line(x1, y1, x0, y0, u < 0.45 ? C.Y : C.RH);
    if (u < 0.3) p.px(x0, y0, C.YH);
  }
}
