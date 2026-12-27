---
name: roblox-headless-oss-2026
description: Verified 2025-2026 headless Linux & Luau open-source stack for Roblox Studio (Rojo / Open Cloud v2 / OCALE), exact rokit.toml and wally.toml pins, strict license rules (banning GPL-3.0 ui-labs in favor of MIT flipbook), runtime animation/ECS/buffer/spatial/persistence/VFX repositories, caveats, and supply-chain anti-malware screening rules. Load when configuring headless CI, Open Cloud OCALE soaks, zero-Animator pose solving, spatial BVH zones, or evaluating Roblox Luau OSS dependencies.
---
# Roblox Headless Linux & Luau Open-Source Stack (2025–2026)

> **Scope:** Applies strictly to `roblox/` (`Luau` / `Rojo` / Open Cloud v2). All production runtime modules under `roblox/src/` remain **zero-dependency out of the box** (`rojo serve` works without `wally install`), 100% `--!strict`, matte PBR (`RGB <= 217`, `0` `Enum.Material.Neon`), non-vocal spatial audio (`AudioPlayer -> Wire -> AudioEqualizer -> Wire -> AudioEmitter`), and **Humanoid-only hostiles** with linear **Pathway Ranks & Elixir Ledger (`Rank 9 -> 1`)**.

---

## 1. Strict License Rules & Supply-Chain Policy

### Mandatory License Decisions
- **BANNED — `PepeElToro41/ui-labs` (`GPL-3.0`):** Strong copyleft license incompatible with closed/commercial Roblox place distribution and clean-room asset pipelines. Do **NOT** install or vendor `ui-labs` in `wally.toml`, `rokit.toml`, or `roblox/`.
- **APPROVED REPLACEMENT — `flipbook-labs/flipbook@2.7.0` (`MIT`):** Use Flipbook as the Storybook-style UI component preview harness inside Studio / dev descriptors.
- **MIT ATTRIBUTION REQUIRED — `bookek/satset@0.6.0` (`MIT`):** Retain copyright notice and MIT license attribution whenever vendoring or adapting `satset` buffer/serialization patterns.
- **General Policy:** Prefer `MIT`, `Apache-2.0`, `MPL-2.0` (file-level only, unmodified), or `ISC`. Any `GPL-*` / `AGPL-*` / `LGPL-*` / `SSPL` / unlicensed repository is rejected unless explicitly isolated outside distributed artifacts and approved.

### Supply-Chain Anti-Malware Screening Rules
Before adding, bumping, or running any external Luau package, Studio plugin, or CLI binary:
1. **Pin Exact Versions + Trust Allow-List:** Never use unpinned floating tags (`@latest`, `@main`). Declare every CLI inside `rokit.toml` `[tools]` AND mirror its owner/repo inside `[trust] allow = [...]`.
2. **Reject Obfuscated or Dynamic-Require Payloads:** Audit downloaded modules for `loadstring`, `getfenv`/`setfenv`, hex/base64-encoded strings, `require(<numericAssetId>)` backdoors, or hidden `HttpService` calls to non-Roblox hosts.
3. **Zero `.ROBLOSECURITY` Cookies:** Authenticate Open Cloud, OCALE, asset uploads, and DataStore batch operations exclusively via scoped **Open Cloud v2 API keys** injected through CI secrets or bounded `.env` lookup (`RBXOC_API_KEY` / `ROBLOX_API_KEY` / `BEDROCK_API_KEY`). Never commit, print, or echo tokens.
4. **Verify Binary Source & Release Checksums:** Install CLIs strictly from official GitHub Releases via `rokit@1.2.0` or verify SHA-256 digests in CI; prefer pure-Python stdlib wrappers (`headless_check.py`, `headless_ocale_soak.py`) over opaque shell installers.
5. **No Runtime `PluginSecurity` / Dev Leakage:** Keep dev packages, soak runners (`roblox/dev_tools/`), and Storybook tools mounted exclusively inside `dev.project.json` (double-guarded by `RunService:IsStudio()` + `Workspace:GetAttribute("DevTestingMode") == true`).

---

