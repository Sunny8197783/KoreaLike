// 오방기 장판(M7 재제작): 깃발이 꽂힌 자리 = 판정 원. 반경 o.r = 실제 판정 반경(크기 사다리), 지속 내내 루프.
// 그림 중심 = 판정 중심 = 깃대 발. 속은 비우고(잡귀·바닥이 보이게) 테로 범위를 말한다.
//  테   : 판정 끝 1px 밝은 선(정확히 r) + 바깥 먹 받침 + 안쪽으로 화염각(깃발 테와 같은 불꽃 톱니) 띠가 천천히 돈다.
//         톱니 하나 건너 끝이 강조색(금). 루프 한 번에 톱니 한 칸 → 이음매 없음.
//  맥동 : 깃대 발에서 테까지 퍼지는 밝은 물결 고리(힘이 퍼진다) → 테에 닿는 순간 테 전체가 번쩍.
//  안   : 0.55r 점선 안고리(테와 반대로 돎) + 네 방위 마름모 표 + 깃대 발 받침 고리. 테를 도는 반짝임 둘.
// o.color: cheong · jeok · hwang · baek · heuk = 그 깃발 색 한 가지 / "obang" = 다섯 색 나침반(동 청 · 남 적 · 서 백 · 북 흑 · 가운데 황).
// 6색: 먹 · 그늘 · 몸 · 빛 · 번쩍 · 강조 (obang: 먹 · 청 · 적 · 황 · 백 · 연황).
import { hex, clamp, TAU, ease } from "../../vendor/pixelfx/src/core/index.js";
import { OB } from "./obanggi_common.js";

const FPS = 8, N = 12, D = N / FPS;

export const meta = {
  name: "Obanggi zone (M7)",
  desc: "Five-direction banner ground mark at the true hit radius: a bright 1px edge on the hit circle with a slowly turning flame-tooth border matching the banner, a pulse that runs from the flagpole out to the edge and flashes it, a counter-turning dashed inner ring, four compass diamonds and two glints running round the rim.",
  tags: ["nk2", "zone", "weapon_white", "flag", "loop"], size: [140, 140], origin: [70, 70], duration: D, loop: true, fps: FPS, bg: "dark",
  options: { r: 66, color: "jeok", seed: 5 },
};

