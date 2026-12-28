#!/usr/bin/env python3
"""
《灵纹产线：深渊撤离》27 条物理建模音效合成管线 (44.1 kHz)
使用 numpy + scipy.signal 构建真实物理声学模型，彻底摒弃廉价正弦/方波电子音：
- 多频段动态共振粉红/棕噪风雪雕塑（低谷风压 + 呼啸共振峰 + 立体声飘雪沙沙颗粒）
- 机械精密触感拟音（徕卡快门/钛金属微动开关、石板落槽、磁吸锁扣、木石闷敲）
- 真实非谐振模态金属/冰晶/青铜钟合成 + Karplus-Strong 物理拨弦/冷玻璃共鸣
- 立体声 Mid/Side 正交厅堂混响（单声道兼容）+ 柔和模拟磁带饱和母带处理
"""

from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "audio"
SR = 44100


# =========================== MASTERING & DSP PRIMITIVES ===========================

def _apply_edge_fades(audio: np.ndarray, sr: int, fade_in_ms: float, fade_out_ms: float) -> np.ndarray:
    """Apply explicit smooth fade-in (default 5ms) and exponential fade-out (40-120ms) to prevent clicks."""
    n = audio.shape[0]
    if n < 8:
        return audio
    out = audio.copy()
    n_in = min(max(4, int(round(sr * fade_in_ms * 0.001))), max(4, n // 5))
    n_out = min(max(8, int(round(sr * fade_out_ms * 0.001))), max(8, int(n * 0.45)))
    env_in = np.sin(np.linspace(0.0, math.pi * 0.5, n_in))
    u = np.linspace(0.0, 1.0, n_out)
    # Exponential decay ending cleanly at exact 0.0
    exp_tail = np.exp(-5.5 * u)
    env_out = (exp_tail - exp_tail[-1]) / (1.0 - exp_tail[-1])
    if out.ndim == 2:
        out[:n_in] *= env_in[:, None]
        out[-n_out:] *= env_out[:, None]
    else:
        out[:n_in] *= env_in
        out[-n_out:] *= env_out
    return out


def stereo_delay_pad(mono: np.ndarray, delay_samples: int, r_gain: float = 0.98) -> np.ndarray:
    """Zero-padded short stereo micro-delay (zero wrap-around, phase-safe)."""
    out = np.empty((len(mono), 2), dtype=np.float64)
    out[:, 0] = mono
    d = max(0, int(delay_samples))
    if d == 0 or d >= len(mono):
        out[:, 1] = mono * r_gain
    else:
        out[:d, 1] = 0.0
        out[d:, 1] = mono[:-d] * r_gain
    return out


def save_wav_stereo(
    path: Path,
    audio: np.ndarray,
    sr: int = SR,
    peak_db: float = -1.5,
    fade_in_ms: float = 5.0,
    fade_out_ms: float = 60.0,
) -> None:
    """Normalize safely with soft analog limiting, edge fades, and write 16-bit PCM WAV."""
    path.parent.mkdir(parents=True, exist_ok=True)
    if audio.ndim == 1:
        audio = np.stack([audio, audio], axis=1)
    audio = np.nan_to_num(audio.astype(np.float64), nan=0.0, posinf=0.0, neginf=0.0)
    # Remove DC offset before fades so edges stay anchored at zero
    audio -= np.mean(audio, axis=0, keepdims=True)
    audio = _apply_edge_fades(audio, sr, fade_in_ms, fade_out_ms)
    # Gentle musical soft-clip saturation for organic warmth
    peak = float(np.max(np.abs(audio)))
    if peak > 1e-8:
        target = 10.0 ** (peak_db / 20.0)
        audio = audio * (target / peak)
        audio = np.tanh(audio * 1.08) / math.tanh(1.08) * target
    pcm = np.clip(audio * 32767.0, -32767, 32767).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())


def save_wav_mono(
    path: Path,
    audio: np.ndarray,
    sr: int = SR,
    peak_db: float = -1.8,
    fade_in_ms: float = 5.0,
    fade_out_ms: float = 40.0,
) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    audio = np.nan_to_num(audio.astype(np.float64), nan=0.0)
    audio -= float(np.mean(audio))
    audio = _apply_edge_fades(audio, sr, fade_in_ms, fade_out_ms)
    peak = float(np.max(np.abs(audio)))
    if peak > 1e-8:
        target = 10.0 ** (peak_db / 20.0)
        audio = audio * (target / peak)
        audio = np.tanh(audio * 1.06) / math.tanh(1.06) * target
    pcm = np.clip(audio * 32767.0, -32767, 32767).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())


def butter_bp(x: np.ndarray, lo: float, hi: float, sr: int = SR, order: int = 2) -> np.ndarray:
    nyq = 0.5 * sr
    lo_n = max(1e-4, min(0.98, lo / nyq))
    hi_n = max(lo_n + 1e-4, min(0.99, hi / nyq))
    sos = signal.butter(order, [lo_n, hi_n], btype="bandpass", output="sos")
    return signal.sosfilt(sos, x, axis=0)


def butter_lp(x: np.ndarray, cutoff: float, sr: int = SR, order: int = 2) -> np.ndarray:
    nyq = 0.5 * sr
    wn = max(1e-4, min(0.99, cutoff / nyq))
    sos = signal.butter(order, wn, btype="lowpass", output="sos")
    return signal.sosfilt(sos, x, axis=0)


def butter_hp(x: np.ndarray, cutoff: float, sr: int = SR, order: int = 2) -> np.ndarray:
    nyq = 0.5 * sr
    wn = max(1e-4, min(0.99, cutoff / nyq))
    sos = signal.butter(order, wn, btype="highpass", output="sos")
    return signal.sosfilt(sos, x, axis=0)


def pink_noise(n: int, rng: np.random.Generator) -> np.ndarray:
    """True 1/f pink noise via spectral shaping (zero digital harshness)."""
    white = rng.standard_normal(n)
    spec = np.fft.rfft(white)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    scale = 1.0 / np.maximum(freqs, 18.0) ** 0.52
    scale[0] = 0.0
    out = np.fft.irfft(spec * scale, n=n)
    return out / (np.std(out) + 1e-9)


def brown_noise(n: int, rng: np.random.Generator) -> np.ndarray:
    white = rng.standard_normal(n)
    spec = np.fft.rfft(white)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    scale = 1.0 / np.maximum(freqs, 16.0) ** 0.95
    scale[0] = 0.0
    out = np.fft.irfft(spec * scale, n=n)
    return out / (np.std(out) + 1e-9)