## 2. Canonical `rokit.toml` & `wally.toml` Pins

### Headless Linux `roblox/rokit.toml` (`rokit@1.2.0`)
```toml
# Requires rokit@1.2.0+ (https://github.com/rojo-rbx/rokit)
[tools]
rojo = "rojo-rbx/rojo@7.8.1"
luau-lsp = "JohnnyMorganz/luau-lsp@1.71.0"
selene = "Kampfkarren/selene@0.33.0"
stylua = "JohnnyMorganz/StyLua@2.7.0"
lune = "lune-org/lune@0.11.2"
wally = "UpliftGames/wally@0.3.2"
wally-package-types = "JohnnyMorganz/wally-package-types@1.7.0"
asphalt = "jackTabsCode/asphalt@2.0.2"
rbxoc = "Gareji-AI/rbxoc@0.8.0"
jest-roblox-cli = "christopher-buss/jest-roblox-cli@0.3.0"
bedrock = "christopher-buss/bedrock@0.2.0"

[trust]
allow = [
  "rojo-rbx/rojo",
  "JohnnyMorganz/luau-lsp",
  "Kampfkarren/selene",
  "JohnnyMorganz/StyLua",
  "lune-org/lune",
  "UpliftGames/wally",
  "JohnnyMorganz/wally-package-types",
  "jackTabsCode/asphalt",
  "Gareji-AI/rbxoc",
  "christopher-buss/jest-roblox-cli",
  "christopher-buss/bedrock",
]
```

> **Note:** On `roblox/wally.toml`, runtime packages (`ShapecastHitbox@0.2.9`, `TopbarPlus@3.5.0`, `SmartBone2@0.5.2` / `0.6.0-rc`, `FastCast2@0.1.7` / `0.1.4`, `Shake@1.1.0`, `ProfileStore@1.0.3`) and optional dev packages (`Iris@2.5.0`, `Conch`, `Promise@4.0.0`, `JestLua@3.20.0`, `flipbook@2.7.0`) are optional; `roblox/src/` runs zero-dependency out of the box.

### Recommended `wally.toml` Reference Pins (Optional Opt-In)
```toml
[dependencies]
ShapecastHitbox = "teamswordphin/shapecasthitbox@0.2.9"
FastCast2 = "weenachuangkud/fastcast2@0.1.4"
SmartBone2 = "smartbone-org/smartbone-2@0.6.0-rc"
Janitor = "howmanysmall/janitor@1.18.3"
t = "osyrisrblx/t@3.1.1"
GreenTea = "corecii/greentea@0.4.11"
Jecs = "ukendio/jecs@1.0.15"
QuickZone = "ldgerrits/quickzone@1.6.0"
ObjectCache = "pyseph/objectcache@1.4.6"
Ripple = "littensy/ripple@0.10.2"
Vide = "centau/vide@0.4.1"
Charm = "littensy/charm@0.11.0-rc.4"
TweenPlus = "alexanderlindholt/tweenplus@2.15.0"

[server-dependencies]
ProfileStore = "madstudioroblox/profilestore@1.0.3"
Lapis = "nezuo/lapis@0.3.5"

[dev-dependencies]
Flipbook = "flipbook-labs/flipbook@2.7.0" # MIT — NEVER PepeElToro41/ui-labs (GPL-3.0)
Iris = "sirmallard/iris@2.5.0"
Jest = "roblox/jest-roblox@3.20.0"
DataStoreServiceMock = "nezuo/data-store-service-mock@0.3.8"
```
*(Verify exact Wally index slugs before running `wally install`; several repos are published via pesde or GitHub Releases rather than the legacy UpliftGames index.)*

---

## 3. Headless Open Cloud, Asset & Toolchain CLIs

