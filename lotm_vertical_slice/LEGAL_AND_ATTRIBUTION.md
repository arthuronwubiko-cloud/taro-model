# Legal, Intellectual Property & Attribution Notice

## 1. Original Intellectual Property
**Legends of the Taros: The Day Has Come** (*Legends of the Taros I*) is an original Victorian-occult action-RPG vertical slice.
- All character names, cultural name pools, ancient bloodline myths, Arcane Path titles, mod polarities, items, lore, and world locations are original or public-domain/historical-cultural creations.
- No copyrighted characters, cast names, proprietary pathway names, or third-party trademarks from external novels or games are included.

## 2. Privacy & Offline-First Data Handling
- **No Telemetry or Tracking:** This game collects zero analytics, zero personal data, and zero crash telemetry.
- **Local Saves Only:** Save files are stored locally on the player's device using ZSTD compression (`user://legends_of_taros_save.zstd`, `user://taros_autosave.zstd`, and `user://taros_settings.cfg`).
- **Optional Peer-to-Peer / Self-Hosted Cross-Play:** Online multiplayer connects only when the player explicitly hosts or enters a room address, and verifies RPC sender peer IDs with bounded payload sanitization on state snapshots.

## 3. Third-Party Engine, Libraries & External Asset Attribution
- **Game Engine:** Built with **Godot Engine 4.3+** (MIT License — https://godotengine.org/license).
- **Hybrid Original + Licensed Third-Party Assets:** Alongside original procedural geometry, custom shaders, and custom GDScript gameplay systems, this project incorporates curated, commercial-use-cleared third-party 3D models, textures, UI fonts/icons, music, sound effects, ambience loops, and pre-rendered neural voice audio (CC0 1.0 / Public Domain, CC-BY 3.0/4.0, MIT, Apache-2.0, BSD, and SIL OFL 1.1).
- **Authoritative License Register:** Every third-party asset, its upstream distribution website ("Owner"), credited creator, source URL, license text snapshot, modification log, and SHA-256 checksum are cataloged in:
  - [`docs/legal/THIRD_PARTY_ASSET_LICENSE_REGISTER.md`](docs/legal/THIRD_PARTY_ASSET_LICENSE_REGISTER.md) (also exported as `.pdf` and `.docx` in `docs/legal/`)
  - Per-category manifests under `assets/third_party/<category>/LICENSES.json` and `license_texts/`
  - In-game Credits manifest: [`data/credits.json`](data/credits.json) (rendered inside the game's Credits menu)
- **Automated License Compliance Gate:** `python3 lotm_vertical_slice/tools/verify_third_party_licenses.py` enforces commercial-only licensing (blocking `NC`, `ND`, `CC-BY-SA`, `GPL`/`AGPL`, personal-use, and unknown licenses), SHA-256 integrity, and 100% file coverage across `assets/third_party/`, `assets/audio/`, and newly added `assets/models/`.

> *Disclaimer: This notice and the accompanying register are compliance engineering records and do not constitute formal legal advice. Qualified legal counsel should review all third-party licenses prior to commercial publication.*
