// 만월도 회전(진화, M7): 월도의 금빛 초승달 날이 '두 자루'(자루 양 끝 쌍날)로 무당 둘레를 휘돌아, 두 초승달 잔상이 맞물려 판정 원 전체를
// 꽉 찬 보름달(滿月) 띠로 채운다. 반경 o.r = 실제 판정 반경(크기 사다리). 그림 중심 = 판정 중심(발). 날 끝이 정확히 r 을 긋는다.
//  f0    : 판정 원 전체가 두 겹(바깥 황백 2px + 먹 받침, 안쪽 달무리 금 점선)으로 번쩍 + 쌍날이 하얗게 달아 나타난다
//          + 팔방(검기 8개가 날아갈 방향)에 금 빛살 눈금.
//  f1~5  : 쌍날이 시계 방향으로 한 바퀴 쓸고, 두 날 뒤 초승달 잔상(금 테 + 적 몸 + 속도 결)이 각각 반 바퀴씩 자라 맞물리며 보름달 띠가 된다.
//          안쪽 달무리(금 1px 점선 고리)가 날을 따라 돈다. 두 날 끝에서 금 불꽃.
//  f6~7  : 날이 사라지고 띠가 가늘어져 원 전체가 금빛 보름달 테(2px→1px)로 환히 남는다.
//  f8~10 : 보름달 테가 팔방 여덟 마디로 갈라져 줄어들며, 마디마다 바깥으로 작은 반달 번쩍임(검기 발사 예고) → 금 십자 반짝임으로 꺼진다.
// 6색: 먹 #1a1a1a · 적 #8c1f22 #c8322d · 황 #a97c1b #e8b931 #fff1b8 (월도와 같은 가족색).
import { hex, clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"),
  GD: hex("#a97c1b"), Y: hex("#e8b931"), YH: hex("#fff1b8"),
};
const FPS = 20, N = 11, END = N / FPS;
const SWEEP = 0.26;          // 쌍날 한 바퀴 쓸기 시간
const TURN = 1.0;            // 쓰는 바퀴 수(쌍날이라 원 전체를 두 번 긋는다)
const DRIFT = 0.18;
const SPAN_MAX = Math.PI * 1.04;   // 날 하나의 잔상 최대 길이(반 바퀴 남짓) — 두 날이 맞물려 보름달
const A0 = -Math.PI / 2;
const T_MOON = SWEEP + 0.04;       // 보름달 테만 남는 시점
const T_BREAK = 0.36;              // 팔방 마디로 갈라지기 시작

export const meta = {
  name: "Manwoldo spin (evolution, M7)",
  desc: "Evolved crescent glaive: twin gold moon blades on one red pole whirl a full turn at the true hit radius; their two crescent smears lock into a complete full-moon band with a rotating inner halo, which resolves into a bright gold full-moon ring and breaks into eight notches that flash outward where the eight crescent waves fly.",
  tags: ["nk2", "melee", "weapon_red", "evolution", "spin", "one-shot"], size: [260, 260], origin: [130, 130], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { r: 99, seed: 5 },
};

