# Legends of the Taros: The Day Has Come — Download & Installation Guide
*(Windows .exe · macOS Universal .dmg · Linux x86_64 Top 10 Gaming Distros)*

> **No Godot installation required:** Each pre-built desktop package bundles the compiled runtime and packed game assets directly inside the executable.

---

## Direct Standalone Downloads

- **Windows 10/11 (x64):** [`LegendsOfTheTaros-Windows-x64.exe`](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download/LegendsOfTheTaros-Windows-x64.exe) (or [`LegendsOfTheTaros-Windows-x64.zip`](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download/LegendsOfTheTaros-Windows-x64.zip))
- **macOS Universal (Apple Silicon M1–M4 & Intel):** [`LegendsOfTheTaros-macOS-Universal.dmg`](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download/LegendsOfTheTaros-macOS-Universal.dmg) · [`.zip` (recommended)](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download/LegendsOfTheTaros-macOS-Universal.zip)
- **Linux x86_64:** [`LegendsOfTheTaros-Linux-x86_64.tar.gz`](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download/LegendsOfTheTaros-Linux-x86_64.tar.gz)

## System Requirements
- **Minimum (Low Power Mode / Low Spark):** Dual-core CPU, Integrated GPU (Intel Iris Plus / UHD / AMD Vega), 4–8 GB RAM, 250 MB free disk space (HDD-safe).
- **Recommended (Balanced / Effect Mode):** Quad-core CPU, Dedicated GPU (GTX 1060 / RX 580 / Apple M1+), 8–16 GB RAM, SSD.
- **Controllers:** PS5 DualSense, Xbox Series/One, Switch Pro, or adaptive gamepads work plug-and-play—press **`[O]`** in-game to customize 17 remappable bindings, 4 layout presets, deadzones, response curves, X/Y/ADS sensitivity, aim assist, and vibration intensity.

---

## Option A — macOS (Apple Silicon M1–M4 & Intel)

1. Download [`LegendsOfTheTaros-macOS-Universal.zip`](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download/LegendsOfTheTaros-macOS-Universal.zip) (recommended — or [`LegendsOfTheTaros-macOS-Universal.dmg`](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download/LegendsOfTheTaros-macOS-Universal.dmg)).
2. Double-click the `.zip` (or open the `.dmg`) and drag **Legends of the Taros.app** into `/Applications`.
3. Because this indie release is Apple ad-hoc signed with `--deep` and game-runtime entitlements on native macOS CI (rather than paid-developer notarized), on first launch **right-click -> Open -> Open**, or run `xattr -cr "/Applications/Legends of the Taros.app"` (and if upgrading or an extractor stripped the seal, `codesign --force --deep --sign - "/Applications/Legends of the Taros.app"`).
4. **Optional contributor build from source:** `brew install --cask godot && git clone https://github.com/arthuronwubiko-cloud/taro-model.git && cd taro-model/lotm_vertical_slice && godot` (export preset: `"macOS"`).
5. **Intel MacBook Tip (Iris Plus / 8–16 GB RAM):** Press **`O`** in-game and pick **`Balanced`** or **`Low Power Mode`** (or type `/preset low_spark`).

---

## Option B — Windows 10 / Windows 11 (Laptop & Desktop)

1. Download [`LegendsOfTheTaros-Windows-x64.exe`](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download/LegendsOfTheTaros-Windows-x64.exe) (or extract `LegendsOfTheTaros-Windows-x64.zip`).
2. Double-click **`LegendsOfTheTaros.exe`**—no external Godot install needed. If SmartScreen prompts, click **More info -> Run anyway**.
3. **Windows TTS Voices:** Windows SAPI voices work automatically for voiced cutscenes and NPCs. Toggle anytime in **`O` Settings**.
4. **Optional contributor build from source:** `winget install GodotEngine.GodotEngine` and run `godot --headless --path lotm_vertical_slice --export-release "Windows Desktop" ../LegendsOfTheTaros-Windows-x64.exe`.

---

## Option C — Linux (Top 10 Gaming Distros)

Extract [`LegendsOfTheTaros-Linux-x86_64.tar.gz`](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest/download/LegendsOfTheTaros-Linux-x86_64.tar.gz) and run:
```bash
tar -xzf LegendsOfTheTaros-Linux-x86_64.tar.gz
chmod +x LegendsOfTheTaros.x86_64
./LegendsOfTheTaros.x86_64
```
All 10 distros below support **Vulkan** and **OpenGL Compatibility** (`--rendering-driver opengl3`) plus optional `speech-dispatcher` voice synthesis and source Godot builds (export preset `"Linux"`):

| # | Gaming Linux Distro | System Packages (Optional TTS & Source Godot) |
| :-: | :--- | :--- |
| 1 | **SteamOS / Bazzite** *(Fedora Atomic)* | `flatpak install flathub org.godotengine.Godot` |
| 2 | **Nobara Linux** *(Fedora-based)* | `sudo dnf install godot speech-dispatcher espeak-ng` |
| 3 | **Pop!_OS** *(Ubuntu-based)* | `flatpak install flathub org.godotengine.Godot && sudo apt install speech-dispatcher espeak-ng` |
| 4 | **CachyOS** *(Arch-based)* | `sudo pacman -S godot speech-dispatcher espeak-ng` |
| 5 | **Garuda Linux** *(Arch-based)* | `sudo pacman -S godot speech-dispatcher espeak-ng` |
| 6 | **Arch Linux** | `sudo pacman -S godot speech-dispatcher espeak-ng` |
| 7 | **Fedora Workstation** | `sudo dnf install godot speech-dispatcher espeak-ng` |
| 8 | **Linux Mint** | `flatpak install flathub org.godotengine.Godot && sudo apt install speech-dispatcher espeak-ng` |
| 9 | **Ubuntu (24.04+)** | `flatpak install flathub org.godotengine.Godot && sudo apt install speech-dispatcher espeak-ng` |
| 10 | **openSUSE Tumbleweed** | `sudo zypper install godot speech-dispatcher espeak-ng` |

- **Steam Deck / Big Picture Tip:** Add `LegendsOfTheTaros.x86_64` as a **Non-Steam Game** in Steam; Steam Input maps automatically to the game's plug-and-play controller layout!

