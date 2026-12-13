#!/usr/bin/env python3
"""
《灵纹产线：深渊撤离》程序化暗黑炼金工坊音效与氛围音合成器
仅使用 Python 标准库 (math, wave, struct, random)，零版权风险，极小包体。
"""

from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "audio"
SAMPLE_RATE = 22050


def write_wav(path: Path, samples: list[float], sample_rate: int = SAMPLE_RATE) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        frames = bytearray()
        for s in samples:
            clamped = max(-1.0, min(1.0, s))
            frames.extend(struct.pack("<h", int(clamped * 32767.0)))
        wf.writeframes(bytes(frames))


def env_ad(t: float, attack: float, duration: float, power: float = 2.0) -> float:
    if t < 0.0 or t > duration:
        return 0.0
    if attack > 0.0 and t < attack:
        return t / attack
    rem = max(0.0, 1.0 - (t - attack) / max(1e-6, duration - attack))
    return rem ** power


def gen_tone(duration: float, fn) -> list[float]:
    n = int(SAMPLE_RATE * duration)
    return [fn(i / SAMPLE_RATE, duration) for i in range(n)]


def build_all() -> None:
    rng = random.Random(20261213)

    # 1. 拾起模块（清脆青铜高泛音）
    write_wav(OUT_DIR / "sfx_pick.wav", gen_tone(0.11, lambda t, d: (
        (math.sin(2 * math.pi * (520 + 680 * t) * t) * 0.55 +
         math.sin(2 * math.pi * 1560 * t) * 0.25) * env_ad(t, 0.005, d, 2.4)
    )))

    # 2. 落格吸附（沉稳石板+鎏金共鸣）
    write_wav(OUT_DIR / "sfx_place.wav", gen_tone(0.18, lambda t, d: (
        (math.sin(2 * math.pi * (160 - 70 * t) * t) * 0.65 +
         math.sin(2 * math.pi * 660 * t) * 0.22 * math.exp(-t * 24) +
         math.sin(2 * math.pi * 990 * t) * 0.14 * math.exp(-t * 18)) * env_ad(t, 0.004, d, 2.1)
    )))

    # 3. 锁格/非法提示（低沉双脉冲）
    write_wav(OUT_DIR / "sfx_invalid.wav", gen_tone(0.20, lambda t, d: (
        (math.sin(2 * math.pi * 145 * t) * 0.5 + math.sin(2 * math.pi * 110 * t) * 0.35)
        * (1.0 if (t < 0.07 or t > 0.10) else 0.15) * env_ad(t, 0.005, d, 1.8)
    )))

    # 4. 保险锁定古玉（清冽五度金鸣）
    write_wav(OUT_DIR / "sfx_insure.wav", gen_tone(0.32, lambda t, d: (
        (math.sin(2 * math.pi * 587.33 * t) * 0.45 +
         math.sin(2 * math.pi * 880.0 * t) * 0.35 * (1.0 if t > 0.04 else 0.0) +
         math.sin(2 * math.pi * 1760.0 * t) * 0.15 * math.exp(-t * 10)) * env_ad(t, 0.008, d, 1.7)
    )))

    # 5. 裂空弩炮（高频电弧尖啸）
    write_wav(OUT_DIR / "sfx_fire_ballista.wav", gen_tone(0.13, lambda t, d: (
        (math.sin(2 * math.pi * (1450 * math.exp(-t * 14) + 280) * t) * 0.45 +
         (rng.uniform(-1, 1) * 0.18 * math.exp(-t * 28))) * env_ad(t, 0.003, d, 2.2)
    )))

    # 6. 蚀炎阵塔（暗红低频脉冲）
    write_wav(OUT_DIR / "sfx_fire_obelisk.wav", gen_tone(0.22, lambda t, d: (
        (math.sin(2 * math.pi * (210 * math.exp(-t * 5) + 72) * t) * 0.55 +
         math.sin(2 * math.pi * 420 * t) * 0.16 * math.exp(-t * 12) +
         rng.uniform(-1, 1) * 0.20 * math.exp(-t * 14)) * env_ad(t, 0.008, d, 1.9)
    )))

    # 7. 暴击鎏金鸣响
    write_wav(OUT_DIR / "sfx_crit.wav", gen_tone(0.24, lambda t, d: (
        (math.sin(2 * math.pi * 1046.5 * t) * 0.42 +
         math.sin(2 * math.pi * 1567.98 * t) * 0.30 +
         math.sin(2 * math.pi * 2093.0 * t) * 0.18) * env_ad(t, 0.003, d, 2.0)
    )))

    # 8. 击杀魂火消散
    write_wav(OUT_DIR / "sfx_kill.wav", gen_tone(0.16, lambda t, d: (
        (math.sin(2 * math.pi * (420 + 360 * t) * t) * 0.35 +
         rng.uniform(-1, 1) * 0.15 * math.exp(-t * 18)) * env_ad(t, 0.004, d, 2.2)
    )))

    # 9. 城墙受击重撞
    write_wav(OUT_DIR / "sfx_wall_hit.wav", gen_tone(0.28, lambda t, d: (
        (math.sin(2 * math.pi * (95 * math.exp(-t * 6) + 38) * t) * 0.72 +
         rng.uniform(-1, 1) * 0.25 * math.exp(-t * 16)) * env_ad(t, 0.004, d, 1.8)
    )))

    # 10. 古玉精炼升阶（三音上升五声琶音）
    notes_ref = [(0.0, 523.25), (0.09, 659.25), (0.18, 783.99), (0.27, 1046.5)]
    def fn_refine(t: float, d: float) -> float:
        acc = 0.0
        for st, hz in notes_ref:
            if t >= st:
                lt = t - st
                acc += (math.sin(2 * math.pi * hz * lt) * 0.32 +
                        math.sin(2 * math.pi * hz * 2.0 * lt) * 0.12) * env_ad(lt, 0.006, 0.28, 1.8)
        return acc
    write_wav(OUT_DIR / "sfx_refine.wav", gen_tone(0.58, fn_refine))

    # 11. 撤离成功凯旋和弦
    notes_ext = [(0.0, 392.0), (0.08, 493.88), (0.16, 587.33), (0.25, 783.99)]
    def fn_extract(t: float, d: float) -> float:
        acc = 0.0
        for st, hz in notes_ext:
            if t >= st:
                lt = t - st
                acc += (math.sin(2 * math.pi * hz * lt) * 0.28 +
                        math.sin(2 * math.pi * hz * 1.5 * lt) * 0.10) * env_ad(lt, 0.012, 0.55, 1.5)
        return acc
    write_wav(OUT_DIR / "sfx_extract.wav", gen_tone(0.85, fn_extract))

    # 12. 贪婪翻车低沉钟鸣
    write_wav(OUT_DIR / "sfx_fail.wav", gen_tone(0.75, lambda t, d: (
        (math.sin(2 * math.pi * (174.61 * math.exp(-t * 1.4)) * t) * 0.50 +
         math.sin(2 * math.pi * 116.54 * t) * 0.32) * env_ad(t, 0.015, d, 1.4)
    )))

    # 13. 永久灵纹刻蚀升级
    write_wav(OUT_DIR / "sfx_upgrade.wav", gen_tone(0.45, lambda t, d: (
        (math.sin(2 * math.pi * (330 + 330 * t) * t) * 0.35 +
         math.sin(2 * math.pi * 880 * t) * 0.25 * (1.0 if t > 0.10 else 0.0) +
         math.sin(2 * math.pi * 1320 * t) * 0.18 * (1.0 if t > 0.16 else 0.0)) * env_ad(t, 0.01, d, 1.5)
    )))

    # 14. 暗黑新中式工坊低频无缝氛围循环 (16 秒，严格整数周期无缝拼接)
    dur = 16.0
    n = int(SAMPLE_RATE * dur)
    bgm: list[float] = []
    # D minor pentatonic drone + slow bell shimmer
    bell_events = [(1.0, 293.66), (5.0, 349.23), (9.0, 440.0), (13.0, 329.63)]
    for i in range(n):
        t = i / SAMPLE_RATE
        # Integer cycles over 16s for seamless loop
        drone = (
            math.sin(2 * math.pi * (73.5) * t) * 0.11 +
            math.sin(2 * math.pi * (110.25) * t) * 0.07 +
            math.sin(2 * math.pi * (147.0) * t) * 0.04 * (0.6 + 0.4 * math.sin(2 * math.pi * 0.125 * t))
        )
        bell = 0.0
        for bt, bhz in bell_events:
            lt = t - bt
            if 0.0 <= lt < 2.6:
                bell += math.sin(2 * math.pi * bhz * lt) * 0.08 * env_ad(lt, 0.03, 2.6, 2.2)
        bgm.append(drone + bell)
    write_wav(OUT_DIR / "bgm_workshop.wav", bgm)
    print(f"Generated 14 procedural audio assets in {OUT_DIR}")


if __name__ == "__main__":
    build_all()
