// 노잣돈(진화, M7) 공용: 지전(jijeon_common.js)의 격자·외곽선·픽셀 퍼펙트를 그대로 가져다 쓰고, 진화 전용 색과 그림만 여기에 둔다.
// 6색: hk 외곽(엽전 구멍도 hk = 진짜 뚫린 구멍) + hw 네 단(YM·Y·YL·YH) + 예약 백 bk(#f2ece0, 흰 무구 해원 빛 = 진화의 뜨거운 심).
// 지전과 같은 노란 종이돈 실루엣 + 가운데 큰 놋 엽전 하나 + 흰 빛 가장자리 + 엽전 꿰미(끈에 꿴 작은 엽전) 꼬리 = '더 큰 지전'.
import { hex } from "../../vendor/pixelfx/src/core/index.js";
export { grid, outline, despeckle, blit, unrotate, perfect } from "./jijeon_common.js";

export const C = {
  OUT: hex("#1a1a1a"),   // hk 외곽 · 엽전 네모 구멍
  YM: hex("#a97c1b"),    // hw1 엽전 테 · 뒷면 그늘
  Y: hex("#e8b931"),     // hw2 엽전 몸 · 뒷면 종이
  YL: hex("#f5d66b"),    // hw3 앞면 종이
  YH: hex("#fff1b8"),    // hw4 빛 받는 면 · 꼬리 머리
  W: hex("#f2ece0"),     // bk 해원 흰 빛(가장자리 번쩍 · 뜨거운 첫 프레임 심)
};

/**
 * 노잣돈 한 장: 지전 bill 과 같은 직사각 종이 + 뒤끝 오린 술, 그러나 엽전은 가운데 큰 놋 엽전 하나(둥근 테 YM + 몸 Y + 네모 구멍 hk).
 * cx, cy 중심 · ax 긴 축 각도 · hl/hw 반길이·반폭 · s 뒤집힘(cos) · bend 양 끝 휨 · glint 0..1 흰 반짝 띠(-1 없음) · fringe 술 길이 · coinR 엽전 반지름(0 = 없음).
 */
export function evoBill(g, cx, cy, ax, hl, hw, s, bend, glint = -1, fringe = 2, coinR = 0) {
  const ca = Math.cos(ax), sa = Math.sin(ax);
  const back = s < 0, sv = Math.sign(s || 1) * Math.max(Math.abs(s), 0.24);
  const ext = hl + hw + Math.abs(bend) + 2;
  const cu = fringe * 0.5;
  for (let iy = Math.floor(cy - ext); iy <= Math.ceil(cy + ext); iy++) {
    for (let ix = Math.floor(cx - ext); ix <= Math.ceil(cx + ext); ix++) {
      const dx = ix + 0.5 - cx, dy = iy + 0.5 - cy;
      const u = dx * ca + dy * sa, w = -dx * sa + dy * ca;
      if (Math.abs(u) > hl) continue;
      const un = u / hl, v = (w - bend * un * un) / sv;
      if (Math.abs(v) > hw) continue;
      if (u < -hl + fringe && Math.abs(sv) > 0.5 && Math.floor((v + hw) / (1.0 * Math.abs(sv) + 0.6)) % 2 === 1) continue;
      const vn = v / hw;
      let col = back ? C.Y : C.YL;
      if (vn < -0.55) col = back ? C.YL : C.W;          // 앞면 위 가장자리 = 흰 빛(진화)
      else if (vn > 0.55) col = back ? C.YM : C.Y;
      if (coinR > 0 && Math.abs(sv) > 0.38) {
        const du = u - cu, d = Math.hypot(du, v);
        if (d < coinR + 0.45) {
          if (d > coinR - 0.95) col = C.YM;                                         // 둥근 테
          else if (back) col = C.YL;                                                // 뒷면: 종이(Y)보다 밝은 엽전
          else col = du + v < -coinR * 0.3 ? C.YH : C.Y;                            // 앞면 놋 몸(왼위 빛)
        }
      }
      if (coinR > 0 && Math.abs(sv) <= 0.38 && vn < -0.3 && un > -0.1) col = C.W;              // 옆으로 선 순간: 앞 절반 윗날 흰 빛
      if (glint >= 0 && !back && Math.abs(un - (glint * 2 - 1)) < 0.11 && vn < 0.3 && col !== C.YM) col = C.W;
      g.set(ix, iy, col);
    }
  }
  // 네모 구멍: 화면 격자에 곧게(회전된 2px 사각형은 화살촉처럼 뭉개진다) — 엽전 가운데 2×2(크면 3×3)
  if (coinR > 0 && Math.abs(sv) > 0.5) {
    const w0 = bend * (cu / hl) ** 2;
    const hx = cx + ca * cu - sa * w0, hy = cy + sa * cu + ca * w0;
    const n = coinR >= 4.6 ? 3 : 2, x0 = Math.round(hx - n / 2), y0 = Math.round(hy - n / 2);
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) if (g.get(x0 + x, y0 + y)) g.set(x0 + x, y0 + y, C.OUT);
  }
}

