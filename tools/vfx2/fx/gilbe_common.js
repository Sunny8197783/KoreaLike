// 길베(M7) 공용: 긴 흰 무명천을 '칸(panel)' 단위로 이어 깐다.
// 왜 칸인가: 천 길이(판정)는 101~403px 이고 폭은 29~70px 이라 길이×폭×16방향 통짜 시트는 텍스처가 수십 MB 가 된다.
// 대신 방향마다 '정수 걸음' S = (round(16cos), round(16sin)) 하나 길이의 칸을 그리고, 코드가 c + k·S 에 k = 0..n-1 로 이어 붙인다.
// S 가 정수라서 칸 경계가 화소 단위로 정확히 맞물린다(이음매·틈 없음): 칸 = 화소 중심의 진행 좌표 s 가 [0, |S|) 인 화소.
// 무늬(접힘 주름·물결)는 s 에 대해 주기 |S| 이므로 이웃 칸과 이어진다. 폭 사다리(o.w = 판정 폭 px)는 칸 시트마다 따로 그린다.
//
// 좌표: 화가의 회전을 쓰지 않는다(p.place(..., 0)) — 화면 화소 중심에서 s(진행)·v(가로, +v = 진행 방향의 오른쪽)를 직접 계산한다.
// 1px 선은 '부축 걸음' 단위(m = max(|ux|,|uy|))로 재서 어느 방향이든 깨끗한 한 줄이 된다.
import { hex } from "../../vendor/pixelfx/src/core/index.js";

export const SEG = 16;                      // 칸 길이 기준(px). 실제 칸 길이 |S| 는 방향마다 15.56~16.16
export const FPS = 10, NLOOP = 8, TLOOP = NLOOP / FPS;   // 살랑임 한 바퀴 0.8초

// 6색(모두 따뜻한 무명·한지 — 잡귀 회색과 색온도로 갈린다): 순백 bk · 한지 4단 · 그늘
export const C = {
  W: hex("#f2ece0"),   // 볕 받은 주름 마루 · 가장자리 · 첫 프레임
  H: hex("#e9dcc0"),   // 밝은 면
  M: hex("#d2c19c"),   // 천 바탕
  S: hex("#b29d76"),   // 주름 그늘
  D: hex("#857154"),   // 접힌 골 · 바늘땀
  K: hex("#5a4a37"),   // 바닥에 지는 그림자
};

export function stepOf(angle) {
  const sx = Math.round(SEG * Math.cos(angle)) + 0, sy = Math.round(SEG * Math.sin(angle)) + 0;
  const L = Math.hypot(sx, sy), ux = sx / L, uy = sy / L;
  const m = Math.max(Math.abs(ux), Math.abs(uy));
  // 가로 법선 n = (-uy, ux) 가 빛(왼쪽 위)·그림자(오른쪽 아래) 어느 쪽인가
  const nLit = -uy * -0.6 + ux * -0.8;      // +v 쪽이 빛을 향하면 > 0
  return { sx, sy, L, ux, uy, m, plusLit: nLit > 0, plusShadow: -uy * 0.6 + ux * 0.8 > 0.25, minusShadow: uy * 0.6 - ux * 0.8 > 0.25 };
}

/** 정사각 캔버스(원점 가운데): 반경 R 안의 모든 것이 들어가게. */
export function squareFrame(R) {
  const H = Math.ceil(R) + 2;
  return { size: [H * 2, H * 2], origin: [H, H] };
}

/** 화가 회전 해제 + 화소 순회. fn(s, v, x, y) → 색 또는 undefined. 박스는 화면 정렬 [-R, R]². */
export function eachPx(p, g, R, fn) {
  p.place(p.tx, p.ty, false, 0);
  p.shade(-R, -R, R, R, (x, y) => fn(x * g.ux + y * g.uy, -x * g.uy + y * g.ux, x, y));
}

