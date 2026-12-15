// 삼지창 정예 표식(M7 재제작, 루프): 표식이 붙은 정예 머리 위에 떠 있는 금빛 부적 + 붉은 과녁, 네 모서리 붉은 조준 꺾쇠가 숨 쉬듯 조였다 풀린다.
// 피벗(0,0) = 머리 위 점(코드: em.pos_of(i) + (0, -body_h - 4)). 아래로 향한 붉은 꼭지가 그 점을 가리킨다.
// 루프 시트 — 원샷 재생기(play_fx)에는 못 들어간다: 표식이 살아 있는 동안 정예마다 draw_sheet(force_loop) 로 그린다.
// 6색: 외곽 #1a1a1a · 적 2단 · 황 3단(종이).
import { Grid, COL as C } from "./samjichang_px.js";

const FPS = 10, N = 8;

export const meta = {
  name: "Samjichang elite mark (M7)",
  desc: "Loop over a marked elite's head: gold talisman paper with a red bullseye, a red pointer down to the head, four red lock-on brackets breathing in and out, a glint sweeping the paper.",
  tags: ["nk2", "weapon_red", "mark", "loop"], size: [21, 25], origin: [10, 24],
  duration: N / FPS, loop: true, fps: FPS, bg: "dark", options: {},
};

/** 부적(가운데 x=0, 위 y0, 9×13) + 과녁 + 꼭지. glint: 빛줄 위치(-99 = 없음). */
export function talisman(g, y0, glint = -99, hot = false) {
  for (let y = 0; y < 13; y++) for (let x = -4; x <= 4; x++) {
    let c = C.Y;
    if (x === 4 || y === 12) c = C.YD;                          // 오른쪽·아래 그늘
    if (x === -4 || y === 0) c = C.YH;                          // 왼쪽·위 빛
    if (x + y === glint || x + y === glint + 1) c = C.YH;       // 훑고 지나가는 빛줄(／)
    if (hot) c = C.YH;
    g.set(x, y0 + y, c);
  }
  // 머리띠 붓획(위) · 과녁(가운데 고리 r3 + 심) · 아래 끝 붓 꼬리
  for (let x = -2; x <= 2; x++) g.set(x, y0 + 2, C.RD);
  const cy = y0 + 7;
  for (const [dx, dy] of [[-1, -3], [0, -3], [1, -3], [-1, 3], [0, 3], [1, 3], [-3, -1], [-3, 0], [-3, 1], [3, -1], [3, 0], [3, 1], [-2, -2], [2, -2], [-2, 2], [2, 2]]) g.set(dx, cy + dy, C.R);
  g.set(0, cy, C.R); g.set(0, cy - 1, C.RD); g.set(0, cy + 1, C.RD); g.set(-1, cy, C.RD); g.set(1, cy, C.RD);
  g.set(0, y0 + 11, C.RD);
  // 아래 붉은 꼭지(머리를 가리킴)
  for (let x = -2; x <= 2; x++) g.set(x, y0 + 14, C.R);
  for (let x = -1; x <= 1; x++) g.set(x, y0 + 15, C.R);
  g.set(0, y0 + 16, C.RD);
}

/** 조준 꺾쇠 넷: 바깥 반폭 ex, 위 y0, 아래 y1, 팔 길이 3. */
export function brackets(g, ex, y0, y1, c = C.R, arm = 3) {
  for (const sx of [-1, 1]) for (const [yy, sy] of [[y0, 1], [y1, -1]]) {
    for (let i = 0; i < arm; i++) { g.set(sx * ex, yy + sy * i, c); g.set(sx * (ex - i), yy, c); }
  }
}

export function draw(p, t) {
  const f = Math.floor(t * FPS + 1e-6) % N;
  const g = new Grid(32);
  const bob = [0, 0, -1, -1, -1, -1, 0, 0][f];
  const y0 = -17 + bob;                                          // 부적 위(꼭지 끝이 피벗 바로 위 -1)
  const glint = [-99, -99, -99, -99, -1, 4, 9, 14][f];
  talisman(g, y0, glint);
  const br = [0, 0, 1, 1, 1, 0, 0, 0][f];                       // 꺾쇠가 1px 풀렸다 조인다
  brackets(g, 7 + br, y0 - 2 - br, y0 + 14 + br);
  g.outline(C.OUT);
  g.emit(p);
}
