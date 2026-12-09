# How to Install — Legends of the Taros: The Day Has Come

> **Standalone Installation Guide** for **Windows 10/11**, **macOS (Apple Silicon & Intel)**, **Top 10 Gaming Linux Distros**, **Mobile Exports (Android / iOS)**, and **Cross-Play Dedicated Hosting**.
>
> Looking for gameplay controls, quests, skill trees, and combat mechanics? See [HOW_TO_PLAY.md](HOW_TO_PLAY.md).
> Looking for slash commands and compass automation? See [WIKI_COMMANDS.md](lotm_vertical_slice/WIKI_COMMANDS.md).

---

## 1. Minimum & Recommended System Requirements

| Component | Minimum (Laptop Low-Power / 30 FPS) | Recommended (60+ FPS · Effect Mode) |
| :--- | :--- | :--- |
| **OS** | Windows 10 (64-bit), macOS 12+, or Linux (2022+ kernel) | Windows 11, macOS 14+, or any Top 10 Gaming Linux Distro |
| **CPU** | Intel i3-6100U / Ryzen 3 / Apple M1 | Intel i5-11400H / Ryzen 5 5600 / Apple M1 Pro+ |
| **RAM** | **4 GB** (`HardwareScaler` + 5×5 / 3×3 chunk ring buffer auto-tunes) | **8 GB+** (supports 7×7 or 9×9 Ultra chunk loading) |
| **GPU / Graphics** | Intel HD 520 / UHD 620 / Iris Plus (Vulkan / Metal) | Dedicated Vulkan 1.2+ or Apple Metal 3 GPU |
| **Storage** | 250 MB free (single ZSTD compressed save slots) | 1 GB SSD free (fast chunk streaming) |
| **Input** | Trackpad + Keyboard, Mouse + Keyboard, Touch, or Controller | Mouse + Keyboard or PS5 DualSense / Xbox / Switch Pro Gamepad |

---

## 2. Installing on macOS (Apple Silicon M1/M2/M3/M4 & Intel Macs)

*Legends of the Taros* builds as a signed/ad-hoc **Universal binary (`.app` / `.dmg`)** covering both `arm64` (Apple Silicon) and `x86_64` (Intel Iris Plus / Vega) with Metal backend support.

### Option A — Play a Pre-Built macOS Release (`.dmg` / `.zip`)
1. Download `Legends_of_the_Taros_macOS_Universal.dmg` from the repository Releases page.
2. Double-click the `.dmg` and drag **Legends of the Taros.app** into **Applications**.
3. If macOS Gatekeeper warns on an ad-hoc build:
   ```bash
   xattr -cr "/Applications/Legends of the Taros.app"
   ```
   Or right-click the app in Finder and click **Open -> Open**.
4. Built-in Voice Synthesis (`NSSpeechSynthesizer` / `AVSpeechSynthesizer`) works out of the box—no extra TTS packages required.

### Option B — Run from Source on macOS (Godot 4.3+)
```bash
# 1. Install Godot 4.3+ and Git via Homebrew
brew install git
brew install --cask godot

# 2. Clone the repository and open the vertical slice
git clone https://github.com/arthuronwubiko-cloud/taro-model.git
cd taro-model
godot --path lotm_vertical_slice
```
*To export a local macOS Universal binary:* `godot --headless --path lotm_vertical_slice --export-release "macOS (Universal Apple Silicon + Intel)" builds/macOS/Legends_of_the_Taros.dmg`

---

## 3. Installing on Windows (Windows 10 & Windows 11 64-bit)

### Option A — Play a Pre-Built Windows Release (`.zip`)
1. Download `Legends_of_the_Taros_Windows_x64.zip`.
2. Right-click the archive -> **Extract All...** into a folder such as `C:\Games\LegendsOfTheTaros\`.
3. Double-click **`Legends_of_the_Taros.exe`**.
4. If Windows SmartScreen appears on an unsigned build, click **More info -> Run anyway**.
5. **Drivers:** Keep DirectX/Vulkan drivers updated (Intel Arc/Iris, NVIDIA GeForce, or AMD Adrenalin). Built-in Windows SAPI voices handle all 16+ NPC TTS cutscenes automatically.

### Option B — Run from Source on Windows (PowerShell / Winget)
```powershell
# 1. Install Godot Engine 4.3+ and Git
winget install --id Git.Git -e
winget install --id GodotEngine.GodotEngine -e

