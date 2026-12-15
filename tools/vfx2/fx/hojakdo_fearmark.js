// 호작도 공포 표식(M7 신규, 루프): 경악(공포) 걸린 귀신 머리 위에 뜨는 작은 범 얼굴. 족자 속 범과 같은 얼굴(흰 눈·먹 동공·이마 줄무늬)이
// 좌우로 1px 떨고, 양옆에 황백 떨림 선이 번갈아 깜박인다 — "범이 이 귀신을 노려보고 있다(겁먹었다)".
// 피벗 = 얼굴 밑 가운데(귀신 머리 꼭대기 위 2~3px 에 둔다). 6색: 먹 · 적 어둠 · 한지 · 황 · 황 어둠 · 황백.
import { hex } from "../../vendor/pixelfx/src/core/index.js";

const FPS = 12, N = 4;
const PAL = { k: "#1a1a1a", r: "#8c1f22", p: "#e9dcc0", y: "#e8b931", d: "#a97c1b", h: "#fff1b8" };

export const meta = {
  name: "Hojakdo fear mark (M7)",
  desc: "Tiny striped tiger face over a feared ghost's head, trembling 1px side to side with flickering fear lines.",
  tags: ["nk2", "weapon_red", "status", "fear", "loop"], size: [17, 12], origin: [8, 11], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: {},
};

// 9×8 범 얼굴(족자 속 범의 축소판)
const FACE = [
  "kk.....kk",
  "kdkkkkkdk",
  "kyykykyyk",
  "kpkkykkpk",
  "kyyydyyyk",
  "kkypkpykk",
  ".kprrrpk.",
  "..kkkkk..",
];

export function draw(p, t) {
  const f = Math.floor(t * FPS + 1e-6) % N;
  const dx = [0, 1, 0, -1][f];
  p.sprite(FACE, PAL, -4 + dx, -8, {});
  // 떨림 선: 양옆 3px 세로 획(황백), 짝수 프레임은 바깥, 홀수 프레임은 1px 안쪽·짧게
  const hc = hex(PAL.h), yc = hex(PAL.y);
  if (f % 2 === 0) {
    for (let k = 0; k < 3; k++) { p.px(-7, -7 + k, hc); p.px(7, -7 + k, hc); }
  } else {
    for (let k = 0; k < 2; k++) { p.px(-6 + dx, -6 + k, yc); p.px(6 + dx, -6 + k, yc); }
  }
}
