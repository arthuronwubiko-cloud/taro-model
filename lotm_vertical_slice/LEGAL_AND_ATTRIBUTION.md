# Legal, Intellectual Property & Attribution Notice

## 1. Original Intellectual Property & Usage Status
**Legends of the Taros: The Day Has Come** (*Legends of the Taros I*) is an original Victorian-occult action-RPG vertical slice.
- **Usage Status (Current Build):** This repository build is currently maintained for **non-commercial testing and evaluation**. Nevertheless, all integrated third-party assets are cleared under commercial-permitting open licenses (`CC0 1.0`, `CC-BY 3.0`, `CC-BY 4.0`, `MIT`, `Apache-2.0`, `BSD`, `SIL OFL 1.1`, and `Public Domain`) with full provenance and attribution recorded.
- All character names, cultural name pools, ancient bloodline myths, Arcane Path titles, mod polarities, items, lore, and world locations are original or public-domain/historical-cultural creations.
- No copyrighted characters, cast names, proprietary pathway names, or third-party trademarks from external novels or games are included.

## 2. Privacy & Offline-First Data Handling
- **No Telemetry or Tracking:** This game collects zero analytics, zero personal data, and zero crash telemetry.
- **Local Saves Only:** Save files are stored locally on the player's device using ZSTD compression (`user://legends_of_taros_save.zstd`, `user://taros_autosave.zstd`, and `user://taros_settings.cfg`).
- **Optional Peer-to-Peer / Self-Hosted Cross-Play:** Online multiplayer connects only when the player explicitly hosts or enters a room address, and verifies RPC sender peer IDs with bounded payload sanitization on state snapshots.

