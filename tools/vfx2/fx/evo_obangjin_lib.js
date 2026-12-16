// 오방진(진화, M7) 공용: 오방 나침 색 · 진 도형(판정 원 · 안에 그린 마름모 진 · 십자) · 화염각 톱니.
// 바탕 무구 오방기(obanggi_zone.js · obanggi_flag.js)의 그림말을 그대로 잇고, 진화는 금 테를 두 겹으로 두르고
// 다섯 기둥(동 · 남 · 서 · 북 · 가운데)을 잇는 진 선을 더한다. 바탕 파일은 고치지 않는다(이 파일만 진화 전용).
// 동쪽 색: 청 램프(ch)는 '적 탄' 색이라(design/19 §5.2 F) 오방진 동쪽은 청록(cr)으로 그린다 — 기둥에 색 곱(PILLAR_EAST_TINT)을 걸지 않는다.
import { hex, TAU } from "../../vendor/pixelfx/src/core/index.js";

// 장판·발동(나침) 6색: 먹 · 동 청록 · 남 적 · 가운데 황(금) · 서 백 · 북 먹 보라
export const NC = {
  OUT: hex("#1a1a1a"), E: hex("#55b8aa"), S: hex("#c8322d"), C: hex("#e8b931"), W: hex("#f2ece0"), N: hex("#544a6b"),
};

/** 방위(화면 각: x 오른쪽 = 동, y 아래 = 남) → 0 동 · 1 남 · 2 서 · 3 북 */
export function sector(a) {
  return ((Math.round(a / (Math.PI / 2)) % 4) + 4) % 4;
}
export const SECT_COL = [NC.E, NC.S, NC.W, NC.N];
export function sectorCol(a) { return SECT_COL[sector(a)]; }

/** 판정 반경 r 에 맞춘 테 치수: 띠 두께 BW · 톱니 깊이 TD · 톱니 수 K(짝수) · 안쪽 진 선이 닿는 반경 RIN */
export function dims(r) {
  const BW = r >= 120 ? 5 : 4;
  const TD = Math.max(6, Math.min(12, Math.round(r * 0.08)));
  const K = Math.max(16, Math.round((TAU * r) / 11) & ~1);
  const RIN = r - (BW + 3) - TD - 3;       // 테(먹 · 금 · 띠 · 금 · 먹) + 톱니 + 2px 여백 안쪽
  return { BW, TD, K, RIN };
}

/**
 * 마름모 진(네 방위 기둥을 잇는 선 |x|+|y| = r)의 둘레 위치 s(동 → 남 → 서 → 북, 시계 방향) — 흐르는 마디용.
 * 픽셀 가운데(.5)에서 |x|+|y| 는 정수 → 1px 계단 대각선이 깨끗하다.
 */
export function diamondS(x, y, r) {
  if (x > 0 && y >= 0) return y;
  if (x <= 0 && y > 0) return r - x;
  if (x < 0 && y <= 0) return 2 * r - y;
  return 3 * r + x;
}

/** 기둥 자리(오방 배치) — arch_drop_zone.gd OBANG_OFFS 와 같은 순서: 청 동 · 적 남 · 황 가운데 · 백 서 · 흑 북 */
export const PILLAR_AT = [[1, 0], [0, 1], [0, 0], [-1, 0], [0, -1]];
