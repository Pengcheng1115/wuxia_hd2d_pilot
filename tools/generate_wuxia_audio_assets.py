#!/usr/bin/env python3
"""
《青溪寒刃》M6-6 原创物理建模江南丝竹 BGM + 青溪立体声空间环境音合成器
- 纯 NumPy + FFmpeg，100% 原创自研、零版权争议（CC0 / 个人自用双安全）
- 乐器物理建模：
  * 古筝 / 古琴：Karplus-Strong 拨弦物理延迟线 + 弦阻尼低通滤波 + 泛音亮拨
  * 琵琶：清脆高速轮指拨弦 + 短衰减高品丝共振
  * 竹笛 / 洞箫：气息粉红噪调制 + 气鸣泛音包络 + 5.2Hz 柔润颤音
  * 二胡：拉弦锯齿共振峰滤波 + 细腻滑音过渡
  * 中国堂鼓 / 梆子：非线性膜振下扫基频 + 木梆清脆瞬态
  * 立体声山水混响：多抽头质数延迟早反射 + 温暖全通尾韵
- 7 条样本级等功率无缝循环 Ogg Vorbis 音轨：
  * bgm/bgm_qingxi_day.ogg     — 《青溪晨雾 · 江南丝竹》（古筝/竹笛/琵琶/二胡，D 宫五声，38.4s 无缝循环）
  * bgm/bgm_qingxi_night.ogg   — 《寒月暗渠 · 古琴洞箫》（古琴/洞箫/微木鱼，A 羽五声，40.0s 无缝循环）
  * bgm/bgm_wuxia_battle.ogg   — 《青溪寒刃 · 琵琶战鼓》（琵琶轮指/大堂鼓/竹笛/古筝扫弦，D 商/A 羽，32.0s 无缝循环）
  * ambience/amb_canal_water.ogg    — 青溪运河潺潺流水 + 间歇水波轻拍木栈 + 远岸轻风（24.0s 无缝循环）
  * ambience/amb_market_bustle.ogg  — 江南市井温和烟火气 + 偶发茶碗清碰/竹梆/算盘珠微响（24.0s 无缝循环）
  * ambience/amb_indoor_inn.ogg     — 醉月客栈木梁暖噪 + 炉火微爆 + 酒壶轻斟（20.0s 无缝循环）
  * ambience/amb_salt_cellar.ogg    — 地下私盐暗窖石窟深沉共鸣 + 回声水滴（20.0s 无缝循环）
"""

from __future__ import annotations

import math
import os
import subprocess
import tempfile
import wave
from pathlib import Path
import numpy as np

SR = 44100
ROOT = Path(__file__).resolve().parent.parent
AUDIO_DIR = ROOT / "godot_project" / "assets" / "audio"
BGM_DIR = AUDIO_DIR / "bgm"
AMB_DIR = AUDIO_DIR / "ambience"

# MIDI note to frequency
def m2f(midi_note: float) -> float:
    return 440.0 * (2.0 ** ((midi_note - 69.0) / 12.0))