## 3. Third-Party Engine, Libraries & External Asset Attribution
- **Game Engine:** Built with **Godot Engine 4.3+** (MIT License — https://godotengine.org/license).
- **Hybrid Original + Licensed Third-Party Assets:** Alongside original procedural geometry, custom shaders, and custom GDScript gameplay systems, this project incorporates curated third-party 3D models, textures, UI fonts/icons, music, sound effects, ambience loops, and pre-rendered neural voice audio (`169` verified asset records across `11` categories).
- **Key Source Websites / Owners & Creators:**
  - **Quaternius (Tomás Laulhé)** — Characters, Animations, Creatures, Environment, Props, Weapons (`CC0 1.0`) — https://quaternius.com
  - **GitHub / Benjamin Canac (`avelune`)** — Modular Fantasy Character Pack Assembly (`MIT`, based on Quaternius `CC0 1.0`) — https://github.com/benjamincanac/avelune
  - **Sketchfab / Vault 3D — Vault Models** — 8 Stylized Fantasy Characters (`CC-BY 4.0`; normalized/rigged via Blender `bpy`) — https://sketchfab.com/Vault_Models | https://vault3d.app
  - **GitHub / RamonLinares (`atlas-09`)** — Stylized Creature Models (`CC0 1.0`) — https://github.com/RamonLinares/atlas-09
  - **OpenGameArt.org & Grab3D (incl. `oosawak/cc0-monsters`)** — Creatures, Music, SFX, Ambience (`CC0 1.0`) — https://opengameart.org
  - **Poly Haven** — Environment, Props/Ores/Compass/Cannon/Crates, Weapons/Shields/Tools, PBR Textures (`CC0 1.0`) — https://polyhaven.com
  - **KayKit (Kay Lousberg)** — Crossbows, Staves, Wand, Quiver, Arrow, Shields (`CC0 1.0`) — https://kaylousberg.com
  - **Open Source 3D Assets (ToxSam / Polygonal Mind)** — Crystal/Ore & Prop Models (`CC0 1.0`) — https://github.com/ToxSam/open-source-3D-assets
  - **Kenney** — SFX & UI Assets (`CC0 1.0`) — https://kenney.nl
  - **Google Fonts** — UI Typography (`OFL-1.1`) — https://fonts.google.com
  - **Hugging Face** — Synthesized Voice Models & Commercial-Safe Datasets (`Public Domain`, `CC0 1.0`, `Apache-2.0`, `CC-BY 4.0`) — https://huggingface.co
- **Design & Research Reference Credits (Non-Commercial Reference Only):**
  - **Mine Piece Wiki (Rivrs / Mineberry Documentation)** — https://rivrs-documentations.gitbook.io/mineberry-wiki/minepiece-wiki-en — consulted purely for gameplay design concepts (sailing boat tiers, elemental/beast/arcane fruit categories, sea-water weakness); zero copyrighted code, textures, models, or trademarks are copied.
  - **ARK Community Mod Concepts** (`Structures Plus / S+`, `Cybers Structures QoL+`, `Dino Storage v2`, `Pelayori's Cryo Storage`, `ARK Additions / Additions Ascended`, `Teraxititan`, `Shiny! Dinos Ascended`, `Super Spyglass Plus`, `Awesome SpyGlass!`, `Der Dino Finder`, `Utilities Plus`, `CKF Remastered`, `JV's Resource Stack`, `Upgrade Station`, `Astraeos` — https://ark.wiki.gg) — consulted purely for high-level QoL/crafting/storage/inspector/world design ideas; zero external mod files, code, textures, models, or trademarks are copied.
  - **JourneyMap (Minecraft Mod)** (https://www.curseforge.com/minecraft/mc-mods/journeymap) — consulted purely for high-level minimap, waypoint, and color-legend UX concepts; zero external mod files, code, textures, models, or trademarks are copied.
- **Authoritative License Register:** Every third-party asset, its upstream distribution website ("Owner"), credited creator, source URL, license text snapshot, modification log, and SHA-256 checksum are cataloged in:
  - [`docs/legal/THIRD_PARTY_ASSET_LICENSE_REGISTER.md`](docs/legal/THIRD_PARTY_ASSET_LICENSE_REGISTER.md) (also exported as `.pdf` and `.docx` in `docs/legal/`)
  - Per-category manifests under `assets/third_party/<category>/LICENSES.json` and `license_texts/`
  - In-game Credits manifest: [`data/credits.json`](data/credits.json) (rendered inside the game's Credits menu)
- **Automated License Compliance Gate:** `python3 lotm_vertical_slice/tools/verify_third_party_licenses.py --check-sync` enforces approved licensing (blocking `NC`, `ND`, `CC-BY-SA`, `GPL`/`AGPL`, personal-use, and unknown licenses), SHA-256 integrity, sync with `data/credits.json` and the register document, and 100% file coverage across `assets/third_party/`, `assets/audio/`, and newly added `assets/models/`.

## 4. Copyright Terms & Conditions
- **Original Project IP (Non-Commercial Test Build):** All original GDScript systems, custom GLSL/Godot shaders, procedural geometry, lore, UI layouts, and project tooling belong to the *Legends of the Taros* Project Authors. This build is provided for **non-commercial testing and evaluation only**; external redistribution, resale, or sublicensing of original project IP is prohibited without express written permission.
- **CC0 1.0 Universal** (https://creativecommons.org/publicdomain/zero/1.0/): Creators waive copyright and related rights to the fullest extent permitted by law. Free to copy, modify, and distribute (including commercially) without mandatory attribution; credited voluntarily for traceability. Provided **AS IS**.
- **CC-BY 4.0** (https://creativecommons.org/licenses/by/4.0/): Free to share, adapt, and use commercially (incl. **Vault Models** characters and CC-BY 4.0 voices) **provided** creator, title, source URL, and license link are credited, modifications (e.g., Blender `bpy` rigging/normalization, format conversion) are indicated, and no extra restrictions impede downstream license rights.
- **MIT License** (https://opensource.org/licenses/MIT): Applies to **Godot Engine 4.3+** and **Benjamin Canac / `avelune`** character assembly. Free to use, copy, modify, and distribute provided the original copyright and permission notices are retained. Provided **AS IS**.
- **Apache-2.0** (https://www.apache.org/licenses/LICENSE-2.0): Applies to Apache-2.0 voice assets. Royalty-free copyright and patent license; requires retaining notices, documenting significant modifications, and keeping the license text/`NOTICE` where applicable.
- **SIL Open Font License 1.1 (`OFL-1.1`)** (https://scripts.sil.org/OFL): Applies to **Google Fonts**. Fonts may be bundled and modified with software/games provided the copyright notice and OFL-1.1 text are retained. Standalone font files **may not be sold by themselves**, and Reserved Font Names must be respected.
- **Public Domain** (https://creativecommons.org/publicdomain/mark/1.0/): Applies to public-domain voice datasets; free of known copyright restrictions. Provenance is tracked in `assets/third_party/voices/LICENSES.json`.
- **External Design & Reference Copyright Notice:** **Vault Models** assets are used strictly under CC-BY 4.0 (`https://sketchfab.com/Vault_Models` | `https://vault3d.app`). The **Mine Piece Wiki (Rivrs / Mineberry)** (`https://rivrs-documentations.gitbook.io/mineberry-wiki/minepiece-wiki-en`) was consulted solely as a high-level gameplay design reference; all external trademarks, wiki text, art, code, and proprietary IP remain the exclusive property of their respective owners and are **not** copied or claimed here.
- **Prohibited Licenses:** Any asset carrying `NC`, `ND`, `CC-BY-SA`, `GPL`/`AGPL`, `LGPL`, personal-use, editorial-only, or unclear terms is strictly excluded by CI.

> *Disclaimer: This notice and the accompanying register are compliance engineering records and do not constitute formal legal advice. Qualified legal counsel should review all third-party licenses prior to commercial publication.*
