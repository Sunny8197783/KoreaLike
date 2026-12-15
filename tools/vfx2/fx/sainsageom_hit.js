// 사인참사검 꿰뚫음(M7 재제작, fx_hit): 검기가 귀신을 지나간 자리에 비스듬한 칼자국이 번쩍 그어지고, 그 위에 금 별 하나가 반짝였다 진다.
// 관통이라 한 번에 여러 마리가 맞는다 — 작게(25px), 짧게(0.25초), 방향 없음. 기점 = 맞은 자리(몸 가운데).
// 6색: 외곽 #1a1a1a · 적 3단 · 황 · 황백.
import { hex, rand } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), RH: hex("#e4604f"), Y: hex("#e8b931"), YH: hex("#fff1b8"),
};
const FPS = 24, N = 6;

export const meta = {
  name: "Sainsageom pierce hit (M7)", desc: "A slanted cut flashes across the struck ghost, a single gold star glints on it, then the cut cools and splits apart.",
  tags: ["nk2", "impact", "weapon_red", "one-shot"], size: [25, 25], origin: [12, 12], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 2 },
};

export function draw(p, t, o) {
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const seed = o.seed;
  // ① 칼자국: 왼쪽 아래 → 오른쪽 위 사선. 0f 황백 심 + 적 테, 1~2f 적, 3f 끝부터 걷히며 둘로 갈라짐
  const L = [9, 10, 10, 9, 7, 0][f];
  if (L > 0) {
    const split = f >= 3 ? f - 2 : 0;                     // 가운데가 벌어진다
    for (let s = -L; s <= L; s++) {
      if (split && Math.abs(s) <= split) continue;
      const x = s, y = -s;
      const edge = Math.abs(s) >= L - 1;
      if (f === 0) {
        p.px(x, y, C.YH); p.px(x + 1, y, edge ? C.Y : C.YH); p.px(x, y + 1, C.Y); p.px(x - 1, y, C.OUT); p.px(x + 1, y + 1, C.OUT);
      } else if (f <= 2) {
        p.px(x, y, f === 1 && !edge ? C.Y : C.RH); p.px(x + 1, y, C.R); p.px(x, y + 1, C.RD); p.px(x + 1, y + 1, C.OUT);
      } else {
        p.px(x, y, edge ? C.RD : C.R); p.px(x + 1, y + 1, C.OUT);
      }
    }
  }
  // ② 금 별: 칼자국 가운데 위에서 1f 에 크게, 2~4f 작아지며 반짝
  const arm = [0, 4, 3, 2, 1, 0][f];
  if (arm > 0) {
    const X = 1, Y = -2;
    p.px(X, Y, C.YH);
    for (let d = 1; d <= arm; d++) {
      const c = d === 1 ? C.YH : d === arm ? C.Y : C.YH;
      p.px(X + d, Y, c); p.px(X - d, Y, c); p.px(X, Y + d, c); p.px(X, Y - d, c);
    }
    if (arm >= 3) for (const [dx, dy] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) p.px(X + dx, Y + dy, C.Y);
  }
  // ③ 붉은 부스러기: 칼자국 양 끝에서 비껴 튀는 점 셋(2~5f)
  for (let i = 0; i < 3; i++) {
    const q = f - 2;
    if (q < 0) continue;
    const sd = i % 2 ? 1 : -1, a = -Math.PI / 4 + (sd > 0 ? 0 : Math.PI) + (rand(seed, i, 1) - 0.5) * 0.9;
    const d = 6 + q * 2 + rand(seed, i, 2) * 2;
    p.px(Math.round(Math.cos(a) * d), Math.round(Math.sin(a) * d), q < 2 ? C.RH : C.RD);
  }
}
