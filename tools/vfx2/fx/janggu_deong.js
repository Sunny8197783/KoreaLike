// 장구 '덩'(M7 재제작): 장구 조임줄(V자로 엮인 줄 + 붉은 부전 마디)을 그대로 둥글게 말아 놓은 두 겹 소리 고리가
// 무당 발밑에서 판정 원(o.r)까지 퍼진다. 반경 o.r = 실제 판정 반경(크기 사다리, 판정 원 = 그림 끝).
// 0f: 판정 원 전체가 흰빛 2px 로 번쩍(어디까지 울리는지) + 가운데 '덩' 고리 → 1~2f: 판정 원이 끊긴 점선으로 남고
// 두 겹 고리(바깥 2px 흰 앞머리 · 안쪽 1px 한지)가 줄과 마디를 끌고 퍼짐 → 7f: 판정 원에 닿아 번쩍
// → 8~11f: 안쪽 고리·줄이 먼저 걷히고 바깥 고리가 끊기며 붉은 마디가 마지막까지 남았다 사라짐.
// 6색: 외곽 #1a1a1a · 적 #8c1f22 #c8322d · 한지 #b29d76 #e9dcc0 · 백 #f2ece0(흰 무구 allow_white).
import { hex, clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"),
  H: hex("#b29d76"), HL: hex("#e9dcc0"), W: hex("#f2ece0"),
};
const FPS = 20, N = 12, EXP = 0.35;          // EXP = weapons.json expand(0.35초): 7f 째에 판정 끝에 닿는다

export const meta = {
  name: "Janggu deong (M7)",
  desc: "Janggu lacing rolled into a ring: a double sound ring tied by zig-zag rope with red tension knots sweeps out to the true hit radius after a full-range flash, then unties from the inside out.",
  tags: ["nk2", "weapon_white", "sound", "pulse", "one-shot"], size: [220, 220], origin: [110, 110],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 106, seed: 5 },
};

