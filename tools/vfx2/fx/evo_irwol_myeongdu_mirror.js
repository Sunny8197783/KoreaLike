// 일월명두 거울(M7 진화): 무당 둘레를 도는 큰 놋쇠 일월(日月) 명두. 루프, 1배. 피벗 = 거울 가운데(코드가 공전 자리 + (0, −16)).
// 명두 거울(지름 15)보다 크고(지름 21) 화려하다 — 같은 가족: 놋쇠 테 · 붉은 매듭 · 붉은 술.
// 진화 표지: 거울면에 붉은 해(왼쪽) · 흰 달(오른쪽) + 아래 다섯 봉우리(일월오봉) 새김, 겹 테, 테 둘레 여섯 갈래 햇살이 번갈아 맥동.
// 1초 루프: 흰 빛 띠가 면을 비스듬히 훑고, 가로 햇살 ↔ 대각 햇살이 번갈아 뻗고, 술이 흔들리고 몸이 1px 떠오른다.
// 6색: 놋쇠 그늘 #6a4a12 · 놋쇠 #a97c1b · 금 #e8b931 · 황백 #fff1b8 · 흰 #f2ece0 · 적 #c8322d(해 · 매듭 · 술).
import { TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C } from "./evo_irwol_myeongdu_lib.js";

const FPS = 12, N = 12;
export const meta = {
  name: "Irwol Myeongdu mirror (M7 evolution)",
  desc: "A large floating brass sun-and-moon shaman mirror: double brass rim, polished face engraved with a red sun, a white moon and five small peaks below, a red cord knot on top and a red tassel below, six sun rays around the rim pulsing in alternation (horizontal / diagonal), a white sheen sweeping the face once a second and a 1 px bob.",
  tags: ["nk2", "prop", "weapon_white", "mirror", "loop", "evolution"], size: [36, 46], origin: [18, 17], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { seed: 3 },
};

// 술(아래): 매듭 3줄 + 가닥 7줄(가닥 사이를 비워 실 술로 읽히게). 가운데 열 = 3. D = 그늘 가닥.
const TASSEL = [
  "...R...",
  "..RRD..",
  "...R...",
  "..RDR..",
  ".R.R.D.",
  ".R.R.D.",
  "R.R.R.D",
  "R.R.R.D",
  "R..R..D",
  "...R...",
];

export function draw(p, t) {
  const f = Math.floor(t * FPS + 1e-6) % N;
  const ph = f / N;
  const by = Math.round(Math.sin(ph * TAU) * 1);
  const sweep = f <= 6 ? -15 + f * 5 : 99;
  const sway = [0, 0.5, 1, 1, 0.5, 0, -0.5, -1, -1, -0.5, 0, 0][f];
  const pulse = Math.sin(ph * TAU * 2);                // 반 초마다 가로 ↔ 대각
  const LA = -0.75 * Math.PI;
  const RIM = 10.5;

  p.shade(-18, -17, 18, 29, (x, y) => {
    const X = x - 0.5, Y = y - 0.5 - by;
    const d = Math.hypot(X, Y);
    const rx = Math.round(X), ry = Math.round(Y);
    // ── 술 ──
    const ty = ry - 11;
    if (ty >= 0 && ty < TASSEL.length) {
      const sh = ty < 3 ? 0 : ty < 6 ? Math.round(sway * 0.5) : Math.round(sway);
      const ch = TASSEL[ty][rx - sh + 3];
      if (ch === "R") return C.R;
      if (ch === "D") return C.D;
    }
    // ── 위 고리 ──
    const ly = ry + 12;
    if (ly >= -1 && ly <= 1 && Math.abs(rx) <= 1) {
      if (rx === 0 && ly === 0) return;
      return Math.abs(rx) === 1 && ly === -1 ? C.D : C.R;
    }
    if (ly === 2 && rx === 0) return C.D;
    // ── 햇살(테 밖): 가로 2 · 대각 4, 번갈아 맥동 ──
    if (d > RIM + 0.5) {
      const ax = Math.abs(rx), ay = Math.abs(ry);
      const hl = 15 + Math.round(pulse * 1.5);           // 가로 햇살 끝
      const dl = 10 + Math.round(-pulse * 1.2);          // 대각 햇살 끝(축 칸)
      if (ry === 0 && ax >= 12 && ax <= hl) return ax <= 13 ? C.YH : C.Y;
      if (ax === ay && ax >= 9 && ax <= dl) return ax === 9 ? C.YH : C.Y;
      // 햇살 뿌리 먹 받침
      if (Math.abs(ry) === 1 && ax >= 12 && ax <= hl - 1) return C.D;
      return;
    }
    if (d > RIM - 0.5) return C.D;                        // 바깥 먹 받침
    const c = Math.cos(Math.atan2(Y, X) - LA);
    if (d > RIM - 1.5) return c > 0.5 ? (c > 0.93 ? C.W : C.YH) : c > -0.55 ? C.Y : C.GD;   // 바깥 테(밝게)
    if (d > RIM - 2.5) return c > -0.2 ? C.GD : C.D;      // 테 사이 새김 골
    if (d > RIM - 3.5) return c > 0.3 ? C.Y : c < -0.5 ? C.YH : C.GD;   // 안쪽 테(빛 반대가 밝다)
    // ── 거울면(반지름 7) ──
    const s2 = X + Y;
    if (Math.abs(s2 - sweep) < 1.1) return C.W;
    if (Math.abs(s2 - sweep + 2) < 0.6) return C.YH;
    // 붉은 해(왼쪽 위) · 흰 초승달(오른쪽 아래) — 대각으로 놓아 얼굴(눈 두 개)로 읽히지 않게
    const sd = Math.hypot(X + 2.2, Y + 2.2);
    if (sd < 2.6) return (rx === -3 && ry === -3) ? C.YH : C.R;
    if (sd < 3.4 && X + Y > -4.4) return C.GD;           // 해 아래오른쪽 그늘
    const md = Math.hypot(X - 2.4, Y - 2.4), mc = Math.hypot(X - 3.6, Y - 1.4);
    if (md < 2.7 && mc >= 2.3) return C.W;               // 초승달
    if (md < 3.4 && mc >= 2.3 && X + Y > 4.8) return C.GD;
    if (c > 0.35 && d > 4.5) return C.YH;
    if (c < -0.55 && d > 5) return C.GD;
    return C.Y;
  });
}
