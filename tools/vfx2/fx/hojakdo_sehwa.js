// 호작도 세화 족자(M7 재제작, fx_prop): 등 뒤 머리 위에 걸리는 까치호랑이 족자. 0~2f 위 축목에서 아래로 풀림(선딜 0.15초)
// → 3f 파동 순간 범 눈이 황백으로 번쩍 + 족자 둘레 금 빛살 8줄 + 1px 튀어 오름 → 4~12f 노려보는 눈(동공이 세로 틈으로) 반짝
// → 13~15f 아래 축목이 말려 올라가며 걷힘. 그림: 붉은 비단 테 · 한지 바탕 · 솔가지와 까치 · 줄무늬 범 얼굴 · 붉은 낙관.
// 피벗 = 아래 축목 가운데 아래(족자 밑동). 6색: 먹 · 적 어둠 · 한지 · 황 · 황 어둠 · 황백.
import { hex } from "../../vendor/pixelfx/src/core/index.js";

const FPS = 20, N = 16, REL = 3;
const PAL = { k: "#1a1a1a", r: "#8c1f22", p: "#e9dcc0", y: "#e8b931", d: "#a97c1b", h: "#fff1b8" };
const C = Object.fromEntries(Object.entries(PAL).map(([k, v]) => [k, hex(v)]));

export const meta = {
  name: "Hojakdo sehwa scroll (M7)",
  desc: "Hanging magpie-and-tiger New Year painting behind the shaman's head: unrolls during the wind-up, the tiger's eyes flash with eight gold rays on the fear wave, glares, then rolls up.",
  tags: ["nk2", "weapon_red", "prop", "fear", "one-shot"], size: [36, 44], origin: [18, 38], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 5 },
};

// 그림 면(12×20): 한지 바탕 위 솔가지·까치(위), 범 얼굴(아래). e = 눈 흰자(번쩍일 때 황백), o = 동공.
const ART = [
  "pppppppppppp",
  "ppppppppkkpp",
  "pppppppkkkkp",
  "ddpppppkpkkk",
  "pdkkkkkkkkpp",
  "pppdpdpppppp",
  "pkkppppppkkp",
  "kdykppppkydk",
  "kyyykkkkyyyk",
  "kyykykkykyyk",
  "kykkkyykkkyk",
  "keeekyykeeek",
  "keoekyykeoek",
  "keeekyykeeek",
  "kyyyyddyyyyk",
  "kkyykddkyykk",
  "kpyppkkppypk",
  "pkppkppkppkp",
  "ppkkkkkkkkpr",
  "pppppppppppr",
];

function painting(p, x0, y0, rows, f) {
  const flash = f === REL || f === REL + 1;       // 번쩍: 눈 전체 황백(동공도 빛에 묻힘)
  const glare = f > REL + 1 && f < 14;            // 노려봄: 눈이 황으로 타오르고 먹 동공, 4f 마다 황백 반짝
  const glint = glare && (f - REL) % 4 === 2;
  for (let r = 0; r < rows; r++) {
    const row = ART[r];
    for (let c = 0; c < 12; c++) {
      let ch = row[c];
      if (ch === "e") ch = flash || glint ? "h" : "p";
      else if (ch === "o") ch = flash ? "h" : "k";
      p.px(x0 + c, y0 + r, C[ch]);
    }
  }
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6);
  // 펼친 줄 수(그림 면 20줄 중): 0~2f 풀림, 13~15f 말림
  const shown = f < REL ? [6, 13, 18][f] : f >= 13 ? [14, 7, 1][f - 13] : 20;
  const bob = f === REL ? -1 : 0;                 // 번쩍일 때 1px 튀어 오름
  const W = 16, X0 = -8;                          // 족자 폭(먹 테 포함) x −8..7
  // 위 축목은 고정(다 풀렸을 때 아래 축목 윗줄 = −2), 아래 축목이 내려오며 풀린다. 위 축목 2줄 + 비단 1줄 + 그림 + 비단 1줄.
  const yTop = -2 - 20 - 4 + bob;
  const Ybot = yTop + shown + 4;
  // 끈
  p.px(-2, yTop - 1, C.k); p.px(1, yTop - 1, C.k); p.px(-1, yTop - 2, C.k); p.px(0, yTop - 2, C.k);
  // 위 축목(먹 + 붉은 꼭지)
  for (let x = X0 - 1; x <= X0 + W; x++) p.px(x, yTop, x === X0 - 1 || x === X0 + W ? C.r : C.k);
  for (let x = X0; x < X0 + W; x++) p.px(x, yTop + 1, C.k);
  // 몸통: 먹 테(x0, x15) · 붉은 비단(x1, x14 + 위아래 1줄) · 그림 12칸
  const y0 = yTop + 2;
  for (let y = y0; y < Ybot; y++) {
    p.px(X0, y, C.k); p.px(X0 + W - 1, y, C.k);
    p.px(X0 + 1, y, C.r); p.px(X0 + W - 2, y, C.r);
  }
  for (let x = X0 + 2; x < X0 + W - 2; x++) { p.px(x, y0, C.r); p.px(x, Ybot - 1, C.r); }
  // 그림: 풀리는 동안은 위에서부터 보이는 줄만
  painting(p, X0 + 2, y0 + 1, shown, f);
  // 아래 축목(말린 종이 두께 = 굵은 먹 2줄, 붉은 꼭지)
  for (let x = X0 - 1; x <= X0 + W; x++) {
    p.px(x, Ybot, x === X0 - 1 || x === X0 + W ? C.r : C.k);
    p.px(x, Ybot + 1, x === X0 - 1 || x === X0 + W ? C.r : C.d);
  }
  // 번쩍: 족자 둘레 금 빛살 8줄(3f 길게 황백 머리, 4f 짧게 끊어져 밖으로)
  if (f === REL || f === REL + 1) {
    const cx = -0.5, cy = (yTop + Ybot) / 2, hw = W / 2 + 1, hh = (Ybot - yTop) / 2 + 1;
    const rays = [[1, 0], [-1, 0], [0, -1], [0, 1], [1, -1], [-1, -1], [1, 1], [-1, 1]];
    for (const [dx, dy] of rays) {
      const diag = dx !== 0 && dy !== 0;
      const sx = cx + dx * (hw + (diag ? 0 : 1)), sy = cy + dy * (hh + (diag ? 0 : 1));
      const L = f === REL ? (diag ? 4 : 5) : 3, off = f === REL ? 0 : 3;
      for (let k = 0; k < L; k++) {
        const x = sx + dx * (k + off), y = sy + dy * (k + off);
        if (dy === 1 && !diag) continue;                       // 아래(무당 머리 쪽)로는 쏘지 않는다
        p.px(x, y, k === L - 1 ? (f === REL ? C.h : C.y) : f === REL ? C.y : C.d);
      }
    }
    // 테 바깥 황 1px 윤곽(족자가 빛난다)
    if (f === REL) {
      for (let y = yTop; y <= Ybot + 1; y++) { p.px(X0 - 2, y, C.y); p.px(X0 + W + 1, y, C.y); }
      for (let x = X0 - 1; x <= X0 + W; x++) p.px(x, yTop - 1, x === -2 || x === 1 || x === -1 || x === 0 ? C.k : C.y);
    }
  }
}