const PAD = 4;
export function frame(o) {
  const R = Math.round(o.r) + PAD;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

// ─── 1px 원(중점 원 알고리즘: 깨끗한 1px 고리). cfn(angle) → 색 또는 0 ─────────────
function circ(p, r, cfn) {
  r = Math.round(r);
  if (r < 1) return;
  let x = r, y = 0, err = 1 - r;
  const put = (px, py) => { const c = cfn(Math.atan2(py, px)); if (c) p.px(px, py, c); };
  while (x >= y) {
    put(x, y); put(y, x); put(-y, x); put(-x, y); put(-x, -y); put(-y, -x); put(y, -x); put(x, -y);
    y++;
    if (err < 0) err += 2 * y + 1;
    else { x--; err += 2 * (y - x) + 1; }
  }
}
// 굵은 고리(중심을 픽셀 칸 0 에 맞춘다: 칸 중심 0.5)
const thick = (p, r, w, c) => p.ring(0.5, 0.5, r + 0.5, w, c);
// 호 길이 기준 점선: len 켜짐 · gap 꺼짐
const dash = (r, len, gap, ph = 0) => (ang) => {
  const s = ((ang + Math.PI) * r + ph) % (len + gap);
  return s < len;
};

// 부전(줄 마디): 마름모 — 먹 외곽, 적 몸, 오른아래 적 그늘, 위 꼭지 흰 반짝
function knot(p, x, y, k, hot, cool) {
  x = Math.round(x); y = Math.round(y);
  for (let dy = -k - 1; dy <= k + 1; dy++)
    for (let dx = -k - 1; dx <= k + 1; dx++) {
      const m = Math.abs(dx) + Math.abs(dy);
      if (m === k + 1) p.px(x + dx, y + dy, C.OUT);
      else if (m <= k) {
        let c = cool ? C.RD : dx + dy > 0 ? C.RD : C.R;
        if (hot && dy === -k && dx === 0) c = C.W;
        if (!cool && hot && m === 0 && k >= 2) c = C.R;
        p.px(x + dx, y + dy, c);
      }
    }
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const R = Math.round(o.r), seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const u = clamp(t / EXP);
  const arrived = t >= EXP - 1e-6;
  const k = arrived ? clamp((t - EXP) / (N / FPS - EXP - 1 / FPS)) : 0;   // 0(닿은 직후)..1(마지막 프레임)
  // 앞머리 반경: 몸 가장자리(0.22R)에서 출발해 ease-out 으로 판정 끝까지. 닿은 프레임은 2px 넘쳤다 돌아온다.
  const r0 = Math.min(R * 0.22, 34);
  let rf = arrived ? R + (f === 7 ? 2 : 0) : lerp(r0, R, 1 - Math.pow(1 - u, 1.15));
  rf = Math.round(rf);

  // ① 판정 원 예고: 0f 흰 2px 실선(먹 테 안팎) → 1f 한지 1px 긴 점선 → 2f 한지_dk 짧은 점선
  if (f === 0) {
    thick(p, R, 2, C.W);
    circ(p, R + 1, () => C.OUT);
    circ(p, R - 2, () => C.OUT);
  } else if (f === 1) {
    const d = dash(R, 9, 4);
    circ(p, R, (a) => (d(a) ? C.HL : 0));
  } else if (f === 2) {
    const d = dash(R, 3, 6);
    circ(p, R, (a) => (d(a) ? C.H : 0));
  }

  // ② 두 겹 고리 + 조임줄
  const gF = Math.round(clamp(R * 0.11, 10, 24));                          // 다 퍼졌을 때 두 고리 사이
  const g = Math.round(gF * (0.5 + 0.5 * clamp((rf - r0) / (R - r0))));
  const ro = rf - 2, ri = rf - 2 - g;                                     // 줄이 묶이는 바깥·안쪽 반경
  const nV = Math.max(12, Math.round((TAU * R) / 18 / 2) * 2);            // 줄 꼭지 수(짝수, 최종 반경 기준 고정)
  const twist = 0.08 * ease.outCubic(u);                                  // 퍼지며 살짝 감긴다
  const th = (i) => twist + (i / nV) * TAU;
  const vx = (i, r) => Math.cos(th(i)) * r, vy = (i, r) => Math.sin(th(i)) * r;

  // 메아리(두 번째 소리 고리): 퍼지는 동안 앞머리 뒤를 따라오는 한지_dk 점선
  if (!arrived && f >= 1) {
    const re = Math.round(ri - 4 - g * 0.6);
    if (re > 10) { const d = dash(re, 5, 4, f * 3); circ(p, re, (a) => (d(a) ? C.H : 0)); }
  }

  // 줄(V 자): 짝수 꼭지는 바깥 고리, 홀수 꼭지는 안쪽 고리. 먹 그림자 1px 아래로.
  // 닿은 뒤엔 줄이 안쪽 끝부터 바깥 고리 쪽으로 걷혀 톱니가 되었다가 사라진다.
  const retract = arrived ? clamp((k - 0.3) / 0.55) : 0;
  const laceOn = (TAU * ri) / nV >= 7;                                  // 꼭지 간격이 좁으면(막 터질 때) 줄·마디 없이 고리만
  const laceCol = !arrived || k < 0.3 ? C.HL : C.H;
  // 부전(마디)이 두 가닥을 모아 묶는다: 바깥 꼭지 둘 → 마디 → 안쪽 꼭지 한 가닥(Y 자). 장구 조임줄 그대로.
  const rk = ri + 1 + (ro - ri - 1) * 0.38;
  const strands = [];
  for (let i = 1; i < nV; i += 2) {
    const kx = vx(i, rk), ky = vy(i, rk);
    for (const j of [i - 1, i + 1]) {
      const ox = vx(j, ro), oy = vy(j, ro);
      strands.push([ox, oy, lerp(kx, ox, retract), lerp(ky, oy, retract)]);
    }
    if (!arrived || k < 0.3) strands.push([kx, ky, vx(i, ri + 1), vy(i, ri + 1)]);
  }
  if (laceOn && retract < 0.75 && k < 0.85) {
    for (const [ox, oy, ix, iy] of strands) p.line(ox, oy + 1, ix, iy + 1, C.OUT);
    for (const [ox, oy, ix, iy] of strands) p.line(ox, oy, ix, iy, laceCol);
  }

  // 안쪽 고리(1px 한지 → 걷힐 때 점선)
  if (!arrived) circ(p, ri, () => (f <= 2 ? C.HL : C.H));
  else if (k < 0.3) circ(p, ri, () => C.H);
  else if (k < 0.6) {
    const d = dash(ri, 5, 5, 3);
    circ(p, ri, (a) => (d(a) ? C.H : 0));
  }

  // 바깥 고리(앞머리): 2px — 바깥 흰 · 안 한지, 먹 테 1px 바깥. 닿은 뒤엔 줄 꼭지마다 한 토막씩 남으며 짧아진다.
  if (!arrived) {
    thick(p, rf, 2, (v) => (v > 0.5 ? C.W : C.HL));
    circ(p, rf + 1, () => C.OUT);
    if (f <= 1) thick(p, rf - 2, 2, C.W);                 // 막 터진 '덩': 4px 흰 심
  } else if (f === 7) {
    thick(p, rf, 3, (v) => (v > 0.6 ? C.W : C.HL));
    circ(p, rf + 1, () => C.OUT);
  } else {
    const half = (TAU / nV) * lerp(0.7, 0.3, clamp((k - 0.3) / 0.55));    // 꼭지 둘레 남는 각(반)
    const on = (a) => {
      let d = (a - twist) / (TAU / nV * 2);
      d = Math.abs(d - Math.round(d)) * (TAU / nV * 2);
      return d <= half;
    };
    if (k < 0.3) thick(p, rf, 2, (v) => (v > 0.5 ? C.HL : C.H));
    else if (k < 0.85) circ(p, rf, (a) => (on(a) ? (k < 0.7 ? C.HL : C.H) : 0));
    else { const d = dash(rf, 6, 5, 2); circ(p, rf, (a) => (d(a) ? C.H : 0)); }   // 마지막: 판정 끝 점선 여운
    circ(p, rf + 1, (a) => ((k < 0.3 || on(a)) && k < 0.85 ? C.OUT : 0));
  }

  // 부전 마디: 안쪽 꼭지에서 바깥으로 40% 지점(두 가닥을 묶는 자리). 줄이 걷히면 줄을 따라 바깥으로 밀려 나가 작아진다.
  const kk = R >= 185 ? 3 : 2;
  if (laceOn && k < 0.85) {
    for (let i = 1; i < nV; i += 2) {
      const a = th(i), rr = lerp(rk, ro - 1, retract);
      const hot = (!arrived && f <= 2) || f === 7;
      const size = k < 0.3 ? kk : k < 0.6 ? kk - 1 : 0;
      knot(p, Math.cos(a) * rr, Math.sin(a) * rr, size, hot, k >= 0.6);
    }
  }
}
