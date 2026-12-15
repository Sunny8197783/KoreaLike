// 철질려 마름쇠(M7 재제작, 바닥 소품 루프): 바닥에 깔린 네 가시 쇠마름쇠 한 개. 세 가시는 땅을 딛고 한 가시는 하늘로 선다.
// 날끝 네 개가 붉게 달아 숨쉬듯 맥동하고(백열 → 적 → 백열), 한 번씩 선 가시를 타고 쇠 반짝임이 오른다.
// 원점 = 판정 중심(땅). 크기 사다리 o.r = 실제 판정 반경(px) — 가시 길이가 반경을 따라 커진다(레벨·도량이 오르면 마름쇠가 커진다).
import { clamp, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, caltropL, caltropGeom, drawCaltrop } from "./cheoljillyeo_lib.js";

const FPS = 8, N = 8;

export const meta = {
  name: "Cheoljillyeo caltrop (M7)",
  desc: "Four-spike iron caltrop resting on three points with one spike standing up; the four tips glow red-hot and breathe, a steel glint climbs the standing spike once a loop.",
  tags: ["nk2", "weapon_red", "prop", "loop"], size: [32, 32], origin: [16, 18], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 11, seed: 3 },
};

export function frame(o) {
  const L = caltropL(o.r), w = Math.ceil(L + 4), up = Math.ceil(L * 1.35 + 3);
  return { size: [w * 2 + 1, up + Math.ceil(L * 0.7) + 4], origin: [w, up] };
}

export function draw(p, t, o) {
  const L = caltropL(o.r);
  const g = caltropGeom(L);
  const f = Math.floor(t * FPS + 1e-6) % N;
  // 맥동: 0..7 → 달기 정도
  const heat = [1, 0.8, 0.55, 0.3, 0.2, 0.3, 0.55, 0.8][f];
  const glint = f >= 3 && f <= 5 ? [0.25, 0.55, 0.85][f - 3] : -1;
  drawCaltrop(p, 0, 0, g, { heat, glint });
}
