// 오방진 기둥 서 있음(진화, M7): 기둥이 선 뒤 수명 내내 도는 루프(8f, 10fps). 그림은 evo_obangjin_pillar.js(drawIdle) 와 같다 —
// 오르는 시트(rise)의 마지막 프레임 = 이 시트 0f, 그래서 rise → idle 로 이어 그리면 끊김이 없다. 원점 = 깃대 발.
import { IDLE, drawIdle } from "./evo_obangjin_pillar.js";

export const meta = {
  name: "Obangjin pillar idle (evo, M7)",
  desc: "The standing five-direction banner of the Obangjin formation, looping: the cloth ripples, the tassel swings, motes in the banner colour climb the gilded pole and the spear tip glints once a loop.",
  tags: ["nk2", "prop", "weapon_white", "evolution", "flag", "loop"], size: [40, 64], origin: [11, 61], duration: IDLE.D, loop: true, fps: IDLE.FPS, bg: "dark",
  options: { color: "jeok", seed: 7 },
};

export function draw(p, t, o) {
  drawIdle(p, t % IDLE.D, o, true);
}
