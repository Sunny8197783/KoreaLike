// 오방기(M7) 공용: 오방색 색 묶음 + 화염각(불꽃 톱니) 모양.
// 색 묶음 {OUT 먹 외곽, D 그늘, M 몸, L 밝은 테, H 번쩍, A 강조(깃 화염각·창끝)} — 시트당 6색 안.
import { hex } from "../../vendor/pixelfx/src/core/index.js";

export const OB = {
  // 청(동): 청 램프는 '적 탄' 색이라 큰 면 없이 선·톱니로만 쓴다.
  cheong: { OUT: hex("#1a1a1a"), D: hex("#1b3a70"), M: hex("#2a5caa"), L: hex("#5f93de"), H: hex("#a9caf5"), A: hex("#f5d66b") },
  // 적(남)
  jeok: { OUT: hex("#1a1a1a"), D: hex("#8c1f22"), M: hex("#c8322d"), L: hex("#e4604f"), H: hex("#f4a183"), A: hex("#f5d66b") },
  // 황(중앙): 강조는 적
  hwang: { OUT: hex("#1a1a1a"), D: hex("#a97c1b"), M: hex("#e8b931"), L: hex("#f5d66b"), H: hex("#fff1b8"), A: hex("#c8322d") },
  // 백(서): 예약 백(bk)은 흰 무구만 — allow_white
  baek: { OUT: hex("#1a1a1a"), D: hex("#b29d76"), M: hex("#d6cfc1"), L: hex("#f2ece0"), H: hex("#f2ece0"), A: hex("#f5d66b") },
  // 흑(북): 어두운 바닥에서 보이도록 보랏빛 먹 띠 + 한지 테 선(RIM)
  heuk: { OUT: hex("#1a1a1a"), D: hex("#2f2840"), M: hex("#3f3654"), L: hex("#544a6b"), H: hex("#d2c19c"), A: hex("#f5d66b"), RIM: hex("#d2c19c") },
};
export const ORDER = ["cheong", "jeok", "hwang", "baek", "heuk"];
export const WOOD = hex("#857154");   // hj1 깃대

/** 화염각 톱니 하나의 깊이(0..1 안에서 u): 비대칭 불꽃(한쪽으로 휜 삼각) — 0 에서 0, 끝에서 0. */
export function flame(u, curl = 0.62) {
  return u < curl ? u / curl : (1 - u) / (1 - curl);
}
