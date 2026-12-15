// 명두 거울(M7 재제작): 무당 둘레를 도는 놋쇠 명두(明斗) 한 개. 루프, 1배.
// 피벗 = 거울 가운데(코드가 공전 자리 + (0, −16) 에 그린다 — 가슴 높이에 떠 있다).
// 놋쇠 테(위왼쪽 빛, 아래오른쪽 그늘) + 황백 거울면 + 면에 새긴 북두 일곱 점 + 위 붉은 매듭 고리 · 아래 붉은 술.
// 1초 루프: 거울면을 흰 빛 띠가 비스듬히 한 번 훑고(0~5f), 테 위로 별빛이 반짝, 술이 흔들리고 몸이 1px 떠오른다.
// 6색: 놋쇠 그늘 #6a4a12 · 놋쇠 #a97c1b · 금 #e8b931 · 황백 #fff1b8 · 흰 #f2ece0 · 적 #c8322d(매듭·술).
import { TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C } from "./myeongdu_common.js";

const FPS = 12, N = 12;
export const meta = {
  name: "Myeongdu mirror (M7)",
  desc: "A floating brass shaman mirror: lit brass rim, pale polished face engraved with the seven stars of the Big Dipper, a red cord knot on top and a red tassel below; a white sheen sweeps across the face once a second, a star twinkles on the rim, the tassel sways and the mirror bobs 1 px.",
  tags: ["nk2", "prop", "weapon_white", "mirror", "loop"], size: [26, 32], origin: [13, 14], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { seed: 3 },
};

// 술(아래): 매듭 2줄 + 술 6줄. 문자 = 색(R 적, D 그늘), 가운데 열 = 2. sway 로 아래 줄일수록 옆으로 민다.
const TASSEL = [
  "..R..",
  ".RRD.",
  "..D..",
  ".RRD.",
  ".RRD.",
  "RRRRD",
  "RRRRD",
  "R.R.D",
];

export function draw(p, t) {
  const f = Math.floor(t * FPS + 1e-6) % N;
  const ph = f / N;
  const by = Math.round(Math.sin(ph * TAU) * 1);      // 떠오름 ±1
  const sweep = f <= 5 ? -11 + f * 4 : 99;            // 빛 띠 위치(x+y 축)
  const sway = [0, 0.5, 1, 1, 0.5, 0, -0.5, -1, -1, -0.5, 0, 0][f];
  const LA = -0.75 * Math.PI;                          // 빛이 오는 쪽(위왼쪽)

  p.shade(-13, -14, 13, 18, (x, y) => {
    const X = x - 0.5, Y = y - 0.5 - by;               // 거울 가운데 = 화소 중심(정수 좌표)
    const d = Math.hypot(X, Y);
    // ── 술 ──
    const ty = Math.round(Y) - 8;
    if (ty >= 0 && ty < TASSEL.length) {
      const sh = ty < 3 ? 0 : ty < 5 ? Math.round(sway * 0.5) : Math.round(sway);
      const tx = Math.round(X) - sh + 2;
      const ch = TASSEL[ty][tx];
      if (ch === "R") return C.R;
      if (ch === "D") return C.D;
    }
    // ── 위 고리 ──
    const ly = Math.round(Y) + 9, lx = Math.round(X);
    if (ly >= -1 && ly <= 1 && Math.abs(lx) <= 1) {
      if (lx === 0 && ly === 0) return;
      return Math.abs(lx) === 1 && ly === -1 ? C.D : C.R;
    }
    if (ly === 2 && lx === 0) return C.D;
    if (d > 7.5) return;
    if (d > 6.5) return C.D;                            // 바깥 먹 받침
    const c = Math.cos(Math.atan2(Y, X) - LA);          // 1 빛 쪽 … −1 그늘 쪽
    if (d > 5.5) return c > 0.5 ? (c > 0.93 ? C.YH : C.Y) : c > -0.55 ? C.GD : C.D;   // 놋쇠 테
    if (d > 4.5) return c > 0.3 ? C.GD : c < -0.5 ? C.Y : C.GD;                       // 안쪽 턱(빛 반대가 밝다)
    // ── 거울면 ──
    const s2 = X + Y;
    if (Math.abs(s2 - sweep) < 1.1) return C.W;
    if (Math.abs(s2 - sweep + 2) < 0.6) return C.YH;
    // 금빛 면 + 위왼쪽 황백 빛 + 비스듬한 흰 반사 두 줄(고정)
    if (Math.abs(s2 + 3) < 0.6 && d < 4.2) return C.W;
    if (Math.abs(s2 + 0) < 0.6 && d < 3.2 && s2 > -99) return C.YH;
    if (c > 0.3 && d > 1.5) return C.YH;
    if (c < -0.55 && d > 3.2) return C.GD;              // 아래오른쪽 그늘
    return C.Y;
  });

  // ── 테 위 별빛(6~9f): 오른쪽 위 ──
  if (f >= 6 && f <= 9) {
    const arm = f === 7 ? 3 : f === 6 || f === 8 ? 2 : 1;
    const cx = 5, cy = -5 + by;
    p.px(cx, cy, C.W);
    for (let i = 1; i <= arm; i++) {
      const c = i === 1 ? C.W : C.YH;
      p.px(cx + i, cy, c); p.px(cx - i, cy, c); p.px(cx, cy + i, c); p.px(cx, cy - i, c);
    }
  }
}
