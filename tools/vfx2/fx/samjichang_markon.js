// 삼지창 표식이 붙는 순간(M7, 원샷): 붉은 과녁 고리가 정예 머리 위로 조여 들고 네 꺾쇠가 바깥에서 날아와 '찰칵' 물린다,
// 금빛 부적이 하얗게 번쩍 붙고 고리가 한 번 바깥으로 퍼지며 꺼진다. 끝난 뒤는 루프 표식(vfx_samjichang_mark)이 이어 받는다.
// 피벗(0,0) = 머리 위 점(코드: em.pos_of(i) + (0, -body_h - 4)) — 루프 표식과 같은 자리.
// 6색: 외곽 #1a1a1a · 적 2단 · 황 3단.
import { Grid, COL as C } from "./samjichang_px.js";
import { talisman, brackets } from "./samjichang_mark.js";

const FPS = 20, N = 5;

export const meta = {
  name: "Samjichang mark lock-on (M7)",
  desc: "One-shot when an elite gets the trident mark: a red bullseye ring closes in, four brackets fly in and snap, the gold talisman flashes on, the ring pops outward and fades.",
  tags: ["nk2", "weapon_red", "mark", "one-shot"], size: [45, 45], origin: [22, 33],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark", options: {},
};

/** 고리(중심 cx,cy, 반경 r): 1px. dash 가 있으면 n 칸마다 하나만. */
function ring(g, cx, cy, r, c, dash = 0) {
  const n = Math.max(12, Math.round(r * 7));
  const seen = new Set();
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2;
    const x = Math.round(cx + Math.cos(a) * r), y = Math.round(cy + Math.sin(a) * r);
    const k = x * 1000 + y;
    if (seen.has(k)) continue;
    seen.add(k);
    if (dash && seen.size % dash !== 0) continue;
    g.set(x, y, c);
  }
}

export function draw(p, t) {
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const g = new Grid(34);
  const y0 = -17, cy = y0 + 7;
  // 조여 드는 고리
  const rr = [16, 12, 9, 0, 0][f];
  if (rr) { ring(g, 0, cy, rr, f === 0 ? C.YH : C.R); if (f <= 1) ring(g, 0, cy, rr - 1, C.R); }
  // 날아드는 꺾쇠(바깥 → 7)
  const ex = [16, 12, 9, 7, 0][f], ey = ex - 7;
  if (ex) brackets(g, ex, y0 - 2 - ey, y0 + 14 + ey, f === 3 ? C.YH : C.R, f <= 1 ? 4 : 3);
  // 부적: 1f 하얗게 번쩍 붙음 → 2~3f 제 색
  if (f >= 1 && f <= 3) talisman(g, y0, -99, f === 1);
  // 0f 가운데 별빛
  if (f === 0) for (let i = -4; i <= 4; i++) { const c = Math.abs(i) <= 1 ? C.YH : C.Y; g.set(i, cy, c); g.set(0, cy + i, c); }
  g.outline(C.OUT);
  // 물린 뒤 바깥으로 퍼지는 점선 고리(외곽선 없이)
  if (f === 3) ring(g, 0, cy, 13, C.R, 2);
  if (f === 4) ring(g, 0, cy, 17, C.RD, 2);
  g.emit(p);
}