| Tool / Repo | Pin | Role | Key Caveats & Limits |
| :--- | :---: | :--- | :--- |
| `rojo-rbx/rokit` | `1.2.0` | Toolchain manager with `[trust]` allow-list | Required to enforce pinned CLI provenance across local Linux/macOS/CI. |
| `rojo-rbx/rojo` | `7.8.1` | Multi-place sync, `sourcemap.json`, `.rbxl` builds | Builds `default`, `sea1`, `sea2`, `sea3`, `dev` project descriptors. |
| `JohnnyMorganz/luau-lsp` | `1.71.0` | Static typechecking (**Solver V2**) | Requires `globalTypes.d.luau` (sourced via `luau-lsp` releases or `m4bwav/roblox-agent`). |
| `Kampfkarren/selene` | `0.33.0` | Luau linter (`roblox` std) | Run alongside `luau-lsp`; suppress nothing globally. |
| `JohnnyMorganz/StyLua` | `2.7.0` | Deterministic formatter (`--check` in CI) | Match `.stylua.toml` line width/indent rules. |
| `lune-org/lune` | `0.11.2` | Standalone Rust Luau runtime for CI scripts | Great for running `headless_datastore_fault_sim.luau` and `.rbxm`/`.rbxl` transforms. |
| `JohnnyMorganz/wally-package-types` | `1.7.0` | Generates `--!strict` export types for Wally packages | Run post-`wally install` using `rojo sourcemap`. |
| `Gareji-AI/rbxoc` | `0.8.0` | Headless Open Cloud CLI (places, OCALE, DataStores) | **Single-JSON stdout**, strict exit codes (**`0`** ok / **`2`** skipped or policy refusal / **`64`** usage error), **`--dry-run`**, fail-closed **`entry_session_locked`** check before mutating live saves. |
| `Roblox/rocale-cli` | latest | Official Open Cloud Luau Execution (`OCALE`) runner | Hard platform limits: **`5m` (`300s`) timeout**, **`10` concurrent tasks/place**, **`4 MB` script**, **`100 MiB` input**, **`256 MiB` output**. |
| `jackTabsCode/asphalt` | `2.0.2` | Declarative asset uploader + typed Luau manifest generator | Configure `style = "nested"`, `bleed = true` (pixel bleed on transparent sprites); keeps `.gitkeep` dirs outside `src/`. |
| `two-percent-rbx/rbx-fbx` | latest | Headless FBX/glTF mesh & animation prep pipeline | Pair with `asphalt@2.0.2` for automated headless asset ingestion. |
| `christopher-buss/jest-roblox-cli` | `0.3.0` | Headless Open Cloud Jest test runner | Bridges local CI to OCALE with `Roblox/jest-roblox@3.20.0`. |
| `Roblox/jest-roblox` | `3.20.0` | Official Luau Jest assertion & runner suite | Runs inside OCALE or Lune/Studio test places. |
| `christopher-buss/bedrock` | `0.2.0` | Declarative multi-place topology, products, badges | `roblox/bedrock.config.luau` uses env-injected IDs & `BEDROCK_API_KEY` (zero cookies). |
| `Sleitnick/rbxcloud` | latest | General-purpose Open Cloud Rust CLI | Useful fallback for universe messaging, memory stores, and asset queries. |
| `Roblox/data-stores-batch-processor-cli` | latest | Official bulk DataStore scan/migration/delete CLI | Pair with `rbxoc` `entry_session_locked` guard; dry-run first on staging. |
| `m4bwav/roblox-agent` | latest | Agent-oriented Roblox tooling & `globalTypes.d.luau` | Verify definitions match `luau-lsp@1.71.0` Solver V2 compatibility. |
| `chteau/rbx-native` | latest | Native-binary Roblox build/tooling helper | Audit release provenance before CI adoption. |

### Open Cloud v2 OCALE Endpoint Contract (`headless_ocale_soak.py`)
```http
POST https://apis.roblox.com/cloud/v2/universes/{universe_id}/places/{place_id}/luau-execution-session-tasks
x-api-key: <RBXOC_API_KEY | ROBLOX_API_KEY>
```
- Guardrails: `timeout <= 300s`, `script_bytes <= 4_000_000`, `input <= 100 MiB`, `output <= 256 MiB`, max `10` concurrent tasks per place (`concurrency: { group: ocale-staging-${{ vars.STAGING_PLACE_ID }}, cancel-in-progress: false }`).
- Refuses live Sea 1/2/3 mutations unless explicit `--publish-live --yes` is supplied.

