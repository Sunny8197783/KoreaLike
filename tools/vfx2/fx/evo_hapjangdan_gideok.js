// 합장단(合長短, 장구 진화) '기덕'(M7): 큰 '덩' 뒤 반박에 두 번 따라붙는 가벼운 두 줄 고리.
// 반경 o.r = 실제 기덕 판정 반경(3.6u × 도량·단계, 크기 사다리). '덩' 판(evo_hapjangdan_deong)과 같은 금·한지·적이지만
// 줄·마디 없이 쌍선(기·덕 두 번 침) + 장단 부호 '기덕'(짧은·긴 세로획 한 쌍)이 앞머리에 박혀 함께 퍼진다 → 덩-기-덕 박이 눈에 갈린다.
// 0f: 판정 원 금 1px 실선(먹 테) + 가운데 작은 흰 고리 → 1~6f: 쌍선(바깥 흰·금 2px, 3px 뒤 한지 1px)과 부호가 퍼짐
// → 7f: 닿아서 흰·금 번쩍 → 8~9f 금 점선으로 꺼짐.
import { clamp, TAU, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, circ, solid, thick, dash } from "./evo_hapjangdan_lib.js";

const FPS = 20, N = 10, EXP = 0.35, HIT = 7;

export const meta = {
  name: "Hapjangdan gideok (evo, M7)",
  desc: "Evolved janggu off-beat: a light twin sound ring (white-gold stroke plus a hanji echo) studded with paired short/long 'gi-deok' rhythm ticks sweeps to the true hit radius after a thin gold range flash, flashes on arrival and fades to a dashed gold edge.",
  tags: ["nk2", "weapon_white", "evolution", "sound", "pulse", "one-shot"], size: [276, 276], origin: [138, 138],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 130, seed: 13 },
};

const PAD = 6;
export function frame(o) {
  const R = Math.round(o.r) + PAD;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

// 기덕 부호: 반지름 방향 짧은 획(기) + 긴 획(덕), 둘레 방향으로 2px 떨어져 나란히. 먹 그림자 1px 아래.
function gideokMark(p, a, r, longL, col) {
  const ca = Math.cos(a), sa = Math.sin(a);
  const tx = -sa, ty = ca;                         // 둘레 방향
  const strokes = [[-1.5, Math.max(1, longL - 2)], [1.5, longL]];
  for (const pass of [0, 1]) {
    for (const [off, L] of strokes) {
      const x0 = ca * (r - L) + tx * off, y0 = sa * (r - L) + ty * off;
      const x1 = ca * r + tx * off, y1 = sa * r + ty * off;
      if (pass === 0) p.line(x0, y0 + 1, x1, y1 + 1, C.OUT);
      else p.line(x0, y0, x1, y1, col);
    }
  }
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const R = Math.round(o.r);
  const f = Math.floor(t * FPS + 1e-6);
  const u = clamp(t / EXP);
  const arrived = f >= HIT;
  const r0 = Math.min(R * 0.2, 28);
  let rf = arrived ? R + (f === HIT ? 1 : 0) : Math.round(lerp(r0, R, 1 - Math.pow(1 - u, 1.2)));

  // 판정 원 예고(덩보다 가볍게): 0f 금 1px 실선 + 먹 테 → 1f 금 긴 점선 → 2f 금 짧은 점선
  if (f === 0) {
    circ(p, R, solid(C.G));
    circ(p, R + 1, solid(C.OUT));
    circ(p, R - 1, solid(C.OUT));
  } else if (f === 1) {
    const d = dash(R, 8, 5);
    circ(p, R, (a) => (d(a) ? C.G : 0));
  } else if (f === 2) {
    const d = dash(R, 3, 8, 4);
    circ(p, R, (a) => (d(a) ? C.G : 0));
  }

  const nM = Math.max(10, Math.round((TAU * R) / 26));
  const rot = TAU / nM / 2;                        // 덩 판의 부호와 반 칸 엇갈림
  if (!arrived) {
    // 쌍선: 바깥 2px(흰 겉·금 속) + 먹 테, 3px 안쪽 한지 1px(덕의 메아리)
    thick(p, rf, 2, (v) => (v > 0.5 ? C.W : C.G));
    circ(p, rf + 1, solid(C.OUT));
    if (rf - 8 > 6) circ(p, rf - 8, solid(f <= 1 ? C.W : C.HL));
    if (f >= 2) {
      const L = f <= 3 ? 4 : 5;
      for (let i = 0; i < nM; i++) gideokMark(p, rot + (i / nM) * TAU, rf - 2, L, f <= 3 ? C.W : C.G);
    }
  } else if (f === HIT) {
    thick(p, rf, 3, (v) => (v > 0.66 ? C.W : v > 0.33 ? C.G : C.W));
    circ(p, rf + 1, solid(C.OUT));
    circ(p, rf - 3, solid(C.OUT));
    for (let i = 0; i < nM; i++) gideokMark(p, rot + (i / nM) * TAU, rf - 3, 5, C.G);
  } else if (f === HIT + 1) {
    const d = dash(R, 9, 4, 2);
    circ(p, R, (a) => (d(a) ? C.HL : 0));
    circ(p, R + 1, (a) => (d(a) ? C.OUT : 0));
    for (let i = 0; i < nM; i++) gideokMark(p, rot + (i / nM) * TAU, R - 2, 3, C.G);
  } else {
    const d = dash(R, 4, 7, 5);
    circ(p, R, (a) => (d(a) ? C.G : 0));
  }
}
