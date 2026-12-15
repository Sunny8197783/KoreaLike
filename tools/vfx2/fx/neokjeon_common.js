// 넋전(M7) 공용: 6색 · 1배 격자(회전 그리기 없음) · 바깥 외곽선 · 오린 종이 인형(넋전) 한 장 래스터 · 종이 조각.
// 넋전 = 한지를 반으로 접어 오린 사람 꼴: 둥근 머리, 옆으로 벌린 팔과 늘어진 소매(배래), A자 치마, 아래 오린 술,
// 치마에 뚫린 마름모 구멍, 가슴의 붉은 고름(강조 jk 점). 왼쪽 반은 빛(백), 오른쪽 반은 그늘(백 어두움), 가운데 접힌 금.
// 6색: 먹 #1a1a1a · 한지 #857154 #b29d76 · 백 #d6cfc1 #f2ece0(allow_white) · 적 #c8322d.
import { hex } from "../../vendor/pixelfx/src/core/index.js";

export const C = {
  OUT: hex("#1a1a1a"),   // hk 외곽: 잡귀 무리 위에서 테를 지킨다
  DD: hex("#857154"),    // hj1 술 끝·종이 뒷면·구멍 언저리
  D: hex("#b29d76"),     // hj2 접힌 금·소매 밑·오른쪽 테
  S: hex("#d6cfc1"),     // bk0 그늘 반쪽
  W: hex("#f2ece0"),     // bk1 빛 반쪽·뜨거운 프레임
  R: hex("#c8322d"),     // jk2 고름(강조 점)
};

/** 원점 중심 정사각 격자(반지름 R px). 칸 (ix, iy) 는 -R..R-1. 값 0 = 빈칸. */
export function grid(R) {
  const S = R * 2;
  return {
    R, S, c: new Int32Array(S * S),
    get(ix, iy) { ix = Math.floor(ix) + R; iy = Math.floor(iy) + R; return ix < 0 || iy < 0 || ix >= S || iy >= S ? 0 : this.c[iy * S + ix]; },
    set(ix, iy, col) { ix = Math.floor(ix) + R; iy = Math.floor(iy) + R; if (ix >= 0 && iy >= 0 && ix < S && iy < S && col) this.c[iy * S + ix] = col; },
    clear(ix, iy) { ix = Math.floor(ix) + R; iy = Math.floor(iy) + R; if (ix >= 0 && iy >= 0 && ix < S && iy < S) this.c[iy * S + ix] = 0; },
    under(ix, iy, col) { if (!this.get(ix, iy)) this.set(ix, iy, col); },
  };
}

/** 바깥(테두리에서 이어진 빈칸) 중 칠한 칸과 4-이웃인 칸을 col 로. 안쪽 구멍(오린 마름모)은 건드리지 않는다. */
export function outline(g, col, skip = null) {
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
  const solid = (k) => c[k] && !(skip && skip(c[k]));
  const add = [];
  for (let k = 0; k < S * S; k++) {
    if (!outside[k]) continue;
    const x = k % S, y = (k / S) | 0;
    if ((x > 0 && solid(k - 1)) || (x < S - 1 && solid(k + 1)) || (y > 0 && solid(k - S)) || (y < S - 1 && solid(k + S))) add.push(k);
  }
  for (const k of add) c[k] = col;
}

/** 4-이웃 없는 외톨이 칸 지우기(keep 색은 남김). */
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

/** painter 회전·반전을 끈다(방향은 격자에서 직접 계산). */
export function unrotate(p) { p.place(p.tx, p.ty, false, 0); }

/** 판정 반경 r(px) → 인형 치수(정수 px). 인형 + 외곽선 ≈ 판정 지름. */
export function dims(r) {
  const hR = 0.22 * r + 0.2;                   // 머리 반지름
  const T = -r + 1;                            // 머리 꼭대기 줄
  const headH = Math.round(2 * hR) + 1;        // 머리 줄 수
  const yn = T + headH;                        // 목
  const ys = yn + 1;                           // 어깨(팔 띠 첫 줄)
  const th = r >= 13 ? 3 : 2;                  // 팔 띠 두께
  const tw = Math.max(2, Math.round(0.2 * r)); // 몸통(저고리) 반폭
  const armL = Math.round(0.86 * r);           // 팔 끝(소매 끝) x
  const yw = ys + Math.max(3, Math.round(0.3 * r)); // 허리(저고리 끝)
  const yb = r - 1;                            // 술 끝 줄
  const flen = Math.max(3, Math.round(0.28 * r));   // 술 길이
  const yk = yb - flen;                        // 치마 끝 → 술 시작
  const sw = Math.round(0.55 * r);             // 치마 아랫단 반폭
  const sleeve = Math.max(2, Math.round(0.27 * r)); // 소매 처짐 깊이
  return { hR, T, headH, yn, ys, th, tw, armL, yw, yk, sw, yb, sleeve, flen };
}