def dynamic_resonant_bp(
    x: np.ndarray,
    freq_curve: np.ndarray,
    q_curve: np.ndarray,
    sr: int = SR,
    block: int = 256,
) -> np.ndarray:
    """Time-varying resonant biquad bandpass filter for authentic howling polar wind."""
    n = len(x)
    y = np.zeros(n, dtype=np.float64)
    z1 = 0.0
    z2 = 0.0
    nyq = 0.5 * sr
    for start in range(0, n, block):
        end = min(n, start + block)
        mid = (start + end) // 2
        f0 = float(np.clip(freq_curve[mid], 35.0, nyq * 0.85))
        q = float(np.clip(q_curve[mid], 0.6, 18.0))
        w0 = 2.0 * math.pi * f0 / sr
        alpha = math.sin(w0) / (2.0 * q)
        c0 = math.cos(w0)
        b0 = alpha
        b1 = 0.0
        b2 = -alpha
        a0 = 1.0 + alpha
        a1 = -2.0 * c0
        a2 = 1.0 - alpha
        b = np.array([b0 / a0, b1 / a0, b2 / a0], dtype=np.float64)
        a = np.array([1.0, a1 / a0, a2 / a0], dtype=np.float64)
        seg, zf = signal.lfilter(b, a, x[start:end], zi=[z1, z2])
        y[start:end] = seg
        z1, z2 = float(zf[0]), float(zf[1])
    return y


def acoustic_reverb(
    audio: np.ndarray,
    sr: int = SR,
    wet: float = 0.28,
    rt60: float = 1.6,
    damp_hz: float = 4200.0,
    width: float = 0.42,
) -> np.ndarray:
    """Mono-compatible stereo hall/winter-cavern reverb via Mid/Side orthogonal IR convolution."""
    if audio.ndim == 1:
        audio = np.stack([audio, audio], axis=1)
    rng = np.random.default_rng(7712)
    ir_len = int(sr * min(3.2, rt60 * 1.15))
    t = np.arange(ir_len, dtype=np.float64) / sr
    decay = np.exp(-6.9078 * t / max(0.2, rt60))
    # Smooth initial build so reverb never smears sharp transients
    predelay = int(0.014 * sr)
    build = np.clip((np.arange(ir_len) - predelay) / (0.018 * sr), 0.0, 1.0)
    env = decay * build

    ir_mid = rng.standard_normal(ir_len) * env
    ir_side = rng.standard_normal(ir_len) * env
    # Subtle early reflections anchored in Mid with gentle stereo spread
    for ms, g_l, g_r in [(17, 0.45, 0.25), (29, 0.22, 0.42), (43, 0.30, 0.18), (61, 0.18, 0.28)]:
        idx = int(ms * 0.001 * sr)
        if idx < ir_len:
            ir_mid[idx] += 0.5 * (g_l + g_r)
            ir_side[idx] += 0.5 * (g_l - g_r)

    ir_mid = butter_lp(butter_hp(ir_mid, 90.0, sr, 2), damp_hz, sr, 2)
    ir_side = butter_lp(butter_hp(ir_side, 160.0, sr, 2), damp_hz, sr, 2)
    # Orthogonalize side IR against mid IR so L/R never cancel in mono sum
    ir_side -= (np.dot(ir_mid, ir_side) / (np.dot(ir_mid, ir_mid) + 1e-12)) * ir_mid
    ir_mid /= np.sqrt(np.sum(ir_mid ** 2) + 1e-12)
    ir_side /= np.sqrt(np.sum(ir_side ** 2) + 1e-12)
    w = float(np.clip(width, 0.0, 0.65))
    ir_l = ir_mid + w * ir_side
    ir_r = ir_mid - w * ir_side
    norm = math.sqrt(1.0 + w * w)
    ir_l /= norm
    ir_r /= norm

    wet_l = signal.fftconvolve(audio[:, 0], ir_l, mode="full")[: len(audio)]
    wet_r = signal.fftconvolve(audio[:, 1], ir_r, mode="full")[: len(audio)]
    out = np.empty_like(audio)
    out[:, 0] = audio[:, 0] * (1.0 - wet * 0.5) + wet_l * wet
    out[:, 1] = audio[:, 1] * (1.0 - wet * 0.5) + wet_r * wet
    return out


def karplus_plucked(
    freq: float,
    dur: float,
    rng: np.random.Generator,
    brightness: float = 0.22,
    damping: float = 0.9965,
    attack_ms: float = 22.0,
    sr: int = SR,
) -> np.ndarray:
    """Physical Karplus-Strong waveguide with warm felt-piano hammer softening (zero metallic twang)."""
    n = int(sr * dur)
    delay = max(4, int(round(sr / max(30.0, freq))))
    # Soft felt-mallet excitation (warmly low-passed noise burst)
    exc = butter_lp(rng.standard_normal(delay), min(sr * 0.36, freq * (1.6 + 4.8 * brightness)), sr, 2)
    exc -= np.mean(exc)
    exc /= (np.max(np.abs(exc)) + 1e-9)
    buf = exc.copy()
    out = np.zeros(n, dtype=np.float64)
    ptr = 0
    prev = buf[-1]
    a = 0.50 + 0.44 * (1.0 - brightness)
    for i in range(n):
        cur = buf[ptr]
        out[i] = cur
        nxt = damping * (a * cur + (1.0 - a) * prev)
        buf[ptr] = nxt
        prev = cur
        ptr += 1
        if ptr >= delay:
            ptr = 0
    # Warm felt-hammer attack removes harsh string pluck
    att = min(n, max(8, int(attack_ms * 0.001 * sr)))
    out[:att] *= np.sin(np.linspace(0.0, math.pi * 0.5, att)) ** 1.6
    out = butter_lp(out, min(sr * 0.42, freq * (2.4 + 6.5 * brightness)), sr, 2)
    rel = min(n, int(0.08 * sr))
    out[-rel:] *= np.linspace(1.0, 0.0, rel)
    return out


def modal_strike(
    dur: float,
    modes: list[tuple[float, float, float]],
    rng: np.random.Generator,
    strike_noise_hz: tuple[float, float] = (1400.0, 5200.0),
    strike_ms: float = 6.0,
    sr: int = SR,
) -> np.ndarray:
    """Physical modal synthesis: real inharmonic metal/glass/stone body modes + physical impact transient."""
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / sr
    out = np.zeros(n, dtype=np.float64)

    # Physical mallet/contact transient (filtered short impulse noise)
    imp = rng.standard_normal(n) * np.exp(-t / max(0.001, strike_ms * 0.001))
    imp = butter_bp(imp, strike_noise_hz[0], strike_noise_hz[1], sr, 2)
    out += imp * 0.42

    for freq, amp, tau in modes:
        if freq >= sr * 0.47:
            continue
        # Tiny natural pitch drop right after physical impact
        ph = 2.0 * math.pi * (freq * t + freq * 0.004 * (1.0 - np.exp(-t / 0.012)) * 0.012)
        phase0 = rng.uniform(0.0, 2.0 * math.pi)
        env = (1.0 - np.exp(-t / 0.0015)) * np.exp(-t / max(0.004, tau))
        out += amp * env * np.sin(ph + phase0)
    return out