---

## 4. Runtime Animation, ECS, Buffer, Spatial, Persistence & VFX Catalog

### A. Zero-Animator Pose Solving & Rigging
- **`MintyWorks/PunchyRoll@0.3.0`** — Headless R15/custom animation playback & blending inspiration; avoids Studio `Animator` lock-in.
- **`ffrostfall/crunchyroll`** — Pure-Luau animation evaluator running identically in headless Luau VM and live Roblox (reference architecture for `roblox/src/shared/HeadlessPoseSolver.luau` with `0.0s` immediate hit-stop freezes and loop-safe marker windows).
- **`smartbone-org/SmartBone-2@0.6.0-rc`** — Secondary spring-bone physics for cloaks, sashes, tails, and Beast morph manes (clamp solver budgets under Thermal FPS Governor).
- **`LeoStormer/ragdoll-system@0.6.4`** — Ball-socket constraint ragdoll states for knocked-out Humanoid combatants (always restore `HipHeight` and clean up weak tables).
- **`MrChickenRocket/sdf-procedural-toolkit`** — Blender-free SDF sculpting / `MeshPart` generation for stylized prop silhouettes and Beast morph parts.

### B. ECS, Scheduling, Networking & Runtime Validation
- **`Ukendio/jecs@1.0.15`** — High-throughput archetype ECS for combat/AI/VFX entity simulation.
- **`PepeElToro41/replecs@0.3.1`** — Delta-compressed ECS replication layer for `jecs` (verify license & exact payload caps).
- **`demi-dog/duplecs@^2.0.0`** — Alternative `jecs` replication adapter (use one replication layer, never stack `replecs` + `duplecs`).
- **`YetAnotherClown/planck@0.2.0`** — Deterministic phase-based ECS system scheduler compatible with `jecs`.
- **`alicesaidhi/jabby`** — Live RBAC-gated ECS entity & phase profiler (Studio/dev only).
- **`bookek/satset@0.6.0` (`MIT` — retain attribution)** — Compact buffer packing & typed serialization helpers; note exact MIT copyright attribution when adapting.
- **`1Axen/blink@0.18.9`** — IDL-compiled binary buffer networking (strict schemas, zero table overhead).
- **`Elitriare/ByteNet-Max`** — High-throughput packet batching over `RemoteEvent` / `UnreliableRemoteEvent` (enforce `assertBinaryBuffer` exact-length, version-byte, and `NaN`/`±inf` checks).
- **`Corecii/GreenTea@0.4.11`** — Runtime typechecker with Luau `--!strict` static type inference parity.
- **`osyrisrblx/t@3.1.1`** — Lightweight runtime argument sanitizer for remote boundaries.
- **`qvyra/geode@0.8.0`** — Procedural/noise/spatial helper toolkit (verify `--!strict` & `@native` hot-path allocs).

### C. Persistence, Session Locking & Fault Simulation
- **`MadStudioRoblox/ProfileStore@1.0.3`** — Production session-locked DataStore wrapper (`ActiveSession` metadata, `EndSession` handoff, retry backoff).
- **`MadStudioRoblox/Replica`** — Selective state-delta replication companion to `ProfileStore` (avoid broadcasting full profiles on HP ticks).
- **`nezuo/lapis@0.3.5`** — Promise-based session-locked DataStore library alternative.
- **`nezuo/data-store-service-mock@0.3.8`** — In-memory `DataStoreService` mock for headless throttling, `UpdateAsync` failure, and session-lock tests.
- **`easy-games/mock-memory-store-service`** — In-memory `MemoryStoreService` mock for matchmaking, cross-server locks, and rolling TTL ledgers.