/**
 * 넋전 한 장을 g 에 칠한다(외곽선은 따로). 중심 (ox, oy) = 판정 중심.
 * o: { flap: 팔 끝 위아래(px, - = 위), sway: 술 끝 좌우(px), lean: 머리 좌우(px), tone: "paper"|"white"|"back",
 *      half: 0 전체 | -1 왼쪽 반만 | 1 오른쪽 반만, halfDx: 반쪽 벌림(px), holes: 구멍 뚫기, tie: 고름 }
 */
export function doll(g, ox, oy, r, o = {}) {
  const d = dims(r);
  const flap = o.flap || 0, sway = o.sway || 0, lean = o.lean || 0;
  const tone = o.tone || "paper", half = o.half || 0, hdx = o.halfDx || 0;
  const holes = o.holes !== false, tie = o.tie !== false;
  const P = tone === "white" ? { L: C.W, Rt: C.W, F: C.W, E: C.S, U: C.S, T: C.W }
    : tone === "back" ? { L: C.S, Rt: C.D, F: C.D, E: C.DD, U: C.DD, T: C.DD }
    : { L: C.W, Rt: C.S, F: C.D, E: C.D, U: C.D, T: C.DD };
  const keepY = o.keepY ?? 1e9;
  const put = (x, y, col) => {
    if (y > keepY) return;
    if ((half === -1 && x > 0) || (half === 1 && x <= 0)) return;   // 반쪽: 접힌 금(x=0)은 왼쪽 반에
    const sx = half ? x + half * hdx : x;
    // 위로 갈수록 머리 쪽이 lean 만큼 기운다(허리 아래는 그대로)
    const k = y < d.yw ? Math.round(lean * (d.yw - y) / (d.yw - d.T)) : 0;
    g.set(ox + sx + k, oy + y, col);
  };
  const side = (x, lit, shade) => (x < 0 ? lit : x > 0 ? shade : P.F);

  // 머리: 원(왼쪽 위 빛, 오른쪽 그늘, 오른쪽 아래 테 한 겹 더 어둡게)
  const hcY = d.T + (d.headH - 1) / 2;
  for (let y = d.T; y < d.T + d.headH; y++) {
    for (let x = -4; x <= 4; x++) {
      const dd = Math.hypot(x, y - hcY);
      if (dd > d.hR + 0.35) continue;
      let col = x < 0 || (x === 0 && y < hcY) ? P.L : P.Rt;
      if (dd > d.hR - 0.65 && x > 0 && y >= hcY) col = P.E;
      put(x, y, col);
    }
  }
  // 목
  put(0, d.yn, P.Rt);
  if (r >= 13) { put(-1, d.yn, P.L); put(1, d.yn, P.Rt); }

  // 팔 + 소매: 어깨(±tw)에서 팔 끝(±armL)까지. 팔 끝은 flap 만큼 휜다(u^1.6), 소매 밑은 배래 곡선으로 처진다.
  for (const sgn of [-1, 1]) {
    const fl = sgn < 0 ? flap : flap * 0.75 + (o.flapR || 0);   // 두 팔이 살짝 엇갈려 펄럭
    for (let ax = d.tw; ax <= d.armL; ax++) {
      const u = (ax - d.tw) / Math.max(1, d.armL - d.tw);
      const top = d.ys + Math.round(0.9 * u + fl * Math.pow(u, 1.6));
      const sl = u > 0.25 && u < 0.97 ? Math.round(d.sleeve * Math.sin(Math.PI * Math.min(1, (u - 0.25) / 0.78) * 0.5) ** 1.2) : 0;
      const bot = top + d.th - 1 + sl;
      const x = sgn * ax;
      for (let y = top; y <= bot; y++) {
        let col = y === top ? P.L : (sgn < 0 ? P.L : P.Rt);
        if (y > top + d.th - 1) col = y === bot ? P.U : (sgn < 0 ? P.Rt : P.Rt);   // 소매 처짐: 그늘, 맨 아래 금
        if (ax === d.armL && y > top) col = P.U;                                     // 소매 끝단
        put(x, y, col);
      }
    }
  }
  // 몸통(어깨 ~ 허리)
  for (let y = d.ys; y <= d.yw; y++) for (let x = -d.tw; x <= d.tw; x++) put(x, y, side(x, P.L, P.Rt));
  // 치마(허리 ~ 아랫단): A자, 살짝 오목
  for (let y = d.yw + 1; y <= d.yk; y++) {
    const u = (y - d.yw) / Math.max(1, d.yk - d.yw);
    const hw = Math.round(d.tw + (d.sw - d.tw) * Math.pow(u, 0.85));
    for (let x = -hw; x <= hw; x++) {
      let col = side(x, P.L, P.Rt);
      if (x === hw && hw > 2) col = P.E;                     // 오른쪽 테
      put(x, y, col);
    }
  }
  // 오린 술: 아랫단 밑으로 1px 가닥, 1px 틈. 끝이 sway 만큼 기운다. 길이가 조금씩 다르다.
  const flen = d.flen;
  for (let x = -d.sw; x <= d.sw; x++) {
    if ((x + d.sw) % 2 === 1) continue;
    const k = (x + d.sw) / 2;
    const len = flen - (k % 3 === 1 ? 1 : 0) - (Math.abs(x) === d.sw ? 1 : 0);
    for (let j = 1; j <= len; j++) {
      const sh = j === len && len >= 2 ? Math.round(sway) : 0;   // 술 끝만 1px 날린다
      let col = j === len ? P.T : x < 0 ? (j === 1 ? P.L : P.Rt) : P.Rt;
      if (x === 0 && j < len) col = P.F;
      put(x + sh, d.yk + j, col);
    }
  }
  // 접힌 금(가운데 세로): 목 아래 ~ 치마 끝 · 허리띠(치마 허리) · 치마 아랫단 금
  for (let y = d.ys + d.th; y <= d.yk; y++) put(0, y, P.F);
  for (let x = -d.tw; x <= d.tw; x++) put(x, d.yw, x <= 0 ? P.Rt : P.F);
  const hwk = d.sw;
  for (let x = -hwk; x <= hwk; x++) if (x > -hwk + 1) put(x, d.yk, x < 0 ? P.Rt : P.F);

  // 오린 구멍: 머리 눈 두 개(오린 얼굴) + 치마 마름모 한 줄(큰 칸은 십자 마름모)
  const cut = (x, y) => {
    if ((half === -1 && x > 0) || (half === 1 && x <= 0)) return;
    const sx = half ? x + half * hdx : x;
    const k = y < d.yw ? Math.round(lean * (d.yw - y) / (d.yw - d.T)) : 0;
    g.clear(ox + sx + k, oy + y);
  };
  if (holes) {
    const ey = Math.round(hcY);
    if (r >= 13) { cut(-1, ey); cut(1, ey); }
    const hy = Math.round((d.yw + 1 + d.yk - 1) / 2);
    const u = (hy - d.yw) / Math.max(1, d.yk - d.yw);
    const hwh = Math.round(d.tw + (d.sw - d.tw) * Math.pow(u, 0.85));
    const hx = Math.max(2, Math.round(hwh * 0.55));
    if (r >= 13) {
      for (const sx of [-hx, hx]) for (const [dx, dy] of [[0, 0], [-1, 0], [1, 0], [0, -1], [0, 1]]) if (dx || dy) cut(sx + dx, hy + dy);
      for (const sx of [-hx, hx]) cut(sx, hy);
    } else if (!half) {
      // 작은 칸: 양옆 구멍 두 개는 '눈'처럼 보여 귀신 얼굴로 읽혔다 → 접힌 금 위 가운데 마름모 구멍 하나(엽전 오림)
      for (const [dx, dy] of [[0, 0], [-1, 0], [1, 0], [0, -1], [0, 1]]) cut(dx, hy + dy);
    }
  }
  // 붉은 고름: 왼쪽 가슴 매듭(2칸) + 아래로 늘어진 끈
  if (tie && tone !== "back" && half <= 0) {
    const ty = d.ys + d.th;
    const tx = -Math.max(1, d.tw - 1);
    put(tx, ty, C.R); put(tx - 1, ty, C.R);
    put(tx - 1, ty + 1, C.R);
    if (r >= 13) { put(tx - 1, ty + 2, C.R); put(tx, ty + 1, C.R); }
  }
  return d;
}
