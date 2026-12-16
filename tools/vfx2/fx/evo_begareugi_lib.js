// 베가르기(evo_begareugi, M7) 공용: 길베 천(gilbe_common.js 의 칸 이어 깔기·16 방향 정수 걸음·s/v 화소 좌표)을 그대로 쓰고,
// 진화다운 세 겹을 더한다 — ① 금실 단(가장자리 금 테 + 금 바늘땀 띠) ② 천 한가운데를 가르는 '베 가름' 틈(속에서 금빛·흰빛이
// 흘러나오고 틈 가장자리는 올이 풀려 들쭉날쭉) ③ 틈을 건너지르다 끊긴 올. 길베(흰 한지 천 + 갈색 땀)와 실루엣은 같고 금·흰 심이 더해진다.
// 칸 주기(|S|)와 루프 주기(TLOOP)는 길베와 같다 — 무늬가 칸 경계에서 이어지고 코드가 같은 시계로 칸을 이어 그린다.
import { hex } from "../../vendor/pixelfx/src/core/index.js";
import { stepOf, squareFrame, eachPx, edgeWob, frac, SEG, FPS, NLOOP, TLOOP } from "./gilbe_common.js";

export { stepOf, squareFrame, eachPx, edgeWob, frac, SEG, FPS, NLOOP, TLOOP };

// 6색: 순백 bk · 한지 밝은 면 · 주름 그늘 · 금 · 짙은 금 · 바닥 그림자
export const C = {
  W: hex("#f2ece0"),   // 볕 받은 주름 마루 · 틈 속 흰 심 · 첫 프레임
  H: hex("#e9dcc0"),   // 천 바탕(한지 밝은 면)
  S: hex("#b29d76"),   // 주름 골 · 그늘 쪽 단
  Y: hex("#e8b931"),   // 금 테 · 틈 속 금빛
  A: hex("#a97c1b"),   // 금 바늘땀 · 틈 가장자리(풀린 올) · 마구리
  K: hex("#5a4a37"),   // 바닥 그림자
};

const TAU = Math.PI * 2;

/** 틈 반폭(가로 화소): 칸 주기로 들쭉날쭉 — 칸을 16 마디로 나눈 고정 표(사인보다 덜 규칙적인 찢긴 결). 이웃 칸과 이어진다. */
const JAG = [0, 0, 1, 1, 2, 2, 2, 1, 1, 0, 0, 1, 1, 2, 1, 1];
const FRAY = [0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0];   // 틈 안으로 삐져나온 올(1 = + 쪽, 2 = − 쪽)
export function tearHalf(g, s, w, open = 1, side = 1) {
  const q = Math.floor(((s / g.L) % 1 + 1) % 1 * 16);
  const j = side > 0 ? JAG[q] : JAG[(q + 6) % 16];
  return Math.max(0, tearBase(w, open) + j * open);
}
/** 들쭉 없는 틈 반폭 — 곧은 입술 줄·주름 시작 자리의 기준. */
export function tearBase(w, open = 1) {
  return (w >= 60 ? 3 : 2) * open;
}
export function frayAt(g, s) {
  return FRAY[Math.floor(((s / g.L) % 1 + 1) % 1 * 16)];
}

/**
 * 베가르기 천 한 화소. s(진행) v(가로) w(판정 폭 px) t(0..TLOOP).
 * opts: still(가장자리 물결 없음) · lift(그림자 화소 수) · hot(떨어지는 순간: 순백 + 금 테) · flat(주름 없음) · open(틈 열림 0..1)
 */
