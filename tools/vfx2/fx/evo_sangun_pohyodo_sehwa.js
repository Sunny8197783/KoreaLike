// 산군포효도(山君咆哮圖, 호작도 진화) 족자(M7, fx_prop 제안 id vfx_sangun_sehwa): 호작도 세화 족자(hojakdo_sehwa.js)의 큰 판.
// 같은 자리·같은 박자(0~2f 풀림 → 3f 포효 → 4~12f 노려봄 → 13~15f 말림)를 지키되, 폭 16 → 22px, 붉은 비단 테 → 금 비단 테 + 황백 꼭지,
// 그림은 '산군(山君)' — 위엔 먹 산봉우리 셋과 붉은 해, 아래엔 앞을 노려보는 큰 범 얼굴(이마 王 줄무늬).
// 3f 포효: 범이 입을 쩍 벌리고(붉은 입 · 한지 송곳니) 눈이 황백으로 번쩍, 족자 둘레 금 빛살 10줄 + 황 윤곽 + 1px 튀어 오름,
// 4~6f 입 양옆으로 금 울림 호 ')' '(' 가 두 겹 퍼짐 → 7f 부터 입을 반쯤 다물고 노려봄(4f 마다 눈 반짝).
// 피벗 = 아래 축목 가운데 아래(족자 밑동) — hojakdo_sehwa 와 같은 기준. 6색: 먹 · 적 어둠 · 한지 · 황 · 황 어둠 · 황백.
import { hex } from "../../vendor/pixelfx/src/core/index.js";

const FPS = 20, N = 16, REL = 3;
const PAL = { k: "#1a1a1a", r: "#8c1f22", p: "#e9dcc0", y: "#e8b931", d: "#a97c1b", h: "#fff1b8" };
const C = Object.fromEntries(Object.entries(PAL).map(([k, v]) => [k, hex(v)]));

export const meta = {
  name: "Sangun pohyodo scroll (evo, M7)",
  desc: "Evolved tiger scroll behind the shaman's head: a wider gold-mounted hanging painting of the mountain lord (ink peaks, red sun, a big frontal striped tiger face). Unrolls in the wind-up, the tiger opens its jaws and roars with flashing eyes, ten gold rays and twin echo arcs, glares, then rolls up.",
  tags: ["nk2", "weapon_red", "evolution", "prop", "fear", "one-shot"], size: [48, 56], origin: [24, 50], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 5 },
};

// 그림 면 16×26. e = 눈 흰자, o = 동공, M = 입(벌림/다묾 줄이 따로).
const TOP = [
  "ppppppppppprrppp",
  "pppppppppprrrrpp",
  "pppppppppprrrrpp",
  "pppppkppppprrppp",
  "ppppkdkppppppppp",
  "pppkdpdkpppkpppp",
  "ppkdpppdkpkdkppp",
  "pkdppppkdkdppkpp",
  "kdppppkppdppppdk",
  "pppppkppppkppppp",
];
const FACE = [
  "pkkppppppppppkkp",
  "kyrkkkkkkkkkkryk",
  "kyykyyykkyyykyyk",
  "kkyyykyyyykyyykk",
  "kyyyyykkkkyyyyyk",
  "kykyyyyyyyyyykyk",
  "kyeeeekyykeeeeyk",
  "kyeoeekyykeoeeyk",
  "kyeeekyddykeeeyk",
  "kkyyyyyddyyyyykk",
  "kykyyykddkyyykyk",
];
const MOUTH_SHUT = [
  "kyyykkkkkkkkyyyk",
  "kykyyykddkyyykyk",
  "kkyyykkkkkkyyykk",
  "pkkyyyyyyyyyykkp",
  "ppkkkkkkkkkkkkpp",
];
const MOUTH_OPEN = [
  "kyyykkkkkkkkyyyk",
  "kykkpkrrrrkpkkyk",
  "kkykrrrrrrrrkykk",
  "pkkykpkrrkpkykkp",
  "ppkkkkkkkkkkkkpp",
];
const MOUTH_HALF = [
  "kyyykkkkkkkkyyyk",
  "kykykpkrrkpkykyk",
  "kkyyykkkkkkyyykk",
  "pkkyyyyyyyyyykkp",
  "ppkkkkkkkkkkkkpp",
];
const ROWS = TOP.length + FACE.length + MOUTH_SHUT.length;   // 26

