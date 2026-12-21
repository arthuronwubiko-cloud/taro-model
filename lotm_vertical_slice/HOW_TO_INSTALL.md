# How to Install — Legends of the Taros: The Day Has Come

> **Standalone Installation Guide** for **Windows 10/11 (`.exe` / `.zip`)**, **macOS Apple Silicon & Intel Universal (`.dmg`)**, **Top 10 Gaming Linux Distros (`.tar.gz`)**, **Controllers**, and **Mobile Cross-Play**.
>
> **No Godot installation required:** Each standalone download bundles the compiled runtime and packed game data directly inside the application executable—download, extract/open, and play.
>
> Looking for gameplay controls, the 100-HP baseline, quests, and combat mechanics? See [HOW_TO_PLAY.md](HOW_TO_PLAY.md).
> Looking for slash commands and compass automation? See [WIKI_COMMANDS.md](lotm_vertical_slice/WIKI_COMMANDS.md).

---

## Direct Standalone Downloads (Zero Dependencies)

Current release: **`v1.7.1`** (`2026-12-21`). Each standalone release is published under a versioned tag (`v1.7.1`, `v1.7.2`, etc.) with versioned filenames (`LegendsOfTheTaros-v<version>-*`) on the [Latest GitHub Release](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest) page and the live auto-synced portal [`https://taro-model.vercel.app/install`](https://taro-model.vercel.app/install).

| Platform | Package | Filename (`v1.7.1`) | Notes |
| :--- | :--- | :--- | :--- |
| **Windows 10/11 (64-bit)** | Self-contained `.exe` (or `.zip`) | `LegendsOfTheTaros-v1.7.1-Windows-x64.exe` (~673 MB) · `LegendsOfTheTaros-v1.7.1-Windows-x64.zip` (~603 MB) | Single executable with embedded runtime; no installer or Godot needed. |
| **macOS 10.13+ (Apple Silicon & Intel)** | Universal 2 `.zip` / `.dmg` | `LegendsOfTheTaros-v1.7.1-macOS-Universal.zip` (~625 MB) · `LegendsOfTheTaros-v1.7.1-macOS-Universal.dmg` (~636 MB) | Native `arm64` (M1–M4) + `x86_64` (Intel) bundle. Use the `.zip` if the `.dmg` will not open. |
| **Linux (`x86_64`)** | Standalone binary archive | `LegendsOfTheTaros-v1.7.1-Linux-x86_64.tar.gz` (~597 MB) | Works across SteamOS, Bazzite, Nobara, Ubuntu, Fedora, Pop!_OS & Arch. |

> **Always download the newest versioned build** directly from [`https://taro-model.vercel.app/install`](https://taro-model.vercel.app/install) or [GitHub Releases (`Latest`)](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest).

---

## Automated Release Packager & CI Tooling (Contributors)

Release versioning is driven from `lotm_vertical_slice/project.godot` (`config/version`) and mirrored in `lotm_vertical_slice/export_presets.cfg` (`[preset.1.options]`):

```bash
npm run version:bump -- --patch   # or explicit X.Y.Z / --minor
npm run verify:release            # checks version parity, macOS HiDPI/Universal & GLBs
npm run test:packager             # validates versioned artifacts + --platform manifest filtering
npm run package:release -- --build-dir build --dist-dir dist
npm run site:sync-release -- --version 1.7.1 --tag v1.7.1 --date 2026-12-21 --commit <sha7>
```

It produces:

- Versioned Windows x64 `.exe` and `.zip` (`LegendsOfTheTaros-v<version>-Windows-x64.*`)
- Versioned macOS Universal 2 `.zip`, `.tar`, and `.dmg` (`arm64` + `x86_64`)
- Versioned Linux x86_64 `.tar.gz` with executable permissions
- `release-manifest.json` with `version`, `tag`, byte sizes, and 8 MB chunked SHA-256 checksums
- A compatibility manifest for the ten supported gaming Linux distributions

In CI (`.github/workflows/release.yml`), Windows and Linux binaries are staged via the pure-Node 22 streaming uploader (`scripts/upload-release-staging.mjs`), signed macOS Universal artifacts are built on native `macos-latest` and checked with `--platform macos`, `publish` verifies every artifact SHA-256 before publishing the tagged release as `Latest` and auto-syncing `site/scripts/release-meta.js`, `site/index.html`, and `site/install.html` back to `main` (triggering Vercel production with `Cache-Control: public, max-age=0, must-revalidate`).

---

## 1. Normal Baseline & High-Res System Requirements

| Component | Normal Baseline (8 GB · 60 FPS Balanced) | High-Res & Ultra (12–16 GB+ · High-Res Effects) |
| :--- | :--- | :--- |
| **OS** | Windows 10 (64-bit), macOS 10.13+, or Linux (2022+ kernel) | Windows 11, macOS 14/15+, or any Top 10 Gaming Linux Distro |
| **CPU** | Intel i3-6100U / Ryzen 3 / Apple M1 | Intel i5-11400H / Ryzen 5 5600 / Apple M1 Pro+ |
| **RAM** | **8 GB** (`Balanced` 60 FPS default, `5×5` chunk ring `/chunks 2`, macOS Retina HiDPI auto-scaling; `Low Power Mode` optional for 4 GB battery laptops) | **12–16 GB+** (`High-Res Effects` pooled shockwaves/HDR bloom/lights & `7×7`–`11×11` Ultra chunks) |
| **GPU / Graphics** | Intel HD 520 / UHD 620 / Iris Plus / Apple Silicon (OpenGL Compatibility / Metal) | Dedicated Vulkan 1.2+ or Apple Metal 3 GPU |
| **Storage** | **1 GB free** (covers ~600–675 MB standalone binary + ZSTD saves) | **2 GB SSD free** (fast chunk streaming & extra saves) |
| **Input** | Trackpad + Keyboard, Mouse + Keyboard, Touch, or Controller | Mouse + Keyboard or PS5 DualSense / Xbox / Switch Pro Gamepad |

---

## 2. Installing on macOS (Apple Silicon M1/M2/M3/M4 & Intel Macs)

*Legends of the Taros* builds as a self-contained **Universal 2 `.zip` / `.dmg`** covering both `arm64` (Apple Silicon) and `x86_64` (Intel) with `NSHighResolutionCapable` Retina HiDPI scaling (`HardwareScaler` keeps crisp 2× UI while tuning 3D render scale for smooth 60 FPS on `3360×2100` displays) and no external Godot installation required.

### Option A — Play the Standalone macOS Release (`.zip`, recommended — or `.dmg`)
1. Download `LegendsOfTheTaros-v1.7.1-macOS-Universal.zip` (recommended) or `LegendsOfTheTaros-v1.7.1-macOS-Universal.dmg` from [`https://taro-model.vercel.app/install`](https://taro-model.vercel.app/install) or [GitHub Releases (`Latest`)](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest).
2. Double-click the `.zip` (Safari/Finder unzip it automatically) and drag **Legends of the Taros.app** into **Applications**. If you use the `.dmg`, open it and drag the app across instead.
3. Because this indie release is Apple ad-hoc signed with `--deep` and game-runtime entitlements on native macOS CI (rather than paid-developer notarized):
   - **macOS 15 Sequoia+ (GUI):** Double-click **Legends of the Taros.app** once, click **Done**, then open **System Settings -> Privacy & Security**, scroll to **Security**, and click **Open Anyway** *(Apple removed Finder right-click -> Open in Sequoia)*.
   - **macOS 14 Sonoma & earlier (GUI):** Right-click (Control-click) **Legends of the Taros.app -> Open -> Open**.
   - **All macOS versions (Terminal):** Clear quarantine directly:
   ```bash
   xattr -cr "/Applications/Legends of the Taros.app"
   # Optional fallback if upgrading from an older archive or an extractor stripped the seal:
   codesign --force --deep --sign - "/Applications/Legends of the Taros.app"
   ```
4. Built-in Voice Synthesis (`NSSpeechSynthesizer` / `AVSpeechSynthesizer`) works out of the box—no extra TTS packages required.

### Option B — Optional: Run or Export from Source on macOS (Contributors)
```bash
brew install git
brew install --cask godot
git clone https://github.com/arthuronwubiko-cloud/taro-model.git
cd taro-model
godot --path lotm_vertical_slice
```
*Export a Universal binary locally:* `godot --headless --path lotm_vertical_slice --export-release "macOS" ../LegendsOfTheTaros-macOS-Universal.zip`

---

## 3. Installing on Windows (Windows 10 & Windows 11 64-bit)

### Option A — Play the Standalone Windows Release (`.exe` or `.zip`)
1. Download `LegendsOfTheTaros-v1.7.1-Windows-x64.exe` directly—or download `LegendsOfTheTaros-v1.7.1-Windows-x64.zip` and extract it to a folder such as `C:\Games\LegendsOfTheTaros\`—from [`https://taro-model.vercel.app/install`](https://taro-model.vercel.app/install) or [GitHub Releases (`Latest`)](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest).
2. Double-click the `.exe`—the engine runtime and packed game assets are already embedded inside the `.exe`, so no Godot installation is needed.
3. If Windows SmartScreen appears on an unsigned indie executable, click **More info -> Run anyway**.
4. **Drivers:** Keep DirectX/Vulkan drivers updated (Intel Arc/Iris, NVIDIA GeForce, or AMD Adrenalin). Built-in Windows SAPI voices handle all 16+ NPC TTS cutscenes automatically.

### Option B — Optional: Run or Export from Source on Windows (PowerShell / Winget)
```powershell
winget install --id Git.Git -e
winget install --id GodotEngine.GodotEngine -e
git clone https://github.com/arthuronwubiko-cloud/taro-model.git
cd taro-model
godot --path lotm_vertical_slice
```
*Export a single `.exe` locally:* `godot --headless --path lotm_vertical_slice --export-release "Windows Desktop" ../LegendsOfTheTaros-Windows-x64.exe`
*If on an Intel UHD laptop on battery:* Open Settings `[O]` inside the game and click **Apply Low Power Mode**, or run `/preset low_power` in the Command Console (`/`).

---

## 4. Installing on Linux — Top 10 Popular Gaming Distros

All Top 10 gaming Linux distributions run *Legends of the Taros* natively via **Vulkan** (or `--rendering-driver opengl3` for older integrated GPUs) with plug-and-play PS5/Xbox/Switch controller `udev` rules.

### Option A — Standalone Linux Binary (No Godot Required)
Download `LegendsOfTheTaros-v1.7.1-Linux-x86_64.tar.gz` from [`https://taro-model.vercel.app/install`](https://taro-model.vercel.app/install) or [GitHub Releases (`Latest`)](https://github.com/arthuronwubiko-cloud/taro-model/releases/latest), then extract and run:
```bash
tar -xzf LegendsOfTheTaros-v1.7.1-Linux-x86_64.tar.gz
chmod +x LegendsOfTheTaros.x86_64
./LegendsOfTheTaros.x86_64
```
*(Append `--rendering-driver opengl3` for legacy non-Vulkan GPUs, or add `LegendsOfTheTaros.x86_64` as a Non-Steam Game on Steam Deck / SteamOS.)*

### Option B — Top 10 Gaming Distro Packages (Optional OS Voice TTS & Source Builds)

| # | Linux Distro | System Packages (Vulkan · OS Voice TTS · Optional Source Godot 4.3+) |
| :--- | :--- | :--- |
| **1** | **SteamOS / HoloISO / Bazzite** | `flatpak install flathub org.godotengine.Godot && flatpak run org.godotengine.Godot` *(immutable base includes Vulkan & Steam Input controller support)* |
| **2** | **Nobara Linux** | `sudo dnf install godot vulkan-loader speech-dispatcher espeak-ng` |
| **3** | **Pop!_OS (System76)** | `sudo apt update && sudo apt install git vulkan-tools speech-dispatcher espeak-ng && flatpak install flathub org.godotengine.Godot` |
| **4** | **CachyOS** | `sudo pacman -Syu godot vulkan-icd-loader speech-dispatcher espeak-ng` |
| **5** | **Garuda Linux** | `sudo pacman -Syu godot vulkan-icd-loader game-devices-udev speech-dispatcher` |
| **6** | **Arch Linux** | `sudo pacman -Syu godot git vulkan-icd-loader speech-dispatcher espeak-ng` |
| **7** | **Fedora Workstation / KDE** | `sudo dnf install godot git mesa-vulkan-drivers speech-dispatcher espeak-ng` |
| **8** | **Linux Mint (21 / 22+)** | `sudo apt update && sudo apt install git mesa-vulkan-drivers speech-dispatcher espeak-ng && flatpak install flathub org.godotengine.Godot` |
| **9** | **Ubuntu (24.04 LTS+)** | `sudo apt update && sudo apt install git mesa-vulkan-drivers speech-dispatcher espeak-ng && snap install godot-4` *(or Flatpak `org.godotengine.Godot`)* |
| **10** | **openSUSE Tumbleweed** | `sudo zypper install godot git libvulkan1 speech-dispatcher espeak-ng` |

---

## 5. Mobile & Industry-Standard Controller Setup

### Controllers (Settings `[O]` -> Controller Tab)
- **PS5 DualSense / PS4 DualShock / Xbox Series / Xbox One / Switch Pro / Adaptive Controllers:** Connect via USB-C or Bluetooth—plug-and-play detection automatically identifies Xbox, PlayStation, or Nintendo button glyphs.
- Open Settings **`[O]`** to configure the full industry-standard controller menu:
  - **4 Layout Presets** (*Default*, *Tactical*, *Bumper Jumper*, *Souls-like*) plus per-action press-to-bind remapping across **17 gameplay actions** (with automatic conflict swapping; `Options/Start` and `Share/Back` stay reserved for menus).
  - **Independent Horizontal (`X`), Vertical (`Y`), and ADS Sensitivity** (`0.25×` to `4.0×` / `1.5×`), plus independent **Invert Look X** and **Invert Look Y** and **Southpaw** stick swap.
  - **Scaled Radial Deadzones** (`0.10` Left Move, `0.08` Right Look, `0.95` Outer full-tilt) with **Linear**, **Dynamic**, and **Exponential** response curves and adjustable **Trigger Threshold** (`0.30` default).
  - **Flip Bumpers & Triggers**, independent **Toggle / Hold** switches for Sprint, Crouch, and Aim (ADS), **Aim Assist** (*Off / Low / Standard / Strong*), **Vibration Intensity** (`0–100%` with **Test Vibration**), and **Reset Controller to Defaults**.
- On Linux desktops without Steam running, ensure your user belongs to the `input` group if Bluetooth pads don't register.

### Mobile Cross-Play Export (Android & iOS)
Export presets in `lotm_vertical_slice/export_presets.cfg` support:
- **Android (`arm64-v8a` + `armeabi-v7a`):** `godot --headless --path lotm_vertical_slice --export-release "Android Mobile Online (arm64 + armv7)" ../LegendsOfTheTaros_Mobile.apk`
- **iOS (`arm64`):** `godot --headless --path lotm_vertical_slice --export-release "iOS Mobile Online (arm64)" ../LegendsOfTheTaros_iOS.ipa`

When launched on Android/iOS, touch virtual joysticks and quick-action buttons enable automatically and connect to desktop hosts over WebSocket port **9050** via the World Map `[M]` menu.

---

## 6. Save Data, Settings & Config Locations (`user://`)

All progress saves into compact **ZSTD-compressed** archives, and settings save in plain INI format:

| Operating System | Save & Config Directory (`user://`) |
| :--- | :--- |
| **Windows** | `%APPDATA%\Godot\app_userdata\Legends of the Taros - The Day Has Come\` |
| **macOS** | `~/Library/Application Support/Godot/app_userdata/Legends of the Taros - The Day Has Come/` |
| **Linux** | `~/.local/share/godot/app_userdata/Legends of the Taros - The Day Has Come/` |

Files inside that directory:
- `legends_of_taros_save.zstd` — Manual save slot (`/save` or `[M]` -> **Save Game**)
- `taros_autosave.zstd` — Rolling autosave slot (triggers automatically on quest completion, 20s cooldown)
- `taros_settings.cfg` — Persistent controls, controller remapping/tuning (`[controller]`), video, FOV, sensitivity, audio TTS, and camera perspective preferences

---

## 7. Running the Headless Verification Suite & Troubleshooting

### Run Godot 4.3+ Headless Verification Tests (Contributors)
```bash
godot --headless --path lotm_vertical_slice --import
godot --headless --path lotm_vertical_slice --script res://tests/run_tests.gd
```

### Troubleshooting Quick Reference

| Issue | Fix |
| :--- | :--- |
| **Low FPS or fan noise on laptop** | **8 GB** systems default to **`Balanced` (`60 FPS`, `5×5` chunks)** with macOS Retina HiDPI scaling. On battery laptops, press `[O]` -> **Low Power Mode** (`30 FPS`, `260m`, `3×3` chunks, `Low Spark`), or run `/preset low_power`; on `12–16 GB+` rigs run `/preset high_res` or `/fx high_res`. |
| **macOS "can't be opened" / SmartScreen prompt** | **macOS 15 Sequoia+:** double-click once -> **Done** -> **System Settings -> Privacy & Security -> Open Anyway** (or run `xattr -cr "/Applications/Legends of the Taros.app"`). **macOS 14 & earlier:** **right-click -> Open**. On Windows SmartScreen, click **More info -> Run anyway**. |
| **Camera drift on an older gamepad** | Open Settings `[O]` -> increase **Right Stick Deadzone** in `0.01` steps (up from `0.08`) until drift stops. |
| **No NPC Voice Audio on Linux** | Install `speech-dispatcher` and `espeak-ng` from the table above and restart the game. On-screen subtitles remain active even when TTS is muted. |
| **Stuck inside a closed menu or cursor won't lock** | Press `Esc` to close the active overlay, then left-click once inside the 3D viewport to capture the mouse look cursor. |
| **Custom Voice Drop-In & Interaction-Only Voices** | NPC voices play only when you interact directly. Drop custom voice clips into your user voice folder alongside the bundled real-life human voice packs and OS TTS fallback. |
| **Accessibility, UI/UX & Gated Tutorial** | Standalone builds ship with Colorblind Accessibility modes, Radial Wheel, Dynamic Crosshair, Top Compass, and a Valorant/Apex-inspired gated tutorial arena for new saves. |


