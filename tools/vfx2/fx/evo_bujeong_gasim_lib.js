// 부정가심(진화: 소금 Lv8 + 무복) 공용 — 소금 결계(sogeum_common.js)의 결정 울타리를 더 크게 세우고, 말뚝 사이에 금줄(새끼 꼰 금빛 줄)을
// 늘어뜨려 한지 오리·숯을 단다. "부정한 것이 못 들어오게 막는 줄" — 바탕 소금과 같은 실루엣(판정 원 둘레 결정 울타리)에 금 강조 층을 더했다.
// 바탕 파일(sogeum_common.js)은 건드리지 않는다: 결정 지도(prism/cube)를 이 파일로 옮겨 와 키·색만 바꿨다.
// 6색: 먹 테 #1a1a1a · 결정 그늘 #544a6b(mk) · 옆면 #d6cfc1(bk) · 윗면 #f2ece0(bk) · 반짝 #fff1b8(hw) · 금줄 #e8b931(hw).
import { hex, clamp, rand, TAU } from "../../vendor/pixelfx/src/core/index.js";

export const C = {
  OUT: hex("#1a1a1a"), SH: hex("#544a6b"), LT: hex("#d6cfc1"),
  WH: hex("#f2ece0"), GL: hex("#fff1b8"), Y: hex("#e8b931"),
};
export const A0 = -Math.PI / 2;

/** 캔버스 여백: 위로 선 큰 말뚝(최대 ~17px) + 꼭대기 반짝임. */
export const PAD = 26;

export const angDist = (a, b) => {
  let d = (a - b) % TAU;
  if (d < -Math.PI) d += TAU;
  if (d > Math.PI) d -= TAU;
  return d;
};

/**
 * 반경 r 둘레의 결정 목록. 짝수 칸 = 말뚝(각기둥), 홀수 칸 = 알갱이(정육면체).
 * 말뚝 4개마다 하나는 '큰 말뚝'(키 +4, 금 꼭대기) — 울타리에 박자가 생긴다.
 */
export function crystals(r, seed) {
  let n = Math.max(12, Math.round((TAU * r) / 8));
  if (n % 2) n++;
  const boost = r >= 170 ? 2 : r >= 125 ? 1 : 0;
  const out = [];
  for (let i = 0; i < n; i++) {
    // 알갱이는 마디 가운데(오리가 매달리는 자리)를 비켜 앉는다
    const a = A0 + (TAU * (i + (i % 2 ? 0 : (rand(seed, i, 1) - 0.5) * 0.2))) / n;
    const x = Math.round(Math.cos(a) * r), y = Math.round(Math.sin(a) * r);
    // 알갱이는 숯 마디(4번째 마디마다 하나 꼴) 아래에만 — 한지 오리가 매달린 마디는 비워 오리가 읽히게
    if (i % 2 === 1 && ((i - 1) / 2) % 3 !== 2) continue;
    const cr = { i, a, x, y, kind: i % 2 === 0 ? "prism" : "cube" };
    if (cr.kind === "prism") {
      cr.great = i % 8 === 0;
      cr.hw = cr.great ? 2 : rand(seed, i, 3) < 0.75 ? 2 : 1;
      cr.h = 8 + Math.floor(rand(seed, i, 4) * 3) + boost + (cr.great ? 8 : 0);
      cr.lean = Math.round(Math.cos(a) * 2.6 + (rand(seed, i, 5) - 0.5) * 1.2);
      cr.twin = rand(seed, i, 6) < 0.35;
    } else {
      cr.s = rand(seed, i, 7) < 0.55 ? 3 : 2;
    }
    out.push(cr);
  }
  return out;
}