export function evoClothPx(g, s, v, w, t, opts = {}) {
  const side = v >= 0 ? 1 : -1;
  const wob = opts.still ? 0 : edgeWob(g, s, t, side);
  const half = w / 2 + wob * g.m * 0.999;
  const e = (half - Math.abs(v)) / g.m;                  // 가장자리에서 안쪽으로 몇 화소
  const lit = side > 0 ? g.plusLit : !g.plusLit;
  const shadowSide = side > 0 ? g.plusShadow : g.minusShadow;
  if (e < 0) {
    if (e >= -(opts.lift || 1) && shadowSide) return C.K;
    return;
  }
  const a = Math.abs(v) / g.m;                           // 가운데 줄에서 몇 화소
  const open = opts.open ?? 1;
  // ── 금실 단: 바깥 금 테 1 · 흰(볕)/한지 1 · 금 바늘땀 띠 1(반 칸 4 마디) · 짙은 금 안 테 1
  if (opts.hot) {
    if (e < 1) return C.Y;
    if (open > 0 && a < 1) return C.Y;                   // 가를 자리 예고(금 한 줄)
    return C.W;
  }
  if (e < 1) return lit ? C.Y : C.A;
  if (e < 2) return lit ? C.W : C.H;
  if (e < 3) return frac(4 * s / g.L + (side > 0 ? 0 : 0.5)) < 0.5 ? C.Y : C.A;
  if (e < 4) return C.S;
  // ── 가운데 틈(베 가름): 속 = 금빛(흰 심 2px 이 마디로 흐름) · 가장자리 = 풀린 올(짙은 금) · 그 바깥 = 들린 천 입술(볕 흰) · 입술 밑 그늘
  const th = tearHalf(g, s, w, open, side);
  if (open > 0) {
    const ph = (s / g.L - t / TLOOP) * TAU;
    if (a < th) {
      const fr = frayAt(g, s);
      if (fr && (fr === 1) === (side > 0) && a >= th - 1.5) return C.H;   // 삐져나온 올
      // 흰 심 2px 은 끊기지 않고, 빛 마디(칸에 둘)가 심을 4px 로 부풀리며 머리 쪽으로 흐른다.
      if (a < 1) return C.W;
      if (a < 2 && Math.sin(ph * 2) > 0.7) return C.W;
      return C.Y;
    }
    if (a < th + 1) return C.A;                          // 풀린 올 가장자리(짙은 금, 찢긴 결 그대로)
    const tb = tearBase(w, open);
    if (a >= tb + 3 && a < tb + 4) return lit ? C.W : C.H;   // 들린 천 입술(곧은 볕 줄 — 들쭉 최대 2 + 올 1 바깥)
  } else if (a < 1) {
    return C.S;                                          // 아직 안 갈라진 접힌 가운데 줄
  }
  if (opts.flat) return C.H;
  // ── 당김 주름(갈라지는 천이 양옆으로 당겨져 생기는 빗살 결): 틈 입술에서 단 쪽으로 비스듬히 — 칸마다 하나씩 '>' 갈매기 모양이
  // 천 머리(진행 방향)를 가리키고, 0.8초에 한 칸씩 머리 쪽으로 흐른다. 골 1px 그늘 + 볕 쪽 1px 순백 마루.
  const inner = (half / g.m) - 4;                        // 단 안쪽 반폭(화소)
  const lip = tearBase(w, open) + 4;
  if (a >= lip && a < inner) {
    const x = (a - lip) / Math.max(1, inner - lip);       // 0(입술) → 1(단)
    const u = s + CHEV * (a - lip) * g.m;                 // 갈매기: 바깥일수록 뒤로
    const fu = frac(u / g.L - t / TLOOP) * g.L;           // 칸 안 자리(px)
    if (x < 0.92 && fu < 1) return C.S;
    if (x < 0.8 && fu >= 1 && fu < 2) return C.W;
    // 단 옆 긴 결(길베와 같은 결 한 줄): 단 안쪽 2px 자리, 칸 주기로 ±1px 물결
    const ph = (s / g.L - t / TLOOP) * TAU;
    const c = inner - 2 + Math.round(0.8 * Math.sin(ph + (side > 0 ? 0 : 1.9)));
    if (Math.floor(a) === Math.floor(c)) return C.S;
  }
  return C.H;
}

const CHEV = 1;     // 갈매기 기울기(가로 1px 당 뒤로 1px — 축 방향에서 깨끗한 45° 계단)
