// 철질려진 부서짐(진화, M7, 원샷 0.4초): 내구를 다 쓴 진의 마름쇠가 황백으로 달아 터지며 네 가시가 흩어진다. 원점 = 판정 중심(땅), o.r = 판정 반경.
// 바탕(철질려 부서짐)과 같은 뒹굴기에 한 겹 더: f0 황백 번쩍 + 큰 금 별 + 판정 테 금 점선(진의 한 자리가 꺼진다),
// f1~4 가시 넷이 금 능선을 번득이며 뒹굴어 한 번 튀고, 금 매듭 허브가 주저앉고, 불티가 황백 → 금 → 적으로 땅을 긁는다.
// f5~7 조각 날끝이 식으며 하나씩 사라진다.
import { rand, lerp, clamp } from "../../vendor/pixelfx/src/core/index.js";
import { C, ROT, caltropEvoL, caltropGeom, drawCaltropEvo, ring, groundSparks, star } from "./evo_cheoljillyeojin_lib.js";

const FPS = 20, N = 8, GRAV = 480;

export const meta = {
  name: "Cheoljillyeojin caltrop break (evolution, M7)",
  desc: "A spent evolved caltrop flashes gold-white with a big gold star and a gold dotted bite rim, then bursts: four gold-ridged spikes tumble outward and bounce, the gold knot hub slumps, and gold sparks scrape out and cool.",
  tags: ["nk2", "weapon_red", "evolution", "ground", "break", "one-shot"], size: [44, 44], origin: [22, 22], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 12, seed: 13 },
};

export function frame(o) {
  const L = caltropEvoL(o.r);
  const R = Math.ceil(Math.max(o.r + 3, L * 1.35 + 6));
  return { size: [R * 2 + 1, R * 2 + 1], origin: [R, R] };
}

/** 부러진 가시 한 토막: 밑동(폭 3) → 날끝(1)으로 가늘어지는 쐐기, 먹 테 + 적 몸 + 금 능선 + 달군 날끝. */
function piece(p, x, y, ang, len, heat) {
  const ca = Math.cos(ang), sa = Math.sin(ang);
  const x0 = x - ca * len * 0.5, y0 = y - sa * len * 0.5;
  const B = Math.ceil(len * 0.5 + 3);
  p.shade(x - B, y - B, x + B, y + B, (px, py) => {
    const dx = px - x0, dy = py - y0;
    const u = (dx * ca + dy * sa) / len, side = -dx * sa + dy * ca;
    if (u < -0.15 || u > 1.12) return;
    const uc = Math.min(1, Math.max(0, u)), hw = 1.25 * (1 - uc) + 0.45, d = Math.abs(side);
    if (d <= hw && u <= 1) {
      const dt = (1 - uc) * len;
      if (dt < 1.1) return heat > 0.6 ? C.Y : heat > 0.3 ? C.G : C.H;
      if (heat < 0.15) return side < 0 && d > hw - 0.8 ? C.J : C.I2;   // 다 식은 토막: 쇠
      return side < 0 && d > hw - 0.8 ? C.G : heat > 0.45 ? C.H : C.J;
    }
    if (d <= hw + 1) return C.O;
  });
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const r = o.r, L = caltropEvoL(r), seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const g = caltropGeom(L, ROT, 0);
  if (f === 0) {
    ring(p, r, C.G, "dots", false);
    drawCaltropEvo(p, 0, 0, g, { hot: true });
    star(p, 0, Math.round(g.hy), 5, C.Y, C.G);
    return;
  }
  const tt = t - 1 / FPS;
  // 금 매듭 허브: 제자리에 주저앉음
  if (f <= 5) {
    const hy = Math.round(lerp(g.hy, -1, clamp(tt / 0.1)));
    p.rect(-2, hy - 1, 4, 3, C.O);
    p.rect(-1, hy - 1, 3, 2, f <= 3 ? C.G : C.I2);
    p.px(-1, hy - 1, f <= 2 ? C.Y : C.G);
  }
  g.sp.forEach((s, i) => {
    const vx0 = s.x1 - s.x0, vy0 = s.y1 - s.y0, n = Math.hypot(vx0, vy0);
    const dx = vx0 / n, dy = s.up ? 0 : vy0 / n;
    const spd = lerp(34, 48, rand(seed, i, 1)) * Math.sqrt(r / 11);
    const side = s.up ? (rand(seed, i, 5) < 0.5 ? -1 : 1) * 0.8 : 0;
    const groundY = s.up ? 2 : s.y1 * 0.9;
    const mx0 = (s.x0 + s.x1) * 0.5, my0 = (s.y0 + s.y1) * 0.5;
    const vy = -lerp(45, 70, rand(seed, i, 2)) + dy * spd;
    const vx = (dx + side) * spd;
    let x = mx0 + vx * tt, y = my0 + vy * tt + 0.5 * GRAV * tt * tt;
    const tHit = (-vy + Math.sqrt(Math.max(0, vy * vy + 2 * GRAV * (groundY - my0)))) / GRAV;
    if (tt > tHit) {
      const t2 = tt - tHit, bv = -0.35 * (vy + GRAV * tHit), bx = vx * 0.4;
      const xh = mx0 + vx * tHit;
      x = xh + bx * Math.min(t2, 0.12);
      y = groundY + Math.min(0, bv * t2 + 0.5 * GRAV * t2 * t2);
    }
    const spin = (s.up ? 1 : -1) * lerp(14, 22, rand(seed, i, 3)) * Math.min(tt, tHit + 0.05);
    const ang = Math.atan2(vy0, vx0) + spin;
    const life = [7, 6, 5, 6][i];
    if (f > life) return;
    piece(p, x, y, ang, Math.max(4, L * 0.75), 1 - tt / 0.32);
  });
  if (f <= 3) groundSparks(p, tt, 6, r * 0.85, 0.15, seed, 0.2, L);
}