// 결정 픽셀 지도: key "x,y" → 'W'(빛면)|'L'(옆면)|'S'(그늘)|'T'(꼭대기)
function prismMap(hw, h, lean, grow) {
  const m = new Map();
  const H = Math.max(1, Math.round(h * grow));
  for (let x = -hw; x <= hw; x++) {
    const top = -H + Math.min(H - 1, Math.round(Math.abs(x) * (hw === 1 ? 2 : 1.6)));
    for (let y = top; y <= 0; y++) {
      const sx = x + Math.round((lean * -y) / Math.max(H, 1));
      let k;
      if (y === top && x === 0) k = "T";
      else if (x < 0) k = y === 0 ? "L" : "W";
      else if (x === 0) k = y < top + 2 ? "W" : y === 0 ? "S" : "L";
      else k = x === hw && hw > 1 ? "S" : y === 0 ? "S" : "L";
      if (hw === 1 && x === 1 && y > top + 1) k = y >= -1 ? "S" : "L";
      m.set(sx + "," + y, k);
    }
  }
  return m;
}
function cubeMap(s, grow) {
  const m = new Map();
  const S = Math.max(1, Math.round(s * grow));
  const w = S + 1;
  const topH = Math.max(1, Math.round(S * 0.67));
  for (let x = 0; x < w; x++) {
    for (let y = -(S + topH) + 1; y <= 0; y++) {
      let k;
      if (y <= -S) k = "W";
      else k = x === w - 1 ? "S" : "L";
      m.set(x - Math.floor(w / 2) + "," + y, k);
    }
  }
  return m;
}

/** 결정 그리기. mode 0 평소 · 1 빛 물결 · 2 달아오름. grow = 솟은 정도. */
export function drawCrystal(p, cr, mode = 0, grow = 1) {
  if (grow <= 0.05) return;
  const maps = [];
  if (cr.kind === "prism") {
    if (cr.twin) maps.push([cubeMap(2, grow), cr.x + (cr.lean >= 0 ? -cr.hw - 2 : cr.hw + 2), cr.y + 1, false]);
    maps.push([prismMap(cr.hw, cr.h, cr.lean, grow), cr.x, cr.y, cr.great]);
  } else maps.push([cubeMap(cr.s, grow), cr.x, cr.y, false]);
  for (const [m, ox, oy] of maps) {
    for (const key of m.keys()) {
      const [x, y] = key.split(",").map(Number);
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        if (!m.has(x + dx + "," + (y + dy))) p.px(ox + x + dx, oy + y + dy, C.OUT);
      }
    }
  }
  for (const [m, ox, oy, great] of maps) {
    // 큰 말뚝: 꼭대기 두 줄만 금(꼭짓점 GL · 그늘 쪽 Y) — 금줄과 한 짝(촛불처럼 보이지 않게 빛면은 흰 채로)
    let topY = 0;
    for (const key of m.keys()) topY = Math.min(topY, Number(key.split(",")[1]));
    for (const [key, k] of m) {
      const [x, y] = key.split(",").map(Number);
      let c;
      if (mode === 2) c = k === "S" ? C.LT : k === "L" ? C.WH : C.GL;
      else if (mode === 1) c = k === "S" ? C.LT : k === "T" ? C.GL : C.WH;
      else c = k === "S" ? C.SH : k === "L" ? C.LT : k === "T" ? (great ? C.GL : C.WH) : C.WH;
      if (great && mode < 2 && y <= topY + 1) c = k === "T" ? C.GL : k === "S" || k === "L" ? C.Y : C.WH;
      p.px(ox + x, oy + y, c);
    }
  }
}

export function tipOf(cr) {
  if (cr.kind === "prism") return [cr.x + cr.lean, cr.y - cr.h];
  return [cr.x, cr.y - Math.round(cr.s * 1.67)];
}

/** 십자 반짝임. */
export function star(p, x, y, arm, c1 = C.GL, c2 = C.WH, core = C.GL) {
  x = Math.round(x); y = Math.round(y);
  for (let k = 1; k <= arm; k++) {
    const c = k === 1 ? c1 : c2;
    p.px(x + k, y, c); p.px(x - k, y, c); p.px(x, y + k, c); p.px(x, y - k, c);
  }
  p.px(x, y, core);
}
/** 대각 반짝임(×). */
export function xstar(p, x, y, arm, c0 = C.GL, c1 = C.WH) {
  x = Math.round(x); y = Math.round(y);
  for (let k = 1; k <= arm; k++) {
    const c = k === 1 ? c1 : C.LT;
    p.px(x + k, y + k, c); p.px(x - k, y - k, c); p.px(x + k, y - k, c); p.px(x - k, y + k, c);
  }
  p.px(x, y, c0);
}

