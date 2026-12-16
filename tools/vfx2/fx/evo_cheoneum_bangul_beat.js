// 천음방울 박(진화 M7, fx_cast vfx_cheoneum_aura): 방울 박(bangul_beat)의 더 큰 판 — 판정 원 위 큰 방울·작은 방울이 한꺼번에 '차르르' 울린다.
// f0 뜨거운 첫 프레임: 판정 원 = 백·황백 3px 띠 + 먹 테로 번쩍, 안쪽 구슬 줄도 백으로(두 겹 = 어디까지 닿는지),
//    방울이 모두 들리며 백으로 달아오르고 큰 별 반짝.
// f1~f4 소리 줄 두 겹(백 앞줄 + 2px 뒤 황백 줄)과 금 점선 두 줄이 안에서 끈까지 퍼진다(방울은 한지 1겹).
//    큰 방울 양옆 소리 무늬 ((( ))) 가 세 겹으로 커지고, 끈을 따라 흰 불 머리가 방울에서 양쪽으로 달려 가운데서 만난다.
// f5~f7 만난 자리 별 반짝 → 흔들림이 잦아들고 끈은 평시(evo_cheoneum_bangul_field 와 같은 모양)로 식는다.
import { clamp, ease } from "../../vendor/pixelfx/src/core/index.js";
import { C, bigAngs, smallAngs, canvasR, cord2, twist, drawBig, drawSmall, bigCenter, onRing, adiff, beadRest, soundArc, glint, dotted } from "./evo_cheoneum_bangul_lib.js";

const FPS = 20, N = 8;

export const meta = {
  name: "Cheoneum bangul beat (evo M7)", desc: "Evolved bell beat on the true hit circle: white-hot double flash of the cord and bead string, every crowned and small bell rings at once, a doubled white sound ring and gold dotted rings sweep out to the cord, white sparks run along the cord and meet in star glints, then everything settles to the field loop.",
  tags: ["nk2", "weapon_white", "aura", "beat", "one-shot", "evolution"], size: [300, 300], origin: [150, 150], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 128, seed: 5 },
};

export function frame(o) {
  const R = canvasR(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const SW = [0, 2, -2, 2, -1, 1, 0, 0];
const LIFT = [2, 1, 0, 0, 0, 0, 0, 0];
const SSW = [0, -1, 1, -1, 1, 0, 0, 0];
// 소리 줄 앞머리(판정 반경 비) f1..f4
const RIP = [0, 0.46, 0.68, 0.84, 0.94];

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const r = Math.round(o.r), f = Math.floor(t * FPS + 1e-6);
  const angs = bigAngs(r), sm = smallAngs(r), n = angs.length, half = Math.PI / n;
  // ① 소리 줄: 백 앞줄 + 2px 뒤 황백 줄(두 겹) + 금 점선 둘. 끈 바로 안쪽(구슬 줄 밖)에서 끝난다.
  if (f >= 1 && f <= 4) {
    const lead = Math.round(r * RIP[f]);
    const rings = [
      [lead, f <= 3 ? C.W : C.YH, null],
      [lead - 2, f <= 2 ? C.YH : C.Y, null],
      [lead - 6 - (f >= 3 ? 1 : 0), C.Y, (k) => k % 3 !== 2],
      [lead - 11 - (f >= 3 ? 2 : 0), C.YM, (k) => k % 3 === 0],
    ];
    for (const [rr, c, keep] of rings) {
      if (rr < 22 || rr > r - 6) continue;
      dotted(p, rr, c, keep || (() => true));
    }
  }
  // ② 첫 프레임: 끈 안쪽 7px 에 황백 1px 고리 하나 더(구슬 줄 백 + 이 줄 = 판정 원이 굵은 금빛 띠로 읽힌다)
  if (f === 0) dotted(p, r - 7, C.YH, (k) => k % 4 !== 3);
  // ③ 끈 + 구슬 줄
  const run = f >= 1 && f <= 5 ? ease.outQuad(clamp(f / 5)) * half : -1;
  cord2(p, r, (L, s, a) => {
    if (f === 0) return L === 0 ? C.W : C.YH;
    if (run >= 0) {
      let dh = -1e9;
      for (const b of angs) dh = Math.max(dh, (run - Math.abs(adiff(a, b))) * r);
      if (dh >= -1 && dh < 2) return C.W;
      if (dh >= 2 && dh < 5) return C.YH;
      if (dh >= 5 && dh < 18) return L === 0 ? C.YH : C.Y;
      if (dh >= 18) return twist(L, s, 0, C.YH, C.Y);
    }
    if (f === 6) return twist(L, s, 0, C.YH, C.Y);
    return twist(L, s, f, C.Y, C.YM);
  }, true, (s, a) => {
    if (f === 0) return C.W;
    if (f === 1) return s % 2 === 0 ? C.YH : C.Y;
    if (run >= 0) {
      let dh = -1e9;
      for (const b of angs) dh = Math.max(dh, (run - Math.abs(adiff(a, b))) * r);
      if (dh >= 0) return ((s % 3) + 3) % 3 === 0 ? C.YH : C.Y;
    }
    return beadRest(s + f);
  }, angs.concat(sm), f === 0 ? 7 : f === 1 ? 11 : f === 2 ? 10 : 9);
  // 달리는 불 머리: 끈 밖으로 삐죽한 백 반짝(f1~f4)
  if (run >= 0 && f <= 4) for (const b of angs) for (const sg of [-1, 1]) {
    const [x, y] = onRing(r, b + sg * run);
    glint(p, x, y, f <= 2 ? 2 : 1, C.W, C.YH);
  }
  // ④ 불이 만나는 자리(큰 방울 사이 = 작은 방울 자리): f5 큰 별, f6 작은 별 — 작은 방울 위
  // ⑤ 작은 방울
  for (let i = 0; i < sm.length; i++) {
    const [ax, ay] = onRing(r, sm[i]);
    const hot = f === 0 || f === 5 ? 2 : f <= 1 || f === 6 ? 1 : 0;
    drawSmall(p, ax, ay - (f === 0 ? 1 : 0), SSW[f] * (i % 2 ? 1 : -1), hot);
    if (f === 5) glint(p, ax, ay - 4, 3, C.W, C.YH);
    if (f === 6) glint(p, ax, ay - 4, 1, C.YH, C.Y);
  }
  // ⑥ 큰 방울 + 소리 무늬 ((( )))
  for (let i = 0; i < n; i++) {
    const [ax, ay] = onRing(r, angs[i]);
    const sw = SW[f] * (i % 2 ? -1 : 1), lift = LIFT[f];
    drawBig(p, ax, ay, sw, lift, f === 0 ? 2 : f <= 2 ? 1 : 0);
    const [cx, cy] = bigCenter(ax, ay, sw, lift);
    if (f <= 4) {
      const arcs = f === 0 ? [11] : f === 1 ? [11, 15] : f === 2 ? [11, 15, 19] : f === 3 ? [15, 19] : [19];
      for (const R of arcs) {
        const outer = R === arcs[arcs.length - 1];
        const c = f >= 3 && outer ? C.YM : R === arcs[0] && f <= 2 ? C.W : C.YH;
        soundArc(p, cx, cy, R, Math.min(0.78, 8.5 / R), c, 1);
        soundArc(p, cx, cy, R, Math.min(0.78, 8.5 / R), c, -1);
      }
    }
    if (f === 0) glint(p, Math.floor(cx) - 4, Math.floor(cy) - 5, 3, C.W, C.YH);
    if (f === 1) glint(p, Math.floor(cx) - 4, Math.floor(cy) - 5, 1, C.YH, C.Y);
  }
}