# =========================== 1. WINTER WIND & SNOW TRANSITION ===========================

def build_snow_transition(rng: np.random.Generator) -> np.ndarray:
    """
    2.85s Stereo Snow-Submersion & Wind-Parting Transition synced to TitleIntroOverlay's 2.50s curve:
    - 0.00..0.92s (先渐快): delicate frost breeze -> accelerating blizzard wind rush sweeping across stereo field
    - 0.92..1.15s (雪白峰值): muffled polar snow crest + soft acoustic frosted glass/piano harmonic bloom
    - 1.15..2.85s (后渐慢): wide wind parting -> silky decelerating snow-crystal drift & mountain air calm
    """
    dur = 2.85
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR

    # Exact speed-ramp intensity curve matching TitleIntroOverlay (peaks sharply near 0.92s, long calm tail)
    rush = np.where(
        t < 0.92,
        0.12 + 0.88 * (np.clip(t / 0.92, 0.0, 1.0) ** 2.15),
        np.exp(-(np.maximum(0.0, t - 0.92) / 0.68) ** 1.25),
    )
    # Soft fade-in at 0.00s and fade-out at 2.85s
    rush *= np.clip(t / 0.06, 0.0, 1.0) * np.clip((dur - t) / 0.45, 0.0, 1.0)

    # Decorrelated stereo noise beds (pink + brown + fine snow powder)
    p_l, p_r = pink_noise(n, rng), pink_noise(n, rng)
    b_l, b_r = brown_noise(n, rng), brown_noise(n, rng)
    w_l, w_r = rng.standard_normal(n), rng.standard_normal(n)

    # Layer 1: Deep polar canyon sub-wind pressure (65..240 Hz)
    low_f = 85.0 + 135.0 * rush
    low_q = 0.95 + 0.45 * rush
    low_l = dynamic_resonant_bp(b_l, low_f, low_q) * (0.30 + 0.70 * rush)
    low_r = dynamic_resonant_bp(b_r, low_f * 1.04, low_q) * (0.30 + 0.70 * rush)

    # Layer 2: Broad natural blizzard air body (low-Q silky wind gusts, ZERO thin jet-whistle!)
    howl_f1 = 220.0 + 520.0 * (rush ** 1.25) + 32.0 * np.sin(2.0 * math.pi * 1.4 * t)
    howl_f2 = 460.0 + 780.0 * (rush ** 1.35) + 48.0 * np.cos(2.0 * math.pi * 1.1 * t)
    howl_q = 1.05 + 0.95 * (rush ** 1.1)
    howl_l = (
        dynamic_resonant_bp(p_l, howl_f1, howl_q) * 0.72
        + dynamic_resonant_bp(p_r, howl_f2, howl_q * 0.9) * 0.36
    ) * (0.20 + 0.80 * (rush ** 1.08))
    howl_r = (
        dynamic_resonant_bp(p_r, howl_f1 * 1.03, howl_q) * 0.72
        + dynamic_resonant_bp(p_l, howl_f2 * 0.97, howl_q * 0.9) * 0.36
    ) * (0.20 + 0.80 * (rush ** 1.08))

    # Layer 3: Velvety driven snow powder brush / ice-grain spray (1800..7200 Hz)
    pan = np.where(t < 1.05, -0.42 + 0.84 * np.clip(t / 1.05, 0.0, 1.0), 0.42 * np.exp(-(t - 1.05) / 0.55))
    pan_l = np.cos((pan + 1.0) * math.pi * 0.25)
    pan_r = np.sin((pan + 1.0) * math.pi * 0.25)
    snow_hi_l = butter_bp(w_l, 1800.0, 7200.0, SR, 2) * (rush ** 1.40) * (0.55 + 0.65 * pan_l)
    snow_hi_r = butter_bp(w_r, 1900.0, 7400.0, SR, 2) * (rush ** 1.40) * (0.55 + 0.65 * pan_r)

    # Layer 4: Hushed distant felt-piano air blooming gently as snow parts open (0.94..2.45s)
    shimmer = np.zeros((n, 2), dtype=np.float64)
    for onset, hz, amp, p_side in [
        (0.95, 293.66, 0.14, -0.22),   # D4 warm hushed felt-piano anchor
        (1.04, 440.00, 0.12, 0.24),    # A4
        (1.16, 659.25, 0.09, -0.14),   # E5 airy winter fifth
        (1.32, 880.00, 0.06, 0.28),    # A5 faint high snow air
    ]:
        st = int(onset * SR)
        rem = min(n - st, int(1.55 * SR))
        if rem > 64:
            note = karplus_plucked(hz, rem / SR, rng, brightness=0.10, damping=0.9982, attack_ms=34.0)
            shimmer[st : st + len(note), 0] += note * amp * (0.76 - 0.32 * p_side)
            shimmer[st : st + len(note), 1] += note * amp * (0.76 + 0.32 * p_side)

    mix = np.zeros((n, 2), dtype=np.float64)
    mix[:, 0] = low_l * 0.65 + howl_l * 0.78 + snow_hi_l * 0.36 + shimmer[:, 0]
    mix[:, 1] = low_r * 0.65 + howl_r * 0.78 + snow_hi_r * 0.36 + shimmer[:, 1]
    mix = butter_lp(mix, 7600.0, SR, 2)

    mix = acoustic_reverb(mix, SR, wet=0.36, rt60=2.1, damp_hz=4400.0, width=0.58)
    # Clean fade at very end
    tail = int(0.32 * SR)
    mix[-tail:] *= np.linspace(1.0, 0.0, tail)[:, None] ** 1.4
    return mix


# =========================== 2. TACTILE PHYSICAL UI FOLEY ===========================