/**
 * 판정 경계 소금 줄(1px) + 바깥 먹 받침. lit(a) 0/1/2, keep(a) false 면 건너뜀.
 */
export function saltLine(p, r, seed, lit = () => 0, keep = () => true) {
  const n = Math.ceil(TAU * r * 1.6);
  const done = new Set();
  const pts = [];
  for (let k = 0; k < n; k++) {
    const a = A0 + (TAU * k) / n;
    const x = Math.round(Math.cos(a) * r), y = Math.round(Math.sin(a) * r);
    const key = x + "," + y;
    if (done.has(key)) continue;
    done.add(key);
    pts.push([x, y, a]);
  }
  const arcLen = (a) => ((a - A0 + TAU) % TAU) * r;
  const seg = (a) => Math.floor(arcLen(a) / 5);
  const gap = (a) => arcLen(a) - seg(a) * 5 < 1 && rand(seed, seg(a), 31) < 0.3;
  for (const [x, y, a] of pts) {
    if (!keep(a) || gap(a)) continue;
    const ox = Math.round(Math.cos(a) * (r + 1)), oy = Math.round(Math.sin(a) * (r + 1));
    if (!done.has(ox + "," + oy)) p.px(ox, oy, C.OUT);
  }
  for (const [x, y, a] of pts) {
    if (!keep(a) || gap(a)) continue;
    const L = lit(a);
    let c = rand(seed, seg(a), 32) < 0.35 ? C.WH : C.LT;
    if (L === 1) c = C.WH;
    else if (L >= 2) c = C.GL;
    p.px(x, y, c);
  }
}

/** 말뚝 목록(각 순서)과 금줄 매듭점: 말뚝 키 55% 높이. */
export function posts(list) {
  return list.filter((c) => c.kind === "prism").map((c) => {
    // 금줄 매듭: 보통 말뚝 키의 80%(큰 말뚝은 같은 높이 — 부적 아래로 줄이 지나 처진 꽃줄이 고르게 이어진다)
    const ah = Math.round((c.great ? c.h - 8 : c.h) * 0.8);
    return { cr: c, a: c.a, ax: c.x + Math.round((c.lean * ah) / c.h), ay: c.y - ah };
  });
}

/**
 * 금줄 한 마디(말뚝 p0 → p1, 처짐 sag) 픽셀: 2px 꼰 새끼. 반환 [{x,y,c,k}] 와 가장 처진 점.
 * lit 0 평소 · 1 금빛 · 2 하얗게. prog 0..1 = 깔린 정도(설치 시트).
 */
export function ropeSeg(p0, p1, sag, lit = 0, prog = 1) {
  const dx = p1.ax - p0.ax, dy = p1.ay - p0.ay;
  const len = Math.hypot(dx, dy);
  const steps = Math.max(2, Math.ceil(len * 1.5));
  const steep = Math.abs(dy) > Math.abs(dx);
  const map = new Map();
  let lowX = p0.ax, lowY = p0.ay, k = 0, last = "";
  for (let s = 0; s <= steps; s++) {
    const t = s / steps;
    if (t > prog + 1e-6) break;
    const x = Math.round(p0.ax + dx * t);
    const y = Math.round(p0.ay + dy * t + sag * 4 * t * (1 - t));
    const key = x + "," + y;
    if (key === last) continue;
    last = key;
    k++;
    // 꼰 새끼: 두 가닥이 엇갈려 사선 줄무늬(3칸 주기)
    // 윗가닥: 금빛 + 3칸마다 금 / 아랫가닥: 금 + 3칸마다 꼬임 그늘(한 칸 어긋나 사선으로 꼬여 보인다)
    const c0 = lit >= 2 ? C.WH : lit === 1 ? C.GL : k % 3 === 0 ? C.Y : C.GL;
    const c1 = lit >= 2 ? C.GL : lit === 1 ? (k % 3 === 1 ? C.Y : C.GL) : k % 3 === 1 ? C.SH : C.Y;
    map.set(key, c0);
    const k2 = steep ? x + 1 + "," + y : x + "," + (y + 1);
    if (!map.has(k2)) map.set(k2, c1);
    if (Math.abs(t - 0.5) < 0.5 / steps + 1e-6 || (s === Math.round(steps / 2))) { lowX = x; lowY = y; }
  }
  return { map, low: [lowX, lowY + (steep ? 0 : 1)], steep };
}