function painting(p, x0, y0, rows, f) {
  const flash = f === REL || f === REL + 1;
  const glare = f > REL + 1 && f < 13;
  const glint = glare && (f - REL) % 4 === 2;
  const mouth = f >= REL && f <= REL + 3 ? MOUTH_OPEN : f > REL + 3 && f < 13 ? MOUTH_HALF : MOUTH_SHUT;
  const art = [...TOP, ...FACE, ...mouth];
  for (let r = 0; r < rows; r++) {
    const row = art[r];
    for (let c = 0; c < 16; c++) {
      let ch = row[c];
      if (ch === "e") ch = flash || glint ? "h" : "p";
      else if (ch === "o") ch = flash ? "h" : "k";
      else if (flash && ch === "y" && r >= TOP.length && r < TOP.length + 6) ch = "y";
      p.px(x0 + c, y0 + r, C[ch]);
    }
  }
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6);
  const shown = f < REL ? [8, 17, 23][f] : f >= 13 ? [18, 9, 1][f - 13] : ROWS;
  const bob = f === REL ? -1 : 0;
  const W = 22, X0 = -11;                         // 족자 폭(먹 테 포함) x −11..10
  // 위 축목 고정(다 풀렸을 때 아래 축목 윗줄 = −2). 위 축목 2줄 + 금 비단 2줄 + 그림 26줄 + 금 비단 2줄.
  const yTop = -2 - ROWS - 6 + bob;
  const Ybot = yTop + shown + 6;
  // 끈(먹 ㅅ 자) + 황백 고리
  p.px(-3, yTop - 1, C.k); p.px(2, yTop - 1, C.k); p.px(-2, yTop - 2, C.k); p.px(1, yTop - 2, C.k);
  p.px(-1, yTop - 3, C.d); p.px(0, yTop - 3, C.d);
  // 위 축목(먹 + 황백 꼭지 2px)
  for (let x = X0 - 2; x <= X0 + W + 1; x++) {
    const cap = x <= X0 - 1 || x >= X0 + W;
    p.px(x, yTop, cap ? C.h : C.k);
    p.px(x, yTop + 1, cap ? C.y : C.k);
  }
  // 몸통: 먹 테(x0, x21) · 금 비단 2칸(x1 황, x2 황 어둠 / 맞은편 대칭) · 그림 16칸
  const y0 = yTop + 2;
  for (let y = y0; y < Ybot; y++) {
    p.px(X0, y, C.k); p.px(X0 + W - 1, y, C.k);
    p.px(X0 + 1, y, C.y); p.px(X0 + W - 2, y, C.y);
    p.px(X0 + 2, y, C.d); p.px(X0 + W - 3, y, C.d);
  }
  for (let x = X0 + 1; x < X0 + W - 1; x++) {
    const edge = x === X0 + 1 || x === X0 + W - 2;
    p.px(x, y0, C.y); p.px(x, y0 + 1, edge ? C.y : C.d);
    p.px(x, Ybot - 1, C.y); p.px(x, Ybot - 2, edge ? C.y : C.d);
  }
  // 그림 면
  painting(p, X0 + 3, y0 + 2, Math.max(0, Math.min(shown, ROWS)), f);

  // 아래 축목(말린 종이 두께 = 굵은 먹 2줄, 황백·황 꼭지)
  for (let x = X0 - 2; x <= X0 + W + 1; x++) {
    const cap = x <= X0 - 1 || x >= X0 + W;
    p.px(x, Ybot, cap ? C.h : C.k);
    p.px(x, Ybot + 1, cap ? C.y : C.d);
  }
  // 포효: 족자 둘레 금 빛살 10줄(3f 길게 황백 머리, 4f 짧게 끊어져 밖으로) + 3f 황 윤곽
  if (f === REL || f === REL + 1) {
    const cx = -0.5, cy = (yTop + Ybot) / 2, hw = W / 2 + 1, hh = (Ybot - yTop) / 2 + 1;
    const rays = [[1, 0, 0], [-1, 0, 0], [0, -1, 0], [1, -1, 0], [-1, -1, 0], [1, 1, 0], [-1, 1, 0], [1, 0, -0.5], [-1, 0, -0.5], [1, 0, 0.5], [-1, 0, 0.5]];
    for (const [dx, dy, yo] of rays) {
      if (dx === 0 && dy === 0) continue;
      const diag = dx !== 0 && dy !== 0;
      const sx = cx + dx * (hw + (diag ? 0 : 1)), sy = cy + dy * (hh + (diag ? 0 : 1)) + yo * hh;
      const L = f === REL ? (diag ? 5 : yo ? 4 : 6) : 3, off = f === REL ? 0 : 4;
      for (let k = 0; k < L; k++) {
        const x = sx + dx * (k + off), y = sy + dy * (k + off);
        p.px(x, y, k === L - 1 ? (f === REL ? C.h : C.y) : f === REL ? C.y : C.d);
      }
    }
    if (f === REL) {
      for (let y = yTop; y <= Ybot + 1; y++) { p.px(X0 - 1, y, C.y); p.px(X0 + W, y, C.y); }
      for (let x = X0 - 1; x <= X0 + W; x++) if (Math.abs(x + 0.5) > 3) p.px(x, yTop - 1, C.y);
    }
  }
  // 포효 울림: 4~6f 입 높이 양옆으로 금 호 두 겹 ')' '(' 가 밖으로 밀려 나감
  if (f >= REL + 1 && f <= REL + 3) {
    const my = Ybot - 6, k = f - REL - 1;
    for (let j = 0; j < 2; j++) {
      const dx0 = W / 2 + 3 + k * 3 + j * 3;
      const h = 3 + k + j;
      const col = j === 0 ? (k === 0 ? C.h : C.y) : C.d;
      if (k === 2 && j === 1) continue;
      for (let yy = -h; yy <= h; yy++) {
        const bend = Math.round((yy * yy) / (h * 2.2));
        p.px(-0.5 + dx0 - bend, my + yy, col);
        p.px(-0.5 - dx0 + bend - 1, my + yy, col);
      }
    }
  }
}
