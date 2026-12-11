"""synth_sfx.py — 스테이지 1 재설계(M2 전투 피드백·성장 / M4 흑룡) 합성 효과음.

numpy + ffmpeg 만 쓴다(scipy·외부 샘플 없음). 모든 난수는 소리별 고정 시드 → 같은 입력이면 같은 파일(결정적).
렌더 경로: float64 합성 → 정규화(단기 라우드니스 + 피크 상한) → 44.1kHz float WAV → ffmpeg libvorbis OGG(q5, bitexact).

사용(저장소 루트에서):
  python -I tools/synth_sfx.py                    # 전부 렌더 → game/assets/sfx/<id>[__vN].ogg + sfx_index.json 갱신
  python -I tools/synth_sfx.py sfx_kill_tick      # 일부만
  python -I tools/synth_sfx.py --register         # data/audio_sfx.json 에 없는 id 만 덧붙임(기존 항목은 손대지 않음)
  python -I tools/synth_sfx.py --wav-dir DIR      # 중간 WAV 를 DIR 에 남김
  python -I tools/synth_sfx.py --report           # 렌더 없이 새 파일·기준 자산 측정(ffmpeg volumedetect)
그다음: bash tools/sync_data.sh  →  godot --headless --path game --import  →  godot --headless --path game res://tests/sfx_synth_check.tscn

레벨 규칙(tools/audio/build_sfx.py CLASS 와 같은 단기 라우드니스 기준, 피크 상한만 -3 dBFS):
  기존 자산 실측(volumedetect) — 평균 -18 ~ -25 dB, 피크 -1 ~ -8 dBFS. 런타임 버스 트림(audio_buses.gd)이 따로 더해진다:
  SfxPlayer -1 · SfxRed -6(+컴프) · SfxRitual -4(+잔향) · SfxEnemy -9(+컴프). 소리별 목표는 REG 의 lufs 값.
음 높이: 게임 기준음 D(경토리 D E G A B). 상행 화음은 솔장조(G B D — 토리 음 안에서 '장조').
  sfx_kill_tick 은 C6(1046.5Hz) 기준 — 라우터가 pitch_scale = 2^(반음/12) 로 사다리를 올린다(+2 반음 = D6 토리 시작음).
주의: tools/audio/gugak_dsp.modal 은 루프 안에서 phase 인자를 덮어써 둘째 모드부터 주파수가 누적된다(1000+3000Hz → 1000+4000Hz).
  여기서는 쓰지 않고 자체 modal() 을 쓴다.
"""
from __future__ import annotations

import argparse
import json
import os
import struct
import subprocess
import sys
import tempfile

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "audio"))
import gugak_dsp as d  # noqa: E402  (numpy + ffmpeg 전용 DSP: 필터·잔향·라우드니스·리미터)
from gugak_dsp import SR, db, n_of, t_axis  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, ".."))
OUT = os.path.join(ROOT, "game", "assets", "sfx")
INDEX = os.path.join(OUT, "sfx_index.json")
DATA = os.path.join(ROOT, "data", "audio_sfx.json")
FFMPEG = os.environ.get("FFMPEG", "ffmpeg")
PEAK_DB = -3.0
OGG_Q = 5.0
TAG = "합성(tools/synth_sfx.py)"


# ================================================================ 음 높이
def mf(m: float) -> float:
    """MIDI 번호 → Hz."""
    return 440.0 * 2.0 ** ((m - 69.0) / 12.0)


C6 = mf(84)
TORI_PC = (2, 4, 7, 9, 11)  # D E G A B


def tori_range(lo: int, hi: int) -> list:
    return [m for m in range(lo, hi + 1) if m % 12 in TORI_PC]


# ================================================================ 기본 생성기
def rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


def env_pts(n: int, pts, power: float = 1.0) -> np.ndarray:
    """[(초, 값), ...] 꺾은선 엔벨로프."""
    e = np.interp(t_axis(n), [p[0] for p in pts], [p[1] for p in pts])
    return e ** power if power != 1.0 else e


def smooth_noise(n: int, rate: float, r: np.random.Generator) -> np.ndarray:
    """rate Hz 정도로 흔들리는 매끈한 잡음(표준편차 1)."""
    k = max(4, int(n / SR * rate) + 4)
    x = np.interp(np.arange(n), np.linspace(0, n - 1, k), r.standard_normal(k))
    x = d.lowpass(x, max(rate, 1.0), 2)
    return x / (x.std() + 1e-9)


def brown(n: int, r: np.random.Generator) -> np.ndarray:
    """갈색 잡음(낮은 굉음 재료). 선형 추세를 빼고 20Hz 아래를 걷어 낸다."""
    x = np.cumsum(r.standard_normal(n))
    x = x - np.linspace(x[0], x[-1], n)
    x = d.highpass(x, 20, 2)
    return x / (np.abs(x).max() + 1e-9)


def peak1(x: np.ndarray) -> np.ndarray:
    return x / (np.abs(x).max() + 1e-12)


def modal(dur: float, modes, r: np.random.Generator | None = None, phase0: float | None = None,
          bend: float = 0.0, bend_tau: float = 0.01) -> np.ndarray:
    """모달 합성 [(Hz, 진폭, 감쇠초)]. bend: 타격 순간 피치 비(1+bend 에서 1 로 지수 수렴, 음수면 아래에서 올라옴)."""
    n = n_of(dur)
    t = t_axis(n)
    g = (1.0 + bend * np.exp(-t / bend_tau)) if bend else None
    out = np.zeros(n)
    for fr, amp, dec in modes:
        if fr >= 0.45 * SR:
            continue
        ph = r.uniform(0, 2 * np.pi) if (phase0 is None and r is not None) else (phase0 or 0.0)
        arg = (2 * np.pi * np.cumsum(fr * g) / SR + ph) if g is not None else (2 * np.pi * fr * t + ph)
        out += amp * np.sin(arg) * np.exp(-t / dec)
    return out


_TAB: dict = {}


def wt_osc(freq: np.ndarray, harmonics: int = 60, even: float = 1.0, phase0: float = 0.0) -> np.ndarray:
    """대역 제한 톱니(파형표). even<1 이면 짝수 배음을 줄여 속 빈 금관 쪽으로."""
    fmax = float(np.max(freq))
    kmax = max(1, min(harmonics, int(0.45 * SR / max(fmax, 1.0))))
    key = (kmax, round(even, 3))
    if key not in _TAB:
        x = np.arange(4096) / 4096
        tab = np.zeros(4096)
        for k in range(1, kmax + 1):
            tab += (1.0 / k) * (even if k % 2 == 0 else 1.0) * np.sin(2 * np.pi * k * x)
        _TAB[key] = tab / np.abs(tab).max()
    tab = _TAB[key]
    pos = ((phase0 + np.cumsum(freq) / SR) % 1.0) * 4096
    i0 = pos.astype(np.int64) % 4096
    fr = pos - np.floor(pos)
    return tab[i0] * (1 - fr) + tab[(i0 + 1) % 4096] * fr


def fft_filter(x: np.ndarray, magfn) -> np.ndarray:
    """영위상 FFT 필터(시간 불변)."""
    n = len(x)
    nfft = 1 << int(np.ceil(np.log2(max(16, n))))
    f = np.fft.rfftfreq(nfft, 1 / SR)
    H = magfn(f)
    if x.ndim == 1:
        return np.fft.irfft(np.fft.rfft(x, nfft) * H, nfft)[:n]
    return np.stack([np.fft.irfft(np.fft.rfft(x[:, c], nfft) * H, nfft)[:n] for c in range(x.shape[1])], axis=1)