def build_ui_hover(rng: np.random.Generator) -> np.ndarray:
    """0.06s Feather-light brushed metal / watch-escapement whisper (zero electronic tone)."""
    dur = 0.062
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    # Soft brushed titanium slide + microscopic mechanical tick
    brush = butter_bp(rng.standard_normal(n), 2800.0, 7400.0, SR, 2) * np.exp(-t / 0.011) * (1.0 - np.exp(-t / 0.0018))
    tick = modal_strike(
        dur,
        [(2350.0, 0.30, 0.009), (4120.0, 0.22, 0.006), (6200.0, 0.12, 0.004)],
        rng,
        strike_noise_hz=(2200.0, 6800.0),
        strike_ms=2.2,
    )
    out = tick * 0.48 + brush * 0.42
    out *= np.clip((dur - t) / 0.012, 0.0, 1.0)
    return out


def build_ui_click(rng: np.random.Generator) -> np.ndarray:
    """0.095s Precision Leica-shutter / machined titanium detent switch click (zero beep)."""
    dur = 0.095
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    # Primary physical switch press (damped solid body thock + crisp metal leaf click)
    press = modal_strike(
        dur,
        [
            (195.0, 0.48, 0.014),   # warm mechanical housing thump
            (690.0, 0.36, 0.011),   # titanium casing body
            (1840.0, 0.28, 0.008),  # crisp detent click
            (3780.0, 0.22, 0.005),  # metallic snap brilliance
            (5900.0, 0.10, 0.003),
        ],
        rng,
        strike_noise_hz=(900.0, 6500.0),
        strike_ms=2.6,
    )
    # Subtle micro release spring settle 19ms later (signature of real mechanical switches!)
    rel_idx = int(0.019 * SR)
    rel_len = n - rel_idx
    rel = modal_strike(
        rel_len / SR,
        [(1320.0, 0.14, 0.007), (3150.0, 0.12, 0.005)],
        rng,
        strike_noise_hz=(2000.0, 6200.0),
        strike_ms=2.0,
    )
    press[rel_idx : rel_idx + len(rel)] += rel * 0.45
    press = butter_lp(press, 5800.0, SR, 2)
    stereo = stereo_delay_pad(press, 3, 0.96)
    stereo = acoustic_reverb(stereo, SR, wet=0.09, rt60=0.35, damp_hz=3600.0)
    return stereo


def build_ui_modal_open(rng: np.random.Generator) -> np.ndarray:
    """0.24s Brushed aluminum archival drawer slide + soft magnetic latch settle."""
    dur = 0.24
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    p_l, p_r = pink_noise(n, rng), pink_noise(n, rng)
    slide_env = (1.0 - np.exp(-t / 0.018)) * np.exp(-t / 0.075)
    f_sweep = 950.0 + 2100.0 * np.clip(t / 0.14, 0.0, 1.0)
    slide_l = dynamic_resonant_bp(p_l, f_sweep, np.full(n, 2.2)) * slide_env * 0.55
    slide_r = dynamic_resonant_bp(p_r, f_sweep * 1.06, np.full(n, 2.2)) * slide_env * 0.55

    # Soft magnetic latch click at 42ms
    latch_st = int(0.042 * SR)
    latch = modal_strike(
        (n - latch_st) / SR,
        [(220.0, 0.40, 0.022), (820.0, 0.26, 0.018), (2180.0, 0.18, 0.014)],
        rng,
        strike_noise_hz=(1200.0, 5000.0),
        strike_ms=3.5,
    )
    mix = np.stack([slide_l, slide_r], axis=1)
    mix[latch_st : latch_st + len(latch), 0] += latch * 0.55
    mix[latch_st : latch_st + len(latch), 1] += latch * 0.52
    mix = acoustic_reverb(mix, SR, wet=0.16, rt60=0.55, damp_hz=4200.0)
    mix[-int(0.025 * SR) :] *= np.linspace(1.0, 0.0, int(0.025 * SR))[:, None]
    return mix


def build_ui_modal_close(rng: np.random.Generator) -> np.ndarray:
    """0.19s Archival folio soft close thump + descending air brush."""
    dur = 0.19
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    p_l, p_r = pink_noise(n, rng), pink_noise(n, rng)
    env = (1.0 - np.exp(-t / 0.012)) * np.exp(-t / 0.052)
    f_sweep = 2200.0 - 1450.0 * np.clip(t / 0.12, 0.0, 1.0)
    sl_l = dynamic_resonant_bp(p_l, f_sweep, np.full(n, 2.0)) * env * 0.45
    sl_r = dynamic_resonant_bp(p_r, f_sweep * 0.95, np.full(n, 2.0)) * env * 0.45

    thump = modal_strike(
        dur,
        [(135.0, 0.58, 0.026), (340.0, 0.30, 0.018), (920.0, 0.14, 0.010)],
        rng,
        strike_noise_hz=(400.0, 2600.0),
        strike_ms=4.5,
    )
    mix = np.stack([sl_l + thump * 0.58, sl_r + thump * 0.56], axis=1)
    mix = acoustic_reverb(mix, SR, wet=0.14, rt60=0.45, damp_hz=3000.0)
    mix[-int(0.02 * SR) :] *= np.linspace(1.0, 0.0, int(0.02 * SR))[:, None]
    return mix


def build_ui_launch(rng: np.random.Generator) -> np.ndarray:
    """0.72s Heavy titanium vault bolt engaging + polar wind exhale + warm acoustic felt-piano D chord."""
    dur = 0.72
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR

    # Heavy physical lock bolt (two-stage solid metal engagement)
    bolt1 = modal_strike(
        dur,
        [(88.0, 0.72, 0.065), (215.0, 0.45, 0.038), (640.0, 0.30, 0.024), (1780.0, 0.22, 0.014)],
        rng,
        strike_noise_hz=(500.0, 4800.0),
        strike_ms=4.5,
    )
    bolt2_st = int(0.055 * SR)
    bolt2 = modal_strike(
        (n - bolt2_st) / SR,
        [(142.0, 0.52, 0.045), (520.0, 0.32, 0.022), (2420.0, 0.20, 0.012)],
        rng,
        strike_noise_hz=(1200.0, 6200.0),
        strike_ms=3.0,
    )
    bolt = bolt1.copy()
    bolt[bolt2_st : bolt2_st + len(bolt2)] += bolt2 * 0.65

    # Polar air pressure release exhale
    wind_l = dynamic_resonant_bp(pink_noise(n, rng), 380.0 + 750.0 * np.exp(-t / 0.22), np.full(n, 2.4))
    wind_r = dynamic_resonant_bp(pink_noise(n, rng), 410.0 + 720.0 * np.exp(-t / 0.22), np.full(n, 2.4))
    w_env = (1.0 - np.exp(-t / 0.025)) * np.exp(-t / 0.26)

    # Warm hushed acoustic felt-piano resonance (D3 + A3 + D4, zero guitar twang!)
    ch = np.zeros((n, 2), dtype=np.float64)
    for st_s, hz, amp, pan in [(0.035, 146.83, 0.28, -0.15), (0.065, 220.0, 0.22, 0.15), (0.10, 293.66, 0.16, 0.0)]:
        s0 = int(st_s * SR)
        note = karplus_plucked(hz, (n - s0) / SR, rng, brightness=0.07, damping=0.9980, attack_ms=36.0)
        ch[s0 : s0 + len(note), 0] += note * amp * (1.0 - 0.3 * pan)
        ch[s0 : s0 + len(note), 1] += note * amp * (1.0 + 0.3 * pan)
    ch = butter_lp(ch, 980.0, SR, 2)

    bolt_st = stereo_delay_pad(bolt, 4, 0.97)
    mix = np.zeros((n, 2), dtype=np.float64)
    mix[:, 0] = bolt_st[:, 0] * 0.62 + wind_l * w_env * 0.34 + ch[:, 0]
    mix[:, 1] = bolt_st[:, 1] * 0.60 + wind_r * w_env * 0.34 + ch[:, 1]
    mix = acoustic_reverb(mix, SR, wet=0.26, rt60=1.25, damp_hz=4200.0)
    return mix


