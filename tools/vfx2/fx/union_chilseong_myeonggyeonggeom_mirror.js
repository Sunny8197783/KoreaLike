// 칠성명경검 명경(결합 M7, 공전 거울 fx_prop): 명두 거울의 큰 형 — 무당 둘레를 도는 놋쇠 명경 네 개 중 하나. 루프, 1배.
// 피벗 = 거울 가운데(코드가 공전 자리 + (0, −14) 에 그린다). 명두 거울(지름 15)보다 크고(지름 19) 테가 두 겹:
// 바깥 놋쇠 테 → 붉은 옻칠 띠(검의 붉음) 위에 박힌 칠성 일곱 점 → 안쪽 놋쇠 턱 → 흰·황백 거울면.
// 루프(14f, 12fps): 칠성 점이 위에서 시계 방향으로 하나씩 흰 십자로 켜지고(두 바퀴째 점이 남는다), 거울면을 흰 빛 띠가 한 번 훑고,
// 위 붉은 매듭·아래 붉은 술이 흔들리며 몸이 1px 떠오른다. 6색: 놋쇠 그늘 · 놋쇠 · 금 · 황백 · 흰 · 적.
import { TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, sevenAngles } from "./union_chilseong_myeonggyeonggeom_lib.js";

const FPS = 12, N = 14;
export const meta = {
  name: "Chilseong myeonggyeong mirror (union M7)",
  desc: "A large floating brass mirror: brass rim, a red lacquer band studded with the seven stars, an inner brass lip and a pale polished face; the seven studs light one by one around the rim as white crosses, a white sheen sweeps the face, the red cord and tassel sway and it bobs 1 px.",
  tags: ["nk2", "prop", "union", "mirror", "loop"], size: [34, 42], origin: [17, 16], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { seed: 5 },
};

// 술(아래): 문자 = 색(R 적, D 그늘). 가운데 열 = 2.
const TASSEL = [
  "..R..",
  ".RRR.",
  "..D..",
  ".RRD.",
  ".RRD.",
  "RRRRD",
  "RRRRD",
  ".RRD.",
  "..D..",
];
const RO = 9.5, RB = 8.5, RL = 7.4, RI = 6.4, RF = 5.5;   // 먹 받침 · 놋쇠 테 · 옻칠 띠 · 안 턱 · 면

export function draw(p, t) {
  const f = Math.floor(t * FPS + 1e-6) % N;
  const ph = f / N;
  const by = Math.round(Math.sin(ph * TAU) * 1);
  const sweep = f >= 7 && f <= 11 ? -9 + (f - 7) * 4.5 : 99;
  const sway = [0, 0.5, 1, 1, 0.5, 0, -0.5, -1, -1, -0.5, 0, 0.5, 0.5, 0][f];
  const LA = -0.75 * Math.PI;
  const studs = sevenAngles().map((a) => [Math.round(Math.cos(a) * 7.0), Math.round(Math.sin(a) * 7.0)]);
  const lit = f % 7;                                     // 지금 켜진 칠성 점

  p.shade(-17, -16, 17, 27, (x, y) => {
    const X = x - 0.5, Y = y - 0.5 - by;
    const d = Math.hypot(X, Y);
    // ── 술 ──
    const ty = Math.round(Y) - 10;
    if (ty >= 0 && ty < TASSEL.length) {
      const sh = ty < 3 ? 0 : ty < 5 ? Math.round(sway * 0.5) : Math.round(sway);
      const tx = Math.round(X) - sh + 2;
      const ch = TASSEL[ty][tx];
      if (ch === "R") return C.R;
      if (ch === "D") return C.D;
    }
    // ── 위 매듭 고리 ──
    const ly = Math.round(Y) + 11, lx = Math.round(X);
    if (ly >= -1 && ly <= 1 && Math.abs(lx) <= 1) {
      if (lx === 0 && ly === 0) return;
      return Math.abs(lx) === 1 && ly === -1 ? C.D : C.R;
    }
    if (ly === 2 && lx === 0) return C.D;
    if (d > RO) return;
    if (d > RB) return C.D;
    const c = Math.cos(Math.atan2(Y, X) - LA);           // 1 빛 쪽 … −1 그늘 쪽
    if (d > RL) return c > 0.55 ? (c > 0.94 ? C.YH : C.Y) : c > -0.5 ? C.GD : C.D;   // 놋쇠 테
    if (d > RI) {                                         // 붉은 옻칠 띠 + 칠성 점
      const rx = Math.round(X), ry = Math.round(Y);
      for (let k = 0; k < 7; k++) if (studs[k][0] === rx && studs[k][1] === ry) return k === lit ? C.W : C.YH;
      return c < -0.6 ? C.D : C.R;
    }
    if (d > RF) return c > 0.3 ? C.GD : c < -0.5 ? C.Y : C.GD;        // 안 턱(빛 반대가 밝다)
    // ── 거울면 ──
    const s2 = X + Y;
    if (Math.abs(s2 - sweep) < 1.1) return C.W;
    if (Math.abs(s2 - sweep + 2) < 0.6) return C.YH;
    if (Math.abs(s2 + 3.5) < 0.6 && d < 4.4) return C.W;        // 고정 반사 두 줄(위왼쪽)
    if (Math.abs(s2 + 1.5) < 0.5 && d < 2.6) return C.W;
    if (c > -0.45 || d < 3.2) return C.YH;            // 닦인 면: 대부분 황백(금화가 아니라 거울로 읽히게)
    if (c < -0.8 && d > 4.4) return C.GD;             // 아래오른쪽 테 안쪽만 금 → 놋쇠 그늘
    return C.Y;
  });

  // ── 켜진 칠성 점의 흰 십자(테 밖으로 2px 나온다): 점마다 2f — 첫 f 큰 십자, 다음 f 작은 십자 ──
  for (const [k, arm] of [[lit, f < 7 ? 2 : 3], [(lit + 6) % 7, 1]]) {
    const [sx, sy] = studs[k];
    const X = sx, Y = sy + by;
    for (let i = 1; i <= arm; i++) {
      const c = i === 1 ? C.W : C.YH;
      const dirs = [[1, 0], [-1, 0], [0, 1], [0, -1]];
      for (const [dx, dy] of dirs) {
        const qx = X + dx * i, qy = Y + dy * i;
        if (Math.hypot(qx, qy) < RL - 0.2) continue;   // 거울면 쪽으로는 뻗지 않는다(면을 가리지 않게)
        p.px(qx, qy, c);
      }
    }
  }
}