### D. Spatial Volumes, Pathfinding, Hitboxes & Projectiles
- **`LDGerrits/QuickZone@1.6.0`** — Fast spatial zone detection without `.Touched` / `GetPartsInPart` physics spam (reference pattern for `roblox/src/shared/QuickBvhZone.luau` `O(log Z)` AABB/cylinder/ring BVH).
- **`nsawill1405/Pathfinding-Plus@0.1.0`** — Enhanced Humanoid pathfinding with dynamic recovery & stuck detection.
- **`weenachuangkud/FastCast2@0.1.4`** — Swept ballistic projectile simulation (note `wally.toml` currently pins `0.1.7`; verify API delta before bumping).
- **`1Axen/Secure-Cast@1.1.4`** — Server-authoritative rewind-friendly projectile validation.
- **`TeamSwordphin/ShapecastHitbox@0.2.9`** — Swept `Blockcast`/`Spherecast` melee hitbox detection.
- **`RedTrioVirus/HitboxClass@1.2.0`** — Modular spatial/overlap hitbox wrapper with clean lifecycle teardown.

### E. VFX Pooling, Decals, UI Reactivity & Dev Tooling
- **`Pyseph/ObjectCache@1.4.6`** — High-throughput `Workspace:BulkMoveTo` part pool (parent transient debris to `Workspace.CurrentCamera` with `Archivable = false`, `CanCollide = false`, `CanTouch = false`, `CanQuery = false`, `CastShadow = false`).
- **`sebasvcx/ViewportStencil`** — Off-axis `ViewportFrame` camera projection on a `SurfaceGui` for zero-mutation craters/decals (reference pattern for `roblox/src/client/ViewportCraterStencil.luau`; enforce matte `Brightness = 1.0`, `LightInfluence = 0.30`, `RGB <= 217`, `0` `Neon`).
- **`azavier-a/Shatterbox`** — Client-side destructible fragment VFX (strictly visual debris; zero server geometry mutation).
- **`AlexanderLindholt/TweenPlus@2.15.0`** — Lightweight pooled tweening with zero per-call `TweenInfo` churn.
- **`littensy/ripple@0.10.2`** — Damped spring physics animator for UI/camera impulses.
- **`centau/vide@0.4.1`** — Fine-grained reactive UI library for strict Luau.
- **`littensy/charm@0.11.0-rc.4`** — Atomic signal state store pairing cleanly with `vide` and `ripple`.
- **`alicesaidhi/conch`** — RBAC-gated developer command console (never expose to normal players or `/` chat).
- **`SirMallard/Iris@2.5.0`** — Immediate-mode ImGui debug/telemetry inspector (RBAC + `dev.project.json` only).
- **`flipbook-labs/flipbook@2.7.0` (`MIT`)** — Approved Storybook UI sandbox (replaces banned `GPL-3.0` `PepeElToro41/ui-labs`).
- **`iDemandSky/Canopy@0.3.0`** — Structured logging / observability utility.
- **`howmanysmall/Janitor@1.18.3`** — Deterministic resource, connection, and instance teardown manager.

---

## 5. Repo-Specific Caveats (`taro-model/roblox`)

1. **Remote Linux Fallback:** `rokit`, `rojo`, `luau-lsp`, `selene`, `stylua`, and `lune` are not guaranteed to exist inside ephemeral remote containers; `roblox/scripts/headless_check.py` auto-resolves `~/.rokit/bin`, `/tmp/luau_bin`, and `PATH`, falling back cleanly to `luau-compile --binary` + JSON descriptor validation (`"mode": "fallback_luau_compile"`).
2. **Matte HDR / Bloom Envelope:** Keep `Light.Brightness <= 1.15`, `ParticleEmitter.LightEmission <= 0.25`, `SurfaceGui`/`BillboardGui.Brightness <= 1.0`, `LightInfluence >= 0.25`, `Highlight.FillTransparency >= 0.85`, `Color3.fromRGB <= 217`, `TextStrokeTransparency = 1`, `ApplyStrokeMode.Border`, and `0` `Enum.Material.Neon`.
3. **No Branching Progression Systems:** Keep progression strictly linear via `PathwayRankTabUI` (`Rank 9 -> 1`, per-Sea caps `7 / 4 / 1`), `statPoints` (`9 pts/lv`), Foundry Temper Scrolls (`weaponInscriptions`), Trial Citadels (`S -> C`), and per-move `[* AWAKENED] <-> [BASE]` toggles (`awakenedMoveToggles`).