# =========================== 3. GAMEPLAY PHYSICAL FOLEY SFX ===========================

def build_gameplay_sfx(rng: np.random.Generator) -> None:
    # sfx_pick: ceramic/stone tile lifted off blueprint paper
    dur = 0.09
    pick = modal_strike(
        dur,
        [(440.0, 0.34, 0.015), (1180.0, 0.32, 0.011), (2640.0, 0.24, 0.008), (4400.0, 0.12, 0.005)],
        rng,
        strike_noise_hz=(1800.0, 7200.0),
        strike_ms=3.2,
    )
    save_wav_mono(OUT_DIR / "sfx_pick.wav", pick, peak_db=-3.0)

    # sfx_place: heavy slate-and-titanium module seating solidly into grid socket
    dur = 0.17
    place_body = modal_strike(
        dur,
        [(118.0, 0.68, 0.034), (285.0, 0.42, 0.022), (760.0, 0.26, 0.016), (1920.0, 0.20, 0.010)],
        rng,
        strike_noise_hz=(600.0, 4200.0),
        strike_ms=3.8,
    )
    # Crisp magnetic pin click 14ms later
    pin_st = int(0.014 * SR)
    pin = modal_strike(
        (len(place_body) - pin_st) / SR,
        [(1680.0, 0.24, 0.011), (3420.0, 0.18, 0.007)],
        rng,
        strike_noise_hz=(2200.0, 6800.0),
        strike_ms=2.0,
    )
    place_body[pin_st : pin_st + len(pin)] += pin * 0.55
    save_wav_stereo(OUT_DIR / "sfx_place.wav", acoustic_reverb(place_body, SR, wet=0.14, rt60=0.45, damp_hz=3200.0), peak_db=-2.2, fade_out_ms=55.0)

    # sfx_invalid: muted wooden-metal mechanical double-knock (NO harsh buzzer!)
    dur = 0.21
    n = int(SR * dur)
    inv = np.zeros(n, dtype=np.float64)
    for st_s, scale in [(0.0, 1.0), (0.078, 0.72)]:
        s0 = int(st_s * SR)
        k = modal_strike(
            (n - s0) / SR,
            [(132.0, 0.62, 0.024), (275.0, 0.36, 0.016), (510.0, 0.18, 0.010)],
            rng,
            strike_noise_hz=(350.0, 1800.0),
            strike_ms=4.5,
        )
        inv[s0 : s0 + len(k)] += k * scale
    save_wav_mono(OUT_DIR / "sfx_invalid.wav", inv, peak_db=-2.8)

    # sfx_insure: crisp brass vault lock click + frosted jade glass chime
    dur = 0.42
    n = int(SR * dur)
    lock = modal_strike(
        dur,
        [(310.0, 0.42, 0.018), (1480.0, 0.32, 0.014), (3120.0, 0.22, 0.009)],
        rng,
        strike_noise_hz=(1400.0, 6200.0),
        strike_ms=2.5,
    )
    chime_st = int(0.032 * SR)
    jade = modal_strike(
        (n - chime_st) / SR,
        # Real crystal/jade inharmonic modal ratios (1.0, 2.756, 5.404)
        [(1174.66, 0.36, 0.18), (1760.0, 0.22, 0.14), (3237.0, 0.11, 0.08)],
        rng,
        strike_noise_hz=(2800.0, 7500.0),
        strike_ms=2.2,
    )
    ins = lock * 0.65
    ins[chime_st : chime_st + len(jade)] += jade * 0.58
    save_wav_stereo(OUT_DIR / "sfx_insure.wav", acoustic_reverb(ins, SR, wet=0.22, rt60=0.9, damp_hz=5400.0), peak_db=-2.0, fade_out_ms=100.0)

    # sfx_fire_ballista: kinetic mechanical rail-bolt release + tight supersonic air whip
    dur = 0.15
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    bolt = modal_strike(
        dur,
        [(165.0, 0.52, 0.022), (620.0, 0.34, 0.014), (1890.0, 0.25, 0.009)],
        rng,
        strike_noise_hz=(1200.0, 7800.0),
        strike_ms=3.0,
    )
    crack = butter_bp(rng.standard_normal(n), 2200.0, 9600.0, SR, 2) * np.exp(-t / 0.018)
    punch = np.sin(2.0 * math.pi * (150.0 * np.exp(-t / 0.025) + 55.0) * t) * np.exp(-t / 0.032) * 0.45
    ballista = bolt * 0.55 + crack * 0.42 + punch * 0.50
    save_wav_mono(OUT_DIR / "sfx_fire_ballista.wav", ballista, peak_db=-2.5)

    # sfx_fire_obelisk: heavy rail-laser cannon recoil thump + air-tear crackle + dark metallic barrel ring
    dur = 0.28
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    sub = np.sin(2.0 * math.pi * (115.0 * np.exp(-t / 0.045) + 42.0) * t) * np.exp(-t / 0.085) * 0.72
    barrel = modal_strike(
        dur,
        [(190.0, 0.38, 0.065), (435.0, 0.26, 0.048), (1120.0, 0.18, 0.028)],
        rng,
        strike_noise_hz=(800.0, 5600.0),
        strike_ms=5.0,
    )
    air_tear = dynamic_resonant_bp(
        rng.standard_normal(n),
        3200.0 * np.exp(-t / 0.07) + 420.0,
        np.full(n, 1.8),
    ) * np.exp(-t / 0.075) * 0.58
    obelisk = sub + barrel * 0.48 + air_tear
    save_wav_stereo(OUT_DIR / "sfx_fire_obelisk.wav", acoustic_reverb(obelisk, SR, wet=0.16, rt60=0.65, damp_hz=3800.0), peak_db=-1.8)

    # sfx_crit: razor-crisp tempered ice/steel shatter resonance
    dur = 0.28
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    shatter = modal_strike(
        dur,
        [(1567.98, 0.40, 0.09), (2349.32, 0.32, 0.075), (3890.0, 0.22, 0.045), (5420.0, 0.14, 0.025)],
        rng,
        strike_noise_hz=(3200.0, 11000.0),
        strike_ms=2.8,
    )
    snap = butter_hp(rng.standard_normal(n), 3800.0, SR, 2) * np.exp(-t / 0.014) * 0.35
    save_wav_stereo(OUT_DIR / "sfx_crit.wav", acoustic_reverb(shatter + snap, SR, wet=0.18, rt60=0.75, damp_hz=6800.0), peak_db=-2.0)

    # sfx_kill: brittle obsidian/ice crumble + low-mid punch + airy ash/snow scatter (+6dB loudness lift)
    dur = 0.21
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    crumble = np.zeros(n, dtype=np.float64)
    for ms, amp, f_lo, f_hi in [(0, 0.90, 650, 3800), (13, 0.72, 1400, 6200), (28, 0.52, 2200, 8200)]:
        s0 = int(ms * 0.001 * SR)
        rem = n - s0
        seg = butter_bp(rng.standard_normal(rem), f_lo, f_hi, SR, 2) * np.exp(-np.arange(rem) / (0.028 * SR))
        crumble[s0:] += seg * amp
    thud = np.sin(2.0 * math.pi * (175.0 * np.exp(-t / 0.030) + 62.0) * t) * np.exp(-t / 0.050) * 0.62
    scatter = butter_bp(pink_noise(n, rng), 1400.0, 6800.0, SR, 2) * np.exp(-t / 0.078) * 0.48
    kill_sig = np.tanh((crumble + thud + scatter) * 1.45)
    save_wav_mono(OUT_DIR / "sfx_kill.wav", kill_sig, peak_db=-0.9, fade_out_ms=50.0)

    # sfx_wall_hit: massive reinforced-concrete gate impact + gravel debris + steel shudder
    dur = 0.38
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    boom = np.sin(2.0 * math.pi * (82.0 * np.exp(-t / 0.055) + 32.0) * t) * np.exp(-t / 0.125) * 0.85
    stone = butter_bp(brown_noise(n, rng), 65.0, 620.0, SR, 2) * np.exp(-t / 0.095) * 0.65
    gravel = butter_bp(rng.standard_normal(n), 1400.0, 5800.0, SR, 2) * np.exp(-t / 0.045) * 0.35
    rebar = modal_strike(dur, [(168.0, 0.26, 0.09), (389.0, 0.16, 0.06)], rng, strike_noise_hz=(400.0, 2200.0), strike_ms=6.0)
    wall = boom + stone + gravel + rebar * 0.45
    save_wav_stereo(OUT_DIR / "sfx_wall_hit.wav", acoustic_reverb(wall, SR, wet=0.20, rt60=0.85, damp_hz=2600.0), peak_db=-1.2, fade_out_ms=80.0)

    # sfx_refine: acoustic glass-harp & frosted bell harmonic arpeggio (D5 -> F#5 -> A5 -> D6)
    dur = 0.82
    n = int(SR * dur)
    ref = np.zeros((n, 2), dtype=np.float64)
    for st_s, hz, pan in [(0.0, 587.33, -0.35), (0.085, 739.99, -0.10), (0.17, 880.00, 0.15), (0.26, 1174.66, 0.35)]:
        s0 = int(st_s * SR)
        rem = n - s0
        tone = karplus_plucked(hz, rem / SR, rng, brightness=0.45, damping=0.9978)
        bell = modal_strike(rem / SR, [(hz, 0.25, 0.22), (hz * 2.756, 0.08, 0.09)], rng, strike_noise_hz=(2400, 6800), strike_ms=2.0)
        voice = tone * 0.62 + bell * 0.38
        ref[s0 : s0 + len(voice), 0] += voice * (0.78 - 0.32 * pan)
        ref[s0 : s0 + len(voice), 1] += voice * (0.78 + 0.32 * pan)
    save_wav_stereo(OUT_DIR / "sfx_refine.wav", acoustic_reverb(ref, SR, wet=0.30, rt60=1.4, damp_hz=5800.0), peak_db=-1.8, fade_out_ms=110.0)

    # sfx_upgrade: heavy hydraulic forge latch + forged steel ring + acoustic triad swell
    dur = 0.65
    n = int(SR * dur)
    forge = modal_strike(
        dur,
        [(130.0, 0.55, 0.06), (392.0, 0.34, 0.14), (784.0, 0.24, 0.18), (1568.0, 0.14, 0.12)],
        rng,
        strike_noise_hz=(900.0, 5200.0),
        strike_ms=4.0,
    )
    up = stereo_delay_pad(forge, 6, 0.98)
    for st_s, hz, pan in [(0.07, 440.0, -0.25), (0.15, 659.25, 0.25)]:
        s0 = int(st_s * SR)
        note = karplus_plucked(hz, (n - s0) / SR, rng, brightness=0.42, damping=0.9976)
        up[s0 : s0 + len(note), 0] += note * 0.35 * (0.8 - 0.25 * pan)
        up[s0 : s0 + len(note), 1] += note * 0.35 * (0.8 + 0.25 * pan)
    save_wav_stereo(OUT_DIR / "sfx_upgrade.wav", acoustic_reverb(up, SR, wet=0.28, rt60=1.2, damp_hz=5200.0), peak_db=-1.8, fade_out_ms=110.0)

    # sfx_extract: luminous felt-piano + wind-breeze triumph chord (D4 -> A4 -> D5 -> F#5 -> A5)
    dur = 1.25
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    ext = np.zeros((n, 2), dtype=np.float64)
    for st_s, hz, amp, pan in [
        (0.00, 293.66, 0.38, -0.30),
        (0.07, 440.00, 0.34, -0.10),
        (0.14, 587.33, 0.34, 0.10),
        (0.22, 739.99, 0.30, 0.25),
        (0.31, 880.00, 0.26, 0.38),
    ]:
        s0 = int(st_s * SR)
        note = karplus_plucked(hz, (n - s0) / SR, rng, brightness=0.38, damping=0.9982)
        ext[s0 : s0 + len(note), 0] += note * amp * (0.80 - 0.30 * pan)
        ext[s0 : s0 + len(note), 1] += note * amp * (0.80 + 0.30 * pan)
    # Soft ascending winter breeze lift
    breeze_env = (1.0 - np.exp(-t / 0.14)) * np.exp(-t / 0.55)
    ext[:, 0] += dynamic_resonant_bp(pink_noise(n, rng), 520.0 + 700.0 * t, np.full(n, 2.5)) * breeze_env * 0.22
    ext[:, 1] += dynamic_resonant_bp(pink_noise(n, rng), 560.0 + 700.0 * t, np.full(n, 2.5)) * breeze_env * 0.22
    save_wav_stereo(OUT_DIR / "sfx_extract.wav", acoustic_reverb(ext, SR, wet=0.36, rt60=1.8, damp_hz=5600.0), peak_db=-1.6, fade_out_ms=120.0)

    # sfx_fail: solemn deep cast-bronze fortress bell toll + cold wind exhale
    dur = 1.35
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    # Authentic minor-third bronze church/fortress bell modal ratios
    bell = modal_strike(
        dur,
        [
            (110.0, 0.52, 0.65),    # hum
            (220.0, 0.44, 0.45),    # prime
            (261.63, 0.34, 0.38),   # minor 3rd (solemn)
            (329.63, 0.22, 0.28),   # 5th
            (440.0, 0.16, 0.20),    # nominal
            (659.25, 0.08, 0.10),
        ],
        rng,
        strike_noise_hz=(300.0, 1900.0),
        strike_ms=8.0,
    )
    sigh_l = dynamic_resonant_bp(brown_noise(n, rng), 340.0 - 160.0 * (t / dur), np.full(n, 2.2)) * np.exp(-t / 0.55) * 0.32
    sigh_r = dynamic_resonant_bp(brown_noise(n, rng), 320.0 - 150.0 * (t / dur), np.full(n, 2.2)) * np.exp(-t / 0.55) * 0.32
    bell_st = stereo_delay_pad(bell, 12, 0.97)
    fail = np.stack([bell_st[:, 0] * 0.72 + sigh_l, bell_st[:, 1] * 0.70 + sigh_r], axis=1)
    save_wav_stereo(OUT_DIR / "sfx_fail.wav", acoustic_reverb(fail, SR, wet=0.34, rt60=1.8, damp_hz=3000.0, width=0.38), peak_db=-1.8, fade_out_ms=120.0)


