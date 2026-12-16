// 만월도 반달 검기(M7 재제작, 진화 투사체 몸통): 월도 날과 같은 금테 붉은 초승달이 진행 방향으로 볼록하게 서서 날아간다.
// 뿔 끝-끝 = 판정 지름(o.r = 판정 반경 16px = wave_width 0.5u). 앞날은 황백 1px 심 + 황 띠, 몸은 적, 등은 적 어둠, 1px 먹 외곽.
// 뒤로 같은 반달 메아리 두 겹(적 실선 · 적 어둠 점선)과 뿔 끝에서 흘러내리는 금 가루. 반짝임이 앞날을 따라 뿔에서 뿔로 흐른다(루프).
// 16 방향: o.angle 마다 화면 격자에서 새로 그린다(회전 그리기 없음). 6색: 먹 #1a1a1a · 적 #8c1f22 #c8322d · 황 #a97c1b #e8b931 #fff1b8.
import { hex, clamp, rand } from "../../vendor/pixelfx/src/core/index.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"),
  GD: hex("#a97c1b"), Y: hex("#e8b931"), YH: hex("#fff1b8"),
};
const FPS = 16, N = 6;

export const meta = {
  name: "Manwoldo crescent wave (M7)",
  desc: "Half-moon sword wave of the evolved crescent glaive: a red crescent with a white-hot gold front edge, horns trailing back, tip-to-tip = hit diameter, two echo crescents and gold dust behind, a glint running horn to horn.",
  tags: ["nk2", "projectile", "weapon_red", "evolution", "loop"], size: [48, 48], origin: [24, 24], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 16, seed: 11 },
};

// 반달 기하(local: x = 진행 방향, y = 옆): 앞 원 A(볼록 앞날) − 뒤 원 B(오목 등). 앞날 꼭대기 x = FA, 뿔 끝 (XT, ±r).
const geom = (r) => {
  const FA = Math.round(r * 0.5);                 // 앞날 꼭대기(판정 중심보다 조금 앞)
  const XT = -Math.round(r * 0.3);                // 뿔 끝 x(뒤로 휜다)
  const T = clamp(Math.round(r * 0.5), 5, 10);    // 가운데 두께
  // A: cx + RA = FA, (XT - cx)^2 + r^2 = RA^2
  const RA = ((FA - XT) ** 2 + r * r) / (2 * (FA - XT));
  const ax = FA - RA;
  const BA = FA - T;                              // 등 꼭대기
  const RB = ((BA - XT) ** 2 + r * r) / (2 * (BA - XT));
  const bx = BA - RB;
  return { FA, XT, T, RA, ax, RB, bx };
};

export function frame(o) {
  const E = Math.ceil(o.r + 7);
  return { size: [E * 2 + 1, E * 2 + 1], origin: [E, E] };
}

export function draw(p, t, o) {
  const r = o.r, seed = o.seed, A = o.angle || 0;
  const cs = Math.cos(A), sn = Math.sin(A);
  p.place(p.tx, p.ty, false, 0);                  // 방향은 여기서 직접(화면 격자) — 반짝임 십자가 늘 화면에 바로 선다
  const toS = (x, y) => [x * cs - y * sn, x * sn + y * cs];
  const f = Math.floor(t * FPS + 1e-6) % N;
  const g = geom(r);
  const E = Math.ceil(r + 7);
  // 반짝임 위치(뿔 → 뿔, 프레임마다 한 칸): v ∈ [-0.85, 0.85]
  const vg = -0.85 + (1.7 * f) / (N - 1);
  const jit = (i) => Math.floor(rand(seed, i, 31 + f) * 2);
  const ech = [
    { s: 4 + jit(1), span: 0.78, col: C.R, dash: false },
    { s: 8 + jit(2) + jit(3), span: 0.46, col: C.RD, dash: false },
  ];

  p.shade(-E, -E, E, E, (x, y) => {
    const lx = x * cs + y * sn, ly = -x * sn + y * cs;
    const dA = Math.hypot(lx - g.ax, ly), dB = Math.hypot(lx - g.bx, ly);
    const dF = g.RA - dA;                          // 앞날에서 안쪽 깊이
    const dK = dB - g.RB;                          // 등에서 안쪽 깊이
    const v = ly / r;
    if (dF >= 0 && dK >= 0) {
      const tip = Math.abs(v) > 0.84;
      if (dF < 1) return tip ? C.Y : C.YH;
      if (dF < 2.1) return Math.abs(v - vg) < 0.16 ? C.YH : tip ? C.R : C.Y;
      if (dK < 1) return C.RD;
      return C.R;
    }
    if (dF > -1.05 && dK > -1.05) return C.OUT;
    // 메아리 반달(앞날 원을 뒤로 민 1px 호) — 본체 뒤에서만
    if (dK < 0) {
      for (let k = 0; k < ech.length; k++) {
        const e = ech[k];
        if (Math.abs(v) > e.span || lx < g.ax - e.s) continue;     // 앞쪽 반원만(뒤쪽 호가 멀리 새지 않게)
        const de = g.RA - Math.hypot(lx - (g.ax - e.s), ly);
        if (de >= 0 && de < 1) {
          if (e.dash && (Math.floor((v + 1) * r * 0.5) + f) % 3 === 0) return;
          return e.col;
        }
      }
    }
  });

  // 금 가루: 두 뿔 끝에서 뒤로 떨어져 나가는 짧은 2px 획 하나씩(프레임마다 밀려나며 식는다) — 점 노이즈 금지
  for (let side = -1; side <= 1; side += 2) {
    const q = ((f + (side > 0 ? 3 : 0)) % N) / (N - 1);           // 0 뿔 → 1 뒤
    if (q > 0.85) continue;
    const bx0 = g.XT - 1 - q * 6;
    const by0 = side * (r - 1 - q * 2);
    const [sx0, sy0] = toS(bx0, by0), [sx1, sy1] = toS(bx0 - 2, by0);
    p.line(sx0, sy0, sx1, sy1, q < 0.35 ? C.Y : C.GD);
  }
  // 앞날 반짝임 십자(앞날 바깥 1px 위): 한 프레임에 하나
  {
    const ly = vg * r;
    const lx = g.ax + Math.sqrt(Math.max(0, g.RA * g.RA - ly * ly)) + 1;
    const [sx, sy] = toS(lx, ly);
    const X = Math.round(sx), Y = Math.round(sy);
    p.px(X, Y, C.YH);
    if (Math.abs(vg) < 0.6) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) p.px(X + dx, Y + dy, C.Y);
  }
}
