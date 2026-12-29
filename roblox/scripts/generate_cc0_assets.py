#!/usr/bin/env python3
"""
generate_cc0_assets.py — Pure Python stdlib CC0 asset generator for Legends of the Taros.

Generates (zero external packages, zero network, deterministic seed):
  1. 8 non-vocal modal-foley CC0 .wav sprite sheets in roblox/assets/audio/
     covering all 64 canonical cues from AudioCatalog.luau with exact
     PlaybackRegion (startSec..endSec) slice metadata.
  2. 49 .rbxmx R15/Beast CubicV2 KeyframeSequence animation clips in
     roblox/assets/animations/ (28 combat/nav/boss/beast from AnimationRegistry.luau
     + 21 unique Beast morph clips), with every KeyframeMarker strictly BEFORE
     the final keyframe.
  3. 5-map 512x512 OpenGL (+Y) PBR trim-sheet PNGs in roblox/assets/pbr/:
       - trim_albedo.png     (35..217 sRGB matte — strictly <= 217)
       - trim_normal.png     (OpenGL +Y tangent-space normal map)
       - trim_roughness.png  (dielectric R >= 0.65, brass/iron R >= 0.36)
       - trim_metalness.png  (strictly binary 0 or 255)
       - trim_ao.png         (crevice ambient occlusion)
  4. Typed --!strict Luau manifests in roblox/src/shared/GeneratedAssets/:
       - init.luau
       - audio.luau
       - animations.luau
       - pbr.luau
     (Does NOT touch ui_atlases.luau — owned by UI pipeline.)

Usage:
  python3 roblox/scripts/generate_cc0_assets.py
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import random
import re
import struct
import sys
import time
import wave
import xml.sax.saxutils as xml_esc
import zlib
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
ROBLOX_DIR = SCRIPT_DIR.parent
SRC_SHARED = ROBLOX_DIR / "src" / "shared"
ASSETS_DIR = ROBLOX_DIR / "assets"
AUDIO_DIR = ASSETS_DIR / "audio"
ANIM_DIR = ASSETS_DIR / "animations"
PBR_DIR = ASSETS_DIR / "pbr"
GEN_LUAU_DIR = SRC_SHARED / "GeneratedAssets"

SAMPLE_RATE = 22050  # Clean non-vocal modal foley, compact repo footprint
GUARD_GAP_SEC = 0.08  # Silence padding between cues in each sprite sheet
PBR_SIZE = 512

# 8 sheets x 8 cues = 64 canonical AudioCatalog cues
AUDIO_SHEETS: list[tuple[str, list[str]]] = [
    (
        "sheet_01_footsteps_solid",
        [
            "footstep_wood_1",
            "footstep_wood_2",
            "footstep_stone_1",
            "footstep_stone_2",
            "footstep_sand_1",
            "footstep_sand_2",
            "footstep_metal_1",
            "footstep_metal_2",
        ],
    ),
    (
        "sheet_02_clockwork",
        [
            "clockwork_tick_1",
            "clockwork_tick_2",
            "clockwork_gear_turn",
            "clockwork_latch",
            "clockwork_spring_wind",
            "clockwork_chime_low",
            "clockwork_chime_high",
            "clockwork_pendulum",
        ],
    ),
    (
        "sheet_03_maritime",
        [
            "hull_creak_low",
            "hull_creak_high",
            "ocean_calm_swell",
            "ocean_wave_crash",
            "squall_wind_gust",
            "salt_fog_hum",
            "sail_canvas_snap",
            "anchor_chain_drop",
        ],
    ),
    (
        "sheet_04_artillery",
        [
            "cannon_blast_light",
            "cannon_blast_heavy",
            "turret_fire_bolt",
            "turret_reload_latch",
            "turret_reload_breech",
            "turret_aim_ratchet",
            "shell_splash",
            "powder_ignite",
        ],
    ),
    (
        "sheet_05_combat_blades",
        [
            "slash_whoosh_light",
            "slash_whoosh_heavy",
            "melee_strike_soft",
            "melee_strike_heavy",
            "blade_draw",
            "blade_clash",
            "parry_clang",
            "parry_ring_tail",
        ],
    ),
    (
        "sheet_06_combat_and_steps",
        [
            "guard_brace",
            "guard_break_shatter",
            "power_bomb_boom",
            "dodge_whoosh",
            "footstep_snow_1",
            "footstep_snow_2",
            "footstep_water_1",
            "footstep_water_2",
        ],
    ),
    (
        "sheet_07_herb",
        [
            "herb_crunch_crisp",
            "herb_crunch_leaf",
            "herb_bloom_chime",
            "herb_pod_pluck",
            "herb_cast_flare",
            "herb_aura_pulse",
            "herb_brew_bubble",
            "herb_essence_hum",
        ],
    ),
    (
        "sheet_08_ui_world",
        [
            "ui_tick",
            "ui_confirm",
            "ui_tab_switch",
            "rank_ascension_bell",
            "waypoint_chime",
            "flashpoint_beacon",
            "tempest_thunder",
            "maelstrom_resonance",
        ],
    ),
]

BEAST_MORPH_IDS: list[str] = [
    "rabbit",
    "lion",
    "falcon",
    "mole",
    "turtle",
    "axolotl",
    "bison",
    "giraffe",
    "rhino",
    "elephant",
    "serpent",
    "hatching",
    "human",
    "golden_giant",
    "phoenix",
    "allosaurus",
    "pteranodon",
    "brachiosaurus",
    "mammoth",
    "leopard",
    "blue_dragon",
]

# Beast family kinematics for distinct CubicV2 keyframe profiles
BEAST_FAMILY_MAP: dict[str, tuple[str, float, float, float]] = {
    "rabbit": ("digitigrade", 0.72, 16.0, 28.0),
    "lion": ("digitigrade", 0.85, 14.0, 24.0),
    "leopard": ("digitigrade", 0.78, 18.0, 26.0),
    "allosaurus": ("digitigrade", 1.05, 12.0, 32.0),
    "falcon": ("raptor", 0.80, 10.0, 46.0),
    "phoenix": ("raptor", 0.95, 12.0, 52.0),
    "pteranodon": ("raptor", 0.92, 9.0, 48.0),
    "hatching": ("raptor", 0.68, 14.0, 34.0),
    "serpent": ("serpentine", 1.10, 22.0, 18.0),
    "blue_dragon": ("serpentine", 1.25, 18.0, 42.0),
    "mole": ("colossal", 0.82, 10.0, 22.0),
    "turtle": ("colossal", 1.15, 7.0, 14.0),
    "axolotl": ("serpentine", 0.88, 15.0, 16.0),
    "bison": ("colossal", 0.98, 11.0, 26.0),
    "giraffe": ("colossal", 1.12, 8.0, 20.0),
    "rhino": ("colossal", 1.02, 12.0, 28.0),
    "elephant": ("colossal", 1.28, 8.0, 24.0),
    "human": ("colossal", 0.90, 12.0, 20.0),
    "golden_giant": ("colossal", 1.32, 9.0, 30.0),
    "brachiosaurus": ("colossal", 1.40, 6.0, 22.0),
    "mammoth": ("colossal", 1.34, 7.0, 25.0),
}

# Pure-Python deterministic PRNG per cue
def _seed_for(tag: str) -> random.Random:
    digest = hashlib.blake2b(tag.encode("utf-8"), digest_size=8).digest()
    return random.Random(int.from_bytes(digest, "little"))


def _synthesize_cue_pcm(cue_id: str) -> list[float]:
    """Non-vocal modal/physical-modeling foley synthesizer (strictly zero vocal formants)."""
    rng = _seed_for(cue_id)
    sr = SAMPLE_RATE
    two_pi = 2.0 * math.pi

    def make_modes(dur: float, modes: list[tuple[float, float, float]], noise_amp: float = 0.0, noise_decay: float = 18.0, pitch_sweep: float = 0.0) -> list[float]:
        n = int(sr * dur)
        out = [0.0] * n
        lp = 0.0
        for i in range(n):
            t = i / sr
            sweep = 1.0 + pitch_sweep * math.exp(-t * 12.0)
            s = 0.0
            for freq, amp, decay in modes:
                s += amp * math.exp(-t * decay) * math.sin(two_pi * freq * sweep * t)
            if noise_amp > 0.0:
                raw_n = rng.uniform(-1.0, 1.0)
                lp = lp * 0.72 + raw_n * 0.28
                s += noise_amp * math.exp(-t * noise_decay) * lp
            # Gentle 3ms fade-in/out to prevent clicks
            env = 1.0
            if i < 66:
                env = i / 66.0
            elif i > n - 88:
                env = (n - i) / 88.0
            out[i] = max(-0.92, min(0.92, s * env))
        return out

    def make_whoosh(dur: float, f_center: float, bp_alpha: float, peak_t: float, amp: float) -> list[float]:
        n = int(sr * dur)
        out = [0.0] * n
        lp = 0.0
        hp = 0.0
        prev = 0.0
        for i in range(n):
            t = i / sr
            u = t / dur
            env = math.sin(math.pi * max(0.0, min(1.0, u))) ** 1.6
            if peak_t > 0:
                env *= math.exp(-abs(u - peak_t) * 2.2)
            raw = rng.uniform(-1.0, 1.0)
            lp = lp + bp_alpha * (raw - lp)
            hp = 0.96 * (hp + lp - prev)
            prev = lp
            tone = 0.14 * math.sin(two_pi * f_center * (0.75 + 0.5 * u) * t)
            out[i] = max(-0.92, min(0.92, amp * env * (hp * 2.2 + tone)))
        return out

    # Cue-specific physical-model recipes
    if cue_id.startswith("footstep_wood"):
        f = 128.0 if cue_id.endswith("1") else 146.0
        return make_modes(0.18, [(f, 0.52, 26.0), (f * 2.18, 0.28, 34.0), (f * 3.74, 0.12, 48.0)], 0.22, 40.0, 0.25)
    if cue_id.startswith("footstep_stone"):
        f = 240.0 if cue_id.endswith("1") else 278.0
        return make_modes(0.16, [(f, 0.34, 34.0), (f * 2.71, 0.22, 46.0), (1120.0, 0.12, 62.0)], 0.30, 52.0, 0.10)
    if cue_id.startswith("footstep_sand"):
        return make_whoosh(0.22, 290.0, 0.18, 0.40, 0.48)
    if cue_id.startswith("footstep_metal"):
        f = 340.0 if cue_id.endswith("1") else 388.0
        return make_modes(0.22, [(f, 0.34, 20.0), (f * 1.56, 0.26, 26.0), (f * 2.76, 0.18, 36.0)], 0.16, 48.0, 0.05)
    if cue_id.startswith("footstep_snow"):
        return make_whoosh(0.20, 620.0, 0.35, 0.35, 0.42)
    if cue_id.startswith("footstep_water"):
        return make_whoosh(0.26, 240.0, 0.15, 0.32, 0.55)

    if cue_id.startswith("clockwork_tick"):
        f = 1650.0 if cue_id.endswith("1") else 1920.0
        return make_modes(0.11, [(f, 0.42, 65.0), (f * 1.47, 0.28, 78.0), (420.0, 0.15, 55.0)], 0.12, 95.0)
    if cue_id == "clockwork_gear_turn":
        return make_modes(0.36, [(190.0, 0.24, 9.0), (485.0, 0.20, 14.0), (1180.0, 0.14, 22.0), (2150.0, 0.08, 30.0)], 0.18, 12.0, -0.06)
    if cue_id == "clockwork_latch":
        return make_modes(0.18, [(820.0, 0.42, 32.0), (1710.0, 0.30, 44.0), (310.0, 0.22, 26.0)], 0.15, 55.0)
    if cue_id == "clockwork_spring_wind":
        n = int(sr * 0.42)
        out = [0.0] * n
        for click in range(6):
            off = int(click * sr * 0.06)
            sub = make_modes(0.05, [(1120.0 + click * 115.0, 0.32, 70.0), (2350.0 + click * 90.0, 0.16, 85.0)])
            for j, v in enumerate(sub):
                if off + j < n:
                    out[off + j] = max(-0.92, min(0.92, out[off + j] + v))
        return out
    if cue_id == "clockwork_chime_low":
        return make_modes(0.68, [(220.0, 0.44, 4.2), (440.0 * 1.003, 0.26, 5.5), (602.0, 0.18, 7.0), (918.0, 0.12, 9.5)])
    if cue_id == "clockwork_chime_high":
        return make_modes(0.52, [(660.0, 0.40, 5.8), (1324.0, 0.24, 7.4), (1992.0, 0.16, 9.8)])
    if cue_id == "clockwork_pendulum":
        return make_whoosh(0.32, 210.0, 0.14, 0.50, 0.45)

    if cue_id == "hull_creak_low":
        return make_modes(0.42, [(92.0, 0.42, 7.0), (147.0, 0.26, 9.5), (271.0, 0.14, 13.0)], 0.15, 10.0, 0.16)
    if cue_id == "hull_creak_high":
        return make_modes(0.34, [(215.0, 0.34, 9.0), (355.0, 0.22, 12.0), (620.0, 0.12, 16.0)], 0.12, 14.0, -0.14)
    if cue_id == "ocean_calm_swell":
        return make_whoosh(0.75, 110.0, 0.08, 0.50, 0.40)
    if cue_id == "ocean_wave_crash":
        return make_whoosh(0.62, 160.0, 0.19, 0.28, 0.72)
    if cue_id == "squall_wind_gust":
        return make_whoosh(0.64, 290.0, 0.12, 0.45, 0.52)
    if cue_id == "salt_fog_hum":
        return make_modes(0.70, [(82.0, 0.36, 2.8), (123.0, 0.22, 3.2), (164.5, 0.12, 4.0)])
    if cue_id == "sail_canvas_snap":
        return make_modes(0.24, [(145.0, 0.32, 22.0), (320.0, 0.18, 28.0)], 0.52, 26.0, 0.32)
    if cue_id == "anchor_chain_drop":
        return make_modes(0.48, [(280.0, 0.34, 10.0), (545.0, 0.28, 13.0), (960.0, 0.22, 17.0), (1490.0, 0.14, 24.0)], 0.28, 16.0)

    if cue_id == "cannon_blast_light":
        return make_modes(0.42, [(74.0, 0.56, 8.5), (142.0, 0.28, 12.0)], 0.58, 11.0, 0.85)
    if cue_id == "cannon_blast_heavy":
        return make_modes(0.62, [(52.0, 0.62, 5.8), (98.0, 0.32, 8.2), (185.0, 0.16, 12.0)], 0.66, 7.8, 1.05)
    if cue_id == "turret_fire_bolt":
        return make_modes(0.26, [(190.0, 0.44, 18.0), (520.0, 0.26, 24.0)], 0.42, 22.0, 0.70)
    if cue_id == "turret_reload_latch":
        return make_modes(0.20, [(610.0, 0.38, 28.0), (1380.0, 0.28, 36.0)], 0.16, 48.0)
    if cue_id == "turret_reload_breech":
        return make_modes(0.28, [(310.0, 0.42, 20.0), (880.0, 0.26, 28.0), (1760.0, 0.14, 40.0)], 0.22, 34.0)
    if cue_id == "turret_aim_ratchet":
        return make_modes(0.14, [(940.0, 0.32, 54.0), (1860.0, 0.20, 68.0)], 0.10, 80.0)
    if cue_id == "shell_splash":
        return make_whoosh(0.48, 220.0, 0.22, 0.24, 0.76)
    if cue_id == "powder_ignite":
        return make_whoosh(0.32, 420.0, 0.34, 0.22, 0.64)

    if cue_id == "slash_whoosh_light":
        return make_whoosh(0.22, 540.0, 0.30, 0.38, 0.56)
    if cue_id == "slash_whoosh_heavy":
        return make_whoosh(0.34, 280.0, 0.20, 0.42, 0.68)
    if cue_id == "melee_strike_soft":
        return make_modes(0.20, [(118.0, 0.52, 24.0), (242.0, 0.22, 34.0)], 0.28, 34.0, 0.48)
    if cue_id == "melee_strike_heavy":
        return make_modes(0.36, [(78.0, 0.60, 12.0), (168.0, 0.28, 18.0)], 0.46, 18.0, 0.78)
    if cue_id == "blade_draw":
        return make_modes(0.34, [(1480.0, 0.26, 9.5), (2420.0, 0.20, 11.5), (3410.0, 0.12, 16.0)], 0.14, 18.0, -0.08)
    if cue_id == "blade_clash":
        return make_modes(0.32, [(740.0, 0.38, 13.0), (1490.0, 0.30, 16.0), (2630.0, 0.20, 22.0)], 0.22, 38.0, 0.04)
    if cue_id == "parry_clang":
        return make_modes(0.46, [(880.0, 0.42, 8.2), (1742.0, 0.32, 10.0), (2795.0, 0.22, 12.5), (3890.0, 0.14, 16.0)], 0.18, 42.0)
    if cue_id == "parry_ring_tail":
        return make_modes(0.56, [(1174.0, 0.32, 5.2), (2354.0, 0.22, 6.8), (3518.0, 0.12, 8.4)])
    if cue_id == "guard_brace":
        return make_modes(0.24, [(160.0, 0.42, 18.0), (390.0, 0.28, 22.0), (880.0, 0.12, 30.0)], 0.18, 28.0, 0.20)
    if cue_id == "guard_break_shatter":
        return make_modes(0.48, [(520.0, 0.34, 11.0), (1180.0, 0.28, 13.0), (2310.0, 0.24, 15.0), (3480.0, 0.18, 18.0)], 0.56, 16.0, -0.18)
    if cue_id == "power_bomb_boom":
        return make_modes(0.64, [(48.0, 0.66, 5.4), (96.0, 0.36, 7.6), (192.0, 0.18, 11.0)], 0.54, 8.5, 1.15)
    if cue_id == "dodge_whoosh":
        return make_whoosh(0.20, 440.0, 0.28, 0.34, 0.52)

    if cue_id.startswith("herb_crunch"):
        return make_modes(0.18, [(420.0, 0.20, 32.0), (1050.0, 0.18, 42.0)], 0.48, 30.0)
    if cue_id == "herb_bloom_chime":
        return make_modes(0.52, [(523.25, 0.30, 5.5), (659.25, 0.24, 6.2), (783.99, 0.20, 7.0), (1046.5, 0.14, 8.5)])
    if cue_id == "herb_pod_pluck":
        return make_modes(0.18, [(310.0, 0.38, 24.0), (620.0, 0.22, 30.0)], 0.16, 40.0, 0.65)
    if cue_id == "herb_cast_flare":
        return make_whoosh(0.38, 520.0, 0.26, 0.28, 0.62)
    if cue_id == "herb_aura_pulse":
        return make_modes(0.46, [(196.0, 0.36, 6.2), (293.66, 0.24, 7.5), (392.0, 0.16, 8.8)])
    if cue_id == "herb_brew_bubble":
        return make_modes(0.28, [(260.0, 0.36, 16.0), (520.0, 0.22, 20.0)], 0.14, 24.0, -0.42)
    if cue_id == "herb_essence_hum":
        return make_modes(0.54, [(146.83, 0.32, 4.2), (220.0, 0.22, 5.0), (329.63, 0.14, 6.2)])

    if cue_id == "ui_tick":
        return make_modes(0.08, [(1280.0, 0.30, 78.0), (2560.0, 0.14, 96.0)])
    if cue_id == "ui_confirm":
        return make_modes(0.24, [(587.33, 0.32, 12.0), (880.0, 0.26, 10.0)])
    if cue_id == "ui_tab_switch":
        return make_modes(0.12, [(740.0, 0.24, 42.0), (1480.0, 0.14, 54.0)], 0.08, 60.0)
    if cue_id == "rank_ascension_bell":
        return make_modes(0.76, [(293.66, 0.42, 3.2), (440.0, 0.30, 3.8), (587.33, 0.24, 4.4), (880.0, 0.18, 5.2), (1174.66, 0.12, 6.4)])
    if cue_id == "waypoint_chime":
        return make_modes(0.44, [(659.25, 0.32, 6.4), (987.77, 0.22, 7.6), (1318.5, 0.14, 9.2)])
    if cue_id == "flashpoint_beacon":
        return make_modes(0.62, [(349.23, 0.36, 4.0), (523.25, 0.26, 4.8), (698.46, 0.18, 5.6)])
    if cue_id == "tempest_thunder":
        return make_modes(0.78, [(46.0, 0.56, 3.8), (84.0, 0.28, 5.0)], 0.62, 4.6, 0.42)
    # maelstrom_resonance / default
    return make_modes(0.72, [(65.41, 0.44, 3.2), (98.0, 0.28, 4.0), (130.81, 0.18, 4.8)], 0.22, 5.2)


def generate_audio_sheets() -> dict[str, Any]:
    AUDIO_DIR.mkdir(parents=True, exist_ok=True)
    gap_samples = int(SAMPLE_RATE * GUARD_GAP_SEC)
    sheet_entries: dict[str, dict[str, Any]] = {}
    cue_regions: dict[str, dict[str, Any]] = {}
    total_cues = 0

    for sheet_name, cues in AUDIO_SHEETS:
        wav_path = AUDIO_DIR / f"{sheet_name}.wav"
        frames: list[int] = []
        cursor = 0
        for cid in cues:
            pcm = _synthesize_cue_pcm(cid)
            start_sec = round(cursor / SAMPLE_RATE, 4)
            end_sec = round((cursor + len(pcm)) / SAMPLE_RATE, 4)
            for s in pcm:
                frames.append(int(max(-32767, min(32767, round(s * 32767.0)))))
            frames.extend([0] * gap_samples)
            cursor += len(pcm) + gap_samples
            cue_regions[cid] = {
                "sheet": sheet_name,
                "startSec": start_sec,
                "endSec": end_sec,
                "durationSec": round(end_sec - start_sec, 4),
            }
            total_cues += 1

        with wave.open(str(wav_path), "wb") as wf:
            wf.setnchannels(1)
            wf.setsampwidth(2)
            wf.setframerate(SAMPLE_RATE)
            wf.writeframes(struct.pack(f"<{len(frames)}h", *frames))

        sheet_entries[sheet_name] = {
            "file": f"assets/audio/{sheet_name}.wav",
            "localContent": f"rbxasset://taros_audio/{sheet_name}.wav",
            "sampleRate": SAMPLE_RATE,
            "durationSec": round(cursor / SAMPLE_RATE, 4),
            "bytes": wav_path.stat().st_size,
            "cues": cues,
        }

    return {
        "sheets": sheet_entries,
        "cues": cue_regions,
        "sheetCount": len(sheet_entries),
        "cueCount": total_cues,
    }


def _euler_deg_to_rot_matrix(rx_deg: float, ry_deg: float, rz_deg: float) -> tuple[float, ...]:
    rx = math.radians(rx_deg)
    ry = math.radians(ry_deg)
    rz = math.radians(rz_deg)
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    # R = Rx * Ry * Rz
    r00 = cy * cz
    r01 = -cy * sz
    r02 = sy
    r10 = sx * sy * cz + cx * sz
    r11 = -sx * sy * sz + cx * cz
    r12 = -sx * cy
    r20 = -cx * sy * cz + sx * sz
    r21 = cx * sy * sz + sx * cz
    r22 = cx * cy
    return (r00, r01, r02, r10, r11, r12, r20, r21, r22)


def _pose_xml(name: str, cf: tuple[float, float, float, float, float, float], indent: int, children_xml: str = "", referent_box: list[int] | None = None) -> str:
    px, py, pz, rx, ry, rz = cf
    r00, r01, r02, r10, r11, r12, r20, r21, r22 = _euler_deg_to_rot_matrix(rx, ry, rz)
    pad = "  " * indent
    ref = f"RBX{referent_box[0]:06d}" if referent_box is not None else "RBX000001"
    if referent_box is not None:
        referent_box[0] += 1
    esc_name = xml_esc.escape(name)
    # Enum.PoseEasingStyle.CubicV2 == 5
    return (
        f'{pad}<Item class="Pose" referent="{ref}">\n'
        f'{pad}  <Properties>\n'
        f'{pad}    <CoordinateFrame name="CFrame">\n'
        f'{pad}      <X>{px:.4f}</X><Y>{py:.4f}</Y><Z>{pz:.4f}</Z>\n'
        f'{pad}      <R00>{r00:.5f}</R00><R01>{r01:.5f}</R01><R02>{r02:.5f}</R02>\n'
        f'{pad}      <R10>{r10:.5f}</R10><R11>{r11:.5f}</R11><R12>{r12:.5f}</R12>\n'
        f'{pad}      <R20>{r20:.5f}</R20><R21>{r21:.5f}</R21><R22>{r22:.5f}</R22>\n'
        f'{pad}    </CoordinateFrame>\n'
        f'{pad}    <token name="EasingDirection">2</token>\n'
        f'{pad}    <token name="EasingStyle">5</token>\n'
        f'{pad}    <string name="Name">{esc_name}</string>\n'
        f'{pad}    <float name="Weight">1</float>\n'
        f'{pad}  </Properties>\n'
        f'{children_xml}'
        f'{pad}</Item>\n'
    )


def _write_rbxmx_clip(
    out_path: Path,
    clip_id: str,
    label: str,
    duration: float,
    looped: bool,
    priority_token: int,
    keyframes: list[tuple[float, list[tuple[str, str, tuple[float, float, float, float, float, float]]], list[tuple[str, str]]]],
) -> dict[str, Any]:
    ref_box = [1]
    kfs_xml: list[str] = []
    marker_count = 0
    # Guarantee strict ordering and marker strictly before final keyframe
    max_t = max(kf[0] for kf in keyframes) if keyframes else duration
    final_t = max(max_t, duration)

    for idx, (t_val, poses, markers) in enumerate(keyframes):
        is_final = (idx == len(keyframes) - 1) or (abs(t_val - final_t) < 1e-6)
        kf_ref = f"RBX{ref_box[0]:06d}"
        ref_box[0] += 1
        # Build nested pose tree under HumanoidRootPart -> LowerTorso -> UpperTorso -> joints
        children_by_parent: dict[str, list[tuple[str, tuple[float, float, float, float, float, float]]]] = {}
        for jname, pname, cf in poses:
            children_by_parent.setdefault(pname, []).append((jname, cf))

        def build_subtree(node: str, depth: int) -> str:
            parts: list[str] = []
            for jname, cf in children_by_parent.get(node, []):
                nested = build_subtree(jname, depth + 1)
                parts.append(_pose_xml(jname, cf, depth, nested, ref_box))
            return "".join(parts)

        # Ensure root HumanoidRootPart always exists
        root_children = build_subtree("HumanoidRootPart", 5)
        root_pose = _pose_xml("HumanoidRootPart", (0.0, 0.0, 0.0, 0.0, 0.0, 0.0), 4, root_children, ref_box)

        marker_xml_parts: list[str] = []
        if not is_final:
            for m_name, m_val in markers:
                m_ref = f"RBX{ref_box[0]:06d}"
                ref_box[0] += 1
                marker_xml_parts.append(
                    f'        <Item class="KeyframeMarker" referent="{m_ref}">\n'
                    f'          <Properties>\n'
                    f'            <string name="Name">{xml_esc.escape(m_name)}</string>\n'
                    f'            <string name="Value">{xml_esc.escape(m_val)}</string>\n'
                    f'          </Properties>\n'
                    f'        </Item>\n'
                )
                marker_count += 1

        kfs_xml.append(
            f'    <Item class="Keyframe" referent="{kf_ref}">\n'
            f'      <Properties>\n'
            f'        <string name="Name">KF_{idx}</string>\n'
            f'        <float name="Time">{t_val:.4f}</float>\n'
            f'      </Properties>\n'
            f'{root_pose}'
            f'{"".join(marker_xml_parts)}'
            f'    </Item>\n'
        )

    xml_text = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<roblox version="4">\n'
        f'  <Item class="KeyframeSequence" referent="RBX000000">\n'
        '    <Properties>\n'
        f'      <bool name="Loop">{"true" if looped else "false"}</bool>\n'
        f'      <string name="Name">{xml_esc.escape(clip_id)}</string>\n'
        f'      <token name="Priority">{priority_token}</token>\n'
        '    </Properties>\n'
        f'{"".join(kfs_xml)}'
        '  </Item>\n'
        '</roblox>\n'
    )
    out_path.write_text(xml_text, encoding="utf-8")
    return {
        "id": clip_id,
        "label": label,
        "file": f"assets/animations/{out_path.name}",
        "localContent": f"rbxasset://taros_animations/{out_path.name}",
        "durationSec": round(final_t, 4),
        "looped": looped,
        "easingStyle": "CubicV2",
        "keyframeCount": len(keyframes),
        "markerCount": marker_count,
        "bytes": out_path.stat().st_size,
    }


PRIORITY_TOKENS = {
    "Core": 1000,
    "Idle": 0,
    "Movement": 1,
    "Action": 2,
    "Action2": 3,
    "Action3": 4,
    "Action4": 5,
}


def _parse_registry_clips() -> list[dict[str, Any]]:
    ar_path = SRC_SHARED / "AnimationRegistry.luau"
    txt = ar_path.read_text(encoding="utf-8")
    clip_ids = re.findall(r'^\s*([a-z0-9_]+)\s*=\s*""', txt, re.M)
    results: list[dict[str, Any]] = []
    # Extract block per clip id cleanly via brace depth
    for cid in clip_ids:
        m = re.search(rf'\n\t{re.escape(cid)}\s*=\s*\{{', txt)
        if not m:
            results.append({"id": cid, "label": cid, "duration": 0.4, "looped": False, "priority": "Action", "keyframes": []})
            continue
        start = m.end() - 1
        depth = 0
        end = start
        for i in range(start, len(txt)):
            if txt[i] == "{":
                depth += 1
            elif txt[i] == "}":
                depth -= 1
                if depth == 0:
                    end = i + 1
                    break
        block = txt[start:end]
        lbl_m = re.search(r'label\s*=\s*"([^"]+)"', block)
        dur_m = re.search(r'duration\s*=\s*([0-9.]+)', block)
        loop_m = re.search(r'looped\s*=\s*(true|false)', block)
        prio_m = re.search(r'priority\s*=\s*"([^"]+)"', block)
        duration = float(dur_m.group(1)) if dur_m else 0.4
        looped = (loop_m.group(1) == "true") if loop_m else False
        prio = prio_m.group(1) if prio_m else "Action"
        label = lbl_m.group(1) if lbl_m else cid

        keyframes = []
        for km in re.finditer(r'kf\(\s*([0-9.]+)\s*,\s*\{(.*?)\}\s*(?:,\s*\{(.*?)\}\s*)?\)', block, re.S):
            t_val = float(km.group(1))
            poses_raw = km.group(2)
            markers_raw = km.group(3) or ""
            poses = []
            for pm in re.finditer(r'p\(\s*"([^"]+)"\s*,\s*"([^"]+)"\s*,\s*([\-0-9.]+)\s*,\s*([\-0-9.]+)\s*,\s*([\-0-9.]+)\s*,\s*([\-0-9.]+)\s*,\s*([\-0-9.]+)\s*,\s*([\-0-9.]+)\s*\)', poses_raw):
                poses.append((pm.group(1), pm.group(2), tuple(float(pm.group(g)) for g in range(3, 9))))
            markers = []
            for mm in re.finditer(r'm\(\s*"([^"]+)"(?:\s*,\s*"([^"]*)")?\s*\)', markers_raw):
                markers.append((mm.group(1), mm.group(2) or cid))
            keyframes.append((t_val, poses, markers))
        if not keyframes:
            keyframes = [
                (0.0, [("UpperTorso", "LowerTorso", (0, 0, 0, 0, -10, 0))], []),
                (round(duration * 0.45, 3), [("UpperTorso", "LowerTorso", (0, 0, -0.1, 8, 16, 0))], [("HitFrame", cid)]),
                (duration, [("UpperTorso", "LowerTorso", (0, 0, 0, 0, 0, 0))], []),
            ]
        # Ensure markers never sit on final keyframe
        final_t = keyframes[-1][0]
        if final_t <= keyframes[0][0] + 0.05:
            final_t = keyframes[0][0] + 0.25
        keyframes[-1] = (final_t, keyframes[-1][1], [])
        for idx in range(len(keyframes) - 1):
            t_v, p_list, m_list = keyframes[idx]
            if t_v >= final_t - 0.02:
                keyframes[idx] = (max(0.0, final_t - 0.04), p_list, m_list)
        results.append({
            "id": cid,
            "label": label,
            "duration": final_t,
            "looped": looped,
            "priority": prio,
            "keyframes": keyframes,
        })
    return results


def generate_animations() -> dict[str, Any]:
    ANIM_DIR.mkdir(parents=True, exist_ok=True)
    clips_meta: dict[str, Any] = {}
    beast_clips_meta: dict[str, Any] = {}

    registry_clips = _parse_registry_clips()
    for clip in registry_clips:
        out_path = ANIM_DIR / f"{clip['id']}.rbxmx"
        meta = _write_rbxmx_clip(
            out_path,
            clip["id"],
            clip["label"],
            clip["duration"],
            clip["looped"],
            PRIORITY_TOKENS.get(clip["priority"], 2),
            clip["keyframes"],
        )
        clips_meta[clip["id"]] = meta

    # 21 unique Beast morph CubicV2 clips
    for bid in BEAST_MORPH_IDS:
        family, dur, body_pitch, limb_swing = BEAST_FAMILY_MAP.get(bid, ("colossal", 0.9, 10.0, 22.0))
        cid = f"beast_morph_{bid}"
        t_mid = round(dur * 0.44, 4)
        t_set = round(dur * 0.72, 4)
        if family == "raptor":
            kfs = [
                (0.0, [("UpperTorso", "LowerTorso", (0, 0, 0, -body_pitch, 0, 0)), ("RightUpperArm", "UpperTorso", (0, 0, 0, -15, 0, limb_swing)), ("LeftUpperArm", "UpperTorso", (0, 0, 0, -15, 0, -limb_swing))], [("Footstep", "wing_up")]),
                (t_mid, [("UpperTorso", "LowerTorso", (0, 0.12, -0.15, body_pitch, 0, 0)), ("RightUpperArm", "UpperTorso", (0, 0, 0, 20, 0, -limb_swing * 0.6)), ("LeftUpperArm", "UpperTorso", (0, 0, 0, 20, 0, limb_swing * 0.6))], [("HitFrame", f"{bid}_wing_snap")]),
                (t_set, [("UpperTorso", "LowerTorso", (0, 0.04, 0, 4, 0, 0)), ("RightUpperArm", "UpperTorso", (0, 0, 0, 0, 0, 8)), ("LeftUpperArm", "UpperTorso", (0, 0, 0, 0, 0, -8))], []),
                (dur, [("UpperTorso", "LowerTorso", (0, 0, 0, 0, 0, 0)), ("RightUpperArm", "UpperTorso", (0, 0, 0, 0, 0, 0)), ("LeftUpperArm", "UpperTorso", (0, 0, 0, 0, 0, 0))], []),
            ]
        elif family == "serpentine":
            kfs = [
                (0.0, [("LowerTorso", "HumanoidRootPart", (0, 0, 0, 4, -body_pitch, 0)), ("UpperTorso", "LowerTorso", (0, 0, 0, 6, body_pitch * 0.9, 8)), ("Head", "UpperTorso", (0, 0, 0, -4, -limb_swing * 0.4, 0))], [("Footstep", "coil")]),
                (t_mid, [("LowerTorso", "HumanoidRootPart", (0, 0.08, -0.18, -6, body_pitch, 0)), ("UpperTorso", "LowerTorso", (0, 0, -0.1, -8, -body_pitch * 0.8, -8)), ("Head", "UpperTorso", (0, 0, 0, 6, limb_swing * 0.5, 0))], [("ParryWindow", f"{bid}_strike")]),
                (t_set, [("LowerTorso", "HumanoidRootPart", (0, 0.02, -0.05, 0, -body_pitch * 0.3, 0)), ("UpperTorso", "LowerTorso", (0, 0, 0, 0, body_pitch * 0.3, 0))], []),
                (dur, [("LowerTorso", "HumanoidRootPart", (0, 0, 0, 0, 0, 0)), ("UpperTorso", "LowerTorso", (0, 0, 0, 0, 0, 0)), ("Head", "UpperTorso", (0, 0, 0, 0, 0, 0))], []),
            ]
        elif family == "digitigrade":
            kfs = [
                (0.0, [("LowerTorso", "HumanoidRootPart", (0, -0.18, 0.1, body_pitch, 0, 0)), ("RightUpperLeg", "LowerTorso", (0, 0, 0, -limb_swing, 0, 0)), ("LeftUpperLeg", "LowerTorso", (0, 0, 0, limb_swing * 0.6, 0, 0))], [("Footstep", "pounce_prep")]),
                (t_mid, [("LowerTorso", "HumanoidRootPart", (0, 0.18, -0.22, -body_pitch * 0.6, 0, 0)), ("RightUpperArm", "UpperTorso", (0, 0, -0.14, -78, 12, 10)), ("RightUpperLeg", "LowerTorso", (0, 0, 0, limb_swing, 0, 0))], [("HitFrame", f"{bid}_lunge")]),
                (t_set, [("LowerTorso", "HumanoidRootPart", (0, -0.08, -0.06, 6, 0, 0)), ("RightUpperArm", "UpperTorso", (0, 0, 0, -24, 0, 4))], []),
                (dur, [("LowerTorso", "HumanoidRootPart", (0, 0, 0, 0, 0, 0)), ("RightUpperArm", "UpperTorso", (0, 0, 0, 0, 0, 0)), ("RightUpperLeg", "LowerTorso", (0, 0, 0, 0, 0, 0)), ("LeftUpperLeg", "LowerTorso", (0, 0, 0, 0, 0, 0))], []),
            ]
        else:  # colossal
            kfs = [
                (0.0, [("LowerTorso", "HumanoidRootPart", (0, 0.05, 0.08, -body_pitch, 0, 0)), ("UpperTorso", "LowerTorso", (0, 0, 0, -10, -14, 0)), ("RightUpperArm", "UpperTorso", (0, 0.08, 0, -110, 0, limb_swing))], [("Footstep", "brace")]),
                (t_mid, [("LowerTorso", "HumanoidRootPart", (0, -0.22, -0.20, body_pitch * 1.4, 0, 0)), ("UpperTorso", "LowerTorso", (0, 0, -0.1, 16, 18, 0)), ("RightUpperArm", "UpperTorso", (0, -0.08, -0.2, -32, 0, 8))], [("HitFrame", f"{bid}_slam")]),
                (t_set, [("LowerTorso", "HumanoidRootPart", (0, -0.08, 0, 4, 0, 0)), ("UpperTorso", "LowerTorso", (0, 0, 0, 4, 0, 0))], []),
                (dur, [("LowerTorso", "HumanoidRootPart", (0, 0, 0, 0, 0, 0)), ("UpperTorso", "LowerTorso", (0, 0, 0, 0, 0, 0)), ("RightUpperArm", "UpperTorso", (0, 0, 0, 0, 0, 0))], []),
            ]
        out_path = ANIM_DIR / f"{cid}.rbxmx"
        meta = _write_rbxmx_clip(out_path, cid, f"Beast Morph: {bid} ({family})", dur, False, PRIORITY_TOKENS["Action2"], kfs)
        meta["beastId"] = bid
        meta["family"] = family
        beast_clips_meta[cid] = meta

    return {
        "combatNavClips": clips_meta,
        "beastClips": beast_clips_meta,
        "combatNavCount": len(clips_meta),
        "beastCount": len(beast_clips_meta),
        "totalCount": len(clips_meta) + len(beast_clips_meta),
    }


def _png_chunk(chunk_type: bytes, data: bytes) -> bytes:
    crc = zlib.crc32(chunk_type + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + chunk_type + data + struct.pack(">I", crc)


def _write_png(path: Path, width: int, height: int, color_type: int, rows: list[bytes]) -> int:
    """Pure stdlib PNG encoder (color_type: 0=grayscale, 2=RGB)."""
    ihdr = struct.pack(">IIBBBBB", width, height, 8, color_type, 0, 0, 0)
    raw = bytearray()
    for row in rows:
        raw.append(0)  # Filter type 0 (None)
        raw.extend(row)
    idat = zlib.compress(bytes(raw), level=6)
    png_bytes = b"\x89PNG\r\n\x1a\n" + _png_chunk(b"IHDR", ihdr) + _png_chunk(b"IDAT", idat) + _png_chunk(b"IEND", b"")
    path.write_bytes(png_bytes)
    return len(png_bytes)


def _hash2(x: int, y: int) -> float:
    n = (x * 374761393 + y * 668265263) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def generate_pbr_trim_sheets() -> dict[str, Any]:
    """Generate 5-map 512x512 OpenGL (+Y) PBR trim sheets (strict matte albedo 35..217, binary metalness)."""
    PBR_DIR.mkdir(parents=True, exist_ok=True)
    w = PBR_SIZE
    h = PBR_SIZE
    band_h = h // 4

    # Precompute tileable heightfield & material masks across 4 horizontal trim bands:
    #   Band 0 (y 0..127):   Weathered limestone masonry (dielectric, R~0.80)
    #   Band 1 (y 128..255): Dark harbor oak timber planks (dielectric, R~0.72)
    #   Band 2 (y 256..383): Oxidized Victorian brass cornice (conductor, metal=255, R~0.42)
    #   Band 3 (y 384..511): Forged wrought iron w/ rivets (conductor, metal=255, R~0.48)
    heights = [[0.0] * w for _ in range(h)]
    albedo_rows: list[bytes] = []
    rough_rows: list[bytes] = []
    metal_rows: list[bytes] = []
    ao_rows: list[bytes] = []

    for y in range(h):
        band = y // band_h
        ly = y % band_h
        ar = bytearray(w * 3)
        rr = bytearray(w)
        mr = bytearray(w)
        ao_r = bytearray(w)

        for x in range(w):
            # Subtle tileable multi-freq grain
            gx = (x / w) * 2.0 * math.pi
            gy = (y / h) * 2.0 * math.pi
            n_val = 0.5 + 0.25 * math.sin(gx * 8 + math.cos(gy * 6)) + 0.25 * (_hash2(x // 2, y // 2) - 0.5) * 1.4
            n_val = max(0.0, min(1.0, n_val))

            if band == 0:  # Limestone masonry
                brick_row = ly // 32
                offset_x = (x + (brick_row % 2) * 32) % 64
                mortar = (ly % 32) < 3 or offset_x < 3
                ht = (0.18 if mortar else 0.72 + (n_val - 0.5) * 0.24)
                base_r, base_g, base_b = (86, 84, 79) if mortar else (142, 136, 124)
                shade = 0.85 + 0.24 * n_val
                r_c = int(max(35, min(217, base_r * shade)))
                g_c = int(max(35, min(217, base_g * shade)))
                b_c = int(max(35, min(217, base_b * shade)))
                rough = 224 if mortar else int(196 + (n_val - 0.5) * 28)  # 0.71..0.88
                metal = 0
                ao = 142 if mortar else int(226 + (n_val - 0.5) * 28)
            elif band == 1:  # Harbor oak timber planks
                seam = (ly % 32) < 2
                grain = 0.5 + 0.5 * math.sin(gx * 4 + math.sin(ly * 0.55) * 0.8 + n_val * 1.6)
                ht = 0.14 if seam else 0.62 + grain * 0.20
                base_r, base_g, base_b = (52, 40, 32) if seam else (106, 79, 58)
                shade = 0.82 + 0.26 * grain
                r_c = int(max(35, min(217, base_r * shade)))
                g_c = int(max(35, min(217, base_g * shade)))
                b_c = int(max(35, min(217, base_b * shade)))
                rough = 218 if seam else int(178 + (1.0 - grain) * 32)  # 0.70..0.85
                metal = 0
                ao = 136 if seam else int(220 + grain * 30)
            elif band == 2:  # Oxidized Victorian brass cornice
                bevel = ly < 10 or ly > band_h - 11 or abs(ly - band_h // 2) < 4
                patina = 1.0 if (n_val > 0.66 and (ly < 24 or ly > band_h - 24)) else 0.0
                ht = (0.88 if bevel else 0.65) + (n_val - 0.5) * 0.08
                if patina > 0.5:
                    base_r, base_g, base_b = (84, 118, 108)
                    metal = 0  # oxidized dielectric verdigris patch
                    rough = 198
                else:
                    base_r, base_g, base_b = (176, 140, 74) if bevel else (154, 120, 62)
                    metal = 255
                    rough = int(104 + (n_val - 0.5) * 20)  # 0.37..0.45 (>= 0.36)
                r_c = int(max(35, min(217, base_r * (0.90 + 0.16 * n_val))))
                g_c = int(max(35, min(217, base_g * (0.90 + 0.16 * n_val))))
                b_c = int(max(35, min(217, base_b * (0.90 + 0.16 * n_val))))
                ao = 178 if bevel else int(232 - patina * 24)
            else:  # Forged wrought iron w/ rivets
                riv_dx = (x % 32) - 16
                riv_dy = (ly % 64) - 14
                dist2 = riv_dx * riv_dx + riv_dy * riv_dy
                is_rivet = dist2 <= 25
                seam = ly < 3 or ly > band_h - 4
                ht = 0.94 if is_rivet else (0.16 if seam else 0.58 + (n_val - 0.5) * 0.14)
                base_r, base_g, base_b = (92, 96, 106) if is_rivet else ((44, 46, 52) if seam else (70, 74, 82))
                shade = 0.86 + 0.24 * n_val
                r_c = int(max(35, min(217, base_r * shade)))
                g_c = int(max(35, min(217, base_g * shade)))
                b_c = int(max(35, min(217, base_b * shade)))
                rough = 196 if seam else int(120 + (n_val - 0.5) * 24)  # 0.42..0.52
                metal = 0 if seam else 255  # Strictly binary 0 / 255
                ao = 140 if seam else (244 if is_rivet else int(218 + (n_val - 0.5) * 20))

            heights[y][x] = ht
            ar[x * 3] = r_c
            ar[x * 3 + 1] = g_c
            ar[x * 3 + 2] = b_c
            rr[x] = max(92, min(245, rough))  # >= 0.36 floor
            mr[x] = 255 if metal >= 128 else 0
            ao_r[x] = max(110, min(255, ao))

        albedo_rows.append(bytes(ar))
        rough_rows.append(bytes(rr))
        metal_rows.append(bytes(mr))
        ao_rows.append(bytes(ao_r))

    # Derive OpenGL (+Y) tangent-space normal map from heightfield (wrapped tileably)
    normal_rows: list[bytes] = []
    strength = 3.2
    for y in range(h):
        nr = bytearray(w * 3)
        ym = (y - 1) % h
        yp = (y + 1) % h
        for x in range(w):
            xm = (x - 1) % w
            xp = (x + 1) % w
            dx = (heights[y][xp] - heights[y][xm]) * strength
            # OpenGL +Y: positive dy points UP (toward smaller image row index y)
            dy = (heights[ym][x] - heights[yp][x]) * strength
            nx, ny, nz = -dx, -dy, 1.0
            inv_len = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            nr[x * 3] = int(max(0, min(255, round((nx * inv_len * 0.5 + 0.5) * 255.0))))
            nr[x * 3 + 1] = int(max(0, min(255, round((ny * inv_len * 0.5 + 0.5) * 255.0))))
            nr[x * 3 + 2] = int(max(128, min(255, round((nz * inv_len * 0.5 + 0.5) * 255.0))))
        normal_rows.append(bytes(nr))

    files = {
        "albedo": ("trim_albedo.png", 2, albedo_rows),
        "normal": ("trim_normal.png", 2, normal_rows),
        "roughness": ("trim_roughness.png", 0, rough_rows),
        "metalness": ("trim_metalness.png", 0, metal_rows),
        "ao": ("trim_ao.png", 0, ao_rows),
    }
    maps_meta: dict[str, Any] = {}
    for key, (fname, ctype, rows) in files.items():
        fpath = PBR_DIR / fname
        size_b = _write_png(fpath, w, h, ctype, rows)
        maps_meta[key] = {
            "file": f"assets/pbr/{fname}",
            "localContent": f"rbxasset://taros_pbr/{fname}",
            "width": w,
            "height": h,
            "bytes": size_b,
        }

    manifest = {
        "resolution": w,
        "normalConvention": "OpenGL+Y",
        "albedoRange": [35, 217],
        "binaryMetalness": True,
        "bands": [
            {"index": 0, "name": "limestone_masonry", "v0": 0.00, "v1": 0.25, "metal": False, "roughnessFloor": 0.71},
            {"index": 1, "name": "harbor_oak_timber", "v0": 0.25, "v1": 0.50, "metal": False, "roughnessFloor": 0.70},
            {"index": 2, "name": "victorian_brass_cornice", "v0": 0.50, "v1": 0.75, "metal": True, "roughnessFloor": 0.37},
            {"index": 3, "name": "wrought_iron_rivets", "v0": 0.75, "v1": 1.00, "metal": True, "roughnessFloor": 0.42},
        ],
        "maps": maps_meta,
    }
    (PBR_DIR / "trim_sheet_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def _luau_str(val: str) -> str:
    return json.dumps(val)


def write_generated_luau_manifests(audio_meta: dict[str, Any], anim_meta: dict[str, Any], pbr_meta: dict[str, Any]) -> None:
    GEN_LUAU_DIR.mkdir(parents=True, exist_ok=True)

    # 1. audio.luau
    a_lines: list[str] = [
        "--!strict",
        "-- AUTO-GENERATED by roblox/scripts/generate_cc0_assets.py (DO NOT EDIT MANUALLY).",
        "-- 8 CC0 non-vocal modal-foley .wav sprite sheets covering 64 canonical cues",
        "-- with exact PlaybackRegion (startSec..endSec) slices.",
        "",
        "export type AudioSheetEntry = {",
        "\tfile: string,",
        "\tassetId: string,",
        "\tlocalContent: string,",
        "\tsampleRate: number,",
        "\tdurationSec: number,",
        "\tbytes: number,",
        "}",
        "",
        "export type AudioCueRegion = {",
        "\tsheet: string,",
        "\tstartSec: number,",
        "\tendSec: number,",
        "\tdurationSec: number,",
        "}",
        "",
        "local AudioAssets = {}",
        "",
        f"AudioAssets.SHEET_COUNT = {audio_meta['sheetCount']}",
        f"AudioAssets.CUE_COUNT = {audio_meta['cueCount']}",
        "",
        "AudioAssets.SHEETS = {",
    ]
    for sname, sinfo in audio_meta["sheets"].items():
        a_lines.append(
            f"\t[{_luau_str(sname)}] = {{\n"
            f"\t\tfile = {_luau_str(sinfo['file'])},\n"
            f"\t\tassetId = \"\",\n"
            f"\t\tlocalContent = {_luau_str(sinfo['localContent'])},\n"
            f"\t\tsampleRate = {sinfo['sampleRate']},\n"
            f"\t\tdurationSec = {sinfo['durationSec']},\n"
            f"\t\tbytes = {sinfo['bytes']},\n"
            f"\t}},"
        )
    a_lines.append("} :: { [string]: AudioSheetEntry }\n")
    a_lines.append("AudioAssets.CUES = {")
    for cid in sorted(audio_meta["cues"].keys()):
        r = audio_meta["cues"][cid]
        a_lines.append(
            f"\t[{_luau_str(cid)}] = {{ sheet = {_luau_str(r['sheet'])}, startSec = {r['startSec']}, endSec = {r['endSec']}, durationSec = {r['durationSec']} }},"
        )
    a_lines.append("} :: { [string]: AudioCueRegion }\n")
    a_lines.append("function AudioAssets.resolveSheetContent(sheetName: string): string")
    a_lines.append("\tlocal entry = AudioAssets.SHEETS[sheetName]")
    a_lines.append("\tif not entry then")
    a_lines.append('\t\treturn ""')
    a_lines.append("\tend")
    a_lines.append('\tif entry.assetId ~= "" then')
    a_lines.append("\t\treturn entry.assetId")
    a_lines.append("\tend")
    a_lines.append("\treturn entry.localContent")
    a_lines.append("end\n")
    a_lines.append("return AudioAssets\n")
    (GEN_LUAU_DIR / "audio.luau").write_text("\n".join(a_lines), encoding="utf-8")

    # 2. animations.luau
    an_lines: list[str] = [
        "--!strict",
        "-- AUTO-GENERATED by roblox/scripts/generate_cc0_assets.py (DO NOT EDIT MANUALLY).",
        "-- 49 CubicV2 R15/Beast .rbxmx KeyframeSequence clips (28 combat/nav + 21 Beast morphs).",
        "-- Every KeyframeMarker sits strictly before the final keyframe.",
        "",
        "export type AnimationAssetEntry = {",
        "\tid: string,",
        "\tfile: string,",
        "\tassetId: string,",
        "\tlocalContent: string,",
        "\tdurationSec: number,",
        "\tlooped: boolean,",
        "\teasingStyle: string,",
        "\tkeyframeCount: number,",
        "\tmarkerCount: number,",
        "\tcategory: string,",
        "}",
        "",
        "local AnimationAssets = {}",
        "",
        f"AnimationAssets.COMBAT_NAV_COUNT = {anim_meta['combatNavCount']}",
        f"AnimationAssets.BEAST_COUNT = {anim_meta['beastCount']}",
        f"AnimationAssets.TOTAL_COUNT = {anim_meta['totalCount']}",
        "",
        "AnimationAssets.CLIPS = {",
    ]
    for cid in sorted(anim_meta["combatNavClips"].keys()):
        c = anim_meta["combatNavClips"][cid]
        an_lines.append(
            f"\t[{_luau_str(cid)}] = {{\n"
            f"\t\tid = {_luau_str(c['id'])},\n"
            f"\t\tfile = {_luau_str(c['file'])},\n"
            f"\t\tassetId = \"\",\n"
            f"\t\tlocalContent = {_luau_str(c['localContent'])},\n"
            f"\t\tdurationSec = {c['durationSec']},\n"
            f"\t\tlooped = {'true' if c['looped'] else 'false'},\n"
            f"\t\teasingStyle = {_luau_str(c['easingStyle'])},\n"
            f"\t\tkeyframeCount = {c['keyframeCount']},\n"
            f"\t\tmarkerCount = {c['markerCount']},\n"
            f"\t\tcategory = \"combat_nav\",\n"
            f"\t}},"
        )
    for cid in sorted(anim_meta["beastClips"].keys()):
        c = anim_meta["beastClips"][cid]
        an_lines.append(
            f"\t[{_luau_str(cid)}] = {{\n"
            f"\t\tid = {_luau_str(c['id'])},\n"
            f"\t\tfile = {_luau_str(c['file'])},\n"
            f"\t\tassetId = \"\",\n"
            f"\t\tlocalContent = {_luau_str(c['localContent'])},\n"
            f"\t\tdurationSec = {c['durationSec']},\n"
            f"\t\tlooped = {'true' if c['looped'] else 'false'},\n"
            f"\t\teasingStyle = {_luau_str(c['easingStyle'])},\n"
            f"\t\tkeyframeCount = {c['keyframeCount']},\n"
            f"\t\tmarkerCount = {c['markerCount']},\n"
            f"\t\tcategory = \"beast_morph\",\n"
            f"\t}},"
        )
    an_lines.append("} :: { [string]: AnimationAssetEntry }\n")
    an_lines.append("function AnimationAssets.resolveClipContent(clipId: string): string")
    an_lines.append("\tlocal entry = AnimationAssets.CLIPS[clipId]")
    an_lines.append("\tif not entry then")
    an_lines.append('\t\treturn ""')
    an_lines.append("\tend")
    an_lines.append('\tif entry.assetId ~= "" then')
    an_lines.append("\t\treturn entry.assetId")
    an_lines.append("\tend")
    an_lines.append("\treturn entry.localContent")
    an_lines.append("end\n")
    an_lines.append("return AnimationAssets\n")
    (GEN_LUAU_DIR / "animations.luau").write_text("\n".join(an_lines), encoding="utf-8")

    # 3. pbr.luau
    p_lines: list[str] = [
        "--!strict",
        "-- AUTO-GENERATED by roblox/scripts/generate_cc0_assets.py (DO NOT EDIT MANUALLY).",
        "-- 5-map 512x512 OpenGL (+Y) PBR trim sheet manifest (matte sRGB 35..217, binary metalness).",
        "",
        "export type PbrMapEntry = {",
        "\tfile: string,",
        "\tassetId: string,",
        "\tlocalContent: string,",
        "\twidth: number,",
        "\theight: number,",
        "\tbytes: number,",
        "}",
        "",
        "export type PbrBandEntry = {",
        "\tindex: number,",
        "\tname: string,",
        "\tv0: number,",
        "\tv1: number,",
        "\tmetal: boolean,",
        "\troughnessFloor: number,",
        "}",
        "",
        "local PbrAssets = {}",
        "",
        f"PbrAssets.RESOLUTION = {pbr_meta['resolution']}",
        'PbrAssets.NORMAL_CONVENTION = "OpenGL+Y"',
        "PbrAssets.ALBEDO_MIN_SRGB = 35",
        "PbrAssets.ALBEDO_MAX_SRGB = 217",
        "PbrAssets.BINARY_METALNESS = true",
        "",
        "PbrAssets.MAPS = {",
    ]
    for mkey, minfo in pbr_meta["maps"].items():
        p_lines.append(
            f"\t[{_luau_str(mkey)}] = {{\n"
            f"\t\tfile = {_luau_str(minfo['file'])},\n"
            f"\t\tassetId = \"\",\n"
            f"\t\tlocalContent = {_luau_str(minfo['localContent'])},\n"
            f"\t\twidth = {minfo['width']},\n"
            f"\t\theight = {minfo['height']},\n"
            f"\t\tbytes = {minfo['bytes']},\n"
            f"\t}},"
        )
    p_lines.append("} :: { [string]: PbrMapEntry }\n")
    p_lines.append("PbrAssets.BANDS = {")
    for b in pbr_meta["bands"]:
        p_lines.append(
            f"\t{{ index = {b['index']}, name = {_luau_str(b['name'])}, v0 = {b['v0']}, v1 = {b['v1']}, metal = {'true' if b['metal'] else 'false'}, roughnessFloor = {b['roughnessFloor']} }},"
        )
    p_lines.append("} :: { PbrBandEntry }\n")
    p_lines.append("return PbrAssets\n")
    (GEN_LUAU_DIR / "pbr.luau").write_text("\n".join(p_lines), encoding="utf-8")

    # 4. init.luau (gracefully exposes optional ui_atlases owned by w2)
    init_code = """--!strict
