# Legends of the Taros: The Day Has Come — Download & Installation Guide
*(Windows 10/11 · macOS Intel & Apple Silicon · Top 10 Gaming Linux Distros)*

---

## System Requirements
- **Minimum (Low Power Mode / Low Spark):** Dual-core CPU, Integrated GPU (Intel Iris Plus / UHD / AMD Vega), 8 GB RAM, 500 MB free disk space (HDD-safe).
- **Recommended (Balanced / Effect Mode):** Quad-core CPU, Dedicated GPU (GTX 1060 / RX 580 / Apple M1+), 16 GB RAM, SSD.
- **Engine:** **Godot 4.3+** (Standard Edition, free & open-source).
- **Controllers:** PS5 DualSense, Xbox Series/One, or any standard USB/Bluetooth gamepad works automatically (plug-and-play).

---

## Option A — macOS (MacBook Pro / Air · Apple Silicon & Intel)

1. **Install Godot 4.3+ (Standard):**
   - Download the **macOS Universal** build from https://godotengine.org/download/macos/
   - Unzip and drag **Godot.app** into `/Applications`.
   - *(Or via Homebrew:)* `brew install --cask godot`
2. **Download the Game Repository:**
   ```bash
   git clone https://github.com/arthuronwubiko-cloud/taro-model.git
   cd taro-model/lotm_vertical_slice
   ```
   *(Or click **Code → Download ZIP** on GitHub and unzip it.)*
3. **Launch & Play:**
   - Open **Godot** → click **Import** → select `lotm_vertical_slice/project.godot` → **Import & Edit**.
   - Press **`Cmd + B`** (or **`F5`**) to Play!
4. **Export a Standalone `.app` (Optional):**
   - In Godot: **Project → Export → macOS (Runnable)** → click **Export Project**.
5. **Intel MacBook Tip (Iris Plus / 8–16 GB RAM):**
   - Press **`O`** in-game to open Settings and pick **`Balanced`** or **`Low Power Mode`** (or type `/preset low_spark`) for smooth frame rates.

---

## Option B — Windows 10 / Windows 11 (Laptop & Desktop)

1. **Install Godot 4.3+ (Standard):**
   - Download **Windows 64-bit** from https://godotengine.org/download/windows/
   - *(Or via Winget in PowerShell:)*
     ```powershell
     winget install GodotEngine.GodotEngine
     ```
2. **Download the Game:**
   ```powershell
   git clone https://github.com/arthuronwubiko-cloud/taro-model.git
   ```
   *(Or download the ZIP from GitHub and right-click → **Extract All**.)*
3. **Launch & Play:**
   - Open **Godot** → **Import** → browse to `taro-model\lotm_vertical_slice\project.godot`.
   - Press **`F5`** to Play!
4. **Export a Standalone `.exe` (Optional):**
   - In Godot: **Project → Export → Windows Desktop** → **Export Project** → save `LegendsOfTheTaros.exe`.
5. **Windows TTS Voices:**
   - Windows SAPI voices work automatically for voiced cutscenes, 18 NPCs, and Hogwarts Legacy-style ambient whispers. Toggle anytime in **`O` Settings**.

---

## Option C — Linux (Top 10 Gaming Distros)

All 10 distros below support **Vulkan** and **OpenGL Compatibility** rendering in Godot 4.3+ and plug-and-play PS5/Xbox controllers.

### Step 1 — Clone the Game (All Linux Distros)
```bash
git clone https://github.com/arthuronwubiko-cloud/taro-model.git
cd taro-model/lotm_vertical_slice
```

### Step 2 — Install Godot 4.3+ & Optional TTS (`speech-dispatcher`) on Your Distro

| # | Gaming Linux Distro | Install Command |
| :-: | :--- | :--- |
| 1 | **SteamOS / Bazzite** *(Fedora Atomic)* | `flatpak install flathub org.godotengine.Godot` |
| 2 | **Nobara Linux** *(Fedora-based)* | `sudo dnf install godot speech-dispatcher` *(or `flatpak install flathub org.godotengine.Godot`)* |
| 3 | **Pop!_OS** *(Ubuntu-based)* | `flatpak install flathub org.godotengine.Godot && sudo apt install speech-dispatcher espeak-ng` |
| 4 | **CachyOS** *(Arch-based)* | `sudo pacman -S godot speech-dispatcher espeak-ng` |
| 5 | **Garuda Linux** *(Arch-based)* | `sudo pacman -S godot speech-dispatcher espeak-ng` |
| 6 | **Arch Linux** | `sudo pacman -S godot speech-dispatcher espeak-ng` |
| 7 | **Fedora Workstation** | `sudo dnf install godot speech-dispatcher espeak-ng` |
| 8 | **Linux Mint** | `flatpak install flathub org.godotengine.Godot && sudo apt install speech-dispatcher espeak-ng` |
| 9 | **Ubuntu (24.04+)** | `flatpak install flathub org.godotengine.Godot && sudo apt install speech-dispatcher espeak-ng` |
| 10 | **openSUSE Tumbleweed** | `sudo zypper install godot speech-dispatcher espeak-ng` |

### Step 3 — Launch on Linux
- **Native package:** `godot --path /path/to/taro-model/lotm_vertical_slice`
- **Flatpak:** `flatpak run org.godotengine.Godot --path /path/to/taro-model/lotm_vertical_slice`
- **Steam Deck / Big Picture Tip:** Add the exported Linux binary (`.x86_64`) as a **Non-Steam Game** in Steam; Steam Input maps automatically to the game's plug-and-play controller layout!
