// 합장단(진화) 공용 붓: 장구 '덩'(janggu_deong.js) 의 1px 원·점선·부전 마디를 옮겨 와 금 테·장단 부호(덩 ⦶)를 더했다.
// 원본(janggu_deong.js)은 손대지 않는다 — 이 파일만 evo_hapjangdan_*.js 가 쓴다.
// 6색: 외곽 #1a1a1a · 적 #8c1f22 #c8322d · 황 #e8b931 · 한지 #e9dcc0 · 백 #f2ece0(흰 무구 allow_white).
import { hex } from "../../vendor/pixelfx/src/core/index.js";

export const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"),
  G: hex("#e8b931"), HL: hex("#e9dcc0"), W: hex("#f2ece0"),
};

// 1px 원(중점 원 알고리즘). cfn(angle) → 색 또는 0
export function circ(p, r, cfn) {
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
export const solid = (c) => () => c;
// 굵은 고리(중심 = 픽셀 칸 0 의 가운데)
export const thick = (p, r, w, c) => p.ring(0.5, 0.5, r + 0.5, w, c);
// 호 길이 기준 점선: len 켜짐 · gap 꺼짐
export const dash = (r, len, gap, ph = 0) => (ang) => {
  const s = ((((ang + Math.PI) * r + ph) % (len + gap)) + (len + gap)) % (len + gap);
  return s < len;
};

// 부전(줄 마디): 마름모 — 먹 외곽, 적 몸, 오른아래 적 그늘, 위 꼭지 흰·금 반짝
export function knot(p, x, y, k, hot, cool, gold) {
  x = Math.round(x); y = Math.round(y);
  if (k <= 0) {
    p.px(x, y, cool ? C.RD : C.R);
    return;
  }
  for (let dy = -k - 1; dy <= k + 1; dy++)
    for (let dx = -k - 1; dx <= k + 1; dx++) {
      const m = Math.abs(dx) + Math.abs(dy);
      if (m === k + 1) p.px(x + dx, y + dy, C.OUT);
      else if (m <= k) {
        let c = cool ? C.RD : dx + dy > 0 ? C.RD : C.R;
        if (gold && m === 0) c = C.G;                       // 진화: 마디 한가운데 금 못
        if (hot && dy === -k && dx === 0) c = C.W;
        p.px(x + dx, y + dy, c);
      }
    }
}

// 장단 부호 '덩'(⦶): 지름 7 원 + 가운데 세로 막대, 먹 그림자 1px 아래. 작게(sz 0)면 3px 금 점 + 막대 끝.
export function deongGlyph(p, x, y, sz, col, bar) {
  x = Math.round(x); y = Math.round(y);
  if (sz <= 0) {
    p.px(x, y + 1, C.OUT); p.px(x, y, col);
    return;
  }
  if (sz === 1) {
    // 5px 원(모서리 빠진 사각) + 막대
    const ring5 = [[-1, -2], [0, -2], [1, -2], [-2, -1], [2, -1], [-2, 0], [2, 0], [-2, 1], [2, 1], [-1, 2], [0, 2], [1, 2]];
    for (const [dx, dy] of ring5) p.px(x + dx, y + dy + 1, C.OUT);
    for (const [dx, dy] of ring5) p.px(x + dx, y + dy, col);
    for (let dy = -1; dy <= 1; dy++) p.px(x, y + dy, bar);
    return;
  }
  const ring7 = [[-1, -3], [0, -3], [1, -3], [-2, -2], [2, -2], [-3, -1], [3, -1], [-3, 0], [3, 0], [-3, 1], [3, 1], [-2, 2], [2, 2], [-1, 3], [0, 3], [1, 3]];
  for (const [dx, dy] of ring7) p.px(x + dx, y + dy + 1, C.OUT);
  for (const [dx, dy] of ring7) p.px(x + dx, y + dy, col);
  for (let dy = -2; dy <= 2; dy++) p.px(x, y + dy, bar);
}

// 4갈래 반짝(별): 가운데 백, 팔 금(길이 a), 끝 1px 먹 없음
export function glint(p, x, y, a, core = C.W, arm = C.G) {
  x = Math.round(x); y = Math.round(y);
  for (let i = 1; i <= a; i++) {
    const c = i === a ? arm : i === 1 ? core : arm;
    p.px(x + i, y, c); p.px(x - i, y, c); p.px(x, y + i, c); p.px(x, y - i, c);
  }
  p.px(x, y, core);
}
