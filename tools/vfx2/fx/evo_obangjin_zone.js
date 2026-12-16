// 오방진 장판(진화, M7): 판정 원(반경 o.r = 실제 판정 반경, 크기 사다리) 그대로의 오방 진. 수명 내내 루프. 중심 = 무당 발(진 가운데).
// 바탕 오방기 장판(나침 띠 + 화염각 톱니)을 키운 것: 같은 띠·톱니에
//  테   : 판정 끝 금 1px + 바깥 먹 받침 + 방위 색 띠(3~4px) + 띠 안쪽 금 1px(금 테 두 겹) + 안쪽으로 화염각 톱니(하나 건너 금 끝)가 돈다.
//  진   : 네 방위 기둥을 잇는 마름모 금 선(|x|+|y| = r, 판정 원에 안에 그린 정사각) — 금 마디가 동 → 남 → 서 → 북으로 흐른다.
//         가운데에서 네 기둥으로 뻗는 방위 색 십자 — 흰 알갱이가 바깥(기둥)으로 흘러간다.
//  맥동 : 진 가운데에서 테까지 퍼지는 흰·금 두 줄 물결 → 테에 닿는 2f 동안 테 전체가 흰빛.
//  자리 : 네 방위 기둥 발 받침(테 위 먹 타원 + 금 테 + 방위 색 안 테). 안고리(0.5r) 방위 색 점선(반대로 돎) + 마름모 표 넷.
//  테를 도는 반짝임 넷.
// 6색: 먹 · 동 청록 · 남 적 · 황(금) · 서 백 · 북 먹 보라.
import { clamp, TAU, ease } from "../../vendor/pixelfx/src/core/index.js";
import { NC, sector, SECT_COL, dims, diamondS } from "./evo_obangjin_lib.js";

const FPS = 8, N = 12, D = N / FPS;

export const meta = {
  name: "Obangjin zone (evo, M7)",
  desc: "Five-direction formation at the true hit radius: a double gold rim around the five-colour compass band and turning flame teeth (the Obanggi zone, grown), a gold diamond linking the four pillar spots with marching gold dashes, a coloured cross feeding white beads out to the pillars, pillar foot plates on the rim, a white-gold pulse that flashes the rim, and four glints running round.",
  tags: ["nk2", "zone", "weapon_white", "evolution", "flag", "loop"], size: [214, 214], origin: [107, 107], duration: D, loop: true, fps: FPS, bg: "dark",
  options: { r: 104, seed: 5 },
};