/** 꿰미에 꿴 작은 엽전(외곽선 없이 끈 위에): spin 0 = 정면 3×3(구멍 hk), 1 = 비스듬 2×3, 2 = 옆 1×3. */
export function tinyCoin(g, ix, iy, spin = 0, hot = false) {
  ix = Math.floor(ix); iy = Math.floor(iy);
  const hi = hot ? C.W : C.YH;
  if (spin === 2) { g.set(ix, iy - 1, hi); g.set(ix, iy, C.YL); g.set(ix, iy + 1, C.YM); return; }
  if (spin === 1) {
    g.set(ix, iy - 1, hi); g.set(ix + 1, iy - 1, C.YL);
    g.set(ix, iy, C.YL); g.set(ix + 1, iy, C.Y);
    g.set(ix, iy + 1, C.Y); g.set(ix + 1, iy + 1, C.YM);
    return;
  }
  const P = [[0, hi, 0], [C.YL, C.OUT, C.Y], [0, C.YM, 0]];
  for (let y = 0; y < 3; y++) for (let x = 0; x < 3; x++) if (P[y][x]) g.set(ix - 1 + x, iy - 1 + y, P[y][x]);
  g.set(ix - 1, iy - 1, C.YL); g.set(ix + 1, iy - 1, C.Y); g.set(ix - 1, iy + 1, C.Y); g.set(ix + 1, iy + 1, C.YM);
}

/** 큰 엽전(맞음·연쇄 끝): 둥근 몸 + 네모 구멍 hk. cs = 옆으로 돈 정도(cos). hot = 흰 번쩍 프레임. */
export function coin(g, cx, cy, rad, cs, hot, hole = -1) {
  const rx = Math.max(0.6, rad * Math.abs(cs)), hs = hole >= 0 ? hole : Math.max(0.9, rad * 0.22);
  for (let iy = Math.floor(cy - rad - 1); iy <= cy + rad + 1; iy++) for (let ix = Math.floor(cx - rad - 1); ix <= cx + rad + 1; ix++) {
    const x = ix + 0.5 - cx, y = iy + 0.5 - cy;
    const e = (x / rx) ** 2 + (y / rad) ** 2;
    if (e > 1) continue;
    let c = hot ? C.W : C.YL;
    if (x / rx + y / rad > 0.75) c = hot ? C.YH : C.Y;
    else if (x / rx + y / rad < -0.8 && !hot) c = C.YH;
    if (Math.abs(cs) > 0.45 && Math.abs(x) < hs * Math.abs(cs) + 0.2 && Math.abs(y) < hs + 0.2) c = C.OUT;
    else if (Math.abs(cs) > 0.6 && e > 0.5 && e < 0.82 && !hot) c = c === C.YH ? C.YL : C.YM;
    g.set(ix, iy, c);
  }
}

/** 흰 별 반짝(플러스): arm 1~3. 가운데 W, 팔 YH→YL. under = 이미 칠한 칸은 두기. */
export function twinkle(g, ix, iy, arm, under = true) {
  ix = Math.floor(ix); iy = Math.floor(iy);
  const put = under ? (x, y, c) => g.under(x, y, c) : (x, y, c) => g.set(x, y, c);
  put(ix, iy, C.W);
  for (let i = 1; i <= arm; i++) {
    const c = i === 1 ? C.YH : C.YL;
    put(ix + i, iy, c); put(ix - i, iy, c); put(ix, iy + i, c); put(ix, iy - i, c);
  }
}
