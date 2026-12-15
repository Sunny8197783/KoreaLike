// 오방기 깃발(M7 재제작): 장판 한가운데 꽂힌 오방신장기 한 폭. 원점 = 깃대 발(= 장판 중심 = 판정 중심), 위로 48px.
// 읽는 법: 무당 키(45px)만 한 깃대 + 금 창끝(번쩍) + 바람에 물결치는 색 천(접힘 그늘·빛) + 둘레 금 화염각(불꽃 톱니) + 가운데 금 고리 무늬
//          + 창끝 아래 같은 색 술. 한 색 = 한 시트(o.color: cheong 청 · jeok 적 · hwang 황 · baek 백 · heuk 흑). 루프.
// 6색: 먹 외곽 · 천 그늘 · 천 몸 · 천 빛 · 깃대 나무(hj1) · 강조(금, 황기는 적).
import { clamp } from "../../vendor/pixelfx/src/core/index.js";
import { OB, WOOD } from "./obanggi_common.js";

const FPS = 10, N = 8, D = N / FPS;
const POLE = 40;          // 깃대 꼭대기 y = -POLE
const CW = 17, CH = 17;   // 천 폭·높이(깃대에서 날리는 쪽으로)
const CT = -39;           // 천 윗단 y
const FT = 3;             // 화염각 깊이

export const meta = {
  name: "Obanggi flag (M7)",
  desc: "Five-direction shaman banner planted at the zone centre: a player-tall pole with a gold spear tip, a rippling cloth in its direction colour with fold shading, a gold flame-tooth border and ring emblem, and a tassel under the tip.",
  tags: ["nk2", "prop", "weapon_white", "flag", "loop"], size: [32, 56], origin: [6, 51], duration: D, loop: true, fps: FPS, bg: "dark",
  options: { color: "jeok", seed: 3 },
};

export function draw(p, t, o) {
  const C = OB[o.color] || OB.jeok;
  const ph = (t / D) * Math.PI * 2;
  const g = new Map();
  const key = (x, y) => x * 1000 + y;
  const set = (x, y, c) => g.set(key(x, y), { x, y, c });
  const has = (x, y) => g.has(key(x, y));

  // ── 천: 깃대 쪽은 묶여 있고 끝으로 갈수록 크게 물결 ──
  const kx = (Math.PI * 2) / 15;
  const wav = (u) => 2.4 * Math.pow(u / CW, 1.1) * Math.sin(kx * u - ph) + 0.6 * (u / CW);   // 끝이 살짝 처진다
  const slope = (u) => wav(u + 0.5) - wav(u - 0.5);
  const tooth = (s, w) => { const q = ((s % w) + w) % w / w; return Math.round(FT * (q < 0.6 ? q / 0.6 : (1 - q) / 0.4)); };
  // 천 몸
  for (let u = 0; u < CW + FT; u++) {
    const x = 2 + u, dy = Math.round(wav(u));
    const s = slope(u);
    const inBody = u < CW;
    const top = CT + dy;
    // 날리는 끝(오른쪽) 화염각: 세로로 톱니
    const bodyBottom = CT + CH - 1 + dy;
    for (let y = top; y <= bodyBottom + FT; y++) {
      const row = y - top;             // 0..
      if (inBody && y <= bodyBottom) {
        let c = C.M;
        if (u <= 1) c = C.D;                                   // 깃대 주머니
        else if (s > 0.42) c = C.D;                            // 접힘 그늘
        else if (s < -0.42) c = C.L;                           // 접힘 빛
        if (row === 0 && u > 1 && c === C.M) c = C.L;          // 윗단 빛
        set(x, y, c);
      } else if (inBody && y > bodyBottom) {
        // 아랫단 화염각(아래로 톱니)
        if (u >= 2 && y - bodyBottom <= tooth(u - 2, 4)) set(x, y, C.A);
      } else if (!inBody && y <= bodyBottom) {
        // 끝단 화염각(옆으로 톱니)
        if (u - CW + 1 <= tooth(row + 1, 4)) set(x, y, C.A);
      }
    }
  }
  // 천 둘레 금 띠(화염각 바로 안쪽 1px)
  for (let u = 2; u < CW; u++) {
    const x = 2 + u, dy = Math.round(wav(u));
    set(x, CT + CH - 1 + dy, C.A);
  }
  for (let y = CT + Math.round(wav(CW - 1)) + 1; y <= CT + CH - 1 + Math.round(wav(CW - 1)); y++) set(2 + CW - 1, y, C.A);
  // 가운데 금 고리 무늬(모양은 그대로, 물결 높이만 따라감): 5x5 고리 + 가운데 점
  {
    const uc = 9, cx = 2 + uc, cy = CT + 8 + Math.round(wav(uc));
    const ring = [[-1, -2], [0, -2], [1, -2], [-2, -1], [2, -1], [-2, 0], [2, 0], [-2, 1], [2, 1], [-1, 2], [0, 2], [1, 2]];
    for (const [dx, dyy] of ring) set(cx + dx, cy + dyy, C.A);
    set(cx, cy, C.A);
  }

  // ── 깃대 2px ──
  for (let y = -1; y >= -POLE; y--) { set(0, y, WOOD); set(1, y, WOOD); }
  // 깃대 금 고리 두 곳
  for (const y of [-12, -22]) { set(0, y, C.A); set(1, y, C.A); }
  // ── 창끝: 받침 + 마름모 날 ──
  const tip = [
    [-POLE - 1, [-1, 0, 1, 2]], [-POLE - 2, [0, 1]],
    [-POLE - 3, [-1, 0, 1, 2]], [-POLE - 4, [-1, 0, 1, 2]], [-POLE - 5, [0, 1]], [-POLE - 6, [0, 1]], [-POLE - 7, [0]],
  ];
  const TIP = o.color === "hwang" ? C.L : C.A;
  for (const [y, xs] of tip) for (const x of xs) set(x, y, TIP);
  // ── 술: 창끝 받침 아래 깃대 왼쪽에 매달려 흔들림 ──
  const sw = Math.sin(ph + 1.2);
  for (let k = 0; k < 6; k++) {
    const x = -1 - Math.round(clamp(k / 5) * (1.2 + 0.9 * sw));
    set(x, -POLE + k, k < 2 ? C.L : C.M);
  }
  set(-2 - Math.round(0.9 + 0.9 * sw), -POLE + 6, C.D);

  // ── 먹 외곽선(4방향) ──
  const cells = [...g.values()];
  const outl = [];
  for (const c of cells) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
    if (!has(c.x + dx, c.y + dy)) outl.push([c.x + dx, c.y + dy]);
  }
  for (const [x, y] of outl) p.px(x, y, C.OUT);
  // 발 그림자(땅에 꽂힌 자리)
  for (let x = -2; x <= 3; x++) p.px(x, 0, C.OUT);
  p.px(-1, 1, C.OUT); p.px(0, 1, C.OUT); p.px(1, 1, C.OUT); p.px(2, 1, C.OUT);
  for (const c of cells) p.px(c.x, c.y, c.c);

  // 창끝 번쩍(루프 한 번, 2프레임)
  const f = Math.floor((t / D) * N + 1e-6) % N;
  if (f === 0 || f === 1) {
    const hy = -POLE - 5;
    const arm = f === 0 ? 2 : 1;
    const TIP = o.color === "hwang" ? C.L : C.A;
    for (let k = 1; k <= arm; k++) { p.px(-1 - k, hy, TIP); p.px(2 + k, hy, TIP); }
    p.px(0, hy - 3, TIP); p.px(0, hy - 4, TIP);
  }
}
