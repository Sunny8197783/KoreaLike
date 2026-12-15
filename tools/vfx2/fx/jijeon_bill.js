// 지전 종이돈 투사체(M7 재제작): 엽전 구멍 뚫린 노란 한지 돈 한 장이 긴 축을 진행 방향에 두고 펄럭이며(앞면 → 옆 → 뒷면 → 옆) 날아간다.
// 뒤끝 오린 술 + 그 뒤로 금빛 물결 꼬리와 떨어져 나가는 종이 부스러기 → 대각선 포함 16방향 어느 쪽으로 가는지 한눈에.
// 루프 8f @16fps. 피벗 = 탄 중심(판정 원 중심). 크기 사다리 r = 탄 판정 반경(px). 6색: hk 외곽 + hw 다섯 단.
import { clamp, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, grid, outline, despeckle, blit, unrotate, bill, perfect } from "./jijeon_common.js";

const FPS = 16, N = 8;

export const meta = {
  name: "Jijeon bill (M7)", desc: "Yellow hanji paper money with punched coin holes, fluttering flat-edge-back-edge along its flight, fringed tail and a wavy gold wake shedding paper flecks.",
  tags: ["nk2", "projectile", "weapon_white", "paper", "loop"], size: [36, 36], origin: [18, 18], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 10, seed: 13 },
};

const R_OF = (r) => Math.ceil(r * 1.75) + 2;

export function frame(o) {
  const R = R_OF(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  const th = o.angle || 0, r = o.r, seed = o.seed;
  unrotate(p);
  const f = Math.floor(t * FPS + 1e-6) % N, ph = (f / N) * TAU;
  const g = grid(R_OF(r));
  const dx = Math.cos(th), dy = Math.sin(th), nx = -dy, ny = dx;
  const hl = r * 0.78, hw = r * 0.5;
  // 펄럭임: 앞면에 조금 더 머문다(뒤집힘 위상을 앞면 쪽으로 당김)
  const s = Math.cos(ph + 0.35 * Math.sin(ph));
  const wob = 0.3 * Math.sin(ph + 0.8);                       // 긴 축이 ±17° 흔들림
  const bend = 1.6 * Math.sin(ph * 2 + 0.6) * (r / 10);       // 양 끝이 들렸다 내려앉음
  const lift = Math.round(Math.sin(ph) * 0.8);                // 진행 직각으로 1px 너울
  const cx = nx * lift, cy = ny * lift;

  // ③ 종이돈 본체(꼬리 위에 덮는다)
  const glint = s > 0.5 ? clamp(0.2 + 0.6 * ((f % N) / N) * 2, 0, 1) : -1;
  const coins = r >= 12 ? 3 : 2;
  const body = grid(g.R);
  bill(body, cx, cy, th + wob, hl, hw, s, bend, glint, clamp(r * 0.16, 1.5, 3), coins);
  despeckle(body);
  for (let k = 0; k < body.c.length; k++) if (body.c[k]) g.c[k] = body.c[k];
  outline(g, C.OUT);
  // ① 꼬리 한 가닥(1px 지전 끈): 뒤끝 가운데에서 진행 반대로, 너울이 앞에서 뒤로 흐른다. 머리 쪽 황백 → 황 → 끝 점선.
  const tail0 = hl - 0.5, tailL = r * 1.15;
  const pts = [];
  for (let i = 0; i <= 40; i++) {
    const u = i / 40, d = tail0 + u * tailL;
    const wv = Math.sin(u * 6.0 - ph) * (0.4 + 1.9 * u);
    pts.push([Math.floor(cx - dx * d + nx * wv), Math.floor(cy - dy * d + ny * wv), u]);
  }
  perfect(pts).forEach(([ix, iy, u], i) => {
    if (u > 0.74 && (i + f) % 2) return;                        // 끝은 점선으로 흩어짐
    g.under(ix, iy, u < 0.3 ? C.YH : u < 0.62 ? C.YL : C.Y);
  });
  // ② 종이 부스러기 2점: 꼬리를 따라 뒤로 흘러가며 작아진다(루프 위상 순환)
  for (let k = 0; k < 2; k++) {
    const u = ((f + k * N * 0.5) % N) / N;
    const d = tail0 + 1 + u * tailL * 1.15;
    const wv = (k ? -1 : 1) * (hw * 0.55 + u * 2.2) + Math.sin(ph + k) * 0.8;
    const x = Math.floor(cx - dx * d + nx * wv), y = Math.floor(cy - dy * d + ny * wv);
    if (u < 0.45) { g.under(x, y, C.YL); g.under(x + (k ? 1 : 0), y + (k ? 0 : 1), C.YM); }
    else if (u < 0.85) g.under(x, y, (f + k) % 2 ? C.YL : C.Y);
  }
  // 앞쪽 끝 반짝(앞면일 때만): 진행 방향 모서리에 1px 황백
  if (s > 0.7 && f % 4 === 0) {
    const x = Math.floor(cx + dx * (hl - 1) - nx * (hw * s - 1)), y = Math.floor(cy + dy * (hl - 1) - ny * (hw * s - 1));
    if (g.get(x, y) && g.get(x, y) !== C.OUT) g.set(x, y, C.YH);
  }
  blit(p, g);
}
