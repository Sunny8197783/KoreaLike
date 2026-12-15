// 지전(M7) 공용: 6색(전부 오방 황 + 먹 외곽) · 화면 격자 버퍼(1배 픽셀, 회전 그리기 없음) · 바깥 외곽선 · 종이돈 한 장 래스터.
// 방향 시트는 painter 회전(셀 최근접 = 스프라이트 회전과 같은 뭉개짐)을 쓰지 않는다: draw 첫 줄에서 회전을 0 으로 되돌리고
// 이 파일의 격자에 방향을 직접 계산해 픽셀마다 칠한다.
import { hex } from "../../vendor/pixelfx/src/core/index.js";

export const C = {
  OUT: hex("#1a1a1a"),   // hk 외곽(회색 잡귀 위에서 테를 지킨다)
  YD: hex("#6a4a12"),    // hw0 엽전 구멍·뒷면 그늘
  YM: hex("#a97c1b"),    // hw1 엽전 테·뒷면
  Y: hex("#e8b931"),     // hw2 종이 몸
  YL: hex("#f5d66b"),    // hw3 빛 받는 가장자리
  YH: hex("#fff1b8"),    // hw4 반짝임·뜨거운 첫 프레임
};

/** 원점 중심 정사각 격자(반지름 R px). 칸 (ix, iy) 는 -R..R-1, 픽셀 중심 = (ix + 0.5, iy + 0.5). 값 0 = 빈칸. */
export function grid(R) {
  const S = R * 2;
  return {
    R, S, c: new Int32Array(S * S),
    get(ix, iy) { ix += R; iy += R; return ix < 0 || iy < 0 || ix >= S || iy >= S ? 0 : this.c[iy * S + ix]; },
    set(ix, iy, col) { ix = Math.floor(ix) + R; iy = Math.floor(iy) + R; if (ix >= 0 && iy >= 0 && ix < S && iy < S && col) this.c[iy * S + ix] = col; },
    /** 비어 있을 때만 칠한다(뒤에 그리는 것이 앞 그림을 덮지 않게). */
    under(ix, iy, col) { if (!this.get(Math.floor(ix), Math.floor(iy))) this.set(ix, iy, col); },
  };
}

/** 바깥(테두리에서 이어진 빈칸) 중 칠한 칸과 4-이웃인 칸을 col 로. 엽전 구멍 같은 안쪽 빈칸은 건드리지 않는다. */
export function outline(g, col) {
  const { S, c } = g, outside = new Uint8Array(S * S), st = [];
  for (let i = 0; i < S; i++) for (const k of [i, (S - 1) * S + i, i * S, i * S + S - 1]) if (!c[k] && !outside[k]) { outside[k] = 1; st.push(k); }
  while (st.length) {
    const k = st.pop(), x = k % S, y = (k / S) | 0;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const nx = x + dx, ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= S || ny >= S) continue;
      const n = ny * S + nx;
      if (!c[n] && !outside[n]) { outside[n] = 1; st.push(n); }
    }
  }
  const add = [];
  for (let k = 0; k < S * S; k++) {
    if (!outside[k]) continue;
    const x = k % S, y = (k / S) | 0;
    if ((x > 0 && c[k - 1]) || (x < S - 1 && c[k + 1]) || (y > 0 && c[k - S]) || (y < S - 1 && c[k + S])) add.push(k);
  }
  for (const k of add) c[k] = col;
}

/** 4-이웃이 하나도 없는 외톨이 칸을 지운다(keep 색은 남긴다: 일부러 찍은 반짝임). */
export function despeckle(g, keep = []) {
  const { S, c } = g, kill = [];
  for (let k = 0; k < S * S; k++) {
    if (!c[k] || keep.includes(c[k])) continue;
    const x = k % S, y = (k / S) | 0;
    if (!((x > 0 && c[k - 1]) || (x < S - 1 && c[k + 1]) || (y > 0 && c[k - S]) || (y < S - 1 && c[k + S]))) kill.push(k);
  }
  for (const k of kill) c[k] = 0;
}

export function blit(p, g) {
  const { R, S, c } = g;
  for (let k = 0; k < S * S; k++) if (c[k]) p.px((k % S) - R, ((k / S) | 0) - R, c[k]);
}

