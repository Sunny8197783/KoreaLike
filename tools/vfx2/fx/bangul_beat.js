// 방울 박(M7 재제작, fx_cast vfx_bangul_aura): 판정 원 위에 걸린 금 방울 세 개가 '찰랑' 울린다. 반경 o.r = 실제 판정 반경(크기 사다리).
// f0 뜨거운 첫 프레임: 판정 원 = 방울 끈이 황백 2px + 먹 테로 번쩍(어디까지 닿는지), 방울이 들리며 반짝, 소리 무늬 ')'.
// f1~f4 한지 소리 줄 1px×3 이 안에서 끈까지 퍼지고(음파 링 선), 끈을 따라 금 불티가 방울에서 양쪽으로 달려 가운데서 만난다.
// f5~f7 방울 흔들림이 잦아들고 끈은 평시 꼰 무늬(bangul_field 와 같은 모양)로 식는다.
import { clamp, ease, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, bellAngs, canvasR, circle1, cord, twist, drawBell, bellAnchor, bellCenter, soundArc, glint, adiff } from "./bangul_common.js";

const FPS = 20, N = 8;

export const meta = {
  name: "Bangul beat (M7)", desc: "Three gold ritual bells hung on the true hit circle ring once: hot gold cord flash, three 1px hanji sound rings sweep out to the cord, gold sparks run along the cord from each bell and meet, bells sway and settle.",
  tags: ["nk2", "weapon_white", "aura", "beat", "one-shot"], size: [200, 200], origin: [100, 100], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 90, seed: 5 },
};

export function frame(o) {
  const R = canvasR(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

// 방울 흔들림(프레임별 px): 친 순간 들림 → 크게 → 잦아듦
const SW = [0, 2, -2, 1, -1, 1, 0, 0];
const LIFT = [1, 0, 0, 0, 0, 0, 0, 0];
// 소리 줄 앞머리 반경(판정 반경 비) — f1..f4
const RIP = [0, 0.5, 0.72, 0.87, 0.96];

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const r = Math.round(o.r), f = Math.floor(t * FPS + 1e-6);
  const angs = bellAngs(r), n = angs.length, half = Math.PI / n;   // 방울 사이 반 간격(불티가 만나는 곳)
  // ① 소리 줄(한지 1px × 3): 앞줄 실선, 둘째 3-1 점선,셋째 드문 점선. 끈 바로 안쪽에서 끝난다.
  if (f >= 1 && f <= 4) {
    const lead = Math.round(r * RIP[f]);
    for (let j = 0; j < 3; j++) {
      const rr = lead - 4 * j - (f >= 3 ? j : 0);
      if (rr < 14 || rr > r - 3) continue;
      const per = j === 0 ? 0 : j === 1 ? 4 : 3;
      for (const q of circle1(rr)) {
        if (per) {
          const k = Math.floor(((q.a + Math.PI) / TAU) * rr * TAU);
          if (j === 1 ? k % per === 3 : k % per !== 0) continue;
        }
        p.px(q.x, q.y, j === 0 && f <= 2 ? C.HJ : j === 0 ? C.HJ : C.YM);
      }
    }
  }
  // ② 첫 프레임: 끈 안쪽 4px 에 한지 1px 고리 한 겹 더(두 줄 = 판정 원이 굵게 읽힌다)
  if (f === 0) for (const q of circle1(r - 4)) p.px(q.x, q.y, C.HJ);
  // ③ 방울 끈(판정 원): f0 황백·금, f1~2 금 꼬임, f3~4 금·중간, f5~ 평시(중간·어둠 — bangul_field 와 같다)
  const run = f >= 1 && f <= 5 ? ease.outQuad(clamp(f / 5)) * half : -1;   // 불이 방울에서 달린 각
  cord(p, r, (L, s, a) => {
    if (f === 0) return L === 0 ? C.YH : C.Y;
    // 끈에 불이 붙듯: 각 방울에서 ±run 까지 밝다 — 머리 4px 황백, 그 뒤 14px 금, 더 뒤(먼저 달아오른 곳)는 금·중간 꼬임
    if (run >= 0) {
      let dh = -1e9;
      for (const b of angs) dh = Math.max(dh, (run - Math.abs(adiff(a, b))) * r);
      if (dh >= -1 && dh < 3) return C.YH;
      if (dh >= 3 && dh < 16) return C.Y;
      if (dh >= 16) return twist(L, s, 0, C.Y, C.YM);
    }
    if (f === 6) return twist(L, s, 0, C.Y, C.YM);
    return twist(L, s, 0, C.YM, C.YD);
  }, f <= 1);
  // 달리는 불 머리: 끈 밖으로 1px 삐죽한 반짝(f1~f4)
  if (run >= 0 && f <= 4) for (const b of angs) for (const sg of [-1, 1]) {
    const a = b + sg * run, x = Math.round(Math.cos(a) * (r - 1) - 0.5), y = Math.round(Math.sin(a) * (r - 1) - 0.5);
    glint(p, x, y, f <= 2 ? 2 : 1, C.YH, C.Y);
  }
  // ④ 불티가 만나는 자리(방울 사이 가운데): f5 반짝 십자, f6 작게
  if (f === 5 || f === 6) for (let i = 0; i < n; i++) {
    const a = angs[i] + half;
    const x = Math.round(Math.cos(a) * (r - 1) - 0.5), y = Math.round(Math.sin(a) * (r - 1) - 0.5);
    glint(p, x, y, f === 5 ? 3 : 1, f === 5 ? C.YH : C.Y, f === 5 ? C.Y : C.Y);
  }
  // ⑤ 방울 셋 + 소리 무늬
  for (let i = 0; i < n; i++) {
    const [ax, ay] = bellAnchor(r, i);
    const sw = SW[f] * (i % 2 ? -1 : 1), lift = LIFT[f];
    drawBell(p, ax, ay, sw, lift, f <= 1);
    const [cx, cy] = bellCenter(ax, ay, sw, lift);
    if (f <= 3) {
      const arcs = f === 0 ? [8] : f === 1 ? [8, 11] : f === 2 ? [11, 14] : [14];
      for (const R of arcs) {
        const c = R === 14 && f === 3 ? C.YM : C.HJ;
        soundArc(p, cx, cy, R, Math.min(0.62, 6 / R), c, 1);
        soundArc(p, cx, cy, R, Math.min(0.62, 6 / R), c, -1);
      }
    }
    if (f === 0) glint(p, Math.floor(cx) - 3, Math.floor(cy) - 4, 2, C.YH, C.HJ);
  }
}