def stft_filter(x: np.ndarray, magfn_t, nfft: int = 2048, hop: int = 512) -> np.ndarray:
    """시간에 따라 변하는 영위상 필터(모노). magfn_t(f[Hz], t[s]) → 크기 응답. 한 창 = 46ms."""
    n = len(x)
    win = np.hanning(nfft + 1)[:-1]
    pad = nfft
    xp = np.concatenate([np.zeros(pad), x, np.zeros(pad + nfft)])
    out = np.zeros(len(xp))
    ws = np.zeros(len(xp))
    f = np.fft.rfftfreq(nfft, 1.0 / SR)
    T = n / SR
    for s in range(0, len(xp) - nfft + 1, hop):
        tc = min(max((s + nfft // 2 - pad) / SR, 0.0), T)
        Y = np.fft.rfft(xp[s:s + nfft] * win) * magfn_t(f, tc)
        out[s:s + nfft] += np.fft.irfft(Y, nfft) * win
        ws[s:s + nfft] += win * win
    return (out / np.maximum(ws, 1e-6))[pad:pad + n]


def band_mag(f: np.ndarray, fc: float, oct_fwhm: float) -> np.ndarray:
    """로그 주파수 가우시안 대역(반치폭 oct_fwhm 옥타브)."""
    oc = np.log2(np.maximum(f, 1.0) / fc)
    return np.exp(-0.5 * (oc / (oct_fwhm / 2.355)) ** 2)


def formant_mag(f: np.ndarray, fm, floor: float = 0.03) -> np.ndarray:
    m = np.full(f.shape, floor)
    for F, B, a in fm:
        m = m + a / (1.0 + ((f - F) / (0.5 * B)) ** 2)
    return m


def lerp_keys(keys, t: float):
    """[(초, [(F,B,a),...]), ...] 사이를 선형 보간."""
    ts = [k[0] for k in keys]
    if t <= ts[0]:
        return keys[0][1]
    if t >= ts[-1]:
        return keys[-1][1]
    i = int(np.searchsorted(ts, t)) - 1
    u = (t - ts[i]) / (ts[i + 1] - ts[i])
    return [tuple(a * (1 - u) + b * u for a, b in zip(fa, fb)) for fa, fb in zip(keys[i][1], keys[i + 1][1])]


def comb_fb(x: np.ndarray, delay_s: float, g: float) -> np.ndarray:
    """되먹임 빗살 필터 y[n] = x[n] + g·y[n-D] — 1/D 배수 공명 = 금속성 울림."""
    D = max(1, int(round(delay_s * SR)))
    y = x.copy()
    for i in range(D, len(y), D):
        seg = y[i:i + D]
        seg += g * y[i - D:i - D + len(seg)]
    return y


def crackle(n: int, r: np.random.Generator, rate: float, band=(1500.0, 7000.0), dens=None, klen: float = 0.0015) -> np.ndarray:
    """튀는 소리(불티·파편·종이 바스락): 포아송 충격 × 짧은 잡음 낟알. dens = 시간별 밀도 배수(길이 n)."""
    k = int(r.poisson(rate * n / SR))
    out = np.zeros(n)
    if k == 0:
        return out
    pos = r.integers(0, n, k)
    amp = r.uniform(0.15, 1.0, k) * r.choice([-1.0, 1.0], k)
    if dens is not None:
        keep = r.uniform(0, 1, k) < np.clip(dens[pos], 0, 1)
        pos, amp = pos[keep], amp[keep] * np.clip(dens[pos[keep]], 0, 1) ** 0.5
    np.add.at(out, pos, amp)
    L = max(8, n_of(klen))
    ker = r.standard_normal(L) * np.exp(-np.arange(L) / (L / 4))
    out = np.convolve(out, ker)[:n]
    return d.bandpass(out, band[0], band[1], 2)


BELL = ((1.0, 1.0, 1.0), (2.0, 0.30, 0.55), (2.76, 0.26, 0.38), (5.40, 0.11, 0.18), (8.93, 0.05, 0.10))


def bell(freq: float, dur: float, decay: float, r: np.random.Generator, bright: float = 1.0, click: float = 0.15) -> np.ndarray:
    """방울·종 배음(1, 2, 2.76, 5.4, 8.93) + 아주 짧은 타격 잡음."""
    n = n_of(dur)
    t = t_axis(n)
    modes = [(freq * q, a * (1.0 if i == 0 else bright), decay * k) for i, (q, a, k) in enumerate(BELL)]
    x = modal(dur, modes, r) * np.clip(t / 0.0012, 0, 1)
    if click > 0:
        x += d.bandpass(r.standard_normal(n), 4000, 12000, 2) * d.env_exp(n, 0.0015) * click
    return x


def sub_drop(dur: float, f_end: float, ratio: float, tau: float, decay: float, attack: float = 0.0015) -> np.ndarray:
    n = n_of(dur)
    return d.pitch_drop_sine(dur, f_end, ratio, tau) * d.env_exp(n, decay, attack)


def fit(x: np.ndarray, dur: float, fout: float) -> np.ndarray:
    """정확한 길이로 자르거나 채우고 끝을 페이드."""
    return d.fade(d.pad_to(x, n_of(dur)), 0.0, fout)


def stereo_pair(fn, seeds) -> np.ndarray:
    """같은 레시피를 시드만 바꿔 좌우로(넓은 상, 모노 합 안전)."""
    return np.stack([fn(rng(seeds[0])), fn(rng(seeds[1]))], axis=1)


# ================================================================ 포효 엔진
def roar_layer(dur: float, f0_pts, amp_pts, fm_keys, r: np.random.Generator, harm: int = 64, even: float = 0.55,
               fry: float = 0.4, rasp: float = 0.3, jitter: float = 0.015, breath: float = 0.3,
               comb_d: float = 0.0031, comb_g: float = 0.6, comb_mix: float = 0.45, vib=(5.5, 0.0)) -> np.ndarray:
    """짐승 성대 근사: 톱니 성문 + 반주기 AM(으르렁 하위 배음) + 거친 떨림 + 성문 동기 숨 잡음
    → 빗살 되먹임(금속 갈림) → 시간 변화 포먼트(모음 쓸림) → 진폭 엔벨로프."""
    n = n_of(dur)
    t = t_axis(n)
    f0 = np.interp(t, [p[0] for p in f0_pts], [p[1] for p in f0_pts])
    jit = smooth_noise(n, 16, r) * jitter + smooth_noise(n, 60, r) * jitter * 0.4
    f = f0 * (1.0 + jit + vib[1] * np.sin(2 * np.pi * vib[0] * t))
    cyc = np.cumsum(f) / SR
    src = wt_osc(f, harm, even)
    src = src * (1.0 + fry * np.sin(np.pi * cyc + 0.3))
    src = src * (1.0 + rasp * 0.6 * smooth_noise(n, 110, r))
    pulse = (0.5 + 0.5 * np.cos(2 * np.pi * cyc)) ** 3
    v = src + r.standard_normal(n) * pulse * breath
    metal = comb_fb(v, comb_d, comb_g)
    v = v + comb_mix * (peak1(metal) * np.abs(v).max() - v)
    v = stft_filter(v, lambda fr, tt: formant_mag(fr, lerp_keys(fm_keys, tt)))
    return peak1(v) * env_pts(n, amp_pts)


def sine_follow(dur: float, f_pts, amp_pts, h2: float = 0.35, h3: float = 0.12) -> np.ndarray:
    """f_pts 를 따라가는 저역 사인(+2·3배음 — 폰·노트북 스피커에서도 '무게'가 들리게)."""
    n = n_of(dur)
    t = t_axis(n)
    f = np.interp(t, [p[0] for p in f_pts], [p[1] for p in f_pts])
    ph = 2 * np.pi * np.cumsum(f) / SR
    return (np.sin(ph) + h2 * np.sin(2 * ph) + h3 * np.sin(3 * ph)) * env_pts(n, amp_pts)


def explosion(dur: float, size: float, r: np.random.Generator) -> np.ndarray:
    """폭발 한 덩어리: 찢는 크랙 + 몸통 잡음 + 구르는 저역 + 하강 서브 + 파편 튐. size 0.3~1."""
    n = n_of(dur)
    t = t_axis(n)
    crack = d.highpass(r.standard_normal(n), 1400, 2) * d.env_exp(n, 0.006 + 0.004 * size, 0.0003)
    body = d.lowpass(r.standard_normal(n), 900 + 500 * (1 - size), 2) * d.env_exp(n, 0.07 + 0.12 * size, 0.0015)
    roll_env = env_pts(n, [(0, 0), (0.012, 0.7), (0.06 + 0.05 * size, 1.0), (dur, 0.0)], 1.6)
    roll = d.lowpass(brown(n, r), 170, 2) * roll_env
    roll = roll * (1.0 + 0.35 * smooth_noise(n, 6, r))
    sub = sub_drop(dur, 30 + 10 * (1 - size), 3.2, 0.035, 0.25 + 0.35 * size, 0.002)
    dens = np.exp(-t / (0.25 + 0.5 * size))
    debris = crackle(n, r, 160 * size + 40, (1200, 6500), dens)
    x = (peak1(crack) * 0.45 + peak1(body) * 0.9 + peak1(roll) * 1.0 + peak1(sub) * 1.0 + peak1(debris) * 0.28)
    return d.saturate(peak1(x) * 0.95, 6.0)


# ================================================================ 마무리·출력
def peak_dbfs(x: np.ndarray) -> float:
    return float(20 * np.log10(np.abs(x).max() + 1e-12))


def finish(x: np.ndarray, lufs: float, peak: float = PEAK_DB, max_gr: float = 3.0) -> np.ndarray:
    """30Hz 고역 통과(DC 포함) → 단기 라우드니스 목표 → 피크 상한(리미터는 최대 max_gr dB 만, 넘치는 몫은 전체 이득으로 낮춤)."""
    x = d.fade(d.highpass(x, 30, 2), 0.0, 0.004)   # 30Hz 아래는 웹·폰 스피커에서 안 들리고 피크만 먹는다
    y = x * db(lufs - d.short_term_max(x))
    pk = peak_dbfs(y)
    if pk > peak + max_gr:
        y = y * db(peak + max_gr - pk)
    if peak_dbfs(y) > peak:
        y = d.limit(y, peak)
    return y


def write_wav(path: str, y: np.ndarray) -> None:
    y = np.ascontiguousarray(np.clip(y, -1, 1).astype("<f4"))
    ch = 1 if y.ndim == 1 else y.shape[1]
    data = y.tobytes()
    hdr = (b"RIFF" + struct.pack("<I", 36 + len(data)) + b"WAVE" + b"fmt " +
           struct.pack("<IHHIIHH", 16, 3, ch, SR, SR * ch * 4, ch * 4, 32) + b"data" + struct.pack("<I", len(data)))
    with open(path, "wb") as fh:
        fh.write(hdr + data)


def encode_ogg(wav: str, ogg: str) -> None:
    subprocess.run([FFMPEG, "-nostdin", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", f"{OGG_Q:g}",
                    "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", ogg], check=True)


def volumedetect(path: str) -> tuple:
    r = subprocess.run([FFMPEG, "-nostdin", "-hide_banner", "-i", path, "-af", "volumedetect", "-f", "null", "-"],
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    mean = mx = float("nan")
    for line in r.stderr.splitlines():
        if "mean_volume:" in line:
            mean = float(line.split("mean_volume:")[1].split()[0])
        elif "max_volume:" in line:
            mx = float(line.split("max_volume:")[1].split()[0])
    return mean, mx


REG: dict = {}  # id → (함수, 등급, 목표 LUFS-S, 설명)


def sfx(sid: str, cls: str, lufs: float, note: str):
    def deco(fn):
        REG[sid] = (fn, cls, lufs, note)
        return fn
    return deco


# ================================================================ M2 — 처치·성장·픽업
KKW = ((1.0, 1.0), (1.52, 0.40), (2.0, 0.55), (2.08, 0.30), (2.63, 0.26), (3.17, 0.20), (3.86, 0.14), (4.61, 0.10), (5.33, 0.07))


def _kill_tick(take: int) -> np.ndarray:
    r = rng(1100 + take)
    dur = 0.062
    n = n_of(dur)
    modes = []
    for i, (q, a) in enumerate(KKW):
        jit = 1.0 if i < 3 else 1.0 + r.uniform(-0.004, 0.004)   # 바닥음·옥타브는 그대로(사다리 음정), 위 배음만 흔든다
        amp = a if i == 0 else a * r.uniform(0.85, 1.15)
        modes.append((C6 * q * jit, amp, 0.034 / (1 + 0.45 * i)))
    tone = modal(dur, modes, r, phase0=np.pi / 2, bend=0.012, bend_tau=0.005)   # 첫 5ms 살짝 높았다가 앉는 금속 '깽'
    click = d.bandpass(r.standard_normal(n), 2500, 9000, 2) * d.env_exp(n, 0.0016)
    x = peak1(tone) * 0.75 + peak1(click) * 0.55
    x = d.lowpass(x, 10000, 4)   # 사다리 +12반음(2배속)에서도 접힘 없이
    x *= env_pts(n, [(0, 1.0), (0.045, 0.55), (dur, 0.0)])
    return d.fade(x, 0.0, 0.012)


@sfx("sfx_kill_tick", "L1", -18.0, "처치 연속음 사다리 한 칸: 꽹과리 결 금속 '깽' 62ms, 기준음 C6(1046.5Hz). 3테이크(바닥음 같음)")
def kill_tick():
    return {"": _kill_tick(0), "__v2": _kill_tick(1), "__v3": _kill_tick(2)}


def _mass_kill(take: int) -> np.ndarray:
    r = rng(1200 + take)
    dur = 0.5
    n = n_of(dur)
    thump = d.saturate(peak1(sub_drop(dur, 54, 2.6, 0.02, 0.085)) * 0.95, 7.0)
    knock = d.bandpass(r.standard_normal(n), 130, 1100, 2) * d.env_exp(n, 0.026, 0.001)
    click = d.highpass(r.standard_normal(n), 3000, 2) * d.env_exp(n, 0.0025)
    air = d.highpass(r.standard_normal(n), 5500, 2) * env_pts(n, [(0, 0), (0.008, 1), (0.18, 0.25), (dur, 0)])
    low = d.mix((thump, 0, 0), (peak1(knock), 0, -5), (peak1(click), 0, -9))
    shim = []
    notes = tori_range(86, 105)
    for k in range(14):
        u = r.uniform(0, 1)
        t0 = 0.012 + 0.3 * u ** 1.6
        m = notes[int(r.integers(0, len(notes)))]
        g = bell(mf(m), 0.3, r.uniform(0.05, 0.13), r, bright=0.6, click=0.05)
        shim.append((d.to_stereo(peak1(g), r.uniform(-0.8, 0.8)), t0, -8.0 - 7.0 * (t0 / 0.32) + r.uniform(-2, 0)))
    x = d.mix((d.to_stereo(low), 0, 0), (d.to_stereo(peak1(air)), 0, -17), *shim)
    x = d.reverb(x, -15, 0.9, 7000, seed=12)
    return fit(x, dur, 0.12)


@sfx("sfx_mass_kill", "L1", -17.0, "대량 처치 순간: 낮은 '쿵'(서브 하강+몸통) + 금빛 반짝임(토리 방울 낟알) 0.5s. 2테이크")
def mass_kill():
    return {"": _mass_kill(0), "__v2": _mass_kill(1)}


@sfx("sfx_levelup_burst", "RIT", -17.0, "레벨업 사건: 밀어내기 '훅' + 솔장조 상행 아르페지오(G5 B5 D6 G6) 방울 배음 + 끝 반짝임 0.6s")
def levelup_burst():
    r = rng(1300)
    dur = 0.6
    n = n_of(dur)
    # 밀어내기 충격파: 빠르게 올라가는 띠 잡음 + 낮은 '훅'
    sw = stft_filter(r.standard_normal(n), lambda f, t: band_mag(f, 350 * (3200 / 350) ** min(t / 0.18, 1.0), 1.4))
    sw = peak1(sw) * env_pts(n, [(0, 0), (0.03, 1.0), (0.2, 0.15), (0.35, 0)])
    whump = peak1(sub_drop(dur, 82, 1.6, 0.03, 0.09))
    parts = [(d.to_stereo(sw), 0, -8), (d.to_stereo(whump), 0, -6)]
    for k, (m, pan) in enumerate(zip((79, 83, 86, 91), (-0.35, -0.12, 0.12, 0.35))):
        b = bell(mf(m), 0.55, 0.32 if k < 3 else 0.42, r, bright=0.9, click=0.12)
        parts.append((d.to_stereo(peak1(b), pan), 0.012 + 0.052 * k, -4.0 + 1.0 * k))
    for k in range(6):
        m = (98, 103, 107, 103, 110, 107)[k]
        g = bell(mf(m), 0.25, 0.07, r, bright=0.5, click=0.0)
        parts.append((d.to_stereo(peak1(g), r.uniform(-0.7, 0.7)), 0.2 + 0.028 * k, -12.0 - k))
    x = d.mix(*parts)
    x = d.reverb(x, -13, 1.0, 7500, seed=13)
    return {"": fit(x, dur, 0.14)}


@sfx("sfx_evolve_burst", "STG", -16.0, "진화 사건: 즉시 충격(서브+타격) + 징 부풀음 '우웅'(D3) + 두 옥타브 솔장조 상행 + 화음 반짝임 1.2s")
def evolve_burst():
    r = rng(1400)
    dur = 1.2
    n = n_of(dur)
    t = t_axis(n)
    impact = d.mix((peak1(sub_drop(dur, 48, 2.8, 0.03, 0.2)), 0, 0),
                   (peak1(d.bandpass(r.standard_normal(n), 120, 1500, 2) * d.env_exp(n, 0.04, 0.001)), 0, -6),
                   (peak1(d.highpass(r.standard_normal(n), 2500, 2) * d.env_exp(n, 0.004)), 0, -10))
    impact = d.saturate(peak1(impact) * 0.95, 5.0)
    # 징: 맥놀이 짝 모드 + 타격 뒤 살짝 올라오는 피치 + 0.35s 까지 부풀었다 가라앉는 진폭
    f0 = mf(50)
    jm = [(f0, 1.0, 1.6), (f0 * 1.0045, 0.75, 1.7), (f0 * 2.03, 0.42, 1.1), (f0 * 2.04, 0.3, 1.0),
          (f0 * 2.98, 0.3, 0.7), (f0 * 4.12, 0.2, 0.45), (f0 * 5.27, 0.12, 0.3), (f0 * 6.6, 0.07, 0.2)]
    gong = modal(dur, jm, r, bend=-0.012, bend_tau=0.25)
    swell = (0.4 + 0.6 * np.clip(t / 0.35, 0, 1) ** 1.5) * np.exp(-np.maximum(t - 0.35, 0) / 0.6)
    gong = peak1(gong * swell)
    hum = sine_follow(dur, [(0, mf(38)), (dur, mf(38))], [(0, 0), (0.3, 1.0), (dur, 0.2)], 0.5, 0.2)
    mallet = d.lowpass(r.standard_normal(n), 500, 2) * d.env_exp(n, 0.02)
    sw = stft_filter(r.standard_normal(n), lambda f, tt: band_mag(f, 300 * (5000 / 300) ** min(tt / 0.3, 1.0), 1.5))
    sw = peak1(sw) * env_pts(n, [(0, 0), (0.04, 1.0), (0.3, 0.2), (0.5, 0)])
    parts = [(d.to_stereo(impact), 0, -1), (d.to_stereo(gong), 0, -3), (d.to_stereo(peak1(hum)), 0, -15),
             (d.to_stereo(peak1(mallet)), 0, -12), (d.to_stereo(sw), 0, -9)]
    arp = (67, 71, 74, 79, 83, 86, 91)
    for k, m in enumerate(arp):
        b = bell(mf(m), 0.9, 0.45, r, bright=0.9, click=0.1)
        parts.append((d.to_stereo(peak1(b), -0.6 + 1.2 * k / (len(arp) - 1)), 0.02 + 0.042 * k, -6.0 + 0.5 * k))
    for k in range(16):
        m = (91, 95, 98, 103)[k % 4]
        g = bell(mf(m), 0.5, 0.18, r, bright=0.5, click=0.0)
        parts.append((d.to_stereo(peak1(g), r.uniform(-0.8, 0.8)), 0.32 + 0.035 * k, -14.0 - 0.6 * k))
    x = d.mix(*parts)
    x = d.reverb(x, -11, 1.5, 7000, seed=14)
    return {"": fit(x, dur, 0.3)}


@sfx("sfx_talisman_blast", "L1", -16.0, "벽사 부적 폭발: 종이 휘날림 + 밝은 상행 쓸림(충격파) + 낮은 '쿵' + 방울 한 점 0.8s")
def talisman_blast():
    r = rng(1500)
    dur = 0.8
    n = n_of(dur)
    t = t_axis(n)

    def paper(rr):
        nz = d.bandpass(rr.standard_normal(n), 1400, 8000, 2)
        crk = crackle(n, rr, 420, (2000, 9000), env_pts(n, [(0, 0.3), (0.06, 1.0), (0.3, 0.2), (dur, 0)]), 0.001)
        flut = 1.0 + 0.8 * smooth_noise(n, 30, rr)
        x = peak1(nz) * np.clip(flut, 0, None) * 0.6 + peak1(crk)
        return x * env_pts(n, [(0, 0), (0.04, 1.0), (0.2, 0.6), (0.4, 0.12), (dur, 0)])
    pap = stereo_pair(paper, (1501, 1502))
    flap = d.bandpass(r.standard_normal(n), 200, 1200, 2) * (1 + 0.9 * np.sin(2 * np.pi * 24 * t)) * env_pts(n, [(0, 0), (0.04, 1), (0.12, 0)])
    tb = 0.06
    boom = d.mix((peak1(sub_drop(dur, 46, 3.0, 0.03, 0.2)), 0, 0),
                 (peak1(d.lowpass(r.standard_normal(n), 320, 2) * d.env_exp(n, 0.12, 0.002)), 0, -4),
                 (peak1(d.bandpass(r.standard_normal(n), 160, 900, 2) * d.env_exp(n, 0.05, 0.001)), 0, -5))
    boom = d.saturate(peak1(boom) * 0.95, 6.0)
    sweep_f = 900 * (5200 / 900) ** np.clip(t / 0.35, 0, 1)
    ph = 2 * np.pi * np.cumsum(sweep_f) / SR
    sweep = (np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.15 * np.sin(3 * ph)) * env_pts(n, [(0, 0), (0.01, 1.0), (0.3, 0.25), (0.5, 0)])
    hiss = stft_filter(r.standard_normal(n), lambda f, tt: band_mag(f, 1500 * (9000 / 1500) ** min(tt / 0.35, 1.0), 1.2))
    hiss = peak1(hiss) * env_pts(n, [(0, 0), (0.02, 1.0), (0.3, 0.2), (0.5, 0)])
    bl = d.mix((d.to_stereo(peak1(bell(mf(86), 0.7, 0.35, r, 0.8, 0.1)), -0.2), 0, 0),
               (d.to_stereo(peak1(bell(mf(93), 0.7, 0.3, r, 0.8, 0.1)), 0.2), 0.01, -2))
    x = d.mix((pap, 0, -1), (d.to_stereo(peak1(flap)), 0, -9), (d.to_stereo(boom), tb, 0),
              (d.to_stereo(peak1(sweep)), tb, -8), (d.to_stereo(hiss), tb, -7), (bl, tb, -10))
    x = d.reverb(x, -12, 1.2, 6500, seed=15)
    return {"": fit(x, dur, 0.2)}


@sfx("sfx_vacuum", "RIT", -17.0, "초혼발 흡수: 올라가는 바람 '휘이잉'(띠 잡음 250→4.5kHz) + 빨라지는 토리 방울 상행 + 끝 반짝 1.0s")
def vacuum():
    r = rng(1600)
    dur = 1.0
    n = n_of(dur)

    def wind(rr):
        x = stft_filter(rr.standard_normal(n), lambda f, tt: band_mag(f, 250 * (4500 / 250) ** min(tt / 0.85, 1.0), 1.1))
        x = peak1(x) * (1.0 + 0.25 * smooth_noise(n, 9, rr))
        return x * env_pts(n, [(0, 0), (0.5, 0.45), (0.82, 1.0), (0.92, 0.35), (dur, 0)], 1.3)
    wnd = stereo_pair(wind, (1601, 1602))
    times = (0.14, 0.31, 0.45, 0.57, 0.66, 0.74, 0.8, 0.85)
    notes = (86, 88, 91, 93, 95, 98, 100, 103)
    parts = [(wnd, 0, 0)]
    for k, (t0, m) in enumerate(zip(times, notes)):
        b = bell(mf(m), 0.4, 0.16 + 0.02 * k, r, bright=0.7, click=0.06)
        parts.append((d.to_stereo(peak1(b), (-0.5 if k % 2 else 0.5) * (1 - k / 9)), t0, -15.0 + 1.1 * k))
    top = d.mix((peak1(bell(mf(103), 0.3, 0.12, r, 0.6, 0.05)), 0, 0), (peak1(bell(mf(110), 0.3, 0.1, r, 0.5, 0.0)), 0.02, -4))
    parts.append((d.to_stereo(top), 0.88, -6))
    x = d.mix(*parts)
    x = d.reverb(x, -14, 0.9, 7500, seed=16)
    return {"": fit(x, dur, 0.1)}


@sfx("sfx_heartbeat", "RIT", -18.0, "심장박 북: 깊은 두 번 박동 '쿵-쿵'(46/52Hz + 2·3배음 + 막힌 두드림) 0.9s, 약 66BPM 반복용")
def heartbeat():
    r = rng(1700)
    dur = 0.9

    def beat(f_end: float) -> np.ndarray:
        m = n_of(0.5)
        thump = d.pitch_drop_sine(0.5, f_end, 2.0, 0.02) * d.env_exp(m, 0.085, 0.003)
        knock = d.lowpass(r.standard_normal(m), 260, 2) * d.env_exp(m, 0.03, 0.002)
        x = peak1(thump) * 0.9 + peak1(knock) * 0.45
        return d.saturate(peak1(x) * 0.95, 7.0)
    x = d.mix((beat(46), 0.0, 0.0), (beat(53), 0.27, -3.5))
    x = d.lowpass(x, 480, 2)
    x = d.reverb(x, -17, 0.8, 1200, seed=17)
    return {"": fit(x, dur, 0.1)}


# ================================================================ M4 — 흑룡
FM_OPEN = [(720, 190, 1.0), (1180, 230, 0.8), (2650, 320, 0.5), (3600, 420, 0.3)]
FM_MID = [(600, 180, 1.0), (1020, 210, 0.6), (2500, 300, 0.38), (3400, 400, 0.22)]
FM_CLOSED = [(400, 160, 1.0), (800, 190, 0.45), (2300, 280, 0.16), (3200, 380, 0.08)]
FM_SCREAM = [(1000, 260, 1.0), (1700, 300, 0.7), (3100, 400, 0.45), (4300, 500, 0.25)]


def _roar_core(dur: float, f0, amp, fm, seed: int, scream_amp=None, scream_db: float = -11.0, sub_db: float = -10.0,
               rumble_db: float = -13.0, fry: float = 0.45, rasp: float = 0.32) -> np.ndarray:
    """좌우 시드가 다른 몸통 + 높은 비명 층 + 서브(f0/2) + 가슴 굉음 → 포화."""
    body = stereo_pair(lambda rr: roar_layer(dur, f0, amp, fm, rr, fry=fry, rasp=rasp), (seed, seed + 1))
    parts = [(body, 0, 0)]
    if scream_amp is not None:
        sc = roar_layer(dur, [(t, f * 3.03) for t, f in f0], scream_amp, [(0, FM_SCREAM)], rng(seed + 2), harm=24,
                        even=0.8, fry=0.12, rasp=0.55, jitter=0.02, breath=0.45, comb_d=0.0019, comb_g=0.5, vib=(7.0, 0.012))
        parts.append((d.to_stereo(sc), 0, scream_db))
    n = n_of(dur)
    sub = sine_follow(dur, [(t, f / 2) for t, f in f0], amp)
    rum = d.lowpass(brown(n, rng(seed + 3)), 140, 2) * env_pts(n, amp)
    parts += [(d.to_stereo(peak1(sub)), 0, sub_db), (d.to_stereo(peak1(rum)), 0, rumble_db)]
    x = d.mix(*parts)
    x = d.peq(x, 2300, 4.0, 0.8)   # 갈림·존재감(폰 스피커에서도 '포효'로 읽히게)
    return d.saturate(peak1(x) * 0.95, 5.0)


def _dragon_roar(take: int) -> np.ndarray:
    k = (1.0, 0.92)[take]
    sh = (0.0, 0.06)[take]
    f0 = [(0, 60 * k), (0.10, 84 * k), (0.38 + sh, 102 * k), (0.85, 96 * k), (1.25 + sh, 82 * k), (1.6, 64 * k), (2.0, 50 * k)]
    amp = [(0, 0), (0.05, 0.6), (0.3, 1.0), (1.15 + sh, 0.85), (1.55, 0.4), (1.9, 0.0), (2.0, 0.0)]
    fm = [(0.0, FM_CLOSED), (0.4 + sh, FM_OPEN), (1.3, FM_MID), (1.9, FM_CLOSED)]
    sca = [(0, 0), (0.22, 0), (0.42 + sh, 1.0), (1.0, 0.7), (1.4, 0), (2.0, 0)]
    x = _roar_core(2.0, f0, amp, fm, 4100 + 10 * take, sca)
    x = d.lowpass(x, 9000, 2)
    x = d.reverb(x, -12, 1.7, 6000, seed=41)
    return fit(x, 2.2, 0.35)


@sfx("sfx_dragon_roar", "STG", -15.0, "흑룡 포효(가까이) 2.2s: 으르렁 성문 + 모음 쓸림(닫힘→열림→닫힘) + 금속 갈림 + 비명 층 + 서브. 2테이크")
def dragon_roar():
    return {"": _dragon_roar(0), "__v2": _dragon_roar(1)}


@sfx("sfx_dragon_roar_far", "STG", -20.0, "흑룡 먼 포효 2.5s: 낮은 몸통 포효를 1.4kHz 로 걸러 멀리 — 젖은 잔향 + 산 메아리(0.42s)")
def dragon_roar_far():
    f0 = [(0, 46), (0.25, 64), (0.6, 80), (1.1, 72), (1.5, 58), (1.95, 44)]
    amp = [(0, 0), (0.25, 0.7), (0.55, 1.0), (1.2, 0.8), (1.65, 0.3), (1.95, 0), (2.0, 0)]
    fm = [(0.0, FM_CLOSED), (0.6, FM_OPEN), (1.4, FM_MID), (1.95, FM_CLOSED)]
    sca = [(0, 0), (0.4, 0), (0.65, 1.0), (1.2, 0.5), (1.5, 0), (2.0, 0)]
    x = _roar_core(2.0, f0, amp, fm, 4000, sca, scream_db=-16.0, sub_db=-12.0, rumble_db=-12.0)
    x = d.lowpass(x, 1400, 3)
    echo = d.lowpass(x, 800, 2)
    x = d.mix((x, 0, -4), (echo, 0.42, -12))
    x = d.reverb(x, 3, 2.6, 2200, seed=40)
    return {"": fit(x, 2.5, 0.45)}


@sfx("sfx_dragon_breath_charge", "STG", -17.0, "브레스 예고 1.0s: 올라가는 숨 쉭(띠 잡음 700→7.5kHz) + 휘파람 + 저역 부풂 — 끝에서 끊겨 sfx_dragon_breath 로")
def dragon_breath_charge():
    r = rng(4300)
    dur = 1.0
    n = n_of(dur)
    t = t_axis(n)
    u = t / dur

    def hiss(rr):
        x = stft_filter(rr.standard_normal(n), lambda f, tt: band_mag(f, 700 * (7500 / 700) ** min(tt / dur, 1.0), 1.3))
        return peak1(x) * (u ** 2.0)
    hs = stereo_pair(hiss, (4301, 4302))
    wf = 450 * (2800 / 450) ** (u ** 1.3) * (1 + (0.004 + 0.02 * u) * np.sin(2 * np.pi * (6 + 8 * u) * t))
    ph = 2 * np.pi * np.cumsum(wf) / SR
    whistle = (np.sin(ph) + 0.25 * np.sin(2 * ph)) * u ** 1.8
    low = d.lowpass(brown(n, r), 220, 2) * u ** 1.5
    sub = sine_follow(dur, [(0, 42), (dur, 60)], [(0, 0), (dur, 1.0)], 0.5, 0.2)
    x = d.mix((hs, 0, 0), (d.to_stereo(peak1(whistle)), 0, -8), (d.to_stereo(peak1(low)), 0, -11), (d.to_stereo(peak1(sub)), 0, -13))
    return {"": d.fade(d.pad_to(x, n), 0.004, 0.03)}


def _breath(take: int) -> np.ndarray:
    dur = 1.2
    n = n_of(dur)
    t = t_axis(n)
    env = env_pts(n, [(0, 0), (0.035, 1.0), (0.25, 0.88), (0.85, 0.82), (dur, 0)])
    sd = 4400 + 10 * take

    def flame(rr):
        nz = d.highpass(d.lowpass(rr.standard_normal(n), 2400, 1), 70, 2)
        turb = 1.0 + 0.45 * smooth_noise(n, 14, rr) + 0.2 * smooth_noise(n, 45, rr)
        band = stft_filter(rr.standard_normal(n),
                           lambda f, tt: band_mag(f, float(np.interp(tt, [0, 0.25, 0.8, 1.2], [500, 1400, 900, 600])), 1.6))
        rum = d.lowpass(brown(n, rr), 150, 2)
        crk = crackle(n, rr, 38, (2000, 8000), None, 0.002)
        x = peak1(nz) * np.clip(turb, 0, None) + peak1(band) * 0.9 + peak1(rum) * 0.55
        return peak1(x) * env + peak1(crk) * env * 0.3
    fl = stereo_pair(flame, (sd, sd + 1))
    puff = peak1(sub_drop(dur, 58, 2.2, 0.03, 0.15))
    x = d.mix((fl, 0, 0), (d.to_stereo(puff), 0, -8))
    x = d.saturate(peak1(x) * 0.95, 4.0)
    x = d.reverb(x, -15, 1.0, 5000, seed=44)
    return fit(x, dur, 0.15)


@sfx("sfx_dragon_breath", "STG", -16.0, "흑룡 불 토함 1.2s: 불길 굉음(난류 잡음·움직이는 띠) + 탁탁 불티 + 첫 '훅'. 2테이크")
def dragon_breath():
    return {"": _breath(0), "__v2": _breath(1)}


def _thunder(take: int) -> np.ndarray:
    r = rng(4500 + take)
    dur = 1.5
    n = n_of(dur)
    t = t_axis(n)
    rips = ((0.0, 1.0), (0.011, 0.7), (0.028, 0.85), (0.052, 0.5), (0.085, 0.35)) if take == 0 else \
           ((0.0, 0.9), (0.017, 1.0), (0.036, 0.6), (0.07, 0.45), (0.11, 0.3))
    m = n_of(0.08)
    crack = d.mix(*[(d.highpass(r.standard_normal(m), 900, 2) * d.env_exp(m, 0.009, 0.0002), t0, 20 * np.log10(a)) for t0, a in rips])
    tear = d.bandpass(r.standard_normal(n), 1500, 9000, 2) * env_pts(n, [(0, 1.0), (0.25, 0.0), (dur, 0)], 2.0)
    tear = tear * np.clip(1.0 + 0.9 * smooth_noise(n, 240, r), 0, None)

    def rumble(rr):
        env = env_pts(n, [(0, 0), (0.04, 0.55), (0.16, 1.0), (0.5, 0.7), (1.0, 0.32), (dur, 0)])
        x = d.lowpass(brown(n, rr), 170, 2) * env * np.clip(1.0 + 0.5 * smooth_noise(n, 4, rr), 0.2, None)
        mid = d.bandpass(brown(n, rr), 80, 600, 2) * env * 0.5
        return peak1(x + mid)
    rum = stereo_pair(rumble, (4510 + take, 4520 + take))
    sub = peak1(sub_drop(dur, 36, 2.0, 0.05, 0.4))
    x = d.mix((d.to_stereo(peak1(crack)), 0, 0), (d.to_stereo(peak1(tear)), 0, -7), (rum, 0, -3), (d.to_stereo(sub), 0.01, -9))
    x = d.reverb(x, -9, 2.0, 5000, seed=45)
    return fit(x, dur, 0.25)


@sfx("sfx_dragon_thunder", "STG", -15.0, "용 낙뢰 1.5s: 찢는 번개 '쩍'(짧은 크랙 5연타 + 찢김) + 구르는 우레 + 서브. 2테이크")
def dragon_thunder():
    return {"": _thunder(0), "__v2": _thunder(1)}


@sfx("sfx_dragon_death", "STG", -14.0, "흑룡 처치 3.0s: 큰 폭발 + 몸마디 연쇄 폭발 4번 + 하강하는 마지막 포효(128→34Hz) + 긴 잔향")
def dragon_death():
    r = rng(4600)
    blasts = ((0.0, 1.0, 0.0), (0.38, 0.6, -0.5), (0.74, 0.5, 0.45), (1.12, 0.42, -0.3), (1.5, 0.32, 0.25))
    parts = []
    for k, (t0, size, pan) in enumerate(blasts):
        e = explosion(2.2 - 0.25 * k, size, rng(4610 + k))
        parts.append((d.to_stereo(e, pan), t0, 20 * np.log10(size) * 0.8))
    f0 = [(0, 105), (0.25, 128), (0.7, 110), (1.4, 78), (2.1, 48), (2.6, 34)]
    amp = [(0, 0), (0.12, 0.8), (0.45, 1.0), (1.3, 0.75), (2.1, 0.35), (2.6, 0), (2.7, 0)]
    fm = [(0.0, FM_MID), (0.5, FM_OPEN), (1.5, FM_MID), (2.5, FM_CLOSED)]
    sca = [(0, 0), (0.15, 0.6), (0.5, 1.0), (0.95, 0), (2.7, 0)]
    roar = _roar_core(2.7, f0, amp, fm, 4650, sca, scream_db=-9.0, sub_db=-6.0, rumble_db=-8.0, fry=0.55, rasp=0.4)
    parts.append((roar, 0.08, 0.0))
    x = d.mix(*parts)
    x = d.lowpass(x, 10000, 2)
    x = d.reverb(x, -9, 2.4, 5000, seed=46)
    return {"": fit(x, 3.0, 0.5)}


@sfx("sfx_ascend", "STG", -17.0, "흰 용 승천 3.0s: 합창 같은 솔장조 '아' 패드(G3 D4 G4 B4 D5) + 위로 올라가는 토리 반짝임 + 맑은 바람")
def ascend():
    r = rng(4700)
    dur = 3.0
    n = n_of(dur)
    t = t_axis(n)
    pad_env = env_pts(n, [(0, 0), (0.9, 0.85), (1.6, 1.0), (2.3, 0.9), (dur, 0)], 1.4)
    FM_AH = [(800, 90, 1.0), (1150, 100, 0.65), (2900, 140, 0.3), (3900, 170, 0.18), (4950, 220, 0.08)]
    ah = lambda f: formant_mag(f, FM_AH, 0.06)  # noqa: E731

    def choir(rr):
        acc = np.zeros(n)
        for m in (55, 62, 67, 71, 74):
            for det in (-0.07, 0.0, 0.07):
                f = mf(m + det) * (1 + 0.004 * np.sin(2 * np.pi * rr.uniform(4.6, 5.6) * t + rr.uniform(0, 6.28)))
                f = f * (1 + 0.012 * np.clip(t / 2.5, 0, 1))   # 끝으로 갈수록 살짝 들림(승천)
                acc += wt_osc(f, 40, 0.9, rr.uniform(0, 1)) * (0.8 if m < 60 else 1.0)
        return peak1(fft_filter(acc, ah)) * pad_env
    ch = stereo_pair(choir, (4701, 4702))
    notes = tori_range(79, 107)
    parts = [(ch, 0, -2)]
    for k in range(64):
        u = k / 63
        tc = 0.15 + 2.45 * u + r.uniform(-0.04, 0.04)
        target = 79 + (107 - 79) * u ** 0.9
        m = min(notes, key=lambda q: abs(q - target + r.uniform(-2.5, 2.5)))
        g = bell(mf(m), 0.6, r.uniform(0.18, 0.4), r, bright=0.55, click=0.0)
        parts.append((d.to_stereo(peak1(g), r.uniform(-0.85, 0.85)), tc, -13.0 + 2.0 * np.sin(np.pi * u) + r.uniform(-2.5, 0)))
    air = stft_filter(r.standard_normal(n), lambda f, tt: band_mag(f, 2000 * (9000 / 2000) ** min(tt / 2.6, 1.0), 1.5))
    parts.append((d.to_stereo(peak1(air) * env_pts(n, [(0, 0), (1.2, 0.6), (2.5, 1.0), (dur, 0)])), 0, -20))
    x = d.mix(*parts)
    x = d.highpass(x, 90, 2)
    x = d.reverb(x, -8, 2.5, 7500, seed=47)
    return {"": fit(x, dur, 0.6)}


# ---------------------------------------------------------------- M4 묶음 N: 흑룡 연출 소리(비늘·쿵·마디 터짐·돌진·여의주·내려찍기)
def _scales(take: int) -> np.ndarray:
    """비늘 스침: 겹친 금속 비늘이 미끄러지는 '촤르르'(빗살 공명 낟알) + 몸통 미끄러짐 저역 + 가죽 쓸림."""
    dur = 0.95
    n = n_of(dur)
    t = t_axis(n)
    sd = 4800 + 10 * take
    sw = env_pts(n, [(0, 0), (0.12, 0.7), (0.38 + 0.05 * take, 1.0), (0.7, 0.45), (dur, 0)], 1.2)

    def chain(rr):
        dens = sw * (0.6 + 0.4 * np.clip(1.0 + smooth_noise(n, 11, rr), 0, None))
        g = crackle(n, rr, 900, (2200, 9000), dens, 0.0012)
        ring = comb_fb(g, 0.00031 + 0.00004 * take, 0.72)       # 얇은 판 공명(금속 비늘)
        ring2 = comb_fb(g, 0.00047, 0.6)
        return peak1(g * 0.6 + peak1(ring) * 0.55 + peak1(ring2) * 0.35) * sw
    ch = stereo_pair(chain, (sd, sd + 1))
    r = rng(sd + 5)
    hide = stft_filter(r.standard_normal(n), lambda f, tt: band_mag(f, float(np.interp(tt, [0, 0.4, dur], [700, 1500, 900])), 1.4))
    hide = peak1(hide) * sw * np.clip(1.0 + 0.5 * smooth_noise(n, 22, r), 0, None)
    body = d.lowpass(brown(n, r), 180, 2) * sw
    x = d.mix((ch, 0, 0), (d.to_stereo(peak1(hide)), 0, -9), (d.to_stereo(peak1(body)), 0, -16))
    x = d.reverb(x, -15, 0.8, 6000, seed=48 + take)
    return fit(x, dur, 0.15)


@sfx("sfx_dragon_scales", "L1", -19.0, "흑룡 비늘 스침 0.95s: 금속 비늘 낟알 '촤르르'(빗살 공명) + 가죽 쓸림 + 몸통 저역. 2테이크")
def dragon_scales():
    return {"": _scales(0), "__v2": _scales(1)}


@sfx("sfx_dragon_thud", "STG", -15.0, "흑룡 HP 0 깊은 쿵 1.4s: 하강 서브(30Hz 끝) + 막힌 몸통 타격 + 땅 울림 + 긴 저역 잔향")
def dragon_thud():
    r = rng(4900)
    dur = 1.4
    n = n_of(dur)
    sub = peak1(sub_drop(dur, 30, 3.0, 0.045, 0.55, 0.002))
    knock = d.lowpass(r.standard_normal(n), 240, 2) * d.env_exp(n, 0.09, 0.0015)
    body = d.bandpass(r.standard_normal(n), 90, 700, 2) * d.env_exp(n, 0.05, 0.001)
    ground = d.lowpass(brown(n, r), 120, 2) * env_pts(n, [(0, 0), (0.03, 1.0), (0.5, 0.45), (dur, 0)], 1.5)
    x = peak1(sub) * 1.0 + peak1(knock) * 0.7 + peak1(body) * 0.35 + peak1(ground) * 0.55
    x = d.saturate(peak1(x) * 0.95, 6.0)
    x = d.lowpass(x, 2200, 2)
    x = d.reverb(d.to_stereo(x), -12, 1.8, 1500, seed=49)
    return {"": fit(x, dur, 0.3)}


def _seg_pop(take: int) -> np.ndarray:
    """마디 하나가 터짐: 비늘 껍질 '팍'(짧은 크랙) + 작은 몸통 펑 + 흩어지는 비늘 조각 짤랑 + 금박 방울 한 점."""
    r = rng(5000 + take)
    dur = 0.5
    n = n_of(dur)
    crack = d.highpass(r.standard_normal(n), 1800, 2) * d.env_exp(n, 0.005, 0.0002)
    pop = d.lowpass(r.standard_normal(n), 700, 2) * d.env_exp(n, 0.04, 0.001)
    sub = sub_drop(dur, 62 + 6 * take, 2.4, 0.02, 0.09)
    shards = crackle(n, r, 260, (3000, 9500), np.exp(-t_axis(n) / 0.12), 0.0009)
    shards = peak1(shards + 0.5 * peak1(comb_fb(shards, 0.00029, 0.65)))
    gold = bell(mf((93, 95, 98)[take]), 0.45, 0.14, r, bright=0.6, click=0.05)
    x = d.mix((d.to_stereo(peak1(crack)), 0, -2), (d.to_stereo(peak1(pop)), 0, 0), (d.to_stereo(peak1(sub)), 0, -3),
              (np.stack([shards, np.roll(shards, 97)], axis=1), 0.008, -8), (d.to_stereo(peak1(gold), (-0.3, 0.0, 0.3)[take]), 0.03, -13))
    x = d.saturate(peak1(x) * 0.95, 4.0)
    x = d.reverb(x, -14, 0.9, 6000, seed=50 + take)
    return fit(x, dur, 0.12)


@sfx("sfx_dragon_seg_pop", "L1", -17.0, "흑룡 마디 터짐 0.5s: 비늘 껍질 '팍' + 몸통 펑 + 비늘 조각 짤랑 + 금박 방울. 3테이크(연출이 꼬리→머리로 음을 올린다)")
def dragon_seg_pop():
    return {"": _seg_pop(0), "__v2": _seg_pop(1), "__v3": _seg_pop(2)}


def _dash(take: int) -> np.ndarray:
    """용 돌진·급강하 바람: 다가왔다 멀어지는 띠 잡음 쓸림(도플러) + 몸통 저역 굉음 + 비늘 낟알."""
    dur = 0.9
    n = n_of(dur)
    t = t_axis(n)
    tc = 0.34 + 0.05 * take
    fc = lambda tt: float(np.interp(tt, [0, tc, dur], [500, 2600, 700]))  # noqa: E731
    env = env_pts(n, [(0, 0), (tc * 0.8, 0.8), (tc, 1.0), (tc + 0.18, 0.5), (dur, 0)], 1.4)

    def wind(rr):
        x = stft_filter(rr.standard_normal(n), lambda f, tt: band_mag(f, fc(tt), 1.0))
        return peak1(x) * env * np.clip(1.0 + 0.3 * smooth_noise(n, 18, rr), 0, None)
    w = stereo_pair(wind, (5100 + 10 * take, 5101 + 10 * take))
    pan = np.clip((t - tc) / 0.3, -1, 1)
    w[:, 0] *= 1.0 - 0.45 * np.clip(pan, 0, 1)
    w[:, 1] *= 1.0 - 0.45 * np.clip(-pan, 0, 1)
    r = rng(5105 + take)
    rum = d.lowpass(brown(n, r), 150, 2) * env
    gr = crackle(n, r, 300, (2500, 8000), env, 0.001)
    x = d.mix((w, 0, 0), (d.to_stereo(peak1(rum)), 0, -6), (d.to_stereo(peak1(gr)), 0, -16))
    x = d.reverb(x, -16, 0.9, 5000, seed=52 + take)
    return fit(x, dur, 0.15)


@sfx("sfx_dragon_dash", "L1", -17.0, "흑룡 돌진·급강하 0.9s: 다가왔다 멀어지는 바람 쓸림(500→2.6k→700Hz, 좌우 이동) + 몸통 굉음 + 비늘 낟알. 2테이크")
def dragon_dash():
    return {"": _dash(0), "__v2": _dash(1)}


@sfx("sfx_dragon_orb", "L1", -18.0, "여의주 맥동 0.8s: 낮은 '우웅' 부풂(FM 저음 D2→D3) + 맑은 유리 배음 반짝 + 짧은 바람 — 탄막 고리를 낼 때")
def dragon_orb():
    r = rng(5200)
    dur = 0.8
    n = n_of(dur)
    t = t_axis(n)
    f = np.interp(t, [0, 0.25, dur], [mf(38), mf(50), mf(47)])
    ph = 2 * np.pi * np.cumsum(f) / SR
    mod = np.sin(2 * np.pi * np.cumsum(f * 1.5) / SR) * env_pts(n, [(0, 0.2), (0.2, 2.2), (dur, 0.4)])
    woom = np.sin(ph + mod) * env_pts(n, [(0, 0), (0.18, 1.0), (0.45, 0.6), (dur, 0)], 1.3)
    glass = d.mix((peak1(bell(mf(86), 0.7, 0.3, r, 0.5, 0.0)), 0.16, 0), (peak1(bell(mf(93), 0.6, 0.25, r, 0.5, 0.0)), 0.19, -3))
    air = stft_filter(r.standard_normal(n), lambda fr, tt: band_mag(fr, 1200 * (5000 / 1200) ** min(tt / 0.3, 1.0), 1.2))
    air = peak1(air) * env_pts(n, [(0, 0), (0.17, 1.0), (0.35, 0), (dur, 0)])
    x = d.mix((d.to_stereo(peak1(woom)), 0, 0), (d.to_stereo(peak1(glass)), 0, -11),
              (d.to_stereo(air), 0, -14))
    x = d.reverb(x, -12, 1.2, 6500, seed=54)
    return {"": fit(x, dur, 0.15)}


def _slam(take: int) -> np.ndarray:
    """꼬리 내려찍기: 무거운 타격(작은 폭발) + 땅 갈라짐 크랙 + 흙 부스러기."""
    r = rng(5300 + take)
    dur = 0.9
    n = n_of(dur)
    hit = explosion(dur, 0.45 + 0.1 * take, r)
    crack = d.bandpass(r.standard_normal(n), 600, 4000, 2) * d.env_exp(n, 0.02, 0.0005)
    crack = crack * np.clip(1.0 + 1.2 * smooth_noise(n, 300, r), 0, None)
    dirt = crackle(n, r, 120, (1500, 6000), np.exp(-t_axis(n) / 0.25), 0.0015)
    x = d.mix((d.to_stereo(peak1(hit)), 0, 0), (d.to_stereo(peak1(crack)), 0.004, -6), (d.to_stereo(peak1(dirt), 0.2 - 0.4 * take), 0.02, -14))
    x = d.lowpass(x, 9000, 2)
    x = d.reverb(x, -14, 1.0, 4000, seed=56 + take)
    return fit(x, dur, 0.2)


@sfx("sfx_dragon_slam", "L1", -16.0, "흑룡 꼬리 내려찍기 0.9s: 무거운 타격 + 땅 갈라짐 '쩍' + 흙 부스러기. 2테이크")
def dragon_slam():
    return {"": _slam(0), "__v2": _slam(1)}


# ================================================================ data/audio_sfx.json 등록 정의
def _def(sid, cat, name_ko, desc, variants, voice_cap, bus, pitch_rand_st=0.0, vol_rand_db=0.0, canon_ref="redesign_m2"):
    return {"id": sid, "cat": cat, "name_ko": name_ko, "desc": desc + " — " + TAG, "priority": "P1", "variants": variants,
            "voice_cap": voice_cap, "bus": bus, "quantize": "N", "pitch_rand_st": pitch_rand_st, "vol_rand_db": vol_rand_db,
            "loop": False, "scope": "v1", "canon_ref": canon_ref}


DEFS = [
    _def("sfx_kill_tick", "system", "처치 연속 '깽'",
         "처치 연속음 사다리 한 칸(꽹과리 결 금속 62ms, 기준음 C6). 라우터가 pitch_scale=2^(반음/12)로 올린다(0.6초 창·반음씩·상한). "
         "퇴치(붉은) 버스 컴프에 묶여 대량 처치에서도 지치지 않게. 피치 랜덤 0(사다리 음정 보존)", 3, 4, "bus_sfx_wpn_red", 0, 0.5),
    _def("sfx_mass_kill", "system", "대량 처치 '쿵'",
         "0.25초 15+ 처치 순간: 낮은 쿵 + 금빛 반짝임 0.5s(40ms 정지와 같은 순간)", 2, 1, "bus_sfx_player", 0.3, 0.5),
    _def("sfx_levelup_burst", "player", "레벨업 터짐",
         "레벨업 사건: 밀어내기 '훅' + 솔장조 상행 아르페지오 방울 0.6s(0.35초 슬로·금빛 충격파와 같은 순간, 카드 전)", 1, 1, "bus_sfx_player"),
    _def("sfx_evolve_burst", "player", "진화 터짐",
         "진화 사건: 즉시 충격 + 징 부풀음 '우웅' + 두 옥타브 상행 + 화음 반짝임 1.2s", 1, 1, "bus_sfx_player"),
    _def("sfx_talisman_blast", "pickup", "벽사 부적 폭발",
         "벽사 부적 줍는 순간 화면 일괄 처치 충격파: 종이 휘날림 + 밝은 상행 쓸림 + 낮은 쿵 0.8s", 1, 1, "bus_sfx_ritual", 0.2),
    _def("sfx_vacuum", "pickup", "초혼발 흡수",
         "초혼발: 넋 구슬이 화면 전체에서 빨려 오는 올라가는 바람 + 토리 방울 상행 1.0s", 1, 1, "bus_sfx_ritual"),
    _def("sfx_heartbeat", "system", "심장박 북",
         "9:30 '무언가 다가온다' 심장박: 깊은 두 번 박동 0.9s(약 66BPM 으로 반복 재생)", 1, 1, "bus_sfx_ritual"),
    _def("sfx_dragon_roar_far", "enemy", "흑룡 먼 포효",
         "용의 전조(5:45·7:30): 먼 포효 2.5s, 고역 걸러짐 + 젖은 잔향 + 메아리", 1, 1, "bus_sfx_ritual", 0.3, 0, "redesign_m4_dragon"),
    _def("sfx_dragon_roar", "enemy", "흑룡 포효",
         "등장·페이즈 전환 포효 2.2s: 으르렁 + 모음 쓸림 + 금속 갈림 + 비명 층 + 서브", 2, 2, "bus_sfx_ritual", 0.2, 0, "redesign_m4_dragon"),
    _def("sfx_dragon_breath_charge", "enemy", "흑룡 숨 모음",
         "브레스 예고 1.0s: 올라가는 숨 쉭 + 휘파람 + 저역 부풂(끝에서 끊김 → sfx_dragon_breath)", 1, 2, "bus_sfx_enemy", 0, 0, "redesign_m4_dragon"),
    _def("sfx_dragon_breath", "enemy", "흑룡 불 토함",
         "브레스 1.2s: 불길 굉음 + 탁탁 불티 + 첫 '훅'", 2, 2, "bus_sfx_enemy", 0.3, 1.0, "redesign_m4_dragon"),
    _def("sfx_dragon_thunder", "enemy", "용 낙뢰",
         "낙뢰 1.5s: 찢는 번개 '쩍' + 구르는 우레", 2, 3, "bus_sfx_enemy", 0.5, 1.0, "redesign_m4_dragon"),
    _def("sfx_dragon_death", "enemy", "흑룡 처치",
         "용 처치 3.0s: 큰 폭발 + 몸마디 연쇄 폭발 + 하강하는 마지막 포효", 1, 1, "bus_sfx_ritual", 0, 0, "redesign_m4_dragon"),
    _def("sfx_ascend", "system", "흰 용 승천",
         "승천 3.0s: 올라가는 반짝임 + 합창 같은 솔장조 '아' 패드", 1, 1, "bus_sfx_ritual", 0, 0, "redesign_m4_dragon"),
    _def("sfx_dragon_scales", "enemy", "흑룡 비늘 스침",
         "용이 내려올 때·돌진 예고·똬리: 금속 비늘 '촤르르' 0.95s", 2, 2, "bus_sfx_enemy", 0.4, 1.0, "redesign_m4_dragon"),
    _def("sfx_dragon_thud", "enemy", "흑룡 쓰러짐 쿵",
         "HP 0 순간(흰 섬광과 같이) 깊은 쿵 1.4s", 1, 1, "bus_sfx_ritual", 0, 0, "redesign_m4_dragon"),
    _def("sfx_dragon_seg_pop", "enemy", "흑룡 마디 터짐",
         "처치 연출: 마디가 꼬리→머리로 차례로 터짐 0.5s(연출이 음높이를 올린다 — 피치 랜덤 0)", 3, 3, "bus_sfx_ritual", 0, 0.5, "redesign_m4_dragon"),
    _def("sfx_dragon_dash", "enemy", "흑룡 돌진 바람",
         "돌진·급강하·등장 내려옴 0.9s: 다가왔다 멀어지는 바람 쓸림", 2, 2, "bus_sfx_enemy", 0.3, 1.0, "redesign_m4_dragon"),
    _def("sfx_dragon_orb", "enemy", "여의주 맥동",
         "여의주 탄막 고리 0.8s: 낮은 '우웅' + 유리 반짝", 1, 2, "bus_sfx_enemy", 0.2, 0.5, "redesign_m4_dragon"),
    _def("sfx_dragon_slam", "enemy", "꼬리 내려찍기",
         "꼬리 내려찍기·급강하 착지 0.9s: 무거운 타격 + 땅 갈라짐", 2, 3, "bus_sfx_enemy", 0.4, 1.0, "redesign_m4_dragon"),
]


def register() -> None:
    src = open(DATA, encoding="utf-8").read()
    data = json.loads(src)
    have = {e["id"] for e in data["sfx"]}
    added = [e for e in DEFS if e["id"] not in have]
    if not added:
        print("[register] nothing to add")
        return
    data["sfx"].extend(added)
    data["count"] = len(data["sfx"])
    data["changelog"].append(f"재설계 M2/M4 합성 SFX {len(added)}건 추가(2026-12-10, tools/synth_sfx.py): "
                             + ", ".join(e["id"] for e in added) + ". 기존 항목 변경 없음.")
    with open(DATA, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    print(f"[register] added {len(added)} -> count {data['count']}")


# ================================================================ main
def render(only: set, wav_dir: str | None, write_index: bool) -> None:
    os.makedirs(OUT, exist_ok=True)
    index = json.load(open(INDEX, encoding="utf-8")) if os.path.exists(INDEX) else {}
    tmp = tempfile.mkdtemp(prefix="synth_sfx_")
    wdir = wav_dir or tmp
    os.makedirs(wdir, exist_ok=True)
    for sid, (fn, cls, lufs, note) in REG.items():
        if only and sid not in only:
            continue
        files = {}
        for var, x in fn().items():
            name = sid + var
            y = finish(x, lufs)
            wav = os.path.join(wdir, name + ".wav")
            write_wav(wav, y)
            ogg = os.path.join(OUT, name + ".ogg")
            encode_ogg(wav, ogg)
            files[name] = {"path": "assets/sfx/" + name + ".ogg", "dur_s": round(len(y) / SR, 3),
                           "lufs_s": round(d.short_term_max(y), 1), "peak_db": round(peak_dbfs(y), 1),
                           "stereo": bool(y.ndim == 2), "loop": False}
        index[sid] = {"class": cls, "note": note + " — " + TAG, "files": files, "samples": []}
        print(f"{sid:26s} {cls:4s} {len(files)} file(s)  " +
              ", ".join(f"{v['dur_s']}s {v['lufs_s']}LUFS pk{v['peak_db']}" for v in files.values()))
    if write_index:
        with open(INDEX, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(json.dumps(index, ensure_ascii=False, indent=1))
    if not wav_dir:
        for f in os.listdir(tmp):
            os.remove(os.path.join(tmp, f))
        os.rmdir(tmp)


REF = ("sfx_sys_hanpa", "sfx_sys_haewon", "sfx_sys_gildakkeum", "stg_mboss_enter", "sfx_evo_reveal",
       "sfx_elite_eodukssini", "sfx_pick_hosinbu", "stg_death")


def report() -> None:
    print(f"{'file':34s} {'dur':>6s} {'mean':>6s} {'max':>6s}")
    for sid in list(REF) + list(REG):
        idx = json.load(open(INDEX, encoding="utf-8"))
        names = list(idx.get(sid, {}).get("files", {}).keys()) or [sid]
        for nm in names:
            p = os.path.join(OUT, nm + ".ogg")
            if not os.path.exists(p):
                print(f"{nm:34s} MISSING")
                continue
            mean, mx = volumedetect(p)
            dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", p],
                                       capture_output=True, text=True).stdout.strip() or "nan")
            print(f"{nm:34s} {dur:6.3f} {mean:6.1f} {mx:6.1f}" + ("   (ref)" if sid in REF else ""))


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--register", action="store_true", help="data/audio_sfx.json 에 없는 항목만 덧붙임")
    ap.add_argument("--wav-dir", default=None)
    ap.add_argument("--report", action="store_true")
    ap.add_argument("--no-index", action="store_true")
    a = ap.parse_args()
    if a.register:
        register()
        return
    if a.report:
        report()
        return
    unknown = [i for i in a.ids if i not in REG]
    if unknown:
        sys.exit("unknown id: " + ", ".join(unknown))
    render(set(a.ids), a.wav_dir, not a.no_index)


if __name__ == "__main__":
    main()