const pad = (r) => Math.round(clamp(r * 0.2, 22, 36));
export function frame(o) {
  const R = Math.round(o.r) + pad(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const headAt = (t) => A0 + TAU * TURN * ease.outQuad(clamp((t + 0.01) / SWEEP)) + DRIFT * ease.outQuad(clamp((t - SWEEP) / (END - SWEEP)));
const wrap = (a) => a - Math.floor(a / TAU) * TAU;
// 팔방 각(검기 방향): k·45°, 동쪽 0 — 시계/반시계 뒤집혀도 같은 자리
const nearOct = (a) => { const s = Math.PI / 4; const k = Math.round(a / s); return Math.abs(a - k * s); };

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const r = o.r, seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const head = headAt(t);
  const swept = head - A0;
  const fade = clamp((t - SWEEP) / (T_MOON + 0.06 - SWEEP));    // 0 쓰는 중 → 1 보름달 테만
  const hot = f === 0;

  // ── 크기(반경 비례) — 월도보다 한 치수 큰 날 ──
  const L = clamp(r * 0.4, 30, 62);
  const bw = clamp(r * 0.15, 11, 22);
  const curl = bw * 0.55;
  const Wmax = clamp(r * 0.17, 14, 26);
  const shaft0 = Math.max(r * 0.4, 40);   // 몸 상자(발 위 ~32px)를 자루가 가로지르지 않게
  const HALO = r - Wmax - 4;                    // 안쪽 달무리 고리 반경

  let span = Math.min(swept, SPAN_MAX);
  const thin = 1 - 0.8 * ease.outQuad(fade);
  const showBlade = t < SWEEP + 0.07;
  const gR = r - L;

  // 두 날(머리 각 head, head+π)
  const heads = [head, head + Math.PI];
  const frames = heads.map((h) => ({ nx: Math.cos(h), ny: Math.sin(h), tx: -Math.sin(h), ty: Math.cos(h) }));

  const lines = [];
  for (let k = 0; k < 3; k++) lines.push({ e: Wmax * [0.5, 0.68, 0.84][k], len: lerp(0.25, 0.6, rand(seed, k, 11)) });

  const ye = (s) => bw * Math.sin(Math.PI * Math.pow(s, 0.8)) - curl * Math.pow(s, 2.6);
  const ys = (s) => -1 - curl * Math.pow(s, 2.6);
  const spike = (s) => Math.max(0, 1 - Math.abs(s - 0.24) / 0.09) * clamp(bw * 0.4, 3, 7);

  // 팔방 마디 반폭(rad): 보름달 테 → 마디 → 점
  const brk = clamp((t - T_BREAK) / (END - 0.04 - T_BREAK));
  const notch = (Math.PI / 8) * (1 - ease.outQuad(brk));

  const blade = (x, y, F) => {
    const bx = x * F.nx + y * F.ny - gR;
    const by = x * F.tx + y * F.ty;
    if (bx > -1.3 && bx < L + 1.5 && Math.abs(by) < bw + curl + 6) {
      const s = bx / L, sc = clamp(s, 0, 1);
      const e1 = ye(sc), s0 = ys(sc), s1 = s0 - spike(sc);
      if (s >= 0 && s <= 1 && by >= s1 && by <= e1) {
        const de = e1 - by, ds = by - s0;
        if (hot) return ds < 1.1 ? C.Y : C.YH;
        if (de < 1.05) return C.YH;
        if (de < 2.1 && sc > 0.25 && sc < 0.85) return C.YH;            // 진화: 앞날 2px 흰 금
        if (ds < 1.1) return C.GD;
        if (sc < 0.3 && ds < (e1 - s0) * 0.45) return C.GD;
        // 날 몸 가운데 붉은 달 문양(1px 테 원) — 만월도 표식
        const mx = bx - L * 0.5, my = by - bw * 0.35;
        const md = Math.hypot(mx, my), mr = clamp(bw * 0.22, 2, 4);
        if (md < mr + 0.5 && md >= mr - 0.5) return C.R;
        return C.Y;
      }
      if (bx >= -1.3 && bx <= L + 1.4 && by >= s1 - 1.25 && by <= e1 + 1.25 && !(bx < 0 && by > -bw * 0.4 - 2.2 && by < bw * 0.5 + 1.2)) return C.OUT;
    }
    if (bx >= -3 && bx < 0 && by > -bw * 0.45 - 1 && by < bw * 0.55) return hot ? C.YH : by > bw * 0.15 ? C.Y : C.GD;
    if (bx >= -4.2 && bx < 0 && by > -bw * 0.45 - 2.2 && by < bw * 0.55 + 1.2) return C.OUT;
    const sx = x * F.nx + y * F.ny;
    if (sx > shaft0 && sx < gR - 3 && Math.abs(by) < 2.6) {
      if (Math.abs(by) >= 1.5) return C.OUT;
      if (sx > gR - 8 && sx < gR - 5.5) return C.GD;                    // 쇠고리
      if (sx > shaft0 && sx < shaft0 + 3) return C.GD;                  // 자루 끝 물미
      return by >= 0 ? C.R : C.RD;
    }
  };

  const RR = r + pad(r);
  p.shade(-RR, -RR, RR, RR, (x, y) => {
    const d = Math.hypot(x, y);
    const ang = Math.atan2(y, x);
    if (showBlade) {
      for (const F of frames) { const c = blade(x, y, F); if (c) return c; }
    }
    // ── 보름달 띠: 두 초승달 잔상 ──
    if (d <= r + 1.6 && span > 0.03 && fade < 1) {
      const back = Math.min(wrap(head - ang), wrap(head + Math.PI - ang));
      if (back <= span) {
        const u = back / span;
        const w = Math.max(1, Wmax * thin * Math.pow(1 - u * 0.85, 1.1));
        const e = r - d;
        if (e < 0) return u < 0.9 && d <= r + 1.05 ? C.OUT : undefined;
        if (e <= w) {
          if (e < 1) return u < 0.25 && fade < 0.3 ? C.YH : C.Y;
          if (e < 2.1 && w > 2.5) return u < 0.8 || fade > 0.3 ? C.Y : C.R;
          if (w - e < 1 && w > 4.5) return C.OUT;
          if (w - e < 2 && w > 7 && u < 0.6) return C.GD;                  // 안쪽 금 테(진화 한 겹 더)
          const v = (w - e) / w;
          let zone = v > 0.5 ? C.R : C.RD;
          for (const ln of lines) if (Math.abs(e - ln.e * thin) < 0.5 && u < ln.len && e < w - 2) { zone = zone === C.RD ? C.R : C.RD; break; }
          if (fade > 0.5 && zone === C.RD) return;
          return zone;
        }
      }
    }
    // ── 보름달 테(쓸고 난 뒤): 원 전체 금 → 팔방 마디로 갈라짐 ──
    if (t >= T_MOON - 0.06 && d <= r + 1.6 && d >= r - 2.6) {
      const dd = d - r;
      const on = t < T_BREAK ? true : nearOct(wrap(ang)) <= notch;
      if (on) {
        const two = t < T_BREAK;
        if (dd > -0.5 && dd <= 0.5) return t < T_MOON + 0.02 ? C.YH : brk > 0.6 ? C.GD : C.Y;
        if (two && dd > -1.5 && dd <= -0.5) return C.Y;
        if (dd > 0.5 && dd <= 1.5) return C.OUT;
        if (dd > (two ? -2.5 : -1.5) && dd <= (two ? -1.5 : -0.5)) return C.OUT;
      }
    }
    // ── 안쪽 달무리: f0 은 금 점선 고리 전체, 쓰는 동안은 두 날 뒤를 따르는 1px 금 호(달빛 안쪽 테) ──
    if (HALO > 20 && f <= 5 && Math.abs(d - HALO) <= 0.5) {
      const back = Math.min(wrap(head - ang), wrap(head + Math.PI - ang));
      if (hot) return Math.floor(((ang + Math.PI) / TAU) * HALO * 1.6) % 2 === 0 ? C.Y : undefined;
      if (back > 0.08 && back < span * 0.55) return back < span * 0.3 ? C.Y : C.GD;
    }
    // ── 판정 원 번쩍(f0 실선 2px, f1 점선) ──
    if (f <= 1) {
      const dd = d - r;
      if (f === 0 && dd > -1.5 && dd <= -0.5) return C.Y;
      if (dd > -0.5 && dd <= 0.5) {
        if (f === 0) return C.YH;
        const k = Math.floor(((ang + Math.PI) / TAU) * r * 2.2);
        if (k % 3 !== 2) return C.Y;
      } else if (f === 0 && dd > 0.5 && dd <= 1.5) return C.OUT;
    }
  });

  // ── 팔방 빛살(f0~1): 원 바깥으로 짧은 금 눈금 — 검기 8개가 날아갈 방향 ──
  if (f <= 1) {
    for (let k = 0; k < 8; k++) {
      const a = (k * Math.PI) / 4, ca = Math.cos(a), sa = Math.sin(a);
      const r0 = r + 3, r1 = r + (f === 0 ? 9 : 6);
      p.line(ca * r0, sa * r0, ca * r1, sa * r1, f === 0 ? C.YH : C.Y);
      p.px(ca * (r1 + 1), sa * (r1 + 1), C.OUT);
    }
  }
  // ── 팔방 반달 번쩍(갈라질 때): 마디 바깥에 속이 찬 작은 반달(검기와 같은 모양, 바깥 볼록) — 검기 발사 예고 ──
  if (t >= T_BREAK - 0.01 && brk < 0.8) {
    const q = brk / 0.8;
    const out = 4 + ease.outQuad(q) * 10;
    const hr = clamp(r * 0.085, 8, 13);                 // 뿔 끝-끝 반폭
    const FA = Math.round(hr * 0.5), XT = -Math.round(hr * 0.35), T = Math.max(3, Math.round(hr * 0.5 * (1 - 0.3 * q)));
    const RA = ((FA - XT) ** 2 + hr * hr) / (2 * (FA - XT)), ax = FA - RA;
    const BA = FA - T, RB = ((BA - XT) ** 2 + hr * hr) / (2 * (BA - XT)), bxc = BA - RB;
    for (let k = 0; k < 8; k++) {
      const a = (k * Math.PI) / 4, ca = Math.cos(a), sa = Math.sin(a);
      const cx = ca * (r + out), cy = sa * (r + out), B = Math.ceil(hr + 3);
      p.shade(Math.round(cx) - B, Math.round(cy) - B, Math.round(cx) + B, Math.round(cy) + B, (x, y) => {
        const dx = x - cx, dy = y - cy;
        const lx = dx * ca + dy * sa, ly = -dx * sa + dy * ca;
        const dF = RA - Math.hypot(lx - ax, ly), dK = Math.hypot(lx - bxc, ly) - RB;
        if (dF >= 0 && dK >= 0) {
          if (dF < 1) return q < 0.5 ? C.YH : C.Y;
          if (dK < 1) return q < 0.5 ? C.R : C.RD;
          return q < 0.3 ? C.YH : q < 0.7 ? C.Y : C.GD;
        }
        if (dF > -1.05 && dK > -1.05) return C.OUT;
      });
    }
  }
  // ── 불꽃: 두 날 끝에서 바깥·앞으로 튀는 획 ──
  const NS = Math.round(clamp(r / 3, 18, 56)), ks = Math.sqrt(r / 80);
  for (let i = 0; i < NS; i++) {
    const t0 = rand(seed, i, 1) * SWEEP * 0.95, life = 0.08 + rand(seed, i, 2) * 0.1, q = (t - t0) / life;
    if (q < 0 || q > 1) continue;
    const a = headAt(t0) + (i % 2 ? Math.PI : 0) - 0.05 - rand(seed, i, 5) * 0.2;
    const ca = Math.cos(a), sa = Math.sin(a);
    const sp = lerp(0.6, 1.2, rand(seed, i, 3));
    const dx = ca * 0.8 - sa * 0.6 * sp, dy = sa * 0.8 + ca * 0.6 * sp, dn = Math.hypot(dx, dy);
    const ux = dx / dn, uy = dy / dn;
    const r0 = r - rand(seed, i, 4) * 3;
    const dist = ease.outQuad(q) * lerp(12, 30, rand(seed, i, 6)) * ks;
    const x0 = ca * r0 + ux * (dist + 2), y0 = sa * r0 + uy * (dist + 2);
    const len = 1 + lerp(3, 7, rand(seed, i, 7)) * (1 - q);
    p.line(x0 - ux * len, y0 - uy * len, x0, y0, q < 0.45 ? C.Y : q < 0.8 ? C.GD : C.R);
    if (q < 0.4) p.px(x0, y0, C.YH);
  }
  // ── 두 날 끝 금 별(쓰는 동안) ──
  if (f >= 1 && t < SWEEP + 0.05) {
    for (const F of frames) {
      const kx = F.nx * (r + 1) - F.tx * curl, ky = F.ny * (r + 1) - F.ty * curl;
      const arm = f <= 2 ? 4 : 3;
      for (let k = 1; k <= arm; k++) {
        const c = k === 1 ? C.YH : k === arm ? C.GD : C.Y;
        p.px(kx + k, ky, c); p.px(kx - k, ky, c); p.px(kx, ky + k, c); p.px(kx, ky - k, c);
      }
      p.px(kx, ky, C.YH);
    }
  }
  // ── 끝 반짝임: 팔방 마디 자리에 금 십자 ──
  if (brk > 0.55) {
    const q = (brk - 0.55) / 0.45;
    for (let k = 0; k < 8; k++) {
      if (rand(seed, k, 61) < 0.25) continue;
      const a = (k * Math.PI) / 4;
      const x0 = Math.round(Math.cos(a) * (r + 1)), y0 = Math.round(Math.sin(a) * (r + 1));
      const arm = q < 0.5 ? 2 : 1;
      p.px(x0, y0, C.YH);
      for (let j = 1; j <= arm; j++) {
        const c = j === 1 ? C.Y : C.GD;
        p.px(x0 + j, y0, c); p.px(x0 - j, y0, c); p.px(x0, y0 + j, c); p.px(x0, y0 - j, c);
      }
    }
  }
}