-- AUTO-GENERATED by roblox/scripts/generate_cc0_assets.py (DO NOT EDIT MANUALLY).
-- Aggregates generated CC0 audio sprite sheets, CubicV2 R15/Beast animations,
-- 5-map PBR trim sheets, and optional UI icon/9-slice atlases (owned by w2).

local audio = require(script.audio)
local animations = require(script.animations)
local pbr = require(script.pbr)

local optionalUiAtlases: any = nil
local uiMod = script:FindFirstChild("ui_atlases")
if uiMod and uiMod:IsA("ModuleScript") then
\tlocal ok, loaded = pcall(require, uiMod)
\tif ok then
\t\toptionalUiAtlases = loaded
\tend
end

local GeneratedAssets = {
\taudio = audio,
\tanimations = animations,
\tpbr = pbr,
\tui_atlases = optionalUiAtlases,
}

return GeneratedAssets
"""
    (GEN_LUAU_DIR / "init.luau").write_text(init_code, encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate CC0 audio sheets, R15/Beast animations, and 5-map PBR trim sheets.")
    parser.add_argument("--json", action="store_true", help="Emit JSON summary to stdout.")
    args = parser.parse_args()

    t0 = time.monotonic()
    audio_meta = generate_audio_sheets()
    anim_meta = generate_animations()
    pbr_meta = generate_pbr_trim_sheets()
    write_generated_luau_manifests(audio_meta, anim_meta, pbr_meta)

    summary = {
        "ok": True,
        "durationSec": round(time.monotonic() - t0, 3),
        "audio": {"sheets": audio_meta["sheetCount"], "cues": audio_meta["cueCount"]},
        "animations": {
            "combatNav": anim_meta["combatNavCount"],
            "beastMorphs": anim_meta["beastCount"],
            "total": anim_meta["totalCount"],
        },
        "pbr": {"maps": len(pbr_meta["maps"]), "resolution": pbr_meta["resolution"], "normalConvention": pbr_meta["normalConvention"]},
        "manifests": [
            "roblox/src/shared/GeneratedAssets/init.luau",
            "roblox/src/shared/GeneratedAssets/audio.luau",
            "roblox/src/shared/GeneratedAssets/animations.luau",
            "roblox/src/shared/GeneratedAssets/pbr.luau",
        ],
    }
    if args.json:
        print(json.dumps(summary, indent=2))
    else:
        print(
            f"Generated CC0 assets in {summary['durationSec']:.2f}s: "
            f"{summary['audio']['sheets']} WAV sheets ({summary['audio']['cues']} cues), "
            f"{summary['animations']['total']} .rbxmx clips ({summary['animations']['combatNav']} combat/nav + {summary['animations']['beastMorphs']} Beast), "
            f"{summary['pbr']['maps']} PBR maps ({summary['pbr']['resolution']}x{summary['pbr']['resolution']} {summary['pbr']['normalConvention']})."
        )
    return 0


if __name__ == "__main__":
    sys.exit(main())
