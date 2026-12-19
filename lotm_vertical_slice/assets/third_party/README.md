# Third-Party Assets & License Compliance

All external/third-party assets used by **Legends of the Taros: The Day Has Come** (`lotm_vertical_slice/`) are tracked in per-category `LICENSES.json` manifests inside this directory and verified automatically by `tools/verify_third_party_licenses.py`.

## Directory Layout

```text
assets/third_party/
  README.md
  LICENSES.schema.json
  <category>/
    LICENSES.json          # JSON array of asset records (see schema)
    license_texts/
      <asset_id>.txt       # Verbatim license text or captured source-page license notice
    <asset files...>       # 3D models, textures, UI icons, fonts, etc. (audio may live in assets/audio/)
```

Valid `<category>` directories:
`characters`, `creatures`, `environment`, `props`, `weapons`, `music`, `sfx`, `ambience`, `voices`, `ui`, `textures`.

> **Note on Audio & Voices:** Audio assets placed under `assets/audio/` (such as `assets/audio/music/*.ogg`, `assets/audio/sfx/*.ogg`, `assets/audio/ambience/*.ogg`, `assets/audio/voice/*.ogg`) MUST still have their license records in `assets/third_party/<music|sfx|ambience|voices>/LICENSES.json` with `local_paths` referencing `assets/audio/...` (relative to `lotm_vertical_slice/`).

## Approved Commercial-Use Licenses

Only licenses that explicitly permit **commercial use** and **modification** are accepted:
- `CC0 1.0` / `Public Domain`
- `CC-BY 4.0` / `CC-BY 3.0` (attribution required)
- `MIT`
- `Apache-2.0`
- `BSD-2-Clause` / `BSD-3-Clause`
- `SIL OFL 1.1` / `OFL-1.1` (fonts only)
- `zlib`

**Strictly prohibited:** `CC-BY-NC`, `CC-BY-ND`, `NC`, `ND`, "Personal Use Only", "Editorial Use Only", `GPL`/`AGPL`, unknown/unverified licenses, or ripped/franchise assets.

## Required Fields per `LICENSES.json` Record

Every element in `LICENSES.json` must be a JSON object with:
- `asset_id`: unique kebab-case identifier (e.g., `"quaternius-medieval-knight"`)
- `local_paths`: non-empty list of paths relative to `lotm_vertical_slice/` (list every file, including converted `.glb`, `.ogg`, `.wav`, `.png`, `.ttf`; `.import` files are exempt)
- `category`: must match the parent directory name
- `website_name`: exact displayed name of the website (e.g., `"Quaternius"`, `"Kenney"`, `"Poly Haven"`, `"OpenGameArt.org"`, `"Hugging Face"`, `"ambientCG"`)
- `website_url`: root HTTPS URL of the website
- `source_page_url`: exact HTTPS URL of the asset page where the license was verified
- `download_url`: direct HTTPS URL of the downloaded file or archive
- `creator_or_owner`: credited creator/author as shown on `source_page_url`
- `license_name`: approved license identifier from the list above
- `license_url`: official HTTPS URL of the license text
- `commercial_use`: `true`
- `modifications_made`: `"None"` or description of conversion/edits (e.g., `"Converted WAV to OGG Vorbis q6 via ffmpeg"`)
- `attribution_text`: formal credit line (`"\"Title\" by Creator (Website), License"`)
- `retrieved_utc`: ISO-8601 UTC timestamp (`"YYYY-MM-DDTHH:MM:SSZ"`)
- `sha256`: object mapping each path in `local_paths` to its 64-character lowercase SHA-256 hex digest (or a single 64-char hex string if `local_paths` has 1 file)

**Additional required fields for `voices`:**
- `dataset_name`: name of the training dataset/corpus (e.g., `"LJSpeech"`, `"LibriTTS-R"`, `"VCTK"`)
- `dataset_license`: commercial-safe license of the training dataset (e.g., `"Public Domain"`, `"CC-BY 4.0"`)

## Verification & Register Generation

Run from repository root:
```bash
python3 lotm_vertical_slice/tools/verify_third_party_licenses.py
python3 lotm_vertical_slice/tools/generate_legal_register.py
```