def karplus_strong(freq: float, dur: float, damp: float = 0.996, brightness: float = 0.55,
                   rng: np.random.Generator | None = None, pluck_pos: float = 0.22) -> np.ndarray:
    """Physical Karplus-Strong plucked string (guzheng / guqin / pipa)."""
    n = max(64, int(dur * SR))
    if rng is None:
        rng = np.random.default_rng(42)
    period = max(2, int(round(SR / max(30.0, freq))))
    # Pluck excitation with comb filter simulating pluck position along string
    noise = rng.uniform(-1.0, 1.0, period).astype(np.float64)
    # Soften harshness by moving-average smoothing
    for _ in range(max(1, int(round((1.0 - brightness) * 4.0)))):
        noise = 0.5 * (noise + np.roll(noise, 1))
    comb_shift = max(1, int(round(period * pluck_pos)))
    noise = noise - 0.55 * np.roll(noise, comb_shift)
    mx = np.max(np.abs(noise)) + 1e-9
    noise = noise / mx

    # Vectorized block-wise delay-line propagation (fast in pure NumPy!)
    out = np.zeros(n, dtype=np.float64)
    buf = noise.copy()
    pos = 0
    # Slight two-point lowpass damping per cycle
    alpha = 0.52 + 0.36 * brightness
    beta = 1.0 - alpha
    while pos < n:
        take = min(period, n - pos)
        out[pos:pos + take] = buf[:take]
        pos += take
        buf = damp * (alpha * buf + beta * np.roll(buf, 1))

    # Natural pluck attack + gentle tail fade
    att = min(int(0.004 * SR), n // 4)
    if att > 1:
        out[:att] *= np.linspace(0.0, 1.0, att)
    rel = min(int(0.08 * SR), n // 3)
    if rel > 1:
        out[-rel:] *= np.linspace(1.0, 0.0, rel)
    return out


def synth_dizi_or_xiao(freq: float, dur: float, is_xiao: bool = False,
                       rng: np.random.Generator | None = None) -> np.ndarray:
    """Expressive bamboo flute (dizi) or vertical flute (xiao) with breath & vibrato."""
    n = max(64, int(dur * SR))
    if rng is None:
        rng = np.random.default_rng(7)
    t = np.arange(n, dtype=np.float64) / SR
    vib_rate = 4.6 if is_xiao else 5.4
    vib_depth = (0.0055 if is_xiao else 0.0085) * np.clip((t - 0.16) / 0.35, 0.0, 1.0)
    inst_f = freq * (1.0 + vib_depth * np.sin(2.0 * np.pi * vib_rate * t))
    phase = np.cumsum(2.0 * np.pi * inst_f / SR)

    if is_xiao:
        tone = (
            0.78 * np.sin(phase)
            + 0.17 * np.sin(2.0 * phase + 0.3)
            + 0.05 * np.sin(3.0 * phase)
        )
    else:
        # Dizi dimo membrane gives brighter 2nd/3rd harmonics
        tone = (
            0.64 * np.sin(phase)
            + 0.25 * np.sin(2.0 * phase + 0.2)
            + 0.09 * np.sin(3.0 * phase)
            + 0.03 * np.sin(4.0 * phase)
        )

    # Filtered breath noise
    raw_n = rng.standard_normal(n)
    k = 12 if is_xiao else 8
    breath = np.convolve(raw_n, np.ones(k) / k, mode="same")
    breath -= np.convolve(breath, np.ones(k * 3) / (k * 3), mode="same")
    breath_gain = 0.075 if is_xiao else 0.048

    # Smooth musical breath envelope
    att = min(0.14 if is_xiao else 0.08, dur * 0.35)
    rel = min(0.22 if is_xiao else 0.14, dur * 0.35)
    env = np.ones(n, dtype=np.float64)
    na = max(1, int(att * SR))
    nr = max(1, int(rel * SR))
    env[:na] = np.sin(np.linspace(0.0, np.pi * 0.5, na)) ** 1.4
    env[-nr:] = np.cos(np.linspace(0.0, np.pi * 0.5, nr)) ** 1.4
    # Subtle natural swell
    swell = 0.88 + 0.12 * np.sin(np.pi * np.clip(t / max(dur, 0.01), 0.0, 1.0))
    return (tone + breath * breath_gain) * env * swell


def synth_erhu(freq_start: float, freq_end: float, dur: float) -> np.ndarray:
    """Warm bowed erhu with expressive portamento & silk resonance."""
    n = max(64, int(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    slide_t = np.clip(t / min(0.14, dur * 0.35), 0.0, 1.0)
    slide = 0.5 - 0.5 * np.cos(np.pi * slide_t)
    base_f = freq_start + (freq_end - freq_start) * slide
    vib = 0.009 * np.clip((t - 0.18) / 0.30, 0.0, 1.0) * np.sin(2.0 * np.pi * 5.6 * t)
    phase = np.cumsum(2.0 * np.pi * base_f * (1.0 + vib) / SR)

    sig = (
        0.52 * np.sin(phase)
        + 0.32 * np.sin(2.0 * phase + 0.4)
        + 0.16 * np.sin(3.0 * phase + 0.7)
        + 0.07 * np.sin(4.0 * phase)
        + 0.03 * np.sin(5.0 * phase)
    )
    na = max(1, int(min(0.16, dur * 0.3) * SR))
    nr = max(1, int(min(0.20, dur * 0.3) * SR))
    env = np.ones(n, dtype=np.float64)
    env[:na] = np.linspace(0.0, 1.0, na) ** 1.3
    env[-nr:] = np.linspace(1.0, 0.0, nr) ** 1.5
    return sig * env


def synth_war_drum(dur: float = 0.65, pitch_hz: float = 92.0, accent: float = 1.0,
                   rng: np.random.Generator | None = None) -> np.ndarray:
    """Chinese tanggu war drum with pitch-drop membrane & wooden rim snap."""
    n = max(64, int(dur * SR))
    if rng is None:
        rng = np.random.default_rng(11)
    t = np.arange(n, dtype=np.float64) / SR
    f = pitch_hz * (0.62 + 0.75 * np.exp(-t * 14.0))
    ph = np.cumsum(2.0 * np.pi * f / SR)
    body = np.sin(ph) * np.exp(-t * 5.2) + 0.32 * np.sin(1.58 * ph) * np.exp(-t * 9.5)
    snap = rng.standard_normal(n) * np.exp(-t * 62.0) * 0.28
    att = np.clip(t / 0.003, 0.0, 1.0)
    return (body * 0.85 + snap) * att * accent


def synth_woodblock(freq: float = 780.0, dur: float = 0.14) -> np.ndarray:
    """Crisp Chinese muyu / bangzi woodblock."""
    n = max(64, int(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    sig = (np.sin(2.0 * np.pi * freq * t) + 0.35 * np.sin(2.0 * np.pi * freq * 2.18 * t)) * np.exp(-t * 32.0)
    sig *= np.clip(t / 0.0018, 0.0, 1.0)
    return sig


def add_stereo(buf: np.ndarray, sig: np.ndarray, start_s: float, gain: float = 1.0, pan: float = 0.0) -> None:
    """Mix mono signal into stereo buffer with equal-power pan (-1..+1) and wrap-around for seamless loop!"""
    total = buf.shape[0]
    idx0 = int(round(start_s * SR)) % total
    ang = (np.clip(pan, -1.0, 1.0) + 1.0) * (math.pi * 0.25)
    gl = gain * math.cos(ang)
    gr = gain * math.sin(ang)
    n = sig.shape[0]
    if idx0 + n <= total:
        buf[idx0:idx0 + n, 0] += sig * gl
        buf[idx0:idx0 + n, 1] += sig * gr
    else:
        first = total - idx0
        buf[idx0:, 0] += sig[:first] * gl
        buf[idx0:, 1] += sig[:first] * gr
        rem = min(n - first, total)
        buf[:rem, 0] += sig[first:first + rem] * gl
        buf[:rem, 1] += sig[first:first + rem] * gr


def apply_stereo_reverb(stereo: np.ndarray, wet: float = 0.28, decay: float = 0.42) -> np.ndarray:
    """Circular stereo multi-tap reverb (inherently seamless at loop boundary!)."""
    out = stereo.copy()
    taps_l = [(0.029, 0.42), (0.053, 0.34), (0.089, 0.26), (0.143, 0.20), (0.211, 0.14), (0.317, 0.09)]
    taps_r = [(0.037, 0.40), (0.061, 0.32), (0.103, 0.25), (0.157, 0.19), (0.229, 0.13), (0.347, 0.08)]
    rev = np.zeros_like(stereo)
    for d_s, g in taps_l:
        sh = int(d_s * SR)
        rev[:, 0] += np.roll(stereo[:, 0], sh) * (g * decay)
        rev[:, 1] += np.roll(stereo[:, 0], sh + 310) * (g * decay * 0.35)
    for d_s, g in taps_r:
        sh = int(d_s * SR)
        rev[:, 1] += np.roll(stereo[:, 1], sh) * (g * decay)
        rev[:, 0] += np.roll(stereo[:, 1], sh + 290) * (g * decay * 0.35)
    # Gentle warmth smoothing on wet tail
    k = 7
    ker = np.ones(k) / k
    rev[:, 0] = np.convolve(np.pad(rev[:, 0], k // 2, mode="wrap"), ker, mode="valid")
    rev[:, 1] = np.convolve(np.pad(rev[:, 1], k // 2, mode="wrap"), ker, mode="valid")
    return out * (1.0 - wet * 0.35) + rev * wet


def make_loop_seamless(stereo: np.ndarray, xfade_s: float = 2.0) -> np.ndarray:
    """Fold tail over head with equal-power cosine fade for guaranteed 0-click looping."""
    xf = min(int(xfade_s * SR), stereo.shape[0] // 4)
    body_len = stereo.shape[0] - xf
    out = stereo[:body_len].copy()
    tail = stereo[body_len:]
    u = np.linspace(0.0, 1.0, xf)[:, None]
    out[:xf] = out[:xf] * np.sin(u * math.pi * 0.5) + tail * np.cos(u * math.pi * 0.5)
    return out


def normalize_and_export_ogg(stereo: np.ndarray, out_ogg: Path, target_rms_db: float = -17.5, q_vorbis: int = 5) -> None:
    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    # Soft limiting + RMS target leveling
    rms = math.sqrt(float(np.mean(stereo ** 2)) + 1e-12)
    target_rms = 10.0 ** (target_rms_db / 20.0)
    gain = min(target_rms / rms, 0.92 / (float(np.max(np.abs(stereo))) + 1e-9))
    s = np.tanh(stereo * gain * 1.08) / math.tanh(1.08)
    s = np.clip(s, -0.98, 0.98)
    pcm = (s * 32767.0).astype(np.int16)

    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        wav_path = tf.name
    try:
        with wave.open(wav_path, "wb") as wf:
            wf.setnchannels(2)
            wf.setsampwidth(2)
            wf.setframerate(SR)
            wf.writeframes(pcm.tobytes())
        cmd = [
            "ffmpeg", "-y", "-loglevel", "error",
            "-i", wav_path,
            "-c:a", "libvorbis", "-q:a", str(q_vorbis),
            "-ar", str(SR), "-ac", "2",
            str(out_ogg),
        ]
        subprocess.run(cmd, check=True, timeout=60)
    finally:
        if os.path.exists(wav_path):
            os.remove(wav_path)


def generate_bgm_qingxi_day() -> None:
    """《青溪晨雾 · 江南丝竹》 — D Major Pentatonic (D E F# A B), 75 BPM, 12 bars = 38.4s seamless loop."""
    rng = np.random.default_rng(20261202)
    beat = 60.0 / 75.0  # 0.8s
    total_beats = 48.0  # 12 bars of 4/4 = 38.4s
    dur = total_beats * beat
    buf = np.zeros((int(round(dur * SR)), 2), dtype=np.float64)

    # 1. Flowing Guzheng arpeggio accompaniment (12-bar Jiangnan harmonic progression)
    chords = [
        [50, 57, 62, 66, 69, 74],  # D5/add9
        [47, 54, 59, 62, 66, 71],  # Bm7
        [45, 52, 57, 64, 69, 73],  # A6 (pentatonic color)
        [50, 57, 62, 66, 69, 74],  # D
        [43, 50, 55, 62, 66, 71],  # Gmaj7
        [50, 57, 62, 66, 69, 74],  # D
        [47, 54, 59, 64, 69, 71],  # Bm11
        [45, 52, 57, 62, 64, 69],  # Asus4 -> A
        [50, 57, 62, 66, 69, 74],  # D
        [43, 50, 57, 62, 66, 71],  # Gmaj9
        [45, 52, 57, 64, 69, 74],  # A11
        [50, 57, 62, 66, 69, 74],  # D home
    ]
    arp_pat = [0, 2, 3, 4, 5, 4, 3, 2]
    for bar_i, ch in enumerate(chords):
        for step_i, idx in enumerate(arp_pat):
            t0 = (bar_i * 4.0 + step_i * 0.5) * beat
            note = ch[idx % len(ch)]
            vel = 0.24 if step_i % 2 == 0 else 0.17
            pl = karplus_strong(m2f(note), 2.35, damp=0.9965, brightness=0.58, rng=rng, pluck_pos=0.20)
            add_stereo(buf, pl, t0, gain=vel, pan=-0.34 + 0.08 * math.sin(bar_i + step_i))
        # Deep bass Guzheng string on beat 1
        bass = karplus_strong(m2f(ch[0] - 12 if ch[0] >= 48 else ch[0]), 3.2, damp=0.9972, brightness=0.35, rng=rng)
        add_stereo(buf, bass, bar_i * 4.0 * beat, gain=0.26, pan=-0.18)

    # 2. Delicate Pipa counter-plucks (right-panned ornamental phrases)
    pipa_phrases = [
        (3.5, 74, 0.7), (3.75, 76, 0.7), (4.0, 78, 1.0),
        (7.5, 76, 0.7), (7.75, 74, 0.7), (8.0, 69, 1.1),
        (11.0, 74, 0.7), (11.25, 78, 0.7), (11.5, 81, 1.0), (12.0, 78, 1.2),
        (19.5, 74, 0.6), (19.75, 76, 0.6), (20.0, 78, 1.1),
        (27.0, 76, 0.7), (27.5, 74, 0.7), (28.0, 71, 1.2),
        (35.5, 78, 0.6), (35.75, 81, 0.6), (36.0, 86, 1.2),
        (43.0, 81, 0.7), (43.5, 78, 0.7), (44.0, 76, 0.8), (44.5, 74, 1.4),
    ]
    for b_pos, midi_n, ndur in pipa_phrases:
        sig = karplus_strong(m2f(midi_n), ndur, damp=0.9925, brightness=0.76, rng=rng, pluck_pos=0.14)
        add_stereo(buf, sig, b_pos * beat, gain=0.18, pan=0.42)

    # 3. Lead Dizi (bamboo flute) lyrical Jiangnan melody (bars 1-8)
    dizi_melody = [
        (0.0, 74, 1.5), (1.5, 76, 0.5), (2.0, 78, 1.0), (3.0, 81, 1.0),
        (4.0, 78, 1.5), (5.5, 76, 0.5), (6.0, 74, 2.0),
        (8.0, 71, 1.0), (9.0, 74, 1.0), (10.0, 76, 1.5), (11.5, 74, 0.5),
        (12.0, 78, 3.0),
        (16.0, 83, 1.5), (17.5, 81, 0.5), (18.0, 78, 1.0), (19.0, 76, 1.0),
        (20.0, 74, 1.5), (21.5, 76, 0.5), (22.0, 78, 1.5), (23.5, 81, 0.5),
        (24.0, 78, 1.0), (25.0, 76, 1.0), (26.0, 74, 1.0), (27.0, 71, 1.0),
        (28.0, 69, 2.5), (30.5, 74, 1.0),
    ]
    for b_pos, midi_n, b_len in dizi_melody:
        sig = synth_dizi_or_xiao(m2f(midi_n), b_len * beat * 0.96, is_xiao=False, rng=rng)
        add_stereo(buf, sig, b_pos * beat, gain=0.22, pan=0.15)

    # 4. Warm Erhu response melody (bars 9-12, gliding silk bridge back to bar 1)
    erhu_melody = [
        (32.0, 66, 69, 1.8), (34.0, 69, 71, 1.8), (36.0, 74, 71, 1.8), (38.0, 69, 66, 1.8),
        (40.0, 64, 66, 1.5), (41.5, 69, 71, 1.0), (42.5, 74, 76, 1.5),
        (44.0, 74, 74, 3.2),
    ]
    for b_pos, m0, m1, b_len in erhu_melody:
        sig = synth_erhu(m2f(m0), m2f(m1), b_len * beat * 0.96)
        add_stereo(buf, sig, b_pos * beat, gain=0.20, pan=-0.16)

    # 5. Gentle wooden clapper accent on bar boundaries
    for bar_i in range(0, 12, 2):
        wb = synth_woodblock(740.0, 0.10)
        add_stereo(buf, wb, (bar_i * 4.0 + 2.0) * beat, gain=0.06, pan=0.28)

    buf = apply_stereo_reverb(buf, wet=0.34, decay=0.46)
    normalize_and_export_ogg(buf, BGM_DIR / "bgm_qingxi_day.ogg", target_rms_db=-18.0, q_vorbis=5)


def generate_bgm_qingxi_night() -> None:
    """《寒月暗渠 · 古琴洞箫》 — A Minor Pentatonic (A C D E G), 60 BPM, 10 bars = 40.0s seamless loop."""
    rng = np.random.default_rng(20261203)
    beat = 1.0  # 60 BPM
    total_beats = 40.0
    buf = np.zeros((int(round(total_beats * beat * SR)), 2), dtype=np.float64)

    # 1. Deep resonant Guqin sparse plucks
    guqin_notes = [
        (0.0, 45, 4.2, 0.30), (2.0, 52, 3.4, 0.22), (3.5, 57, 2.8, 0.20),
        (4.0, 48, 4.0, 0.28), (6.5, 55, 3.0, 0.20),
        (8.0, 43, 4.2, 0.28), (10.0, 50, 3.2, 0.22), (11.5, 55, 2.6, 0.19),
        (12.0, 45, 4.5, 0.30), (14.5, 52, 3.0, 0.20),
        (16.0, 40, 4.2, 0.28), (18.0, 48, 3.2, 0.21), (19.5, 52, 2.8, 0.19),
        (20.0, 43, 4.2, 0.28), (22.0, 50, 3.2, 0.20),
        (24.0, 45, 4.2, 0.30), (26.0, 55, 3.2, 0.21), (27.5, 57, 2.8, 0.20),
        (28.0, 50, 4.2, 0.26), (30.5, 52, 3.2, 0.20),
        (32.0, 40, 4.4, 0.28), (34.0, 47, 3.2, 0.20), (35.5, 52, 2.8, 0.19),
        (36.0, 45, 4.6, 0.30), (38.0, 52, 3.0, 0.18),
    ]
    for b_pos, midi_n, ndur, vel in guqin_notes:
        sig = karplus_strong(m2f(midi_n), ndur, damp=0.9978, brightness=0.34, rng=rng, pluck_pos=0.28)
        add_stereo(buf, sig, b_pos * beat, gain=vel, pan=-0.25 + 0.12 * math.sin(b_pos))

    # 2. Haunting Xiao (vertical bamboo flute) night intrigue melody
    xiao_notes = [
        (1.0, 69, 2.8), (4.5, 72, 2.0), (6.5, 74, 1.5), (8.0, 76, 3.2),
        (12.5, 74, 1.5), (14.0, 72, 1.8), (16.0, 69, 3.4),
        (21.0, 67, 2.2), (23.5, 69, 2.0), (26.0, 72, 2.2), (28.5, 74, 2.8),
        (32.0, 76, 2.0), (34.0, 72, 1.8), (36.0, 69, 3.6),
    ]
    for b_pos, midi_n, b_len in xiao_notes:
        sig = synth_dizi_or_xiao(m2f(midi_n), b_len * beat, is_xiao=True, rng=rng)
        add_stereo(buf, sig, b_pos * beat, gain=0.23, pan=0.22)

    # 3. Sparse low temple woodblock pulse (creates ancient night watchman tension)
    for b_pos in [0.0, 4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0]:
        wb = synth_woodblock(520.0, 0.14)
        add_stereo(buf, wb, b_pos * beat, gain=0.075, pan=0.35)
        wb2 = synth_woodblock(610.0, 0.11)
        add_stereo(buf, wb2, (b_pos + 2.5) * beat, gain=0.045, pan=-0.30)

    buf = apply_stereo_reverb(buf, wet=0.46, decay=0.56)
    normalize_and_export_ogg(buf, BGM_DIR / "bgm_qingxi_night.ogg", target_rms_db=-19.0, q_vorbis=5)


def generate_bgm_wuxia_battle() -> None:
    """《青溪寒刃 · 琵琶战鼓》 — D Dorian / Pentatonic, 120 BPM, 16 bars = 32.0s seamless loop."""
    rng = np.random.default_rng(20261204)
    beat = 60.0 / 120.0  # 0.5s
    total_beats = 64.0  # 16 bars = 32.0s
    buf = np.zeros((int(round(total_beats * beat * SR)), 2), dtype=np.float64)

    # 1. Driving Chinese war drums (tanggu + rim hits)
    for bar_i in range(16):
        b0 = bar_i * 4.0
        for off, pitch, acc in [
            (0.0, 86.0, 0.52), (0.75, 118.0, 0.24), (1.5, 92.0, 0.40),
            (2.0, 84.0, 0.46), (2.5, 124.0, 0.22), (3.0, 96.0, 0.38), (3.5, 116.0, 0.30),
        ]:
            d = synth_war_drum(0.42, pitch, acc, rng=rng)
            add_stereo(buf, d, (b0 + off) * beat, gain=0.62, pan=-0.12 if off in [0.0, 2.0] else 0.16)
        if bar_i % 4 == 3:
            # Dramatic drum roll fill into next phrase
            for ri in range(6):
                d = synth_war_drum(0.22, 108.0 + ri * 8.0, 0.28 + ri * 0.04, rng=rng)
                add_stereo(buf, d, (b0 + 2.5 + ri * 0.25) * beat, gain=0.52, pan=0.0)

    # 2. Urgent Pipa sixteenth-note ostinato (martial duel tension!)
    roots = [50, 50, 48, 48, 45, 45, 43, 45, 50, 50, 53, 52, 48, 45, 43, 45]
    for bar_i, r in enumerate(roots):
        pat = [r, r + 7, r + 12, r + 7, r + 10, r + 7, r + 12, r + 14]
        for si, mn in enumerate(pat):
            t0 = (bar_i * 4.0 + si * 0.5) * beat
            sig = karplus_strong(m2f(mn), 0.46, damp=0.988, brightness=0.84, rng=rng, pluck_pos=0.12)
            add_stereo(buf, sig, t0, gain=0.22 if si % 2 == 0 else 0.16, pan=0.36)
        # Heavy Guzheng low power pluck on bar downbeats
        gz = karplus_strong(m2f(r - 12), 1.6, damp=0.995, brightness=0.52, rng=rng)
        add_stereo(buf, gz, bar_i * 4.0 * beat, gain=0.34, pan=-0.34)

    # 3. Soaring heroic Dizi sword-duel theme
    dizi_btl = [
        (0.0, 74, 1.0), (1.0, 77, 0.5), (1.5, 79, 0.5), (2.0, 81, 1.5), (3.5, 79, 0.5),
        (4.0, 77, 1.0), (5.0, 74, 1.0), (6.0, 72, 1.5), (7.5, 74, 0.5),
        (8.0, 77, 1.0), (9.0, 79, 1.0), (10.0, 81, 1.0), (11.0, 86, 1.0),
        (12.0, 84, 1.0), (13.0, 81, 1.0), (14.0, 79, 2.0),
        (16.0, 81, 1.0), (17.0, 84, 0.5), (17.5, 86, 0.5), (18.0, 88, 1.5), (19.5, 86, 0.5),
        (20.0, 84, 1.0), (21.0, 81, 1.0), (22.0, 79, 1.0), (23.0, 77, 1.0),
        (24.0, 74, 1.5), (25.5, 77, 0.5), (26.0, 79, 1.0), (27.0, 81, 1.0),
        (28.0, 79, 1.0), (29.0, 77, 1.0), (30.0, 74, 2.0),
        # Second half: intense Erhu + Dizi unison climax
        (32.0, 86, 1.5), (33.5, 84, 0.5), (34.0, 81, 1.0), (35.0, 79, 1.0),
        (36.0, 77, 1.5), (37.5, 79, 0.5), (38.0, 81, 2.0),
        (40.0, 84, 1.0), (41.0, 86, 1.0), (42.0, 88, 1.5), (43.5, 86, 0.5),
        (44.0, 81, 2.0), (46.0, 79, 2.0),
        (48.0, 77, 1.0), (49.0, 79, 0.5), (49.5, 81, 0.5), (50.0, 84, 1.5), (51.5, 81, 0.5),
        (52.0, 79, 1.0), (53.0, 77, 1.0), (54.0, 74, 1.5), (55.5, 72, 0.5),
        (56.0, 74, 1.0), (57.0, 77, 1.0), (58.0, 79, 1.0), (59.0, 81, 1.0),
        (60.0, 79, 1.5), (61.5, 77, 0.5), (62.0, 74, 2.0),
    ]
    for b_pos, midi_n, b_len in dizi_btl:
        sig = synth_dizi_or_xiao(m2f(midi_n), b_len * beat * 0.94, is_xiao=False, rng=rng)
        add_stereo(buf, sig, b_pos * beat, gain=0.22, pan=-0.08)
        if b_pos >= 32.0:
            eh = synth_erhu(m2f(midi_n - 12), m2f(midi_n - 12), b_len * beat * 0.96)
            add_stereo(buf, eh, b_pos * beat, gain=0.18, pan=0.18)

    buf = apply_stereo_reverb(buf, wet=0.24, decay=0.36)
    normalize_and_export_ogg(buf, BGM_DIR / "bgm_wuxia_battle.ogg", target_rms_db=-15.5, q_vorbis=5)


def make_pink_noise(n: int, rng: np.random.Generator) -> np.ndarray:
    """Fast FFT 1/f pink noise."""
    white = rng.standard_normal(n)
    spec = np.fft.rfft(white)
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    scale = 1.0 / np.sqrt(np.maximum(freqs, 18.0))
    scale[0] = 0.0
    pink = np.fft.irfft(spec * scale, n=n)
    return pink / (np.std(pink) + 1e-9)


def bandpass_fft(sig: np.ndarray, f_lo: float, f_hi: float) -> np.ndarray:
    n = sig.shape[0]
    spec = np.fft.rfft(sig)
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    mask = ((freqs >= f_lo) & (freqs <= f_hi)).astype(np.float64)
    # Soft cosine rolloff edges
    lo_edge = (freqs >= f_lo * 0.65) & (freqs < f_lo)
    hi_edge = (freqs > f_hi) & (freqs <= f_hi * 1.45)
    mask[lo_edge] = 0.5 * (1.0 - np.cos(np.pi * (freqs[lo_edge] - f_lo * 0.65) / max(1.0, f_lo * 0.35)))
    mask[hi_edge] = 0.5 * (1.0 + np.cos(np.pi * (freqs[hi_edge] - f_hi) / max(1.0, f_hi * 0.45)))
    return np.fft.irfft(spec * mask, n=n)


def generate_amb_canal_water() -> None:
    """青溪运河潺潺流水 + 木栈轻拍水波 + 远岸轻风（24.0s 无缝循环）."""
    rng = np.random.default_rng(301)
    dur_raw = 26.0
    n = int(dur_raw * SR)
    t = np.arange(n, dtype=np.float64) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    for ch in range(2):
        pink = make_pink_noise(n, rng)
        flow_low = bandpass_fft(pink, 140.0, 620.0) * (0.55 + 0.14 * np.sin(2.0 * np.pi * (0.14 + 0.03 * ch) * t + ch))
        babble = bandpass_fft(make_pink_noise(n, rng), 750.0, 2600.0) * (0.28 + 0.18 * np.sin(2.0 * np.pi * (0.37 + 0.05 * ch) * t + 1.2 * ch))
        breeze = bandpass_fft(make_pink_noise(n, rng), 260.0, 900.0) * (0.12 * (0.5 + 0.5 * np.sin(2.0 * np.pi * 0.09 * t + ch * 1.7)))
        buf[:, ch] = flow_low * 0.62 + babble * 0.38 + breeze * 0.45

    # Gentle water laps & ripples along stone bank
    for _ in range(42):
        t0 = float(rng.uniform(0.5, dur_raw - 2.0))
        f0 = float(rng.uniform(360.0, 920.0))
        ld = float(rng.uniform(0.18, 0.48))
        ln = int(ld * SR)
        lt = np.arange(ln, dtype=np.float64) / SR
        lap = np.sin(2.0 * np.pi * (f0 + 180.0 * lt / ld) * lt) * np.exp(-lt * 9.5) * np.sin(np.pi * lt / ld)
        add_stereo(buf, lap, t0, gain=float(rng.uniform(0.03, 0.075)), pan=float(rng.uniform(-0.8, 0.8)))

    buf = make_loop_seamless(buf, xfade_s=2.0)
    normalize_and_export_ogg(buf, AMB_DIR / "amb_canal_water.ogg", target_rms_db=-22.5, q_vorbis=4)


def generate_amb_market_bustle() -> None:
    """江南集市温和烟火气 + 偶发茶盏清碰/竹梆/算盘珠微响（24.0s 无缝循环）."""
    rng = np.random.default_rng(302)
    dur_raw = 26.0
    n = int(dur_raw * SR)
    t = np.arange(n, dtype=np.float64) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    # Warm distant crowd murmur (human vocal formant bands 280-780Hz & 950-1650Hz, heavily smoothed)
    for ch in range(2):
        p1 = make_pink_noise(n, rng)
        p2 = make_pink_noise(n, rng)
        murmur_a = bandpass_fft(p1, 240.0, 680.0) * (0.55 + 0.20 * np.sin(2.0 * np.pi * (0.21 + 0.04 * ch) * t + ch))
        murmur_b = bandpass_fft(p2, 850.0, 1550.0) * (0.25 + 0.14 * np.sin(2.0 * np.pi * (0.31 + 0.03 * ch) * t + 2.1 * ch))
        air = bandpass_fft(make_pink_noise(n, rng), 1800.0, 4200.0) * 0.06
        buf[:, ch] = murmur_a * 0.68 + murmur_b * 0.40 + air

    # Occasional teacups clinking, distant bamboo clapper, wooden abacus clicks
    for _ in range(18):
        t0 = float(rng.uniform(0.4, dur_raw - 1.5))
        kind = int(rng.integers(0, 3))
        if kind == 0:
            # Porcelain teacup clink
            ln = int(0.18 * SR)
            lt = np.arange(ln) / SR
            clink = (np.sin(2.0 * np.pi * 2480.0 * lt) + 0.55 * np.sin(2.0 * np.pi * 3920.0 * lt)) * np.exp(-lt * 26.0)
            add_stereo(buf, clink, t0, gain=0.055, pan=float(rng.uniform(-0.75, 0.75)))
        elif kind == 1:
            # Distant hawker bamboo bangzi double tap
            for dt in [0.0, 0.16]:
                wb = synth_woodblock(float(rng.uniform(860.0, 1080.0)), 0.09)
                add_stereo(buf, wb, t0 + dt, gain=0.065, pan=float(rng.uniform(-0.8, 0.8)))
        else:
            # Soft abacus / wooden crate thud
            wb = synth_woodblock(float(rng.uniform(420.0, 560.0)), 0.08)
            add_stereo(buf, wb, t0, gain=0.05, pan=float(rng.uniform(-0.6, 0.6)))

    buf = make_loop_seamless(buf, xfade_s=2.0)
    normalize_and_export_ogg(buf, AMB_DIR / "amb_market_bustle.ogg", target_rms_db=-24.0, q_vorbis=4)


def generate_amb_indoor_inn() -> None:
    """醉月客栈室内木梁暖噪 + 灶火微爆 + 酒盏轻碰（20.0s 无缝循环）."""
    rng = np.random.default_rng(303)
    dur_raw = 22.0
    n = int(dur_raw * SR)
    t = np.arange(n, dtype=np.float64) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    for ch in range(2):
        warm_room = bandpass_fft(make_pink_noise(n, rng), 110.0, 420.0) * (0.55 + 0.12 * np.sin(2.0 * np.pi * 0.16 * t + ch))
        hearth_hum = bandpass_fft(make_pink_noise(n, rng), 420.0, 1100.0) * 0.20
        buf[:, ch] = warm_room * 0.72 + hearth_hum * 0.42

    # Soft hearth crackles + ceramic wine cup clinks
    for _ in range(36):
        t0 = float(rng.uniform(0.3, dur_raw - 1.2))
        ln = int(0.035 * SR)
        lt = np.arange(ln) / SR
        crackle = rng.standard_normal(ln) * np.exp(-lt * 130.0) * 0.45
        add_stereo(buf, crackle, t0, gain=0.14, pan=float(rng.uniform(0.1, 0.75)))
    for _ in range(10):
        t0 = float(rng.uniform(0.6, dur_raw - 1.5))
        ln = int(0.16 * SR)
        lt = np.arange(ln) / SR
        cup = (np.sin(2.0 * np.pi * 2120.0 * lt) + 0.45 * np.sin(2.0 * np.pi * 3340.0 * lt)) * np.exp(-lt * 22.0)
        add_stereo(buf, cup, t0, gain=0.06, pan=float(rng.uniform(-0.7, 0.4)))

    buf = make_loop_seamless(buf, xfade_s=2.0)
    normalize_and_export_ogg(buf, AMB_DIR / "amb_indoor_inn.ogg", target_rms_db=-24.5, q_vorbis=4)


def generate_amb_salt_cellar() -> None:
    """地下私盐暗窖阴冷石窟低频共鸣 + 回声水滴（20.0s 无缝循环）."""
    rng = np.random.default_rng(304)
    dur_raw = 22.0
    n = int(dur_raw * SR)
    t = np.arange(n, dtype=np.float64) / SR
    buf = np.zeros((n, 2), dtype=np.float64)

    for ch in range(2):
        cavern = bandpass_fft(make_pink_noise(n, rng), 55.0, 210.0) * (0.65 + 0.16 * np.sin(2.0 * np.pi * 0.11 * t + ch * 1.4))
        seep = bandpass_fft(make_pink_noise(n, rng), 320.0, 1150.0) * 0.10
        buf[:, ch] = cavern * 0.75 + seep

    # Resonant stone-cavern water droplets
    for _ in range(20):
        t0 = float(rng.uniform(0.5, dur_raw - 1.5))
        f0 = float(rng.uniform(980.0, 1780.0))
        ln = int(0.11 * SR)
        lt = np.arange(ln) / SR
        f_sweep = f0 * (1.0 + 0.42 * (lt / 0.11))
        ph = np.cumsum(2.0 * np.pi * f_sweep / SR)
        drop = np.sin(ph) * np.exp(-lt * 34.0) * np.clip(lt / 0.002, 0.0, 1.0)
        add_stereo(buf, drop, t0, gain=float(rng.uniform(0.11, 0.20)), pan=float(rng.uniform(-0.75, 0.75)))

    buf = apply_stereo_reverb(buf, wet=0.52, decay=0.62)
    buf = make_loop_seamless(buf, xfade_s=2.0)
    normalize_and_export_ogg(buf, AMB_DIR / "amb_salt_cellar.ogg", target_rms_db=-23.5, q_vorbis=4)


def main() -> None:
    print("Generating M6-6 Jiangnan Wuxia BGM & Ambience (.ogg)...")
    generate_bgm_qingxi_day()
    generate_bgm_qingxi_night()
    generate_bgm_wuxia_battle()
    generate_amb_canal_water()
    generate_amb_market_bustle()
    generate_amb_indoor_inn()
    generate_amb_salt_cellar()
    for p in sorted(list(BGM_DIR.glob("*.ogg")) + list(AMB_DIR.glob("*.ogg"))):
        print(f"  OK  {p.relative_to(ROOT)}  ({p.stat().st_size / 1024.0:.1f} KB)")


if __name__ == "__main__":
    main()
