# Legends of the Taros: The Day Has Come — Download & Installation Guide
*(Current Release: **`v1.7.1`** · Windows `.exe` · macOS Universal `.dmg`/`.zip` · Linux `x86_64` Top 10 Gaming Distros)*

> **No Godot installation required:** Each pre-built desktop package bundles the compiled Godot 4.3 runtime and packed game assets directly inside the executable. Every release uses versioned filenames (`LegendsOfTheTaros-v<version>-*`) under a versioned GitHub Release tag (`v1.7.1`, `v1.7.2`, etc.).

---

## Direct Standalone Downloads (`v1.7.1`)

Download directly from the live auto-synced portal or GitHub Releases (`Latest`):
- **Live Download Portal:** [`https://taro-model.vercel.app/install`](https://taro-model.vercel.app/install)
- **GitHub Releases (`Latest`):** [Legends of the Taros `v1.7.1` (`Latest`)](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest)

| Platform | File (`v1.7.1`) | Approx. Size |
| :--- | :--- | :---: |
| **Windows 10/11 (x64)** | `LegendsOfTheTaros-v1.7.1-Windows-x64.exe` (or `LegendsOfTheTaros-v1.7.1-Windows-x64.zip`) | ~673 MB / ~603 MB |
| **macOS Universal (Apple Silicon M1–M4 & Intel)** | `LegendsOfTheTaros-v1.7.1-macOS-Universal.zip` (recommended) or `LegendsOfTheTaros-v1.7.1-macOS-Universal.dmg` | ~625 MB / ~636 MB |
| **Linux `x86_64`** | `LegendsOfTheTaros-v1.7.1-Linux-x86_64.tar.gz` | ~597 MB |

*(Checksum manifest: `release-manifest.json` attached to every release.)*

## System Requirements
- **Normal Baseline (8 GB · 60 FPS Balanced):** Dual-core CPU, Integrated GPU (Intel Iris Plus / UHD / AMD Vega / Apple M1), **8 GB RAM** (`Balanced` 60 FPS default, `5×5` chunks `/chunks 2`, macOS Retina HiDPI scaling), **1 GB free disk space** (covers ~600–675 MB standalone binary + ZSTD saves; optional `Low Power Mode` for 4 GB battery laptops).
- **Recommended / High-Res (`12–16 GB+` · High-Res Effects):** Quad-core CPU, Dedicated GPU (GTX 1060 / RX 580 / Apple M1 Pro+), **12–16 GB+ RAM** (`High-Res Effects` pooled shockwaves/HDR bloom/lights & `7×7`–`11×11` Ultra chunks), **2 GB SSD free**.
- **Controllers:** PS5 DualSense, Xbox Series/One, Switch Pro, or adaptive gamepads work plug-and-play—press **`[Esc]` / `[O]`** in-game to customize 17 remappable bindings, 4 layout presets, deadzones, response curves, X/Y/ADS sensitivity, aim assist, and vibration intensity.

---

## Option A — macOS (Apple Silicon M1–M4 & Intel)

1. Download `LegendsOfTheTaros-v1.7.1-macOS-Universal.zip` (recommended) or `LegendsOfTheTaros-v1.7.1-macOS-Universal.dmg` from [`https://taro-model.vercel.app/install`](https://taro-model.vercel.app/install) or [GitHub Releases (`Latest`)](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest).
2. Double-click the `.zip` (or open the `.dmg`) and drag **Legends of the Taros.app** into `/Applications`.
3. On first launch (ad-hoc signed indie release):
   - **macOS 15 Sequoia+:** Double-click once -> **Done** -> **System Settings -> Privacy & Security -> Open Anyway**.
   - **macOS 14 Sonoma & earlier:** **Right-click -> Open -> Open**.
   - **Terminal (all macOS):** `xattr -cr "/Applications/Legends of the Taros.app"`.
4. **Optional contributor build from source:** `brew install --cask godot && git clone https://github.com/arthuronwubiko-cloud/taro-model.git && cd taro-model/lotm_vertical_slice && godot` (export preset: `"macOS"`).
5. **Performance Tuning:** **8 GB** devices default to **`Balanced` (60 FPS, `5×5` chunks)** with macOS Retina HiDPI scaling. On `12–16 GB+` rigs run `/preset high_res` or `/fx high_res` for pooled shockwave rings and dynamic lights; on battery laptops pick **`Low Power Mode`** (`/preset low_power`).

---

## Option B — Windows 10 / Windows 11 (Laptop & Desktop)

1. Download `LegendsOfTheTaros-v1.7.1-Windows-x64.exe` (or extract `LegendsOfTheTaros-v1.7.1-Windows-x64.zip`) from [`https://taro-model.vercel.app/install`](https://taro-model.vercel.app/install) or [GitHub Releases (`Latest`)](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest).
2. Double-click the `.exe`—no external Godot install needed. If SmartScreen prompts, click **More info -> Run anyway**.
3. **Windows TTS Voices:** Windows SAPI voices work automatically for voiced cutscenes and NPCs. Toggle anytime in **`O` Settings**.
4. **Optional contributor build from source:** `winget install GodotEngine.GodotEngine` and run `godot --headless --path lotm_vertical_slice --export-release "Windows Desktop" ../LegendsOfTheTaros-Windows-x64.exe`.

---

## Option C — Linux (Top 10 Gaming Distros)

Download `LegendsOfTheTaros-v1.7.1-Linux-x86_64.tar.gz` from [`https://taro-model.vercel.app/install`](https://taro-model.vercel.app/install) or [GitHub Releases (`Latest`)](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest), extract, and run:
```bash
tar -xzf LegendsOfTheTaros-v1.7.1-Linux-x86_64.tar.gz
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