export function frame(o) {
  const R = Math.round(o.r) + 4;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  const r = Math.round(o.r), ph = (t / D) % 1;
  const f = Math.floor(ph * N + 1e-6);
  const { BW, TD, K, RIN } = dims(r);
  const flash = f === 9 || f === 10;                 // 맥동이 테에 닿은 2f
  const pu = ease.outQuad(clamp(ph / 0.75));
  const pr = r * 0.12 + (RIN - r * 0.12) * pu;       // 맥동 고리 반경(가운데 → 톱니 안쪽)
  const pulseOn = f <= 8;
  const ri = Math.round(r * 0.5);
  const KD = Math.max(16, Math.round((TAU * ri) / 9));
  const DP = (4 * r) / 12;                            // 진 선 위 흰 알갱이 12개(루프 한 번에 한 칸 흐름)
  const R = r + 3;

  // 진 선(마름모) 위인가: 0 아님 · 1 금 · 2 흰 알갱이(동 → 남 → 서 → 북으로 흐름)
  const onDia = (x, y) => {
    if (Math.abs(Math.abs(x) + Math.abs(y) - r) >= 0.5) return 0;
    if (Math.hypot(x, y) > RIN) return 0;
    const s = diamondS(x, y, r);
    return ((s - ph * DP) % DP + DP) % DP < 4 ? 2 : 1;
  };

  p.shade(-R, -R, R, R, (x, y) => {
    const d = Math.hypot(x, y), a = Math.atan2(y, x), e = r - d;
    const sc = SECT_COL[sector(a)];
    // ── 테: 먹 받침 · 판정 끝 금 · 띠 · 금 · 먹 ──
    if (e < -1.5) return;
    if (e < -0.5) return NC.OUT;
    if (e < 0.5) return flash ? NC.W : NC.C;
    if (e < 0.5 + BW) {
      // 띠: 방위 색. 방위 경계(45°)에 금 못 2px
      const da = Math.abs(((a / (Math.PI / 2)) % 1 + 1) % 1 - 0.5) * (Math.PI / 2) * d;   // 경계까지 호 길이
      if (da < 1.0) return NC.C;
      return sc;
    }
    if (e < 1.5 + BW) return flash ? NC.W : NC.C;
    if (e < 2.5 + BW) return NC.OUT;
    // ── 화염각 톱니(대칭 삼각, 루프 한 번에 한 칸) ──
    const eT = e - (2.5 + BW);
    const s = (((a + Math.PI) / TAU) * K + ph) % K;
    const ti = Math.floor(s), q = s - ti;
    const h = TD * (1 - Math.abs(2 * q - 1));
    if (eT < h) {
      if (ti % 2 === 0 && eT >= TD - 3) return NC.C;     // 하나 건너 톱니 끝 금
      return sc;
    }
    if (eT < h + 1 && h > 0.8) return NC.OUT;            // 톱니 안쪽 먹 테
    // ── 맥동: 흰 줄(앞) + 금 줄(2px 뒤), 4px 선 · 2px 틈 ──
    if (pulseOn) {
      const seg = Math.floor(((a + Math.PI) / TAU) * Math.max(18, Math.round((TAU * pr) / 6)) * 3);
      if (Math.abs(d - pr) < 0.5 && seg % 3 !== 2) return NC.W;
      if (Math.abs(d - (pr - 2)) < 0.5 && seg % 3 !== 2 && pr > r * 0.2) return NC.C;
    }
    // ── 진 마름모 금 선 + 아래 먹 그림자 1px ──
    const dk = onDia(x, y);
    if (dk) return dk === 2 ? NC.W : NC.C;
    if (onDia(x, y - 1)) return NC.OUT;
    // ── 십자: 가운데(무당 몸 밖)에서 안고리 너머 기둥 쪽으로, 방위 색 1px + 흰 알갱이(바깥으로 흐름) ──
    const ax = Math.abs(x), ay = Math.abs(y);
    const along = ay < 0.6 ? ax : ax < 0.6 ? ay : -1;
    if (along > r * 0.24 && along < RIN) {
      const span = RIN - r * 0.24;
      const u = (along - r * 0.24) / span;
      const bead = ((u - ph) % 0.5 + 0.5) % 0.5;           // 루프 한 번에 알갱이 두 개가 기둥까지
      if (bead < 6 / span) return NC.W;
      return sc;
    }
    // ── 안고리(0.5r): 방위 색 점선, 반대로 돎 ──
    if (Math.abs(d - ri) < 0.5) {
      const s2 = (((a + Math.PI) / TAU) * KD - ph * 2 + KD * 4) % KD;
      if (s2 % 1 < 0.55) return sc;
    }
  });

  // ── 안고리 마름모 표 넷(방위 색 · 흰 속 · 먹 테) ──
  for (let k = 0; k < 4; k++) {
    const ang = (k * Math.PI) / 2;
    const cx = Math.round(Math.cos(ang) * ri), cy = Math.round(Math.sin(ang) * ri);
    for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) {
      const m = Math.abs(dx) + Math.abs(dy);
      if (m === 4) p.px(cx + dx, cy + dy, NC.OUT);
      else if (m <= 3) p.px(cx + dx, cy + dy, m <= 1 ? NC.W : m === 3 ? NC.C : SECT_COL[k]);
    }
  }
  // ── 기둥 발 받침(테 위 네 방위): 먹 타원 + 금 테 + 방위 색 안 테 ──
  for (let k = 0; k < 4; k++) {
    const ang = (k * Math.PI) / 2;
    const cx = Math.round(Math.cos(ang) * r), cy = Math.round(Math.sin(ang) * r);
    const RX = 9, RY = 4;
    p.shade(cx - RX - 1, cy - RY - 1, cx + RX + 1, cy + RY + 1, (x, y) => {
      const q = Math.hypot((x - cx) / (RX + 0.5), (y - cy) / (RY + 0.5));
      if (q > 1.18) return;
      if (q > 1.0) return NC.OUT;
      if (q > 0.78) return flash ? NC.W : NC.C;
      if (q > 0.56) return SECT_COL[k];
      return NC.OUT;
    });
  }
  // ── 테를 도는 반짝임 넷(흰 십자 + 금 끝) ──
  for (let k = 0; k < 4; k++) {
    const g = Math.PI / 4 + (k * TAU) / 4 + ph * (TAU / 4);
    const gx = Math.round(Math.cos(g) * r), gy = Math.round(Math.sin(g) * r);
    p.px(gx, gy, NC.W);
    for (let j = 1; j <= 2; j++) {
      const c = j === 1 ? NC.W : NC.C;
      p.px(gx + j, gy, c); p.px(gx - j, gy, c); p.px(gx, gy + j, c); p.px(gx, gy - j, c);
    }
  }
}
