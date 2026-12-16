// 천음방울 결(진화 M7, 상시 범위 루프 vfx_cheoneum_aura_field): 판정 원 = 먹 테 + 밝은 금 꼰 노끈 + 안쪽 구슬 줄(두 겹 결계),
// 그 위에 보주 꼭지 큰 방울(5~8)과 사이사이 작은 방울이 살랑인다. 큰 방울에서 흰 불 머리가 끈을 따라 다음 방울로 달린다(천음이 도는 결계).
// 방울(bangul_field) 과 같은 가족 — 끈이 더 밝고, 한 겹 더, 방울이 더 크고 더 많다.
// 박(evo_cheoneum_bangul_beat) 끝 프레임과 같은 모양 — 박 시트가 끝나면 이 루프로 이어 그린다.
import { C, bigAngs, smallAngs, canvasR, cord2, twist, drawBig, drawSmall, onRing, adiff, beadRest } from "./evo_cheoneum_bangul_lib.js";

const FPS = 8, N = 16;

export const meta = {
  name: "Cheoneum bangul field (evo M7)", desc: "Always-on range of the evolved bell aura: a bright twisted gold cord with an inner bead string on the true hit circle, crowned bells with white tassels and small bells between them sway; a white-hot spark runs bell to bell.",
  tags: ["nk2", "weapon_white", "aura", "loop", "evolution"], size: [300, 300], origin: [150, 150], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 128, seed: 7 },
};

export function frame(o) {
  const R = canvasR(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const SWAY = [0, 0, 1, 1, 1, 0, 0, 0, 0, 0, -1, -1, -1, 0, 0, 0];

export function draw(p, t, o) {
  const r = Math.round(o.r), f = Math.floor(t * FPS + 1e-6) % N;
  const angs = bigAngs(r), sm = smallAngs(r), n = angs.length, gap = (Math.PI * 2) / n;
  // 흰 불 머리: 큰 방울 → 다음 큰 방울(16프레임에 한 칸) — 머리 백 2px, 황백 3px, 금 8px 꼬리
  const head = (f / N) * gap + 0.12;
  cord2(p, r, (L, s, a) => {
    for (const b of angs) {
      const d = adiff(a, b + head) * r;          // 머리 앞(+) / 뒤(−) px
      if (d > -2 && d <= 0.5) return C.W;
      if (d > -5 && d <= -2) return C.YH;
      if (d > -13 && d <= -5) return L === 0 ? C.YH : C.Y;
    }
    return twist(L, s, f, C.Y, C.YM);
  }, true, (s, a) => {
    for (const b of angs) {
      const d = adiff(a, b + head) * r;
      if (d > -10 && d <= 0.5) return ((s % 2) + 2) % 2 === 0 ? C.Y : C.YM;   // 불 머리 안쪽 구슬이 따라 켜진다
    }
    return beadRest(s + f);
  }, angs.concat(sm), 9);
  for (let i = 0; i < sm.length; i++) {
    const [ax, ay] = onRing(r, sm[i]);
    drawSmall(p, ax, ay, SWAY[(f + i * 3 + 4) % N] * (i % 2 ? 1 : -1), 0);
  }
  for (let i = 0; i < n; i++) {
    const [ax, ay] = onRing(r, angs[i]);
    drawBig(p, ax, ay, SWAY[(f + i * 5) % N] * (i % 2 ? -1 : 1), 0, 0);
  }
}