export function paintRope(p, seg) {
  for (const key of seg.map.keys()) {
    const [x, y] = key.split(",").map(Number);
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      if (!seg.map.has(x + dx + "," + (y + dy))) p.px(x + dx, y + dy, C.OUT);
    }
  }
  for (const [key, c] of seg.map) {
    const [x, y] = key.split(",").map(Number);
    p.px(x, y, c);
  }
}

/**
 * 금줄에 다는 한지 오리(접은 흰 종이, 2px 폭 · 길이 L) — 줄 아래 (x, y) 에 매달려 끝이 sway(−1..1) 만큼 흔들린다.
 * lit 1 이면 하얗게 달아오름.
 */
export function paperStrip(p, x, y, L, sway, lit = 0) {
  // 접은 한지 오리: 3칸마다 한 칸씩 꺾이는 번개꼴(ㄹ 접음) — 결정 기둥과 다른 '종이' 실루엣
  const pts = [];
  for (let j = 0; j < L; j++) {
    const zig = Math.floor(j / 3) % 2;
    const sx = x + zig + (j >= Math.ceil(L / 2) ? sway : 0);
    pts.push([sx, y + j, j === L - 1]);
  }
  const m = new Map();
  for (const [sx, sy, tip] of pts) {
    m.set(sx + "," + sy, "W");
    if (!tip) m.set(sx + 1 + "," + sy, "L");
  }
  for (const key of m.keys()) {
    const [px, py] = key.split(",").map(Number);
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1]]) {
      if (!m.has(px + dx + "," + (py + dy))) p.px(px + dx, py + dy, C.OUT);
    }
  }
  for (const [key, k] of m) {
    const [px, py] = key.split(",").map(Number);
    // 접힌 금: 가운데 한 칸 접힘 그늘
    const fold = py === y + Math.floor(L / 2) && k === "L";
    p.px(px, py, lit ? (k === "W" ? C.GL : C.WH) : k === "W" ? C.WH : fold ? C.SH : C.LT);
  }
}

/**
 * 큰 말뚝에 붙인 노란 부적(5×8): 먹 테 · 금 바탕 · 윗줄 금빛 · 가운데 그늘 획(내리긋기 + 가로 두 획) — 진화 결계의 표.
 * (cx, top) = 부적 위 가운데. lit ≥ 1 이면 바탕이 금빛으로 달아오른다.
 */
export function talisman(p, cx, top, lit = 0, hot = false) {
  const x0 = cx - 2, W = 5, H = 8;
  for (let x = x0 - 1; x <= x0 + W; x++) { p.px(x, top - 1, C.OUT); p.px(x, top + H, C.OUT); }
  for (let y = top; y < top + H; y++) { p.px(x0 - 1, y, C.OUT); p.px(x0 + W, y, C.OUT); }
  for (let y = top; y < top + H; y++) {
    for (let x = x0; x < x0 + W; x++) {
      let c = y === top ? C.GL : lit >= 1 || hot ? C.GL : C.Y;
      if (hot) c = y === top ? C.WH : C.GL;
      p.px(x, y, c);
    }
  }
  // 부적 획: 내리긋기 + 가로 두 획 + 아래 갈래
  const ink = hot ? C.Y : C.SH;
  for (let y = top + 2; y <= top + 6; y++) p.px(cx, y, ink);
  p.px(cx - 1, top + 2, ink); p.px(cx + 1, top + 2, ink);
  p.px(cx - 1, top + 4, ink); p.px(cx + 1, top + 4, ink);
  p.px(cx - 1, top + 6, ink); p.px(cx + 1, top + 6, ink);
}