def build_extra_sfx(rng: np.random.Generator) -> list[Path]:
    """8 compact mono 44.1 kHz physical-modeling foley cues (<=250 KB raw total)."""
    created: list[Path] = []

    # 1. sfx_boss_horn (0.78s, ~68.8 KB): deep bronze-brass abyssal foghorn + sub wind growl
    dur = 0.78
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    f0 = 73.42 * (1.0 + 0.03 * np.exp(-t / 0.14) - 0.04 * (t / dur))  # D2 solemn drop
    phase = 2.0 * math.pi * np.cumsum(f0) / SR
    brass = np.zeros(n, dtype=np.float64)
    for k, amp in [(1, 0.85), (2, 0.62), (3, 0.42), (4, 0.25), (5, 0.16), (6, 0.10)]:
        brass += amp * np.sin(k * phase + 0.2 * k)
    horn_env = (1.0 - np.exp(-t / 0.075)) * np.exp(-np.maximum(0.0, t - 0.28) / 0.26)
    brass_raw = np.tanh(brass * 1.18)
    brass = (
        butter_lp(brass_raw, 1050.0, SR, 2) * 0.72
        + dynamic_resonant_bp(brass_raw, 280.0 + 340.0 * horn_env, np.full(n, 1.4)) * 0.38
    ) * horn_env
    breath = dynamic_resonant_bp(brown_noise(n, rng), 180.0 + 220.0 * horn_env, np.full(n, 2.0)) * horn_env * 0.42
    p = OUT_DIR / "sfx_boss_horn.wav"
    save_wav_mono(p, brass + breath, peak_db=-1.2, fade_in_ms=10.0, fade_out_ms=120.0)
    created.append(p)

    # 2. sfx_wave_clear (0.56s, ~49.4 KB): ascending frosted glass triad D5 -> A5 -> D6
    dur = 0.56
    n = int(SR * dur)
    wc = np.zeros(n, dtype=np.float64)
    for st_s, hz, amp in [(0.0, 587.33, 0.44), (0.075, 880.0, 0.40), (0.155, 1174.66, 0.36)]:
        s0 = int(st_s * SR)
        rem = n - s0
        ch = modal_strike(rem / SR, [(hz, 0.55, 0.24), (hz * 2.0, 0.20, 0.14), (hz * 2.756, 0.10, 0.09)], rng, (2400, 6800), 2.5)
        wc[s0:] += ch * amp
    p = OUT_DIR / "sfx_wave_clear.wav"
    save_wav_mono(p, butter_lp(wc, 6800.0, SR, 2), peak_db=-1.8, fade_out_ms=100.0)
    created.append(p)

    # 3. sfx_hp_alarm (0.34s, ~30.0 KB): muffled low sub-heartbeat double-pulse + bulkhead warning knock
    dur = 0.34
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    alarm = np.zeros(n, dtype=np.float64)
    for st_s, gain, base_hz in [(0.0, 1.0, 64.0), (0.135, 0.78, 56.0)]:
        s0 = int(st_s * SR)
        rem = n - s0
        ts = np.arange(rem, dtype=np.float64) / SR
        thump = np.sin(2.0 * math.pi * (base_hz + 48.0 * np.exp(-ts / 0.022)) * ts) * np.exp(-ts / 0.055)
        knock = modal_strike(rem / SR, [(195.0, 0.36, 0.028), (442.0, 0.22, 0.018)], rng, (480, 2100), 4.0)
        alarm[s0:] += (thump * 0.85 + knock * 0.42) * gain
    p = OUT_DIR / "sfx_hp_alarm.wav"
    save_wav_mono(p, butter_lp(alarm, 2200.0, SR, 2), peak_db=-1.5, fade_out_ms=65.0)
    created.append(p)

    # 4. sfx_extract_tick (0.14s, ~12.3 KB): taut chronometer escapement tick + subtle steel ping
    dur = 0.14
    tick = modal_strike(
        dur,
        [(980.0, 0.36, 0.016), (2240.0, 0.42, 0.012), (3890.0, 0.28, 0.008), (5420.0, 0.12, 0.005)],
        rng,
        strike_noise_hz=(2200.0, 7600.0),
        strike_ms=1.8,
    )
    p = OUT_DIR / "sfx_extract_tick.wav"
    save_wav_mono(p, tick, peak_db=-2.2, fade_out_ms=40.0)
    created.append(p)

    # 5. sfx_railgun_heavy (0.34s, ~30.0 KB): electromagnetic rail crack + deep recoil + barrel ring
    dur = 0.34
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    sub = np.sin(2.0 * math.pi * (165.0 * np.exp(-t / 0.032) + 40.0) * t) * np.exp(-t / 0.092) * 0.90
    crack = butter_bp(rng.standard_normal(n), 1800.0, 9200.0, SR, 2) * np.exp(-t / 0.024) * 0.65
    sweep = dynamic_resonant_bp(rng.standard_normal(n), 4200.0 * np.exp(-t / 0.055) + 280.0, np.full(n, 2.2)) * np.exp(-t / 0.080) * 0.55
    barrel = modal_strike(dur, [(145.0, 0.45, 0.075), (368.0, 0.32, 0.055), (1240.0, 0.20, 0.028)], rng, (900, 5600), 3.5)
    rail = np.tanh((sub + crack + sweep + barrel * 0.48) * 1.32)
    p = OUT_DIR / "sfx_railgun_heavy.wav"
    save_wav_mono(p, rail, peak_db=-1.2, fade_out_ms=75.0)
    created.append(p)

    # 6. sfx_arc_zap (0.20s, ~17.6 KB): air-ionizing spark snap + short coil resonance
    dur = 0.20
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    burst = np.zeros(n, dtype=np.float64)
    for ms, g, f0 in [(0, 1.0, 2900.0), (22, 0.62, 3700.0), (51, 0.42, 2400.0)]:
        s0 = int(ms * 0.001 * SR)
        rem = n - s0
        ts = np.arange(rem, dtype=np.float64) / SR
        cr = butter_bp(rng.standard_normal(rem), f0 * 0.6, min(11000.0, f0 * 2.4), SR, 2) * np.exp(-ts / 0.015)
        burst[s0:] += cr * g
    fm_freq = 1450.0 * np.exp(-t / 0.055) + 320.0 + 380.0 * np.sin(2.0 * math.pi * 68.0 * t)
    coil = np.sin(2.0 * math.pi * np.cumsum(fm_freq) / SR) * np.exp(-t / 0.058) * 0.42
    p = OUT_DIR / "sfx_arc_zap.wav"
    save_wav_mono(p, np.tanh((burst + coil) * 1.2), peak_db=-1.8, fade_out_ms=48.0)
    created.append(p)

    # 7. sfx_ice_shatter (0.28s, ~24.7 KB): crystalline multi-shard ice fracture burst + modal tinkles
    dur = 0.28
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float64) / SR
    ice = butter_hp(rng.standard_normal(n), 3200.0, SR, 2) * np.exp(-t / 0.018) * 0.48
    for st_s, f_base, amp in [(0.0, 1760.0, 0.45), (0.019, 2637.0, 0.36), (0.041, 3520.0, 0.28), (0.068, 4186.0, 0.22)]:
        s0 = int(st_s * SR)
        rem = n - s0
        shard = modal_strike(
            rem / SR,
            [(f_base, 0.55, 0.055), (f_base * 1.48, 0.32, 0.038), (f_base * 2.13, 0.16, 0.022)],
            rng,
            (3200, 10500),
            1.8,
        )
        ice[s0:] += shard * amp
    p = OUT_DIR / "sfx_ice_shatter.wav"
    save_wav_mono(p, ice, peak_db=-1.8, fade_out_ms=65.0)
    created.append(p)

    # 8. sfx_socket_snap (0.11s, ~9.7 KB): tactile titanium magnetic pin-detent socket snap
    dur = 0.11
    n = int(SR * dur)
    snap = modal_strike(
        dur,
        [(185.0, 0.52, 0.018), (640.0, 0.36, 0.014), (2180.0, 0.30, 0.009), (4120.0, 0.18, 0.005)],
        rng,
        strike_noise_hz=(1400.0, 6800.0),
        strike_ms=2.2,
    )
    pin_st = int(0.016 * SR)
    pin = modal_strike((n - pin_st) / SR, [(1540.0, 0.28, 0.009), (3260.0, 0.20, 0.006)], rng, (2400, 7200), 1.6)
    snap[pin_st:] += pin * 0.62
    p = OUT_DIR / "sfx_socket_snap.wav"
    save_wav_mono(p, snap, peak_db=-2.0, fade_out_ms=36.0)
    created.append(p)

    return created


