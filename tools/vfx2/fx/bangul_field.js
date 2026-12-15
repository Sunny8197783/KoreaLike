// 방울 결(M7 재제작, 상시 범위 루프 vfx_bangul_aura_field): 판정 원 = 금 꼰 노끈, 그 위에 금 방울 셋이 바람에 살랑인다.
// 오라 무구라 판정이 늘 켜져 있으니 범위도 늘 보인다(예전 1px α0.22 점선 대신). 꼬임 무늬가 천천히 돌아 '살아 있는 결계'로 읽힌다.
// 박(bangul_beat) 끝 프레임과 같은 모양 — 박 시트가 끝나면 이 루프로 이어 그린다.
import { TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, bellAngs, canvasR, cord, twist, drawBell, bellAnchor, adiff } from "./bangul_common.js";

const FPS = 8, N = 16;

export const meta = {
  name: "Bangul field (M7)", desc: "Always-on range of the bell aura: a slowly turning twisted gold cord on the true hit circle with gold bells swaying on it (3 bells at Lv1, more as the circle grows).",
  tags: ["nk2", "weapon_white", "aura", "loop"], size: [200, 200], origin: [100, 100], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 90, seed: 7 },
};

export function frame(o) {
  const R = canvasR(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

// 살랑임(16프레임 한 바퀴), 방울마다 위상이 다르다
const SWAY = [0, 0, 1, 1, 1, 0, 0, 0, 0, 0, -1, -1, -1, 0, 0, 0];

export function draw(p, t, o) {
  const r = Math.round(o.r), f = Math.floor(t * FPS + 1e-6) % N;
  // 꼬임이 한 프레임에 1px 돈다(4프레임 한 주기 — 16프레임 루프에 맞물림). 방울 사이를 지나는 반짝 한 점(방울→방울, 한 바퀴 120°).
  const angs = bellAngs(r), n = angs.length;
  const gl = (f / N) * (TAU / n);
  cord(p, r, (L, s, a) => {
    for (const b of angs) {
      const d = adiff(a, b + 0.18 + gl);
      if (Math.abs(d) * r < 1.5) return C.Y;
    }
    return twist(L, s, f, C.YM, C.YD);
  }, false);
  for (let i = 0; i < n; i++) {
    const [ax, ay] = bellAnchor(r, i);
    drawBell(p, ax, ay, SWAY[(f + i * 5) % N] * (i % 2 ? -1 : 1), 0, false);
  }
}
