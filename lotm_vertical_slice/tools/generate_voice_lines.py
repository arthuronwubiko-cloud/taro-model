#!/usr/bin/env python3
"""Offline multi-voice OGG generator for Legends of the Taros: The Day Has Come.

Synthesizes every cutscene, NPC dialogue line, standing reaction, Alchemist
pathway greeting, biome ambient whisper, villain boss taunt, and player combat
bark using Piper TTS (MIT engine) across 11 verified commercial-OK voice models
(17+ distinct human speakers) with per-character pitch/rate/timbre shaping.

Outputs:
  - lotm_vertical_slice/assets/audio/voice/<group>/<line_id>.ogg
  - lotm_vertical_slice/data/voice_cast.json
  - lotm_vertical_slice/assets/third_party/voices/LICENSES.json
  - lotm_vertical_slice/assets/third_party/voices/license_texts/<asset_id>.txt

Usage (from repo root or lotm_vertical_slice/):
  /tmp/piper-venv/bin/python lotm_vertical_slice/tools/generate_voice_lines.py
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import math
import os
import re
import subprocess
import sys
import tempfile
import urllib.request
import wave
from typing import Any

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(TOOLS_DIR)
VOICE_AUDIO_DIR = os.path.join(PROJECT_DIR, "assets", "audio", "voice")
VOICE_CAST_JSON = os.path.join(PROJECT_DIR, "data", "voice_cast.json")
THIRD_PARTY_VOICES_DIR = os.path.join(PROJECT_DIR, "assets", "third_party", "voices")
LICENSE_TEXTS_DIR = os.path.join(THIRD_PARTY_VOICES_DIR, "license_texts")
LICENSES_JSON = os.path.join(THIRD_PARTY_VOICES_DIR, "LICENSES.json")

DEFAULT_MODEL_CACHE = "/tmp/piper_models"
HF_BASE_URL = "https://huggingface.co/rhasspy/piper-voices"

# All 31 Arcane Pathways from scripts/data/game_catalog.gd
ARCANE_PATHWAYS: list[str] = [
    "Unawakened Mortal",
    "Seer of Fog", "Chronos Weaver", "Rift Walker", "Mind Architect", "Solar Herald", "Tempest Sovereign",
    "Ivory Scholar", "Penitent Shade", "Nocturne Veil", "Pale Ferryman", "Dusk Colossus",
    "Calamity Witch", "War Marshal", "Arcane Hermit", "Forge Savant", "Fate Spinner",
    "Verdant Matron", "Crimson Lunar", "Abyssal Maw", "Bound Wraith", "Shadow Sovereign", "Law Arbiter",
    "Mirage Dancer", "Gilded Miser", "Iron Orator", "Ash Nomad", "Waking Dreamer", "Soul Broker",
    "Thorn Penitent", "Star Magistrate",
]

STANDING_TIERS: list[tuple[str, str]] = [
    ("honored", "honored"),
    ("favored", "favored"),
    ("neutral", "neutral"),
    ("wary", "wary"),
    ("distrusted", "distrusted"),
]

# Commercial-OK Piper TTS models (verified via each MODEL_CARD)
PIPER_MODELS: dict[str, dict[str, Any]] = {
    "en_US-norman-medium": {
        "asset_id": "piper-en-us-norman-medium",
        "hf_subpath": "en/en_US/norman/medium",
        "title": "Piper TTS Voice: en_US-norman-medium",
        "creator_or_owner": "Bryce Beattie & Rhasspy / Piper Contributors (LibriVox recordings)",
        "license_name": "Public Domain",
        "license_url": "https://creativecommons.org/publicdomain/mark/1.0/",
        "dataset_name": "LibriVox Public Domain Audiobook Recordings (Norman)",
        "dataset_license": "Public Domain (https://librivox.org)",
        "attribution_text": "Piper TTS voice 'en_US-norman-medium' (Hugging Face / Rhasspy), Public Domain dataset; Piper engine MIT",
    },
    "en_US-john-medium": {
        "asset_id": "piper-en-us-john-medium",
        "hf_subpath": "en/en_US/john/medium",
        "title": "Piper TTS Voice: en_US-john-medium",
        "creator_or_owner": "Bryce Beattie & Rhasspy / Piper Contributors (LibriVox recordings)",
        "license_name": "Public Domain",
        "license_url": "https://creativecommons.org/publicdomain/mark/1.0/",
        "dataset_name": "LibriVox Public Domain Audiobook Recordings (John)",
        "dataset_license": "Public Domain (https://librivox.org)",
        "attribution_text": "Piper TTS voice 'en_US-john-medium' (Hugging Face / Rhasspy), Public Domain dataset; Piper engine MIT",
    },
    "en_US-bryce-medium": {
        "asset_id": "piper-en-us-bryce-medium",
        "hf_subpath": "en/en_US/bryce/medium",
        "title": "Piper TTS Voice: en_US-bryce-medium",
        "creator_or_owner": "Bryce Beattie & Rhasspy / Piper Contributors",
        "license_name": "Public Domain",
        "license_url": "https://creativecommons.org/publicdomain/mark/1.0/",
        "dataset_name": "Bryce Beattie Voice Dataset (Public Domain)",
        "dataset_license": "Public Domain",
        "attribution_text": "Piper TTS voice 'en_US-bryce-medium' by Bryce Beattie (Hugging Face / Rhasspy), Public Domain; Piper engine MIT",
    },
    "en_US-kristin-medium": {
        "asset_id": "piper-en-us-kristin-medium",
        "hf_subpath": "en/en_US/kristin/medium",
        "title": "Piper TTS Voice: en_US-kristin-medium",
        "creator_or_owner": "Bryce Beattie & Rhasspy / Piper Contributors (LibriVox recordings)",
        "license_name": "Public Domain",
        "license_url": "https://creativecommons.org/publicdomain/mark/1.0/",
        "dataset_name": "LibriVox Public Domain Audiobook Recordings (Kristin)",
        "dataset_license": "Public Domain (https://librivox.org)",
        "attribution_text": "Piper TTS voice 'en_US-kristin-medium' (Hugging Face / Rhasspy), Public Domain dataset; Piper engine MIT",
    },
    "en_US-ljspeech-medium": {
        "asset_id": "piper-en-us-ljspeech-medium",
        "hf_subpath": "en/en_US/ljspeech/medium",
        "title": "Piper TTS Voice: en_US-ljspeech-medium",
        "creator_or_owner": "Keith Ito (LJ Speech Dataset) & Bryce Beattie / Rhasspy (Piper Voice)",
        "license_name": "Public Domain",
        "license_url": "https://creativecommons.org/publicdomain/mark/1.0/",
        "dataset_name": "The LJ Speech Dataset (https://keithito.com/LJ-Speech-Dataset/)",
        "dataset_license": "Public Domain",
        "attribution_text": "Piper TTS voice 'en_US-ljspeech-medium' using LJ Speech Dataset (Hugging Face / Rhasspy), Public Domain; Piper engine MIT",
    },
    "en_US-joe-medium": {
        "asset_id": "piper-en-us-joe-medium",
        "hf_subpath": "en/en_US/joe/medium",
        "title": "Piper TTS Voice: en_US-joe-medium",
        "creator_or_owner": "Open Home Foundation & Rhasspy (Piper Voices)",
        "license_name": "CC0 1.0",
        "license_url": "https://creativecommons.org/publicdomain/zero/1.0/",
        "dataset_name": "Open Home Foundation Voice Datasets - Joe (https://github.com/OHF-Voice/voice-datasets)",
        "dataset_license": "CC0 1.0",
        "attribution_text": "Piper TTS voice 'en_US-joe-medium' by Open Home Foundation / Rhasspy (Hugging Face), CC0 1.0",
    },
    "en_US-mike-medium": {
        "asset_id": "piper-en-us-mike-medium",
        "hf_subpath": "en/en_US/mike/medium",
        "title": "Piper TTS Voice: en_US-mike-medium",
        "creator_or_owner": "Open Home Foundation & Rhasspy (Piper Voices)",
        "license_name": "CC0 1.0",
        "license_url": "https://creativecommons.org/publicdomain/zero/1.0/",
        "dataset_name": "Open Home Foundation Voice Datasets - Mike (https://github.com/OHF-Voice/voice-datasets)",
        "dataset_license": "CC0 1.0",
        "attribution_text": "Piper TTS voice 'en_US-mike-medium' by Open Home Foundation / Rhasspy (Hugging Face), CC0 1.0",
    },
    "en_US-sam-medium": {
        "asset_id": "piper-en-us-sam-medium",
        "hf_subpath": "en/en_US/sam/medium",
        "title": "Piper TTS Voice: en_US-sam-medium",
        "creator_or_owner": "Accenture Non-Binary Voice Project & Rhasspy (Piper Voices)",
        "license_name": "Apache-2.0",
        "license_url": "https://www.apache.org/licenses/LICENSE-2.0",
        "dataset_name": "Sam Accenture Non-Binary Voice Files (https://github.com/Sam-Accenture-Non-Binary-Voice/non-binary-voice-files)",
        "dataset_license": "Apache-2.0",
        "attribution_text": "Piper TTS voice 'en_US-sam-medium' (Hugging Face / Rhasspy), Sam Non-Binary Voice Dataset, Apache-2.0",
    },
    "en_GB-cori-medium": {
        "asset_id": "piper-en-gb-cori-medium",
        "hf_subpath": "en/en_GB/cori/medium",
        "title": "Piper TTS Voice: en_GB-cori-medium",
        "creator_or_owner": "Cori Samuel (LibriVox), NVIDIA Corporation (OpenSLR 109), & Rhasspy / Piper Contributors",
        "license_name": "CC-BY 4.0",
        "license_url": "https://creativecommons.org/licenses/by/4.0/",
        "dataset_name": "Hi-Fi Multi-Speaker English TTS Dataset (OpenSLR 109, Reader 92: Cori Samuel)",
        "dataset_license": "CC-BY 4.0",
        "attribution_text": "Piper TTS voice 'en_GB-cori-medium' (Cori Samuel / NVIDIA Hi-Fi TTS OpenSLR 109 via Hugging Face), CC-BY 4.0",
    },
    "en_GB-alba-medium": {
        "asset_id": "piper-en-gb-alba-medium",
        "hf_subpath": "en/en_GB/alba/medium",
        "title": "Piper TTS Voice: en_GB-alba-medium",
        "creator_or_owner": "University of Edinburgh (DataShare 10283/3270) & Rhasspy (Piper Voices)",
        "license_name": "CC-BY 4.0",
        "license_url": "https://creativecommons.org/licenses/by/4.0/",
        "dataset_name": "Alba Scottish English Speech Dataset (University of Edinburgh DataShare 10283/3270)",
        "dataset_license": "CC-BY 4.0",
        "attribution_text": "Piper TTS voice 'en_GB-alba-medium' (University of Edinburgh Alba dataset via Hugging Face / Rhasspy), CC-BY 4.0",
    },
    "en_GB-vctk-medium": {
        "asset_id": "piper-en-gb-vctk-medium",
        "hf_subpath": "en/en_GB/vctk/medium",
        "title": "Piper TTS Voice: en_GB-vctk-medium (Multi-Speaker UK/Accented Corpus)",
        "creator_or_owner": "Christophe Veaux, Junichi Yamagishi, Kirsten MacDonald (University of Edinburgh VCTK 0.92) & Rhasspy",
        "license_name": "CC-BY 4.0",
        "license_url": "https://creativecommons.org/licenses/by/4.0/",
        "dataset_name": "CSTR VCTK Corpus 0.92 (University of Edinburgh DataShare 10283/3443)",
        "dataset_license": "CC-BY 4.0",
        "attribution_text": "Piper TTS voice 'en_GB-vctk-medium' (CSTR VCTK Corpus 0.92, Univ. of Edinburgh via Hugging Face / Rhasspy), CC-BY 4.0",
    },
}

# Distinct character voice cast (> 20 character profiles across 17+ physical speakers)
VOICE_CAST: dict[str, dict[str, Any]] = {
    "chronicler": {
        "display_name": "Chronicler",
        "role": "narrator",
        "description": "Deep, seasoned storytelling baritone (US mature narrator)",
        "model": "en_US-norman-medium",
        "speaker": None,
        "length_scale": 1.07,
        "pitch_semitones": -0.5,
        "noise_scale": 0.58,
        "noise_w_scale": 0.72,
        "fx": "narrator",
    },
    "shrine_whisper": {
        "display_name": "Shrine Whisper",
        "role": "oracle",
        "description": "Ethereal, reverberant British mystic voice",
        "model": "en_GB-cori-medium",
        "speaker": None,
        "length_scale": 1.15,
        "pitch_semitones": -1.4,
        "noise_scale": 0.62,
        "noise_w_scale": 0.75,
        "fx": "shrine",
    },
    "npc_oracle": {
        "display_name": "Oracle Sybil",
        "role": "oracle",
        "description": "Poised British RP seer with unhurried cadence",
        "model": "en_GB-cori-medium",
        "speaker": None,
        "length_scale": 1.10,
        "pitch_semitones": 0.5,
        "noise_scale": 0.60,
        "noise_w_scale": 0.75,
        "fx": "clean",
    },
    "npc_observation_tutor": {
        "display_name": "Seer Kora",
        "role": "tutor",
        "description": "Crisp, focused US female instinct mentor",
        "model": "en_US-ljspeech-medium",
        "speaker": None,
        "length_scale": 1.03,
        "pitch_semitones": 0.5,
        "noise_scale": 0.55,
        "noise_w_scale": 0.70,
        "fx": "clean",
    },
    "npc_merchant": {
        "display_name": "Merchant Amara",
        "role": "merchant",
        "description": "Warm, lively US contralto merchant",
        "model": "en_US-kristin-medium",
        "speaker": None,
        "length_scale": 0.94,
        "pitch_semitones": 0.8,
        "noise_scale": 0.65,
        "noise_w_scale": 0.80,
        "fx": "clean",
    },
    "npc_archivist": {
        "display_name": "Archivist Maren",
        "role": "scholar",
        "description": "Measured Scottish-accented lorekeeper",
        "model": "en_GB-alba-medium",
        "speaker": None,
        "length_scale": 1.08,
        "pitch_semitones": -0.4,
        "noise_scale": 0.55,
        "noise_w_scale": 0.70,
        "fx": "clean",
    },
    "npc_tilda": {
        "display_name": "Clocksmith Tilda",
        "role": "artisan",
        "description": "Bright, brisk Scottish-accented clockwork smith",
        "model": "en_GB-alba-medium",
        "speaker": None,
        "length_scale": 0.89,
        "pitch_semitones": 1.6,
        "noise_scale": 0.64,
        "noise_w_scale": 0.78,
        "fx": "clean",
    },
    "npc_sylva": {
        "display_name": "Ranger Sylva",
        "role": "scout",
        "description": "Accented, alert woodland scout (VCTK p248)",
        "model": "en_GB-vctk-medium",
        "speaker": "p248",
        "length_scale": 0.96,
        "pitch_semitones": 0.4,
        "noise_scale": 0.42,
        "noise_w_scale": 0.55,
        "fx": "clean",
    },
    "npc_isolde": {
        "display_name": "Navigator Isolde",
        "role": "sailor",
        "description": "Clear English maritime navigator (VCTK p225)",
        "model": "en_GB-vctk-medium",
        "speaker": "p225",
        "length_scale": 1.00,
        "pitch_semitones": 0.2,
        "noise_scale": 0.40,
        "noise_w_scale": 0.52,
        "fx": "clean",
    },
    "npc_forgemaster": {
        "display_name": "Forgemaster Kaelen",
        "role": "artisan",
        "description": "Gruff, weathered master blacksmith",
        "model": "en_US-john-medium",
        "speaker": None,
        "length_scale": 1.04,
        "pitch_semitones": -1.4,
        "noise_scale": 0.58,
        "noise_w_scale": 0.72,
        "fx": "warm_low",
    },
    "npc_armament_tutor": {
        "display_name": "Master Kenji",
        "role": "tutor",
        "description": "Stoic, disciplined martial arts master (VCTK p259)",
        "model": "en_GB-vctk-medium",
        "speaker": "p259",
        "length_scale": 1.08,
        "pitch_semitones": -0.7,
        "noise_scale": 0.40,
        "noise_w_scale": 0.52,
        "fx": "clean",
    },
    "npc_orin": {
        "display_name": "Machinist Orin",
        "role": "tinkerer",
        "description": "Energetic young Tinkertown gearhead",
        "model": "en_US-bryce-medium",
        "speaker": None,
        "length_scale": 0.90,
        "pitch_semitones": 0.7,
        "noise_scale": 0.65,
        "noise_w_scale": 0.80,
        "fx": "clean",
    },
    "npc_vane": {
        "display_name": "Inventor Vane",
        "role": "tinkerer",
        "description": "Fast-talking eccentric astral inventor",
        "model": "en_US-sam-medium",
        "speaker": None,
        "length_scale": 0.88,
        "pitch_semitones": 0.8,
        "noise_scale": 0.58,
        "noise_w_scale": 0.60,
        "fx": "clean",
    },
    "npc_alchemist": {
        "display_name": "Alchemist Vesper",
        "role": "alchemist",
        "description": "Calm, intriguing arcane researcher",
        "model": "en_US-sam-medium",
        "speaker": None,
        "length_scale": 1.06,
        "pitch_semitones": -0.6,
        "noise_scale": 0.52,
        "noise_w_scale": 0.55,
        "fx": "clean",
    },
    "npc_constable": {
        "display_name": "Constable Bram",
        "role": "guardian",
        "description": "Steady, authoritative town constable",
        "model": "en_US-joe-medium",
        "speaker": None,
        "length_scale": 1.00,
        "pitch_semitones": -0.7,
        "noise_scale": 0.52,
        "noise_w_scale": 0.55,
        "fx": "clean",
    },
    "npc_barkeep": {
        "display_name": "Barkeep Doren",
        "role": "merchant",
        "description": "Jovial, brisk tavern keeper",
        "model": "en_US-mike-medium",
        "speaker": None,
        "length_scale": 0.94,
        "pitch_semitones": 0.6,
        "noise_scale": 0.55,
        "noise_w_scale": 0.58,
        "fx": "clean",
    },
    "npc_captain": {
        "display_name": "Captain Thorne",
        "role": "sailor",
        "description": "Booming Scottish-accented sea captain (VCTK p241)",
        "model": "en_GB-vctk-medium",
        "speaker": "p241",
        "length_scale": 0.98,
        "pitch_semitones": -1.3,
        "noise_scale": 0.45,
        "noise_w_scale": 0.58,
        "fx": "warm_low",
    },
    "npc_rell": {
        "display_name": "Quartermaster Rell",
        "role": "merchant",
        "description": "Weathered British harbor quartermaster (VCTK p226)",
        "model": "en_GB-vctk-medium",
        "speaker": "p226",
        "length_scale": 1.00,
        "pitch_semitones": -0.3,
        "noise_scale": 0.40,
        "noise_w_scale": 0.52,
        "fx": "clean",
    },
    "npc_bjorn": {
        "display_name": "Frostwarden Bjorn",
        "role": "guardian",
        "description": "Deep, gravelly northern giant-warden (VCTK p254)",
        "model": "en_GB-vctk-medium",
        "speaker": "p254",
        "length_scale": 1.12,
        "pitch_semitones": -1.8,
        "noise_scale": 0.42,
        "noise_w_scale": 0.55,
        "fx": "warm_low",
    },
    "npc_tariq": {
        "display_name": "Nomad Tariq",
        "role": "scout",
        "description": "Seasoned Sunscorch desert wanderer (VCTK p227)",
        "model": "en_GB-vctk-medium",
        "speaker": "p227",
        "length_scale": 1.02,
        "pitch_semitones": -0.4,
        "noise_scale": 0.40,
        "noise_w_scale": 0.52,
        "fx": "clean",
    },
    "townsfolk": {
        "display_name": "Townsfolk",
        "role": "civilian",
        "description": "Friendly Dawnlight citizen",
        "model": "en_US-joe-medium",
        "speaker": None,
        "length_scale": 1.00,
        "pitch_semitones": 0.3,
        "noise_scale": 0.50,
        "noise_w_scale": 0.52,
        "fx": "clean",
    },
    # Villains & Bosses
    "villain_oni_hanpon": {
        "display_name": "Oni Hanpon",
        "role": "villain",
        "description": "Brutal Oni warlord with deep booming resonance",
        "model": "en_US-john-medium",
        "speaker": None,
        "length_scale": 1.06,
        "pitch_semitones": -3.4,
        "noise_scale": 0.68,
        "noise_w_scale": 0.80,
        "fx": "villain",
    },
    "villain_oni_tennen": {
        "display_name": "Oni Tennen Suit",
        "role": "villain",
        "description": "Eerie spirit-armored duelist",
        "model": "en_US-sam-medium",
        "speaker": None,
        "length_scale": 1.04,
        "pitch_semitones": -2.6,
        "noise_scale": 0.58,
        "noise_w_scale": 0.65,
        "fx": "villain_spirit",
    },
    "villain_alpha_rex": {
        "display_name": "Alpha Taros Rex",
        "role": "villain",
        "description": "Colossal Ashlands apex tyrant",
        "model": "en_GB-vctk-medium",
        "speaker": "p254",
        "length_scale": 1.14,
        "pitch_semitones": -4.0,
        "noise_scale": 0.48,
        "noise_w_scale": 0.62,
        "fx": "villain",
    },
    "villain_gargoyle": {
        "display_name": "Alley Gargoyle",
        "role": "villain",
        "description": "Snarling nocturnal rooftop predator",
        "model": "en_US-mike-medium",
        "speaker": None,
        "length_scale": 0.94,
        "pitch_semitones": -2.8,
        "noise_scale": 0.65,
        "noise_w_scale": 0.72,
        "fx": "villain",
    },
    # Player Barks (3 vocal identities)
    "player_male": {
        "display_name": "Player (Male)",
        "role": "player_bark",
        "description": "Heroic young male combat & awakening barks",
        "model": "en_US-bryce-medium",
        "speaker": None,
        "length_scale": 0.91,
        "pitch_semitones": -0.4,
        "noise_scale": 0.66,
        "noise_w_scale": 0.78,
        "fx": "bark",
    },
    "player_female": {
        "display_name": "Player (Female)",
        "role": "player_bark",
        "description": "Heroic young female combat & awakening barks (VCTK p236)",
        "model": "en_GB-vctk-medium",
        "speaker": "p236",
        "length_scale": 0.91,
        "pitch_semitones": 0.0,
        "noise_scale": 0.46,
        "noise_w_scale": 0.60,
        "fx": "bark",
    },
    "player_neutral": {
        "display_name": "Player (Neutral)",
        "role": "player_bark",
        "description": "Heroic agile neutral combat & awakening barks",
        "model": "en_US-sam-medium",
        "speaker": None,
        "length_scale": 0.91,
        "pitch_semitones": 0.2,
        "noise_scale": 0.56,
        "noise_w_scale": 0.62,
        "fx": "bark",
    },
    # Ambient Passing Whispers (6 distinct townsfolk/traveler voices)
    "whisper_a": {
        "display_name": "Passing Whisper",
        "role": "whisper",
        "description": "Hushed US female passerby",
        "model": "en_US-ljspeech-medium",
        "speaker": None,
        "length_scale": 0.98,
        "pitch_semitones": -0.4,
        "noise_scale": 0.55,
        "noise_w_scale": 0.68,
        "fx": "whisper",
    },
    "whisper_b": {
        "display_name": "Passing Whisper",
        "role": "whisper",
        "description": "Hushed Scottish passerby",
        "model": "en_GB-alba-medium",
        "speaker": None,
        "length_scale": 1.00,
        "pitch_semitones": 0.3,
        "noise_scale": 0.55,
        "noise_w_scale": 0.65,
        "fx": "whisper",
    },
    "whisper_c": {
        "display_name": "Passing Whisper",
        "role": "whisper",
        "description": "Hushed deep male passerby",
        "model": "en_US-joe-medium",
        "speaker": None,
        "length_scale": 1.02,
        "pitch_semitones": -0.3,
        "noise_scale": 0.52,
        "noise_w_scale": 0.58,
        "fx": "whisper",
    },
    "whisper_d": {
        "display_name": "Passing Whisper",
        "role": "whisper",
        "description": "Hushed young male passerby",
        "model": "en_US-bryce-medium",
        "speaker": None,
        "length_scale": 0.96,
        "pitch_semitones": 0.2,
        "noise_scale": 0.58,
        "noise_w_scale": 0.68,
        "fx": "whisper",
    },
    "whisper_e": {
        "display_name": "Passing Whisper",
        "role": "whisper",
        "description": "Hushed British RP passerby (VCTK p225)",
        "model": "en_GB-vctk-medium",
        "speaker": "p225",
        "length_scale": 1.00,
        "pitch_semitones": -0.2,
        "noise_scale": 0.42,
        "noise_w_scale": 0.55,
        "fx": "whisper",
    },
    "whisper_f": {
        "display_name": "Passing Whisper",
        "role": "whisper",
        "description": "Hushed warm female passerby",
        "model": "en_US-kristin-medium",
        "speaker": None,
        "length_scale": 0.98,
        "pitch_semitones": -0.3,
        "noise_scale": 0.58,
        "noise_w_scale": 0.68,
        "fx": "whisper",
    },
}


def slugify(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")


def build_line_catalog() -> dict[str, Any]:
    """Build every cutscene, NPC, standing, pathway, whisper, villain, and player bark line."""
    entries: list[dict[str, Any]] = []

    def add(key: str, group: str, voice_id: str, speaker: str, text: str, meta: dict[str, Any] | None = None) -> None:
        entries.append({
            "key": key,
            "rel_path": f"assets/audio/voice/{group}/{key}.ogg",
            "voice_id": voice_id,
            "speaker": speaker,
            "text": text,
            "meta": meta or {},
        })

    # 1. Cutscenes
    cutscenes = {
        "prologue": [
            ("chronicler", "Chronicler", "Before the first brass clock struck in Ironspire, the skies fractured into thirty silent Paths—each a crown, each a curse."),
            ("chronicler", "Chronicler", "Empires rose on steam and starlight, while ancient bloodlines weighed one another with wary eyes across every harbor and forge."),
            ("chronicler", "Chronicler", "You arrive with no Path carved into your soul, only your wits and your name. Seek a glowing Shrine, arm yourself, and march toward Tinkertown—for the Day has come."),
        ],
        "awakening": [
            ("shrine_whisper", "Shrine Whisper", "A card turns in the unseen dark. The seal breaks—not by choice, but by destiny."),
            ("chronicler", "Chronicler", "Power now hums in your veins. Brew Sequence potions at the Ritual Cauldron, and carry your newly awakened flame east toward Tinkertown."),
        ],
        "tinkertown_arrival": [
            ("chronicler", "Chronicler", "Act II — The Gears of Tinkertown. Beneath towering copper pistons and whistling steam-pipes, the heart of the realm beats faster than any mortal pulse."),
            ("npc_orin", "Machinist Orin", "Oi! New face by the Grand Gear-Spire! If you survived the road here, come speak with me—our Clockwork Conduit is bleeding astral sparks into the Ashlands!"),
        ],
    }
    for cid, lines in cutscenes.items():
        for idx, (vid, spk, txt) in enumerate(lines):
            add(f"{cid}_{idx:02d}", "cutscene", vid, spk, txt, {"cutscene_id": cid, "index": idx})

    # 2. Fixed NPC Openers & Followups
    npc_lines: dict[str, dict[str, Any]] = {
        "npc_forgemaster": {
            "voice_id": "npc_forgemaster",
            "speaker": "Forgemaster Kaelen",
            "has_standing": True,
            "openers": [
                "Steel doesn't care about titles, friend—only heat and hammer timing.",
                "Step up to the anvil! Keep the furnace near 72 percent if you want steel that sings.",
                "A dull blade won't scratch an Ash Wyvern's scales. Let's forge something worthy.",
            ],
            "followups": [
                "Use the Realistic Forge beside me [E] to craft rare weapons, then march east toward Tinkertown.",
            ],
        },
        "npc_alchemist": {
            "voice_id": "npc_alchemist",
            "speaker": "Alchemist Vesper",
            "has_standing": False,
            "openers": [
                "Mind the glassware—one stray spark and we'll both wake up in the Astral mist.",
            ],
            "followups": [
                "Seek the glowing Unknown Pathway Shrines across the biomes first, then return to my Cauldron [E] to advance your Sequence.",
            ],
        },
        "npc_merchant": {
            "voice_id": "npc_merchant",
            "speaker": "Merchant Amara",
            "has_standing": True,
            "openers": [
                "Welcome to the finest stall in Dawnlight! Weapons, hooks, and rare curiosities.",
                "Coins talk, traveler—and bloodline reputation talks even louder.",
            ],
            "followups": [
                "If regional bias ever raises my prices, buy my Neutral Banner—it locks trade to fair 1.0x rates.",
            ],
        },
        "npc_captain": {
            "voice_id": "npc_captain",
            "speaker": "Captain Thorne",
            "has_standing": False,
            "openers": [
                "Salt in the air and thunder past the reef—just how I like it!",
                "My galleon is moored right at the pier. Press [E] aboard and sail the Endless Sea!",
            ],
            "followups": [
                "Keep an eye out for Reef Leviathans past the lighthouse, and swing by Tinkertown to the southwest if you need steam-parts.",
            ],
        },
        "npc_orin": {
            "voice_id": "npc_orin",
            "speaker": "Machinist Orin",
            "has_standing": False,
            "openers": [
                "Welcome to Tinkertown, hero! Every gear in this district runs on compressed steam and stubbornness.",
                "You made it past the wilds! The Grand Gear-Spire is singing at full pressure today.",
            ],
            "followups": [
                "Our Clockwork Conduit drew the Alpha Taros Rex out of the Obsidian Ashlands. Bring it down to finish Act II!",
            ],
        },
        "npc_archivist": {
            "voice_id": "npc_archivist",
            "speaker": "Archivist Maren",
            "has_standing": False,
            "openers": [
                "Thirty Paths, thirty destinies... and not a single one can be bought with gold.",
                "The Chronicles say every biome hides a piece of the Shattered Deck.",
            ],
            "followups": [
                "Press [J] anytime to read your Story Journal, Side Missions, and Achievements.",
            ],
        },
        "npc_constable": {
            "voice_id": "npc_constable",
            "speaker": "Constable Bram",
            "has_standing": True,
            "openers": [
                "Keep your lantern lit after dusk—Alley Gargoyles love the fog.",
                "All quiet in Dawnlight Plaza, though travelers report Thorn Raptors prowling the Whisperwoods.",
            ],
            "followups": [],
        },
        "npc_oracle": {
            "voice_id": "npc_oracle",
            "speaker": "Oracle Sybil",
            "has_standing": False,
            "openers": [
                "I drew three cards for you this morning: the Tower, the Wheel, and the Clockwork Crown.",
                "Your shadow walks beside a dragon and a gear. Tinkertown awaits your footsteps.",
                "Knock a great beast unconscious with heavy blows, and its spirit yields twice as fast.",
            ],
            "followups": [],
        },
        "npc_barkeep": {
            "voice_id": "npc_barkeep",
            "speaker": "Barkeep Doren",
            "has_standing": True,
            "openers": [
                "Warm cider, hot rumors! Word is the Obsidian Ashlands are glowing brighter tonight.",
                "Heard someone sailed a galleon straight around the globe and back before dawn!",
            ],
            "followups": [],
        },
        "npc_tilda": {
            "voice_id": "npc_tilda",
            "speaker": "Clocksmith Tilda",
            "has_standing": False,
            "openers": [
                "Mind your boots around the steam-valves! Tinkertown was built for speed, not naps.",
                "If a Steam Sentinel locks eyes with you, don't strike first—they're neutral unless provoked!",
            ],
            "followups": [],
        },
        "npc_vane": {
            "voice_id": "npc_vane",
            "speaker": "Inventor Vane",
            "has_standing": False,
            "openers": [
                "Astral Waygates! Drop up to two Personal Anchors with [U], then warp across the world in [M]!",
                "Once you awaken a Pathway, press [G] to Astral Blink right past an enemy's lunge!",
            ],
            "followups": [],
        },
        "npc_rell": {
            "voice_id": "npc_rell",
            "speaker": "Quartermaster Rell",
            "has_standing": True,
            "openers": [
                "Crates from Tinkertown, spice from Sunscorch Desert—every biome trades through this pier.",
                "Watch the Tide Snappers along the beach; their shells are tougher than ship-oak.",
            ],
            "followups": [],
        },
        "npc_isolde": {
            "voice_id": "npc_isolde",
            "speaker": "Navigator Isolde",
            "has_standing": False,
            "openers": [
                "From the Lighthouse you can see all six biomes when the Render Distance is high!",
                "Set your compass north for the Ashlands, west for the Whisperwoods, or southwest for Frostpeak Tundra.",
            ],
            "followups": [],
        },
        "npc_sylva": {
            "voice_id": "npc_sylva",
            "speaker": "Ranger Sylva",
            "has_standing": False,
            "openers": [
                "Tread softly in the Whisperwoods. Mossback Striders and Glimmer Stags won't harm you unless startled.",
                "Canopy Stalkers and Thorn Raptors hunt by scent—use a Perfect Dodge [Q] when they glow gold!",
            ],
            "followups": [],
        },
        "npc_tariq": {
            "voice_id": "npc_tariq",
            "speaker": "Nomad Tariq",
            "has_standing": True,
            "openers": [
                "The Sunscorch Desert tests every traveler's hydration and nerve.",
                "Dune Carapaces are peaceful until struck, but Sunscale Scorpions and Mirage Serpents attack on sight.",
            ],
            "followups": [],
        },
        "npc_bjorn": {
            "voice_id": "npc_bjorn",
            "speaker": "Frostwarden Bjorn",
            "has_standing": False,
            "openers": [
                "Cold wind off Frostpeak! Respect the Glacial Mammoths and keep your steel ready for Direwolves.",
                "If you hear wings overhead in the snow, that's a Rime Drake—parry [F] right as it dives!",
            ],
            "followups": [],
        },
        "npc_armament_tutor": {
            "voice_id": "npc_armament_tutor",
            "speaker": "Master Kenji",
            "has_standing": False,
            "openers": [
                "Iron breaks, traveler. Willpower hardened into Armament Aura does not.",
                "You seek the obsidian coat of the old brawlers? Bring 75 gold and clench your fists.",
            ],
            "followups": [
                "Toggle Armament Aura with [H]. Every strike you land with fists, gauntlets, claws, or blades feeds your Aura—from Stage 0 Knuckles all the way to Stage 5 Full-Body Sovereign Aura!",
            ],
        },
        "npc_observation_tutor": {
            "voice_id": "npc_observation_tutor",
            "speaker": "Seer Kora",
            "has_standing": False,
            "openers": [
                "Close your eyes and hear the strike before the beast even lifts its claw.",
                "Instinct is not luck—it is Observation Aura. Bring 100 gold and I will open your inner sight.",
            ],
            "followups": [
                "Toggle Observation Aura with [K]. Every attack you auto-dodge builds Instinct XP, expanding your dodge charges from 2 up to 8!",
            ],
        },
        "townsfolk": {
            "voice_id": "townsfolk",
            "speaker": "Townsfolk",
            "has_standing": True,
            "openers": [
                "May the Tarot cards favor your road today.",
            ],
            "followups": [],
        },
    }

    for npc_id, info in npc_lines.items():
        vid = info["voice_id"]
        spk = info["speaker"]
        for i, txt in enumerate(info["openers"]):
            add(f"{npc_id}_opener_{i:02d}", "npc", vid, spk, txt, {"npc_id": npc_id, "kind": "opener", "index": i})
        for i, txt in enumerate(info["followups"]):
            add(f"{npc_id}_followup_{i:02d}", "npc", vid, spk, txt, {"npc_id": npc_id, "kind": "followup", "index": i})
        if info["has_standing"]:
            add(
                f"{npc_id}_standing_banner_00", "npc", vid, spk,
                "I see you fly the Neutral Banner—smart. Here, gold weighs the same for every bloodline.",
                {"npc_id": npc_id, "kind": "standing", "tier": "banner", "index": 0},
            )
            add(
                f"{npc_id}_standing_banner_01", "npc", vid, spk,
                "Under the Neutral Banner, old grudges stay outside my door. Fair terms only.",
                {"npc_id": npc_id, "kind": "standing", "tier": "banner", "index": 1},
            )
            for tier_key, tier_word in STANDING_TIERS:
                add(
                    f"{npc_id}_standing_{tier_key}", "npc", vid, spk,
                    f"Word around the plaza puts your bloodline in {tier_word} standing today.",
                    {"npc_id": npc_id, "kind": "standing", "tier": tier_key},
                )

    # 3. Alchemist Vesper Pathway-Specific Greetings (all 31 pathways!)
    for pw in ARCANE_PATHWAYS:
        slug = slugify(pw)
        if pw == "Unawakened Mortal":
            txt = "Ah, an Unawakened soul... I can smell starlight and iron on your coat."
        else:
            txt = f"Ah, a walker of the {pw} Path... I can smell starlight and iron on your coat."
        add(f"alchemist_pathway_{slug}", "npc", "npc_alchemist", "Alchemist Vesper", txt, {"npc_id": "npc_alchemist", "pathway": pw})

    # 4. Biome Ambient Whispers (all 17 rumors across 6 distinct passerby voices)
    whispers_by_biome: dict[str, list[tuple[str, str]]] = {
        "Dawnlight Hub Plaza": [
            ("whisper_a", "Did you hear that? Another Unawakened mortal touched a Shrine last night and came back glowing. Stay sharp out there."),
            ("whisper_b", "Keep your voice down... Merchant Amara adjusts her ledger whenever a rare bloodline walks past. May the cards turn kindly for you."),
            ("whisper_c", "They say the mist remembers... the old Tarot cards have been shuffling themselves inside the Library vaults. Hush — here comes someone now."),
            ("whisper_d", "Mark my words, traveler... a Neutral Banner buys more peace than a pouch of sovereigns these days. The Day has truly come."),
        ],
        "Tinkertown Clockwork District": [
            ("whisper_d", "Someone by the lanterns swore the Grand Gear-Spire skipped a beat at midnight — Machinist Orin hasn't slept since. Stay sharp out there."),
            ("whisper_e", "Listen closely to the wind... Clockwork Stalkers have been humming an old Fifth Epoch lullaby in the alleys. Don't say I didn't warn you."),
            ("whisper_c", "Mark my words, traveler... Inventor Vane thinks the Astral Waygates are pulling power straight from the gears. The Day has truly come."),
        ],
        "Emerald Whisperwoods": [
            ("whisper_f", "Keep your voice down... Thorn Raptors hunt in pairs beneath the canopy — watch the ferns. Stay sharp out there."),
            ("whisper_b", "Did you hear that? A Glimmer Stag was seen drinking near the northern Shrine at dusk. May the cards turn kindly for you."),
        ],
        "Sunscorch Desert": [
            ("whisper_c", "Mark my words, traveler... Mirage Serpents burrow beneath the red dunes until you step right over them. Don't say I didn't warn you."),
            ("whisper_a", "Someone by the lanterns swore Nomad Tariq says the desert sun reveals shrines that night tries to hide. May the cards turn kindly for you."),
        ],
        "Frostpeak Tundra": [
            ("whisper_e", "Did you hear that? Glacial Mammoths won't charge unless you strike first, but Frost Direwolves never wait. Stay sharp out there."),
            ("whisper_f", "Listen closely to the wind... Rime Drakes circle the ice spires whenever a storm rolls off the sea. Don't say I didn't warn you."),
        ],
        "Obsidian Ashlands": [
            ("whisper_c", "Did you hear that? The Alpha Taros Rex shook the basalt ridges an hour ago. Stay sharp out there."),
            ("whisper_d", "Mark my words, traveler... only fools enter the Ashlands without a forged blade or an awakened Sequence. Don't say I didn't warn you."),
        ],
        "Harbor of Dawn": [
            ("whisper_b", "Someone by the lanterns swore Captain Thorne saw a Reef Leviathan shadow his galleon past the lighthouse. Don't say I didn't warn you."),
            ("whisper_e", "Listen closely to the wind... every gale from the Endless Sea carries salt and old prophecies. The Day has truly come."),
        ],
    }
    for biome, wlist in whispers_by_biome.items():
        bslug = slugify(biome)
        for i, (vid, txt) in enumerate(wlist):
            add(f"whisper_{bslug}_{i:02d}", "whisper", vid, "Passing Whisper", txt, {"biome": biome, "index": i})

    # 5. Villain & Boss Taunts
    villains: dict[str, tuple[str, str, list[str]]] = {
        "Oni_Hanpon": (
            "villain_oni_hanpon",
            "Oni Hanpon",
            [
                "A mortal dares step into my war-path? Your bones will ring like iron!",
                "Steel meets oni wrath! Show me if your Sequence holds!",
                "You stand before Hanpon—kneel or be broken!",
            ],
        ),
        "Oni_Tennen_Suit": (
            "villain_oni_tennen",
            "Oni Tennen Suit",
            [
                "The spirit armor awakens... every strike only feeds my resonance.",
                "Hollow mortals wander Tinkertown. Let us test your resolve.",
                "Step into the mist, challenger!",
            ],
        ),
        "Obsidian_Oni": (
            "villain_oni_hanpon",
            "Obsidian Oni",
            [
                "Ash and ember claim the weak! Come, taste obsidian!",
                "The Ashlands forge only survivors. You are not ready!",
                "My kanabo will shatter your guard!",
            ],
        ),
        "Alpha_Taros_Rex": (
            "villain_alpha_rex",
            "Alpha Taros Rex",
            [
                "You trespass in the Obsidian Crown's domain... perish in flame!",
                "Thirty Paths, and none shall save you from the Alpha!",
                "Enough! Witness the true wrath of the Fifth Epoch!",
                "Fall, little spark, before the mountain burns!",
            ],
        ),
        "Alley_Gargoyle": (
            "villain_gargoyle",
            "Alley Gargoyle",
            [
                "Shadows cling to Dawnlight's eaves... and we are watching!",
                "Drop your lantern, mortal—the night belongs to stone and fang!",
                "Too slow! Look to the rooftops!",
            ],
        ),
    }
    for sp_name, (vid, spk, lines) in villains.items():
        vslug = slugify(sp_name)
        for i, txt in enumerate(lines):
            add(f"{vslug}_taunt_{i:02d}", "villain", vid, spk, txt, {"species": sp_name, "index": i})

    # 6. Player Barks (Male / Female / Neutral)
    player_bark_lines: dict[str, list[str]] = {
        "attack_light": ["Hah!", "Strike!"],
        "attack_heavy": ["Break through!", "Take this!"],
        "dodge": ["Too slow!", "Missed me!"],
        "parry": ["Not today!", "Blocked!"],
        "hurt": ["Gah!", "Stay sharp!"],
        "level_up": ["My Sequence ascends!"],
        "shrine_awaken": ["The Tarot answers!"],
    }
    for pv_id in ("player_male", "player_female", "player_neutral"):
        spk = VOICE_CAST[pv_id]["display_name"]
        for cat, lines in player_bark_lines.items():
            for i, txt in enumerate(lines):
                add(f"{pv_id}_{cat}_{i:02d}", "player", pv_id, spk, txt, {"player_voice": pv_id, "category": cat, "index": i})

    return {"entries": entries, "npc_lines": npc_lines}


def sanitize_spoken_text(text: str) -> str:
    """Turn UI keybind brackets like [E] or [Tab] into natural spoken text for TTS."""
    t = text
    t = re.sub(r"\[([A-Z0-9])\]", r"\1", t)
    t = t.replace("—", ", ")
    t = re.sub(r"\s{2,}", " ", t).strip()
    t = re.sub(r"\s+([,.!?])", r"\1", t)
    return t


def ensure_model_cached(model_name: str, cache_dir: str) -> tuple[str, str, str]:
    info = PIPER_MODELS[model_name]
    subpath = info["hf_subpath"]
    os.makedirs(cache_dir, exist_ok=True)
    onnx_p = os.path.join(cache_dir, f"{model_name}.onnx")
    json_p = os.path.join(cache_dir, f"{model_name}.onnx.json")
    mc_p = os.path.join(cache_dir, f"{model_name}.MODEL_CARD.md")

    for dst, url in [
        (onnx_p, f"{HF_BASE_URL}/resolve/main/{subpath}/{model_name}.onnx"),
        (json_p, f"{HF_BASE_URL}/resolve/main/{subpath}/{model_name}.onnx.json"),
        (mc_p, f"{HF_BASE_URL}/raw/main/{subpath}/MODEL_CARD"),
    ]:
        if not os.path.isfile(dst):
            print(f"[download] {url} -> {dst}", flush=True)
            urllib.request.urlretrieve(url, dst)
    return onnx_p, json_p, mc_p


def wav_to_ogg(wav_path: str, ogg_path: str, sample_rate: int, pitch_semitones: float, fx: str) -> None:
    os.makedirs(os.path.dirname(ogg_path), exist_ok=True)
    filters: list[str] = []

    if abs(pitch_semitones) > 0.01:
        factor = 2.0 ** (pitch_semitones / 12.0)
        new_sr = max(8000, int(round(sample_rate * factor)))
        tempo = 1.0 / factor
        filters.append(f"asetrate={new_sr}")
        filters.append(f"atempo={tempo:.6f}")

    filters.append("aresample=44100")
    filters.append("highpass=f=75")

    if fx == "narrator":
        filters.append("equalizer=f=180:t=q:w=1.1:g=2.2")
    elif fx == "warm_low":
        filters.append("equalizer=f=160:t=q:w=1.0:g=3.0")
    elif fx == "shrine":
        filters.append("aecho=0.8:0.86:55|115:0.26|0.12")
    elif fx == "villain":
        filters.append("equalizer=f=130:t=q:w=1.0:g=4.0")
        filters.append("aecho=0.8:0.84:42|95:0.25|0.12")
    elif fx == "villain_spirit":
        filters.append("equalizer=f=1200:t=q:w=1.2:g=2.5")
        filters.append("aecho=0.8:0.88:35|75:0.30|0.16")
    elif fx == "whisper":
        filters.append("lowpass=f=5600")
        filters.append("volume=0.82")
    elif fx == "bark":
        filters.append("acompressor=threshold=-16dB:ratio=3:attack=5:release=60")

    # Gentle peak normalization + silence trim at start/end
    filters.append("silenceremove=start_periods=1:start_silence=0.05:start_threshold=-52dB")
    filters.append("dynaudnorm=f=150:g=7:p=0.90")

    cmd = [
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-i", wav_path,
        "-ac", "1", "-ar", "44100",
        "-af", ",".join(filters),
        "-c:a", "libvorbis", "-q:a", "4",
        ogg_path,
    ]
    subprocess.run(cmd, check=True)


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def write_license_records(entries: list[dict[str, Any]], model_cache: str) -> None:
    os.makedirs(LICENSE_TEXTS_DIR, exist_ok=True)
    now_utc = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    files_by_model: dict[str, list[str]] = {m: [] for m in PIPER_MODELS}
    for ent in entries:
        vid = ent["voice_id"]
        mname = VOICE_CAST[vid]["model"]
        files_by_model[mname].append(ent["rel_path"])

    records: list[dict[str, Any]] = []
    for mname, info in PIPER_MODELS.items():
        local_paths = sorted(set(files_by_model.get(mname, [])))
        if not local_paths:
            continue
        asset_id = info["asset_id"]
        subpath = info["hf_subpath"]
        mc_path = os.path.join(model_cache, f"{mname}.MODEL_CARD.md")
        mc_text = ""
        if os.path.isfile(mc_path):
            with open(mc_path, encoding="utf-8") as f:
                mc_text = f.read().strip()

        lic_snap_rel = f"assets/third_party/voices/license_texts/{asset_id}.txt"
        lic_snap_abs = os.path.join(PROJECT_DIR, lic_snap_rel)
        with open(lic_snap_abs, "w", encoding="utf-8") as f:
            f.write(
                f"Asset ID: {asset_id}\n"
                f"Model: {mname}\n"
                f"Source Page: {HF_BASE_URL}/tree/main/{subpath}\n"
                f"Download URL: {HF_BASE_URL}/resolve/main/{subpath}/{mname}.onnx\n"
                f"License: {info['license_name']} ({info['license_url']})\n"
                f"Dataset: {info['dataset_name']}\n"
                f"Dataset License: {info['dataset_license']}\n"
                f"Engine: Piper TTS (MIT License, https://github.com/rhasspy/piper)\n\n"
                f"=== Upstream Hugging Face MODEL_CARD Snapshot ===\n{mc_text}\n"
            )

        sha_map: dict[str, str] = {}
        for rel in local_paths:
            abs_p = os.path.join(PROJECT_DIR, rel)
            sha_map[rel] = sha256_file(abs_p)

        records.append({
            "asset_id": asset_id,
            "title": info["title"],
            "local_paths": local_paths,
            "category": "voices",
            "website_name": "Hugging Face",
            "website_url": f"{HF_BASE_URL}",
            "source_page_url": f"{HF_BASE_URL}/tree/main/{subpath}",
            "download_url": f"{HF_BASE_URL}/resolve/main/{subpath}/{mname}.onnx",
            "creator_or_owner": info["creator_or_owner"],
            "license_name": info["license_name"],
            "license_url": info["license_url"],
            "dataset_name": info["dataset_name"],
            "dataset_license": info["dataset_license"],
            "commercial_use": True,
            "modifications_made": "Synthesized offline dialogue/bark/whisper lines via Piper TTS (MIT) with per-character pitch/rate/EQ shaping and encoded to 44.1kHz mono OGG Vorbis.",
            "attribution_text": info["attribution_text"],
            "retrieved_utc": now_utc,
            "sha256": sha_map,
            "license_text_path": lic_snap_rel,
        })

    with open(LICENSES_JSON, "w", encoding="utf-8") as f:
        json.dump(records, f, indent=2)
        f.write("\n")
    print(f"[licenses] Wrote {len(records)} voice model records to {LICENSES_JSON}")


def write_voice_cast_json(entries: list[dict[str, Any]], npc_lines: dict[str, Any]) -> None:
    speaker_to_voice: dict[str, str] = {}
    for vid, vinfo in VOICE_CAST.items():
        speaker_to_voice[vid] = vid
        if vinfo["role"] != "whisper":
            speaker_to_voice[vinfo["display_name"]] = vid
    speaker_to_voice["Passing Whisper"] = "whisper_a"
    speaker_to_voice["Townsfolk"] = "townsfolk"
    speaker_to_voice["Narrator"] = "chronicler"

    # Build indexed lookup tables for DialogueAndVoiceSystem
    cutscenes: dict[str, list[dict[str, str]]] = {}
    npc_map: dict[str, dict[str, Any]] = {}
    whispers_by_biome: dict[str, list[dict[str, str]]] = {}
    villains: dict[str, list[dict[str, str]]] = {}
    player_barks: dict[str, dict[str, list[dict[str, str]]]] = {}

    for ent in entries:
        res_path = "res://" + ent["rel_path"]
        meta = ent["meta"]
        if ent["rel_path"].startswith("assets/audio/voice/cutscene/"):
            cid = meta["cutscene_id"]
            cutscenes.setdefault(cid, []).append({
                "speaker": ent["speaker"],
                "voice_id": ent["voice_id"],
                "text": ent["text"],
                "voice_file": res_path,
            })
        elif ent["rel_path"].startswith("assets/audio/voice/npc/"):
            nid = meta["npc_id"]
            bucket = npc_map.setdefault(nid, {
                "voice_id": ent["voice_id"],
                "speaker": ent["speaker"],
                "openers": [],
                "followups": [],
                "standing_banner": [],
                "standing_tiers": {},
                "pathway_openers": {},
            })
            kind = meta.get("kind", "")
            if kind == "opener":
                bucket["openers"].append({"text": ent["text"], "voice_file": res_path})
            elif kind == "followup":
                bucket["followups"].append({"text": ent["text"], "voice_file": res_path})
            elif kind == "standing":
                tier = meta["tier"]
                if tier == "banner":
                    bucket["standing_banner"].append({"text": ent["text"], "voice_file": res_path})
                else:
                    bucket["standing_tiers"][tier] = {"text": ent["text"], "voice_file": res_path}
            elif "pathway" in meta:
                bucket["pathway_openers"][meta["pathway"]] = {"text": ent["text"], "voice_file": res_path}
        elif ent["rel_path"].startswith("assets/audio/voice/whisper/"):
            biome = meta["biome"]
            whispers_by_biome.setdefault(biome, []).append({
                "speaker": ent["speaker"],
                "voice_id": ent["voice_id"],
                "text": ent["text"],
                "voice_file": res_path,
            })
        elif ent["rel_path"].startswith("assets/audio/voice/villain/"):
            sp = meta["species"]
            villains.setdefault(sp, []).append({
                "speaker": ent["speaker"],
                "voice_id": ent["voice_id"],
                "text": ent["text"],
                "voice_file": res_path,
            })
        elif ent["rel_path"].startswith("assets/audio/voice/player/"):
            pv = meta["player_voice"]
            cat = meta["category"]
            player_barks.setdefault(pv, {}).setdefault(cat, []).append({
                "speaker": ent["speaker"],
                "voice_id": ent["voice_id"],
                "text": ent["text"],
                "voice_file": res_path,
            })

    data = {
        "schema_version": "1.0",
        "voice_count": len(VOICE_CAST),
        "distinct_model_count": len(PIPER_MODELS),
        "voices": VOICE_CAST,
        "speaker_to_voice": speaker_to_voice,
        "cutscenes": cutscenes,
        "npcs": npc_map,
        "whispers_by_biome": whispers_by_biome,
        "villains": villains,
        "player_barks": player_barks,
    }
    os.makedirs(os.path.dirname(VOICE_CAST_JSON), exist_ok=True)
    with open(VOICE_CAST_JSON, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    print(f"[cast] Wrote {VOICE_CAST_JSON} ({len(entries)} lines across {len(VOICE_CAST)} character profiles)")


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate offline Piper TTS OGG voice lines.")
    parser.add_argument("--model-cache", default=DEFAULT_MODEL_CACHE, help="Directory to cache Piper .onnx models")
    parser.add_argument("--force", action="store_true", help="Regenerate existing .ogg files")
    parser.add_argument("--licenses-only", action="store_true", help="Only rewrite voice_cast.json and LICENSES.json")
    args = parser.parse_args()

    catalog = build_line_catalog()
    entries: list[dict[str, Any]] = catalog["entries"]
    npc_lines: dict[str, Any] = catalog["npc_lines"]

    if not args.licenses_only:
        from piper_tts.config import SynthesisConfig
        from piper_tts.voice import PiperVoice

        # Group synthesis work by model so each ONNX model loads ONCE
        by_model: dict[str, list[dict[str, Any]]] = {}
        for ent in entries:
            out_abs = os.path.join(PROJECT_DIR, ent["rel_path"])
            if not args.force and os.path.isfile(out_abs) and os.path.getsize(out_abs) > 512:
                continue
            mname = VOICE_CAST[ent["voice_id"]]["model"]
            by_model.setdefault(mname, []).append(ent)

        total_todo = sum(len(v) for v in by_model.values())
        print(f"[synth] {total_todo} line(s) to generate across {len(by_model)} model(s)...", flush=True)

        done = 0
        with tempfile.TemporaryDirectory(prefix="taros_piper_") as tmp_dir:
            for mname, model_entries in by_model.items():
                onnx_p, json_p, _ = ensure_model_cached(mname, args.model_cache)
                with open(json_p, encoding="utf-8") as f:
                    cfg_json = json.load(f)
                smap: dict[str, int] = cfg_json.get("speaker_id_map", {})
                sample_rate = int(cfg_json.get("audio", {}).get("sample_rate", 22050))
                print(f"[model] Loading {mname} ({len(model_entries)} lines)...", flush=True)
                voice = PiperVoice.load(onnx_p, config_path=json_p)

                for ent in model_entries:
                    vcfg = VOICE_CAST[ent["voice_id"]]
                    spk_name = vcfg.get("speaker")
                    spk_id = smap.get(spk_name) if spk_name else None
                    syn_cfg = SynthesisConfig(
                        speaker_id=spk_id,
                        length_scale=float(vcfg["length_scale"]),
                        noise_scale=float(vcfg["noise_scale"]),
                        noise_w_scale=float(vcfg["noise_w_scale"]),
                    )
                    wav_p = os.path.join(tmp_dir, f"{ent['key']}.wav")
                    ogg_p = os.path.join(PROJECT_DIR, ent["rel_path"])
                    spoken = sanitize_spoken_text(ent["text"])
                    with wave.open(wav_p, "wb") as wf:
                        voice.synthesize_wav(spoken, wf, syn_cfg)
                    wav_to_ogg(wav_p, ogg_p, sample_rate, float(vcfg["pitch_semitones"]), str(vcfg["fx"]))
                    done += 1
                    if done % 25 == 0 or done == total_todo:
                        print(f"[synth] Progress: {done}/{total_todo}", flush=True)

    # Ensure model cards are cached for license text snapshots
    for mname in PIPER_MODELS:
        ensure_model_cached(mname, args.model_cache)

    write_voice_cast_json(entries, npc_lines)
    write_license_records(entries, args.model_cache)
    print("[done] All voice lines, voice_cast.json, and LICENSES.json updated.", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