def build_all() -> None:
    rng = np.random.default_rng(20261214)

    # 1. Hero Snow-Submersion Transition & Tactile Mechanical UI Foley
    save_wav_stereo(OUT_DIR / "sfx_snow_transition.wav", build_snow_transition(rng), SR, peak_db=-1.2, fade_out_ms=120.0)
    save_wav_mono(OUT_DIR / "sfx_ui_hover.wav", build_ui_hover(rng), SR, peak_db=-4.0, fade_out_ms=24.0)
    save_wav_stereo(OUT_DIR / "sfx_ui_click.wav", build_ui_click(rng), SR, peak_db=-2.4, fade_out_ms=36.0)
    save_wav_stereo(OUT_DIR / "sfx_ui_modal_open.wav", build_ui_modal_open(rng), SR, peak_db=-2.5, fade_out_ms=60.0)
    save_wav_stereo(OUT_DIR / "sfx_ui_modal_close.wav", build_ui_modal_close(rng), SR, peak_db=-2.8, fade_out_ms=55.0)
    save_wav_stereo(OUT_DIR / "sfx_ui_launch.wav", build_ui_launch(rng), SR, peak_db=-1.6, fade_out_ms=100.0)

    # 2. All 13 Gameplay Physical Foley SFX
    build_gameplay_sfx(rng)

    # 3. 8 Compact New Physical-Modeling SFX
    extras = build_extra_sfx(rng)

    wavs = sorted(OUT_DIR.glob("sfx_*.wav"))
    total_kb = sum(p.stat().st_size for p in wavs) / 1024.0
    extra_kb = sum(p.stat().st_size for p in extras) / 1024.0
    print(f"Generated {len(wavs)} physical-modeling acoustic WAVs ({total_kb:.1f} KB total; {len(extras)} new = {extra_kb:.1f} KB) in {OUT_DIR}")


if __name__ == "__main__":
    build_all()
