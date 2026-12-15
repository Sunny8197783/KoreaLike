// 오방기 버프(M7 재제작): 무당이 깃발 자리 안에 서 있는 동안 발밑에 그리는 표시. 원점 = 무당 발. 루프.
// 발 둘레 타원(23x9, 무당 그림자·금 고리 바깥)을 대각선으로 네 칸 나눠 제 색 칸만 칠한다(청 = 오른쪽 뒤 · 적 = 오른쪽 앞 · 백 = 왼쪽 앞 · 황 = 왼쪽 뒤)
// → 여러 깃발 버프가 겹치면 칸이 모여 한 바퀴가 된다. 제 칸 바깥에서 같은 색 '^' 꺾쇠가 올라간다(힘이 오른다).
// 꺾쇠는 몸 상자(가로 ±14) 밖, 색마다 다른 줄(청 +25 · 적 +20 · 황 −20 · 백 −25)과 다른 박자로 오른다.
// o.color: cheong · jeok · hwang · baek. 5색: 먹 · 그늘 · 몸 · 빛 · 번쩍.
import { TAU } from "../../vendor/pixelfx/src/core/index.js";
import { OB } from "./obanggi_common.js";

const FPS = 8, N = 8, D = N / FPS;
// 발 둘레 타원의 네 사분면(대각선으로 나눠 칸 길이가 같다): 청 = 오른쪽 뒤 · 적 = 오른쪽 앞 · 백 = 왼쪽 앞 · 황 = 왼쪽 뒤
const SECT = { cheong: -0.5, jeok: 0.5, baek: 1.5, hwang: 2.5 };   // 칸 가운데 각(× π/2)
const COLX = { cheong: 25, jeok: 20, hwang: -20, baek: -25 };   // 게임 통합: 무당 그림(±14) 밖
const PH0 = { cheong: 0, jeok: 0.25, hwang: 0.5, baek: 0.75 };

export const meta = {
  name: "Obanggi buff (M7)",
  desc: "Foot marker while the shaman stands in a banner zone: one quarter of a 23x9 ellipse outside the shaman's shadow and gold ring in the banner colour (east, south, west or north) so several buffs join into a full ring, and rising '^' chevrons of the same colour beside the body.",
  tags: ["nk2", "status", "weapon_white", "flag", "loop"], size: [60, 46], origin: [30, 33], duration: D, loop: true, fps: FPS, bg: "dark",
  options: { color: "jeok", seed: 1 },
};

export function draw(p, t, o) {
  const C = OB[o.color] || OB.jeok;
  const ph = (t / D) % 1;
  const sec = SECT[o.color] ?? 0.5;
  const f = Math.floor(ph * N + 1e-6);
  const hot = f === Math.floor((PH0[o.color] ?? 0) * N) % N;   // 루프 한 번, 제 박자에 칸이 번쩍
  // ── 발 둘레 타원 칸(바깥 먹 · 빛 테 · 몸) ──
  const RX = 23, RY = 9;   // 게임 통합: 무당 그림자(36x13)·금 고리(18x6) 바깥 — 안쪽이면 몸 밑에 가려 안 보였다
  const lo = (sec - 0.5) * (TAU / 4) + 0.1, hi = (sec + 0.5) * (TAU / 4) - 0.1;
  p.shade(-RX - 2, -RY - 2, RX + 2, RY + 2, (x, y) => {
    let aa = Math.atan2(y / RY, x / RX);
    while (aa < lo) aa += TAU;
    if (aa > hi) return;
    const dn = Math.hypot(x / RX, y / RY);
    if (dn > 1.2) return;
    if (dn > 1.0) return C.OUT;
    if (Math.hypot(x / (RX - 1.4), y / (RY - 1.1)) > 1.0) return hot ? C.H : C.L;
    if (Math.hypot(x / (RX - 2.6), y / (RY - 2.1)) > 1.0) return C.M;
    if (Math.hypot(x / (RX - 3.6), y / (RY - 3.0)) > 1.0) return C.OUT;
  });
  // ── 굵은 꺾쇠 두 개가 번갈아 오른다(7x4, 먹 외곽) ──
  const x0 = COLX[o.color] ?? 11;
  const CH = [[0, 0, 0], [-1, 1, 0], [0, 1, 1], [1, 1, 0], [-2, 2, 0], [-1, 2, 1], [1, 2, 1], [2, 2, 0], [-3, 3, 0], [-2, 3, 1], [2, 3, 1], [3, 3, 0]];
  for (const k of [0, 0.5]) {
    const q = (ph + k + (PH0[o.color] ?? 0)) % 1;
    if (q > 0.88) continue;
    const y0 = Math.round(-9 - q * 22);
    const c1 = q < 0.12 ? C.H : q < 0.65 ? C.L : C.M, c2 = q < 0.65 ? C.M : C.D;
    const g = new Set(CH.map(([dx, dy]) => dx * 100 + dy));
    for (const [dx, dy] of CH) for (const [ex, ey] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      if (!g.has((dx + ex) * 100 + dy + ey)) p.px(x0 + dx + ex, y0 + dy + ey, C.OUT);
    }
    for (const [dx, dy, sh] of CH) p.px(x0 + dx, y0 + dy, sh ? c2 : c1);
  }
}