const frac = (x) => x - Math.floor(x);
export { frac };

/** 가장자리 물결: 진행 s·시각 t 에 따른 가장자리 들고남(−1·0·+1 화소). side ±1. 주기 |S|(칸), TLOOP. */
export function edgeWob(g, s, t, side) {
  const ph = (s / g.L) * Math.PI * 2 - (t / TLOOP) * Math.PI * 2 + (side > 0 ? 0 : 2.1);
  const v = Math.sin(ph);
  return v > 0.62 ? 1 : v < -0.62 ? -1 : 0;
}

/**
 * 천 바탕 한 화소. s(진행) v(가로) — 판정 폭 w, 시각 t(0..TLOOP), opts.flat(펴지는 중: 주름 없음), opts.hot(순백).
 * 반환: 색 | undefined(천 밖). 그림자 화소도 여기서(가장자리 밖 1px, 아래쪽).
 */
export function clothPx(g, s, v, w, t, opts = {}) {
  const side = v >= 0 ? 1 : -1;
  const wob = opts.still ? 0 : edgeWob(g, s, t, side);
  const half = w / 2 + wob * g.m * 0.999;
  const e = (half - Math.abs(v)) / g.m;                 // 가장자리에서 안쪽으로 몇 화소
  const lit = side > 0 ? g.plusLit : !g.plusLit;
  const shadowSide = side > 0 ? g.plusShadow : g.minusShadow;
  if (e < 0) {
    if (e >= -(opts.lift || 1) && shadowSide) return C.K;   // 바닥 그림자(천이 살짝 떠 있다)
    return;
  }
  if (opts.hot) return e < 1 ? C.H : C.W;
  // 단(hem): 바깥 테 · 접어 박은 띠 · 바늘땀
  if (e < 1) return lit ? C.W : C.M;
  if (opts.flat) {
    if (e < 2) return lit ? C.H : C.M;
    if (e < 3) return frac(4 * s / g.L) < 0.5 ? C.S : C.H;
    return C.H;
  }
  if (e < 2) return lit ? C.H : C.M;
  if (e < 3) return frac(4 * s / g.L) < 0.5 ? C.S : (lit ? C.H : C.M);   // 바늘땀(반 칸 4 마디)
  // 길이 방향 주름: 긴 천이 끌려가며 생기는 결이 길이로 흐른다(칸마다 같은 주기 → 이어 붙여도 끊기지 않는 긴 줄).
  // 줄마다 1px 그늘 + 빛 쪽 1px 순백 마루, 칸 주기로 ±1px 물결치며(살랑임) 시간에 따라 바깥으로 흐른다.
  // 셋째 줄은 칸의 60% 만 보이는 짧은 주름 — 규칙적인 줄무늬를 깬다.
  const hw = Math.max(1, w / 2);
  const kv = v / g.m;                                    // 가로 화소 좌표(부축 걸음)
  const ph = (s / g.L - t / TLOOP) * Math.PI * 2;
  const hl = g.plusLit ? -1 : 1;                         // 마루(순백)는 골의 빛 쪽 이웃
  for (let i = 0; i < WR.length; i++) {
    const [pos, amp, off, vis] = WR[i];
    if (vis < 1 && frac(s / g.L - t / TLOOP + off) > vis) continue;
    const c = Math.round((pos * hw) / g.m + amp * Math.sin(ph + off * 6.283));
    const k = Math.floor(kv);
    if (k === c) return i === 2 ? C.M : C.S;
    if (k === c + hl) return C.W;
    if (i < 2 && k === c - hl) return C.M;            // 골의 그늘 쪽 비탈(한 톤)
  }
  return C.H;
}

// 주름 줄: [가로 자리(반폭 비), 물결 폭(px), 위상, 보이는 비율]
const WR = [[-0.34, 0.75, 0.0, 1], [0.3, 0.75, 0.45, 1], [0.66, 0.6, 0.2, 0.6]];