/** 숯 덩이(금줄의 숯): 2×2 먹 + 1px 그늘 빛. */
export function charcoal(p, x, y) {
  p.px(x, y, C.OUT); p.px(x + 1, y, C.SH); p.px(x, y + 1, C.OUT); p.px(x + 1, y + 1, C.OUT);
  p.px(x, y + 2, C.OUT);
}

/**
 * 울타리 전체(결정 + 금줄 + 오리) 그리기 — 먼 것(위)부터 y 순으로 겹친다.
 * opt: { lit(a) → 0/1/2, grow(cr) → 0..1.25 | null(안 그림), rope(i) → 0..1 깔린 정도, hot(cr) → bool, sway(i) → -1..1, strips(i) → 0..1 }
 */
export function drawFence(p, r, seed, opt, pre = null) {
  const list = crystals(r, seed);
  const ps = posts(list);
  if (pre) pre(ps);
  const lit = opt.lit || (() => 0);
  const items = [];
  for (const cr of list) items.push({ y: cr.y, kind: 0, cr });
  for (let i = 0; i < ps.length; i++) {
    const p0 = ps[i], p1 = ps[(i + 1) % ps.length];
    items.push({ y: Math.max(p0.cr.y, p1.cr.y) - 0.5, kind: 1, i, p0, p1 });
  }
  items.sort((u, v) => u.y - v.y || u.kind - v.kind);
  const late = [];
  for (const it of items) {
    if (it.kind === 0) {
      const g = opt.grow ? opt.grow(it.cr) : 1;
      if (g === null || g <= 0.05) continue;
      const L = lit(it.cr.a);
      const hot = opt.hot ? opt.hot(it.cr) : false;
      drawCrystal(p, it.cr, hot ? 2 : L, L === 2 && it.cr.kind === "prism" && g === 1 ? (it.cr.h + 1) / it.cr.h : g);
      if (it.cr.great && g >= 0.95 && (opt.talisman ? opt.talisman(it.cr) : true)) {
        const cr = it.cr;
        late.push(() => talisman(p, cr.x + Math.round((cr.lean * (cr.h - 5)) / cr.h), cr.y - cr.h + 4, L, hot));
      }
    } else {
      const prog = opt.rope ? opt.rope(it.i) : 1;
      if (prog <= 0) continue;
      const len = Math.hypot(it.p1.ax - it.p0.ax, it.p1.ay - it.p0.ay);
      const am = (it.p0.a + angDist(it.p1.a, it.p0.a) / 2);
      const L = lit(am);
      const seg = ropeSeg(it.p0, it.p1, clamp(len * 0.2, 1, 4), L, prog);
      paintRope(p, seg);
      const sp = opt.strips ? opt.strips(it.i) : prog >= 1 ? 1 : 0;
      if (sp > 0 && prog >= 1 && !seg.steep) {
        const [lx, ly] = seg.low;
        if (it.i % 3 === 2) late.push(() => charcoal(p, lx, ly + 1));
        else {
          const Lmax = it.i % 3 === 0 ? 9 : 7;
          const sw = opt.sway ? opt.sway(it.i) : 0;
          late.push(() => paperStrip(p, lx, ly + 1, Math.max(1, Math.round(Lmax * sp)), sw, L >= 1 ? 1 : 0));
        }
      } else if (sp > 0 && prog >= 1 && seg.steep && it.i % 2 === 0) {
        // 세로로 선 마디(좌우 둘레): 오리를 옆으로 짧게 — 줄 바깥쪽에 2px
        const [lx, ly] = seg.low;
        const side = Math.cos(am) >= 0 ? 2 : -2;
        p.px(lx + side, ly, L >= 1 ? C.GL : C.WH); p.px(lx + side, ly + 1, L >= 1 ? C.WH : C.LT);
        p.px(lx + side, ly + 2, C.OUT); p.px(lx + side + Math.sign(side), ly, C.OUT); p.px(lx + side + Math.sign(side), ly + 1, C.OUT);
      }
    }
  }
  for (const fn of late) fn();
  return { list, ps };
}