# 2. Clone and launch the game
git clone https://github.com/arthuronwubiko-cloud/taro-model.git
cd taro-model
godot --path lotm_vertical_slice
```
*If on an Intel UHD laptop on battery:* Open Settings `[O]` inside the game and click **Apply Low Power Mode**, or run `/preset low_power` in the Command Console (`/`).

---

## 4. Installing on Linux — Top 10 Popular Gaming Distros

All Top 10 gaming Linux distributions run *Legends of the Taros* natively via **Vulkan** (or `--rendering-driver opengl3` for older integrated GPUs) with plug-and-play PS5/Xbox controller `udev` rules.

1. **Install Godot 4.3+ and OS Voice TTS (`speech-dispatcher`)** for your distro:

| # | Linux Distro | Install Command (Godot 4.3+ · Vulkan Drivers · OS Voice TTS) |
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

2. **Clone & Run Natively:**
   ```bash
   git clone https://github.com/arthuronwubiko-cloud/taro-model.git
   cd taro-model
   godot --path lotm_vertical_slice
   ```
3. **Or Run Exported Linux Binary (`.x86_64`):**
   ```bash
   chmod +x Legends_of_the_Taros.x86_64
   ./Legends_of_the_Taros.x86_64
   ```
   *(For older non-Vulkan integrated GPUs, append `--rendering-driver opengl3`.)*

---

## 5. Mobile & Controller Plug-and-Play Setup

### Controllers (Zero Extra Software Needed)
- **PS5 DualSense / PS4 DualShock / Xbox Series / Xbox One / Switch Pro:** Connect via USB-C or Bluetooth. `PlayerController` auto-detects any `InputEventJoypadButton` and `InputEventJoypadMotion` (`0.16` stick deadzone).
- On Linux desktops without Steam running, ensure your user belongs to the `input` group if Bluetooth pads don't register.

### Mobile Cross-Play Export (Android & iOS)
Export presets in `lotm_vertical_slice/export_presets.cfg` support:
- **Android (`arm64-v8a`, GL Compatibility):** `godot --headless --path lotm_vertical_slice --export-release "Android (Mobile Cross-Play)" builds/Android/Legends_of_the_Taros.apk`
- **iOS (`arm64`, GL Compatibility):** `godot --headless --path lotm_vertical_slice --export-release "iOS (Mobile Cross-Play)" builds/iOS/Legends_of_the_Taros.ipa`

When launched on Android/iOS (or via the `OnlineCrossplayAndMobileSystem`), touch virtual joysticks and quick-action buttons enable automatically. You can connect desktop and mobile sessions over WebSocket port **9050** via the World Map `[M]` menu.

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
- `taros_settings.cfg` — Persistent graphics, FOV, sensitivity, audio TTS, and camera perspective preferences

---

## 7. Running the Headless Verification Suite & Troubleshooting

### Run Godot 4.3+ Headless Verification Tests
```bash
godot --headless --path lotm_vertical_slice --script res://tests/run_tests.gd
```

### Troubleshooting Quick Reference

| Issue | Fix |
| :--- | :--- |
| **Low FPS or fan noise on laptop** | Press `[O]` -> click **Low Power Mode** (`30 FPS` cap, `260m` render, `3×3` chunks, `Low Spark`), or run `/preset low_power`. |
| **No NPC Voice Audio on Linux** | Install `speech-dispatcher` and `espeak-ng` from the table above, then restart Godot. On-screen subtitles still display even without TTS. |
| **Stuck inside a closed menu or cursor won't lock** | Press `Esc` to close the active overlay, then left-click once inside the 3D viewport to capture the mouse look cursor. |
| **Need the web version of this guide** | Open the companion static site (`/install`) or see [HOW_TO_PLAY.md](HOW_TO_PLAY.md) for full gameplay documentation. |