export function frame(o) {
  const R = Math.round(o.r) + 3;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const OBANG = {
  OUT: hex("#1a1a1a"), E: hex("#5f93de"), S: hex("#c8322d"), C: hex("#e8b931"), W: hex("#f2ece0"), N: hex("#544a6b"),
};
// 방위 → 색(화면: x 오른쪽 = 동, y 아래 = 남)
function sectorCol(a) {
  const k = ((Math.round(a / (Math.PI / 2)) % 4) + 4) % 4;   // 0 동, 1 남, 2 서, 3 북
  return [OBANG.E, OBANG.S, OBANG.W, OBANG.N][k];
}

// 흑 장판 전용 색(검토 12-16): 깃발 흑(먹 보라 2f2840~544a6b)을 그대로 쓰면 어두운 바닥(#3a3630 언저리)에서 띠·톱니가 묻혀
// Lv1(깃발 하나) 다섯 번에 한 번은 범위가 안 보였다 → 판정 끝 연한 한지 선 + 띠 안쪽 한지 선(띠를 두 줄로 가둔다) + 밝은 먹 보라 띠·톱니.
// 백(꽉 찬 흰 띠)과는 '어두운 띠를 두 흰 선이 가둔다'로 구별된다. 6색: 먹 · 먹 보라 3f3654 · 544a6b · 한지 d2c19c · e9dcc0 · 금.
const ZHEUK = {
  OUT: hex("#1a1a1a"), D: hex("#3f3654"), M: hex("#544a6b"), L: hex("#d2c19c"), H: hex("#e9dcc0"), A: hex("#f5d66b"),
  RIM: hex("#e9dcc0"), FRAME: hex("#d2c19c"), RING: hex("#544a6b"), DF: hex("#544a6b"), DM: hex("#3f3654"), DC: hex("#e9dcc0"),
};

export function draw(p, t, o) {
  const r = o.r, ph = (t / D) % 1;
  const obang = o.color === "obang";
  const C = obang ? null : o.color === "heuk" ? ZHEUK : OB[o.color] || OB.jeok;
  const OUT = obang ? OBANG.OUT : C.OUT;
  // 역할 → 색(obang 은 테·맥동 = 황, 번쩍 = 백, 띠·톱니 = 방위 색)
  const col = (role, a) => {
    if (!obang) return C[role];
    if (role === "H") return OBANG.W;
    if (role === "L" || role === "A" || role === "D") return OBANG.C;
    return sectorCol(a);
  };

  const K = Math.max(14, Math.round((TAU * r) / 12) & ~1);   // 톱니 수(짝수: 하나 건너 강조)
  const TD = clamp(Math.round(r * 0.08), 4, 9);              // 톱니 깊이
  const BW = r >= 80 ? 3 : 2;                                 // 띠 두께(테 선 안쪽)
  // 맥동: 깃대 발 → 테
  const pu = ease.outQuad(clamp(ph / 0.8));
  const pr = lerp0(r * 0.1, r - 2, pu);
  const flash = ph >= 0.8 && ph < 0.92;                        // 테에 닿은 순간
  const rIn = Math.round(r * 0.55);
  const KD = Math.max(12, Math.round((TAU * rIn) / 8));        // 안고리 점선 마디(4px 선 + 4px 틈)
  const glints = [0, 0.5].map((k) => -Math.PI / 2 + TAU * ((ph * 0.5 + k) % 1));

  const R = Math.round(r) + 2;
  p.shade(-R, -R, R, R, (x, y) => {
    const d = Math.hypot(x, y), a = Math.atan2(y, x);
    const e = r - d;                     // 테에서 안쪽 거리
    // ── 테: 바깥 먹 받침 + 판정 끝 1px ──
    if (e < -1.5) return;
    if (e < -0.5) return OUT;
    if (e < 0.5) return flash ? col("H", a) : obang ? OBANG.C : C.RIM || C.L;
    // ── 띠 ──
    if (e < 0.5 + BW) {
      if (flash) return col("L", a);
      if (!obang && e >= BW - 0.5) return C.FRAME || C.D;   // 띠 안쪽 그늘 1px(흑: 한지 선)
      return obang ? sectorCol(a) : C.M;
    }
    // ── 화염각 톱니(대칭 삼각, 루프 한 번에 한 칸 돎) ──
    const s = (((a + Math.PI) / TAU) * K + ph) % K;
    const ti = Math.floor(s), q = s - ti;
    const h = TD * (1 - Math.abs(2 * q - 1));
    const eT = e - (0.5 + BW);
    if (eT < h) {
      if (ti % 2 === 0 && eT >= TD - 2.6) return col("A", a);   // 하나 건너 톱니 끝 = 강조색
      if (obang) return sectorCol(a);
      return q < 0.5 ? (flash ? C.L : C.M) : C.D;
    }
    if (eT < h + 1 && h > 0.8) return OUT;             // 톱니 안쪽 먹 테
    // 장판 가장자리 겹선: 톱니 골보다 2px 안, 실선
    if (Math.abs(eT - (TD + 2)) < 0.5) return obang ? OBANG.C : C.D;
    // ── 맥동 고리(4px 선 + 2px 틈) ──
    if (ph < 0.84 && Math.abs(d - pr) < 0.5) {
      const kk = Math.floor(((a + Math.PI) / TAU) * Math.max(12, Math.round((TAU * pr) / 6)) * 3);
      if (kk % 3 !== 2) return col("L", a);
    }
    // ── 안고리(반대로 돎) ──
    if (Math.abs(d - rIn) < 0.5) {
      const s2 = (((a + Math.PI) / TAU) * KD - ph * 2 + KD * 4) % KD;
      if (s2 % 1 < 0.5) return obang ? OBANG.C : C.RING || C.D;
    }
    // ── 깃대 발 받침 고리 ──
    if (Math.abs(d - 4.5) < 0.5) return obang ? OBANG.C : C.RING || C.D;
  });

  // ── 네 방위 마름모(안고리 위): 동 · 남 · 서 · 북 ──
  for (let k = 0; k < 4; k++) {
    const a = (k * Math.PI) / 2;
    const cx = Math.round(Math.cos(a) * rIn), cy = Math.round(Math.sin(a) * rIn);
    const fill = obang ? [OBANG.E, OBANG.S, OBANG.W, OBANG.N][k] : C.DF || C.L;
    const core = obang ? OBANG.C : C.DC || C.H;
    for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) {
      const m = Math.abs(dx) + Math.abs(dy);
      if (m === 4) p.px(cx + dx, cy + dy, OUT);
      else if (m <= 3) p.px(cx + dx, cy + dy, m <= 1 ? core : m === 3 && !obang ? C.DM || C.M : fill);
    }
  }
  // ── 테를 도는 반짝임 둘 ──
  for (const g of glints) {
    const gx = Math.round(Math.cos(g) * r), gy = Math.round(Math.sin(g) * r);
    const H = col("H", g), L = obang ? OBANG.C : C.L;
    p.px(gx, gy, H);
    for (let k = 1; k <= 2; k++) {
      const c = k === 1 ? H : L;
      p.px(gx + k, gy, c); p.px(gx - k, gy, c); p.px(gx, gy + k, c); p.px(gx, gy - k, c);
    }
  }
}

function lerp0(a, b, t) { return a + (b - a) * t; }