/** painter 회전·반전을 끈다(방향은 격자에서 직접). */
export function unrotate(p) { p.place(p.tx, p.ty, false, 0); }

/**
 * 종이돈 한 장(지전): 노란 한지 직사각형 + 엽전(둥근 테 + 네모 구멍) n 개 + 뒤끝 오린 술(톱니).
 * cx, cy 중심 · ax 긴 축 각도 · hl/hw 반길이·반폭(평평할 때) · s = 뒤집힘(cos, 음수 = 뒷면) · bend = 양 끝 휨(px) · glint 0..1 반짝 띠 위치(없으면 -1).
 * fringe = 뒤끝(-u) 술 길이(px).
 */
export function bill(g, cx, cy, ax, hl, hw, s, bend, glint = -1, fringe = 2, coins = 2) {
  const ca = Math.cos(ax), sa = Math.sin(ax);
  const back = s < 0, sv = Math.sign(s || 1) * Math.max(Math.abs(s), 0.24);
  const ext = hl + hw + Math.abs(bend) + 2;
  const rc = Math.min(hw * 0.64, hl / (coins + 0.2)), hs = Math.max(0.75, rc * 0.36);
  const step = (2 * hl - fringe) / coins;
  for (let iy = Math.floor(cy - ext); iy <= Math.ceil(cy + ext); iy++) {
    for (let ix = Math.floor(cx - ext); ix <= Math.ceil(cx + ext); ix++) {
      const dx = ix + 0.5 - cx, dy = iy + 0.5 - cy;
      const u = dx * ca + dy * sa, w = -dx * sa + dy * ca;
      if (Math.abs(u) > hl) continue;
      const un = u / hl, v = (w - bend * un * un) / sv;
      if (Math.abs(v) > hw) continue;
      // 뒤끝 술: 폭 방향 2px 마다 한 칸 비움(지전 끝을 오린 모양)
      if (u < -hl + fringe && Math.abs(sv) > 0.5 && Math.floor((v + hw) / (1.0 * Math.abs(sv) + 0.6)) % 2 === 1) continue;
      const vn = v / hw;
      // 앞면 = 밝은 황(YL) 몸 · 위 가장자리 황백 · 아래 가장자리 황 / 뒷면 = 황 몸 · 아래 그늘 황갈 — 뒤집혀도 노란 종이로 읽힌다
      let col = back ? C.Y : C.YL;
      if (vn < -0.52) col = back ? C.YL : C.YH;
      else if (vn > 0.55) col = back ? C.YM : C.Y;
      // 엽전: 술 앞쪽 구간에 고르게
      if (Math.abs(sv) > 0.42) {
        for (let k = 0; k < coins; k++) {
          const cu = -hl + fringe + step * (k + 0.5), du = u - cu, dv = v;
          const d = Math.hypot(du, dv);
          if (Math.abs(du) < hs && Math.abs(dv) < hs) col = C.YD;          // 네모 구멍
          else if (!back && Math.abs(d - rc) < 0.55) col = C.YM;            // 둥근 테(인쇄, 앞면만)
        }
      }
      if (glint >= 0 && !back && Math.abs(un - (glint * 2 - 1)) < 0.1 && vn < 0.2 && col !== C.YD) col = C.YH;
      g.set(ix, iy, col);
    }
  }
}

/** 정수 칸 목록 → 픽셀 퍼펙트(같은 칸 중복·L자 모서리 제거). */
export function perfect(pts) {
  const a = [];
  for (const q of pts) { const l = a[a.length - 1]; if (!l || l[0] !== q[0] || l[1] !== q[1]) a.push(q); }
  const out = [];
  for (let i = 0; i < a.length; i++) {
    const pr = out[out.length - 1], nx = a[i + 1], c = a[i];
    if (pr && nx && Math.abs(pr[0] - nx[0]) === 1 && Math.abs(pr[1] - nx[1]) === 1 &&
      (pr[0] === c[0] || pr[1] === c[1]) && (nx[0] === c[0] || nx[1] === c[1])) continue;
    out.push(c);
  }
  return out;
}
