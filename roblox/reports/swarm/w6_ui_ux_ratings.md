# Wave 6 UI/UX Tab-by-Tab Audit & Ratings Report (First Sea)

**Auditor:** `@ui-ux-tab-rater` (Swarm `first-sea-sandbox-ui-audit`)  
**Audit Harness:** `roblox/tests/sandbox/w6_ui_ux_audit.luau` (compiled with `/tmp/luau_bin/luau-compile` & executed cleanly with `/tmp/luau_bin/luau`)  
**Scope:** All 10 client UI/UX scripts in `roblox/src/client/` (`HudAndMenus.luau`, `TarosStyleSheet.luau`, `NavalTurretHUD.luau`, `QuestAndApothecaryUI.luau`, `SocialAndCodexUI.luau`, `ItemTooltipComponent.luau`, `ChatAndOverheadTitleController.luau`, `GrappleController.luau`, `PbrMaterialInit.client.luau`, `Main.client.luau`).

---

## Executive Summary

| Metric | Result |
| :--- | :--- |
| **Overall Average Score** | **7.21 / 10.0** |
| **Tabs / Surfaces Audited** | **19** |
| **MANDATORY REPAIR (`< 8.0/10`)** | **16** (`T01`–`T09`, `T11`–`T12`, `T14`, `T16`–`T19`) |
| **POLISH UPGRADE (`8.0–9.9/10`)** | **3** (`T10` Codes `8.2`, `T13` Quest Dialog `8.1`, `T15` Boat Dealer `8.4`) |
| **800x360 SafeArea Collisions / Clips** | **20** detected across Raw `800x360`, SafeArea `712x324 @1.00x`, and `712x324 @1.25x` |
| **Cramped Touch Targets (`< 44px`)** | **29 / 42** audited interactive controls fail the 44px minimum on 800x360 |
| **2026 Compliance Drifts** | **1 CRITICAL** (`TextStrokeTransparency = 0.25`), **8 HIGH**, **1 MEDIUM** |
| **Locked Intentional Overrides** | **PASSED** (`StatConfig = 9 pts/lvl`, `156 Titles`, `108+5 Devil Fruits`) |
| **Border-Only `UIStroke` Audit** | **PASS (8/8)** — Every `Instance.new("UIStroke")` sets `Enum.ApplyStrokeMode.Border` |

### Key Device Tie-Breaker Findings (Compact Notch Mobile `800x360` vs Desktop `1920x1080`)
1. **Right-Side Vertical Collision (`skillStackFrame` vs `mobileCluster`):** `HudAndMenus.luau:3305` assumes an `844x390` viewport. On `800x360` raw, `skillStackFrame` (`Y = 80..190`) overlaps `mobileCluster` (`Y = 180..352`) by **10px**; inside SafeArea (`712x324`), the overlap grows to **46px** (`172x46 = 7,912 px²`), and at `1.25x` UIScale it explodes to **137.5px** (`29,562 px²`).
2. **`NavalTurretHUD` Seated Collision:** `NavalTurretHUD.luau:263-264` anchors `HelmPanel` (`292x134`) at `(1, -18, 1, -110)`, colliding directly with BOTH `skillStackFrame` (`164x110px` SafeArea overlap) AND `mobileCluster` (`186x70px` overlap).
3. **Left-Side `menuDrawer` vs Virtual Thumbstick:** `HudAndMenus.luau:3978-3979` places the 2x6 drawer (`208x198` at `Y = 96..294`) directly over the bottom-left mobile thumbstick zone (`160x132px` SafeArea overlap).
4. **Systemic `StateSync` Scroll-Reset Bug:** `HudAndMenus.luau:3563-3588` destroys and recreates `modalContent` on every `StateSync` packet (HP/Energy regen ticks), snapping `ScrollingFrame.CanvasPosition` back to `0` while browsing 156 Titles or 60 Accessories.
5. **Systemic `StyleSheet` Precedence Block:** `TarosStyleSheet.luau:245` unconditionally executes `applyFallbackColors(tokens)` even when `styleEngineAvailable == true`, writing inline properties (`BackgroundColor3`, `UIStroke.Color`) that override Roblox 2026 `StyleRule` selectors. Only 4 targets are tagged.

---

## Master Tab-by-Tab Rating Table (0.0 – 10.0)

| ID | Tab / Surface | Score | Gate | Mobile (800x360) | Desktop (1920x1080) | 2026 Compliance | Primary Source |
| :--- | :--- | :---: | :--- | :---: | :---: | :---: | :--- |
| **T01** | Core 4-Slot Hotbar & Status Bars | **7.6** | **MANDATORY REPAIR** | 7.2 | 8.8 | 6.8 | `HudAndMenus.luau:4118-4299` |
| **T02** | Mobile Skill Stack, Crosshair, Thumb Arc, Haki Pills & `mobileZoanBtn` | **6.4** | **MANDATORY REPAIR** | 5.8 | 6.5 | 6.9 | `HudAndMenus.luau:3114-3312,4302-4518` |
| **T03** | Left-Side Collapsible Menu Drawer & Currency/Quest Tracker | **6.6** | **MANDATORY REPAIR** | 5.5 | 8.2 | 6.1 | `HudAndMenus.luau:3914-4115` |
| **T04** | Stats Tab (9 pts/lv) | **7.4** | **MANDATORY REPAIR** | 6.5 | 8.6 | 7.1 | `HudAndMenus.luau:262-336` |
| **T05** | Items / Bag & `ItemTooltipComponent` | **6.8** | **MANDATORY REPAIR** | 5.8 | 7.8 | 6.8 | `HudAndMenus.luau:339-637`; `ItemTooltipComponent.luau` |
| **T06** | Pathway Ranks & Elixir Ledger (Rank 9→1) | **7.8** | **MANDATORY REPAIR** | 7.4 | 8.4 | 7.6 | `HudAndMenus.luau:640-751` |
| **T07** | Titles Tab (156 Titles Vault) | **6.5** | **MANDATORY REPAIR** | 5.8 | 7.4 | 6.3 | `HudAndMenus.luau:754-845` |
| **T08** | Shop Tab (Perm Fruits, 4H Stock & Gacha) | **7.3** | **MANDATORY REPAIR** | 6.6 | 8.2 | 7.1 | `HudAndMenus.luau:1747-1958` |
| **T09** | Party / Mutual Allies Tab | **7.1** | **MANDATORY REPAIR** | 6.0 | 8.2 | 7.1 | `HudAndMenus.luau:962-1172` |
| **T10** | Codes Tab (Promo Redemption) | **8.2** | **POLISH UPGRADE** | 8.0 | 8.6 | 8.0 | `HudAndMenus.luau:848-882` |
| **T11** | JourneyMap Tab (21-Island Chart) | **6.9** | **MANDATORY REPAIR** | 5.8 | 8.0 | 6.9 | `HudAndMenus.luau:885-959` |
| **T12** | Settings Tab (UI Scale 75–125%, Theme, Fast Mode) | **7.9** | **MANDATORY REPAIR** | 7.6 | 8.4 | 7.7 | `HudAndMenus.luau:2718-2803`; `TarosStyleSheet.luau` |
| **T13** | Quest Giver Dialog (63-Island Atlas) | **8.1** | **POLISH UPGRADE** | 7.6 | 8.8 | 7.9 | `QuestAndApothecaryUI.luau:197-274` |
| **T14** | #2 Sanctum & Apothecary Cauldron UI | **7.4** | **MANDATORY REPAIR** | 6.6 | 8.5 | 7.1 | `QuestAndApothecaryUI.luau:277-555` |
| **T15** | Naval Boat Dealer Showroom (14 Vessels) | **8.4** | **POLISH UPGRADE** | 8.2 | 8.8 | 8.2 | `HudAndMenus.luau:1616-1693` |
| **T16** | `NavalTurretHUD` (`InputContext` 2500 & Aiming Arc) | **6.7** | **MANDATORY REPAIR** | 5.2 | 8.4 | 6.5 | `NavalTurretHUD.luau:161-502` |
| **T17** | Secret Order / Aura Bounty / #0 Dummy Modal | **6.9** | **MANDATORY REPAIR** | 6.2 | 7.8 | 6.7 | `SocialAndCodexUI.luau:72-228` |
| **T18** | 8-Tab Discovery Codex Modal | **5.8** | **MANDATORY REPAIR** | 5.6 | 6.2 | 5.6 | `SocialAndCodexUI.luau:230-286` |
| **T19** | Overhead Titles & `TextChatService` Prefix UI | **7.2** | **MANDATORY REPAIR** | 6.6 | 8.6 | 6.4 | `ChatAndOverheadTitleController.luau:73-278` |
| — | **OVERALL AVERAGE (19 Surfaces)** | **7.21** | **16 REPAIR / 3 POLISH** | **6.47** | **8.11** | **6.93** | — |

---

## Detailed Tab-by-Tab Evaluations & Repair Blueprints

### T01. Core 4-Slot Hotbar & Status Bars (HP / Energy / EXP / Mastery)
- **Score:** **7.6 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (7.2/10):** 4-slot hotbar height is `52px` (`HudAndMenus.luau:3276, 4256`) — passes `>= 44px` at 1.0x scale. Rotated 45° Diamond Level Badge (`36x36`, max right edge `54.3px`) cleanly clears the `60px`-offset status bars (`HudAndMenus.luau:4224-4238`). However, `bottomCenter` (`min 300px`, `0.50*W = 400px` centered at `X = 200..600`) overlaps `mobileCluster` (`X = 596..792`) by **4px** raw, **26px** in SafeArea (`712x324`), and **121.5px** at `1.25x` UIScale. Micro-bars (`FURY`/`LOGIA`/`POSTURE`) use `TextSize = 8` (`HudAndMenus.luau:4165`), becoming `6px` at `0.75x` scale.
- **Desktop (1920x1080) Readability (8.8/10):** Crisp `540px`-capped layout (`HudAndMenus.luau:3263`), clear gold active-slot border (`2.4px`), contextual Tri-Tag Resonance, Ally Duo, and Presence Suppression badges stack cleanly above the bar.
- **2026 Styling/Input Compliance (6.8/10):** `screenGui.IgnoreGuiInset = false` (`HudAndMenus.luau:3706`) without `ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets`. Hotbar keys `1`–`4` use legacy `UserInputService.InputBegan` (`Main.client.luau:322-329`) instead of `InputContext`/`InputAction`. Hotbar buttons hardcode `BackgroundColor3` instead of using `TarosStyleSheet` tags.
- **Strengths:** Strict 4-slot isolation (zero Slot 5), non-overlapping Diamond Level Badge math, contextual Fury/Logia/Posture micro-bars that stay hidden when irrelevant, and `POTION READY!` Slot 4 indicator.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:3255-3259`: `bottomCenter` centered at `0.5` collides horizontally with `mobileCluster` on 800x360 SafeArea (`26px` overlap at 1.0x, `121.5px` at 1.25x).
  - `HudAndMenus.luau:3706`: Missing `screenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets`.
  - `HudAndMenus.luau:4165`: Micro-bar `TextSize = 8` is illegible on compact mobile.
  - `Main.client.luau:322-329`: Legacy `UserInputService.InputBegan` instead of `InputContext`.
- **Repair Blueprint:**
  1. Set `screenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets` on `TarosHud`.
  2. In compact mode (`applyResponsiveLayout`), shift `bottomCenter` anchor slightly left (`Position = UDim2.new(0.42, 0, 1, -6)`) and cap `MaxSize.X = 330` so its right edge stays `<= 495px`, guaranteeing `>= 20px` clearance from `mobileCluster`.
  3. Raise micro-bar height from `12px` to `16px` and `TextSize` from `8` to `10`.
  4. Migrate `1`–`4` hotbar selection into a `CoreHudInputContext` (`Priority = 1000`) with `InputAction` + `InputBinding` leaves.

---

### T02. Mobile Right-Side Skill Stack, Green Crosshair, Thumb Arc, Haki Pills & `mobileZoanBtn`
- **Score:** **6.4 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (5.8/10):** Thumb arc circles are well-sized at 1.0x (`58/54/50/48/46px`, `HudAndMenus.luau:4387-4513`) with tap-hold charge fill (`0.0s -> 1.2s`, `HudAndMenus.luau:3153-3223`) and cyan `[COUNTER QUEUED]` stun feedback (`HudAndMenus.luau:2925-2932`). **CRITICAL COLLISION:** `skillStackFrame` (`Y = 80..190`) overlaps `mobileCluster` (`Y = 180..352` raw, `Y = 144..316` SafeArea) by **10px raw / 46px SafeArea / 137.5px at 1.25x**, directly covering `mobileZoanBtn` and `blockBtn`! Furthermore, `skillStackFrame` cells (`84x34px`, `HudAndMenus.luau:3116`) and Haki pills (`busoPill` `100x28`, `instinctPill` `112x28`, `HudAndMenus.luau:3285-3287`) are all `< 44px`.
- **Desktop (1920x1080) Readability (6.5/10):** Vertical skill list (`202x32` per row) and `AIM` toggle work well, **BUT Desktop players have ZERO way to toggle Zoan Form (`ToggleZoanForm`)** because `mobileZoanBtn` (`HudAndMenus.luau:4513-4518`) lives exclusively inside `mobileCluster` (`Visible = false` on Desktop) and `Main.client.luau` has no keybind for it!
- **2026 Styling/Input Compliance (6.9/10):** `HudAndMenus.luau:212` (`isCompactLayout`) and `HudAndMenus.luau:4367` (`mobileCluster.Visible = UserInputService.TouchEnabled`) rely on legacy `TouchEnabled` instead of strictly `UserInputService.PreferredInput == Enum.PreferredInput.Touch`. Skills `Z/X/C/V/F/G` use legacy `UserInputService.InputBegan` (`Main.client.luau:368-379`).
- **Strengths:** Smooth tap-hold charge bar, cyan `[COUNTER QUEUED]` visual, green 22px crosshair (`#44FF76`), and server-synced `mobileZoanBtn` state (`BASE` / `HYBRID` / `BEAST`).
- **Exact Weaknesses:**
  - `HudAndMenus.luau:3306-3307, 4364-4365`: `skillStackFrame` overlaps `mobileCluster` by `46px` on `712x324` SafeArea.
  - `HudAndMenus.luau:3116, 3285-3287`: Skill cells (`34px`) and Haki pills (`28px`) violate the `44px` minimum touch target.
  - `HudAndMenus.luau:212, 4367`: Legacy `UserInputService.TouchEnabled` misfires on Windows touchscreen laptops.
  - `HudAndMenus.luau:4513-4518` & `Main.client.luau`: No Desktop Zoan transform button or keybind (e.g., `[Y]` or pill in `rightTop`).
- **Repair Blueprint:**
  1. Replace `TouchEnabled` with `PreferredInput == Enum.PreferredInput.Touch` in `isCompactLayout()` and `applyResponsiveLayout()` (updating `mobileCluster.Visible` dynamically on `PreferredInput` change unless Studio preview override is active).
  2. Raise Haki pills to `44px` tall on mobile (`Position = UDim2.new(1, -8, 0, 2)`) and place `skillStackFrame` in a single horizontal strip above `bottomCenter` or a compact 3x2 grid (`44px` cells) anchored at `Y = 50..142` with `mobileCluster` scaled to `168px` height (`Y = 152..320`), guaranteeing zero overlap on `712x324`.
  3. Add a Desktop Zoan Form pill inside `rightTop` (visible when `isZoan`) and bind `Enum.KeyCode.Y` in `CoreCombatInputContext` to `ToggleZoanForm`.

---

### T03. Left-Side Collapsible Menu Drawer & Currency / Quest Tracker
- **Score:** **6.6 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (5.5/10):** Severe touch-target and thumbstick-overlap failures:
  - `menuToggleBtn` is `92x24px` (`HudAndMenus.luau:3247`) — **24px tall** (`18px` at 0.75x).
  - `menuDrawer` grid cells are `100x26px` (`HudAndMenus.luau:3984`) — **26px tall** (`19.5px` at 0.75x).
  - `questCard` abandon `X` button is `26x22px` (`HudAndMenus.luau:4083`) — nearly untappable without mis-taps.
  - `questRepeatBtn` is `192x34px` (`HudAndMenus.luau:2995`).
  - When `menuDrawer` opens (`Y = 96..294`), it overlaps the mobile virtual thumbstick zone (`160x132px` SafeArea collision), blocking movement!
- **Desktop (1920x1080) Readability (8.2/10):** Clean currency stack (`V|`, `𝕋`, `Aura`), crisp gold `Menu` toggle, and automatic quest-card shift (`Y = 278` when drawer opens).
- **2026 Styling/Input Compliance (6.1/10):** Only `currencyCard` is tagged `.TarosCard` (`TarosStyleSheet.luau:216`), and its `BackgroundColor3` is overwritten by `applyFallbackColors`. `menuDrawer` buttons and `questCard` are untagged.
- **Strengths:** Cleanly hides `questCard` while `menuDrawer` is open in compact mode (`HudAndMenus.luau:3008`), includes 6s `[REPEAT QUEST]` button, and gates `[DEV]` strictly behind server RBAC.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:3247, 3984, 4025, 4083, 2995`: Five controls below `44px` (`24px`, `26px`, `24px`, `22px`, `34px`).
  - `HudAndMenus.luau:3978-3979`: Open `menuDrawer` collides with bottom-left virtual thumbstick (`21,120 px²` SafeArea overlap).
- **Repair Blueprint:**
  1. Increase `menuToggleBtn` to `104x44px` and `questRepeatBtn` to `192x44px`; widen `questCard` abandon button to `44x44px` with a confirmation tap or hold.
  2. On compact mobile, render `menuDrawer` as a horizontal top-anchored ribbon or full-modal quick-hub overlay (so it never overlaps the left thumbstick) with `44px`-tall cells.
  3. Tag `questCard` and drawer buttons with `.TarosCard` and `.TarosButton` in `TarosStyleSheet`.

---

### T04. Stats Tab (9 pts/lv — Intentional Override PASSED)
- **Score:** **7.4 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (6.5/10):** `+1`, `+9`, `+50` allocation buttons are `0.12` width (`~46px`) by **`28px` tall** (`HudAndMenus.luau:310`) — at `0.75x` UIScale they shrink to `34.5x21px`! `refundBtn` is `38px` tall (`HudAndMenus.luau:325`). Shared modal `closeBtn` is `32x32px` (`HudAndMenus.luau:4573`).
- **Desktop (1920x1080) Readability (8.6/10):** Excellent clarity: shows `[Category] Label — Lv.X (Eff Y)` with live soft-cap tiers (`1-800 1.00x`, `801-2,000 0.72x`, `2,001+ 0.48x`) and clear 9 pts/lvl math.
- **2026 Styling/Input Compliance (7.1/10):** Zero `StyleSheet` tags on rows/buttons; `desc` (`HudAndMenus.luau:296-305`) and `+1/+9/+50` buttons (`HudAndMenus.luau:308-317`) omit explicit `TextStrokeTransparency = 1` (relying on `StyleRule`, which only works when `StyleLink` is supported). Scroll resets on every `StateSync` (`HudAndMenus.luau:3564`).
- **Strengths:** Intentional 9 pts/lv override cleanly surfaced, effective-point soft-cap preview, and one-tap `+9` (1 level) bulk allocator.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:310, 325`: `+1/+9/+50` (`28px`) and `refundBtn` (`38px`) are `< 44px`.
  - `HudAndMenus.luau:3564`: `renderStatsModal()` destroys and recreates the scroller on every `StateSync`, resetting scroll position.
- **Repair Blueprint:**
  1. Increase stat row height from `44px` to `56px` and `+1/+9/+50` buttons to `44px` tall; raise `refundBtn` to `44px` tall and `closeBtn` to `44x44px`.
  2. Cache row widgets by `statKey` and update `.Text`/`.BackgroundColor3` in place on `StateSync` (or preserve `sc.CanvasPosition`).

---

### T05. Items / Bag & `ItemTooltipComponent`
- **Score:** **6.8 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (5.8/10):**
  - `useBtn` on Special Items is `72x24px` (`HudAndMenus.luau:575`) and `eqBtn` on Boss Accessories is `82x24px` (`HudAndMenus.luau:620`) — **24px tall** (`18px` at 0.75x)!
  - `sipBtn` / `saltBtn` row is `34px` tall (`HudAndMenus.luau:505`), and Elixir Vault buttons are `42px` (`HudAndMenus.luau:421`).
  - `ItemTooltipComponent.luau:96, 108, 122` uses **`TextSize = 9`** for badges, quirks, and pity counters (`6.75px` at 0.75x — unreadable!).
  - Dumps Weapons + Fruits + Potions + Reagents + 7 Special Items + **60 Boss Accessories** (75+ rows) into one uncategorized vertical scroller with zero sub-tabs or search!
- **Desktop (1920x1080) Readability (7.8/10):** `ItemTooltipComponent.renderCapBar` (`CDR -28% / DR 45% / Dodges +4`) is clean and informative, and rarity-colored border strokes distinguish grades well, though 75+ flat rows still require heavy scrolling.
- **2026 Styling/Input Compliance (6.8/10):** `ItemTooltipComponent.luau` strictly enforces `TextStrokeTransparency = 1`, `ApplyStrokeMode.Border`, and `RGB <= 217`. However, zero `TarosStyleSheet` tags are applied, and `StateSync` resets scroll position (`HudAndMenus.luau:3565`).
- **Strengths:** Reusable `ItemTooltipComponent` with live Global Cap Preview Bar, pity counters (`Pity X/Y`), and matte-ink `RGB <= 217` palette.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:505, 575, 620`: Action buttons are `24px–34px` tall (`< 44px`).
  - `ItemTooltipComponent.luau:96, 108, 122`: `TextSize = 9` is too small on mobile.
  - `HudAndMenus.luau:339-637`: Missing sub-tabs (Weapons / Fruits / Alchemy / Accessories) + scroll reset on `StateSync`.
- **Repair Blueprint:**
  1. Add a 4-pill sub-tab bar (`44px` tall): `Gear & Fruits`, `Alchemy`, `Utility (7)`, `Wardrobe (60)` with an `Owned Only` filter toggle.
  2. Raise `ItemTooltipComponent` minimum `TextSize` to `11` (`12` for headers) and resize `useBtn`/`eqBtn` to `92x44px` (increasing card height to `84px` when actionable).
  3. Preserve `CanvasPosition` across `StateSync` updates.

---

### T06. Pathway Ranks & Elixir Ledger (Rank 9→1)
- **Score:** **7.8 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (7.4/10):** Unawakened mortal CTA buttons (`48px` and `46px`, `HudAndMenus.luau:651, 665`) pass the `44px` gate! However, once awakened, `m1Box` (`44px`, `HudAndMenus.luau:713`) and Sequence cards (`44px`, `HudAndMenus.luau:728`) use fixed `44px` height with `TextWrapped = true` — on `800x360` (`424px` usable width), multi-move Sequence strings wrap onto 3 lines and clip vertically!
- **Desktop (1920x1080) Readability (8.4/10):** Clean `Seq 9 -> Seq 1` vertical progression ladder with active-sequence `2.2px` border highlight and mastery thresholds (`Mas.0` to `Mas.400`).
- **2026 Styling/Input Compliance (7.6/10):** `m1Box` (`HudAndMenus.luau:712`) and `lbl` (`HudAndMenus.luau:739`) omit explicit `TextStrokeTransparency = 1`; cards are not tagged for `TarosStyleSheet`.
- **Strengths:** Clear unawakened onboarding (`5,000 V|` initiation + direct `SAIL TO #2 GULL-CRY LIGHTHOUSE`), clean Pathway #31 Dev view, and mastery-requirement visibility.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:713, 728`: Fixed `44px` card height clips wrapped move text on 800x360 mobile.
  - `HudAndMenus.luau:712, 739`: Missing explicit `TextStrokeTransparency = 1`.
  - `HudAndMenus.luau:3566`: Full scroller rebuild on `StateSync`.
- **Repair Blueprint:**
  1. Set `AutomaticSize = Enum.AutomaticSize.Y` with `UIPadding` (`8px` vertical) on `m1Box` and each Sequence `card` (keeping `MinSize.Y = 48`).
  2. Add explicit `TextStrokeTransparency = 1`, a Mastery progress bar toward the next Sequence, and `.TarosCard` tagging.

---

### T07. Titles Tab (156 Titles Vault — Intentional Override PASSED)
- **Score:** **6.5 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (5.8/10):** `UNEQUIP TITLE` / `COLOR MODE` buttons are `36px` tall (`HudAndMenus.luau:767`) and every row's `EQUIP` button is **`28px` tall** (`HudAndMenus.luau:831`, `21px` at 0.75x). Rendering all 156 titles in one flat list with zero search, zero category filter, and `StateSync` scroll-reset makes finding/equipping a title on mobile painful.
- **Desktop (1920x1080) Readability (7.4/10):** Color-coded title previews and requirement descriptions are legible, but the **header copy is stale**: `HudAndMenus.luau:761-762` hardcodes `"TITLE SPECIALIST VAULT (105+ TITLES)"` and `"Unlocked: %d / 105"` instead of `#TitleRegistry.LIST` (**156 Titles**).
- **2026 Styling/Input Compliance (6.3/10):** `uneq`, `whiteBtn`, `lbl`, `req`, and `btn` (`HudAndMenus.luau:771-838`) omit explicit `TextStrokeTransparency = 1` and have zero `TarosStyleSheet` tags.
- **Strengths:** Supports Plain-White accessibility toggle, server-authoritative equip/unequip, and full 156-title registry rendering.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:761-762`: Stale hardcoded `/ 105` count instead of `#TitleRegistry.LIST` (156).
  - `HudAndMenus.luau:767, 831`: Buttons are `36px` and `28px` tall (`< 44px`).
  - `HudAndMenus.luau:798-844` & `3567`: 156 flat rows with no search/filter + scroll reset on `StateSync`.
- **Repair Blueprint:**
  1. Replace hardcoded `105` with `#TitleRegistry.LIST` (`156`).
  2. Add a `44px` search box + `Unlocked Only` toggle + category filter pills.
  3. Raise top action buttons and row `EQUIP` buttons to `44px` tall (row height `54px`) and preserve `CanvasPosition`.

---

### T08. Shop Tab (Fruit Trader / Gacha — 4H Stock, Perm Fruits & 108+5 Catalog)
- **Score:** **7.3 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (6.6/10):** `ROLL RANDOM DEVIL FRUIT` is `48px` (`HudAndMenus.luau:1759` — PASS), but `BUY STOCK` (`HudAndMenus.luau:1821`) and `BUY PERM` / `EQUIP PERM` (`HudAndMenus.luau:1889`) are **`30px` tall** (`22.5px` at 0.75x). Labels (`lbl`, `topLbl`, `subLbl`) omit `TextWrapped = true`, causing long Mythical fruit names + prices to clip on `424px` modal width.
- **Desktop (1920x1080) Readability (8.2/10):** Clear 4-hour stock countdown, rarity odds transparency (`55.3% / 27% / 14% / 3.2% / 0.5%`), and locked Second-Sea Awakening previews (108+5 intentional override PASSED).
- **2026 Styling/Input Compliance (7.1/10):** Uses `TextStrokeTransparency = 1` and `ApplyStrokeMode.Border` throughout, but zero `TarosStyleSheet` tags. Also `FruitGacha` is missing from the `updateState` live-refresh whitelist (`HudAndMenus.luau:3579` only refreshes `FruitTrader`).
- **Strengths:** Live 4H LCG stock timer, Perm Fruit ownership/equip state, and clean Second-Sea preview section.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:1821, 1889`: `BUY STOCK` and `BUY/EQUIP PERM` buttons are `30px` tall (`< 44px`).
  - `HudAndMenus.luau:1807-1817, 1863-1885`: Missing `TextWrapped = true` / `TextTruncate = AtEnd` on fruit labels.
  - `HudAndMenus.luau:3579`: `FruitGacha` modal does not live-refresh on `StateSync`.
- **Repair Blueprint:**
  1. Increase stock/perm row height to `56px` and `buyBtn`/`permBtn` to `116x44px`.
  2. Add `TextTruncate = Enum.TextTruncate.AtEnd` on title lines and `TextWrapped = true` on awakening subtitles.
  3. Add `activeModalName == "FruitGacha"` to the `updateState` refresh list (with `CanvasPosition` preservation).

---

### T09. Party / Mutual Allies Tab
- **Score:** **7.1 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (6.0/10):** Every single interactive button — `ACCEPT`, `DECLINE`, `UNALLY`, and `INVITE` (`HudAndMenus.luau:1013, 1028, 1098, 1149`) — is **`26px` tall** (`19.5px` at 0.75x)! On `800x360`, `ACCEPT` (`0.20` width = `~80px`) and `DECLINE` (`0.19` = `~76px`) sit side-by-side at `26px` height, making accidental declines very likely.
- **Desktop (1920x1080) Readability (8.2/10):** Clear `+6% Self + +3%×N Radiated` Duo status header, live stud distance per ally, and green border highlight when `<= 180 studs`.
- **2026 Styling/Input Compliance (7.1/10):** `unally` (`HudAndMenus.luau:1096`), `nHdr` (`1112`), `lbl` (`1136`), `invBtn` (`1147`), and `solo` (`1163`) omit explicit `TextStrokeTransparency = 1`; zero `TarosStyleSheet` tags.
- **Strengths:** Live `AllySync` refresh, stud-distance indicators, and clear mutual-ally Duo aura math.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:1013, 1028, 1098, 1149`: All action buttons are `26px` tall (`< 44px`).
  - `HudAndMenus.luau:1096-1170`: Missing explicit `TextStrokeTransparency = 1`.
- **Repair Blueprint:**
  1. Increase Ally/Invite rows to `56px` height and all buttons (`ACCEPT`, `DECLINE`, `UNALLY`, `INVITE`) to `44px` height with `8px` horizontal gap.
  2. Add explicit `TextStrokeTransparency = 1` and `.TarosCard` tags.

---

### T10. Codes Tab (Promo Redemption)
- **Score:** **8.2 / 10.0** — **POLISH UPGRADE**
- **Mobile (800x360) Ergonomics (8.0/10):** Both the `TextBox` (`HudAndMenus.luau:855`) and `REDEEM` button (`HudAndMenus.luau:868`) are **`44px` tall** — passes the mobile touch-target gate! However, `modalSub` lists 7 sample codes in a single `20px` non-wrapped line (`HudAndMenus.luau:851, 4562`) that clips on `800x360`.
- **Desktop (1920x1080) Readability (8.6/10):** Clean, focused single-purpose modal with high-contrast cyan input border and green CTA.
- **2026 Styling/Input Compliance (8.0/10):** Clean `UIStroke` border (`ApplyStrokeMode.Border`), zero `/` chat commands; minor polish needed for `TextStrokeTransparency = 1` on `box`/`btn` and `FocusLost(enterPressed)` keyboard submission.
- **Strengths:** Meets `44px` touch target minimum, zero clutter, and does not suffer from `StateSync` scroll-reset.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:851`: Sample code list clips in `20px` `modalSub` on 800x360.
  - `HudAndMenus.luau:853-881`: Missing `box.FocusLost` Enter-key submit and redeemed-code history chips.
- **Polish Blueprint:**
  1. Move the sample promo codes into clickable `44px` quick-fill pills below the input box and bind `box.FocusLost:Connect(function(enter) ... end)`.
  2. Add explicit `TextStrokeTransparency = 1` and show a "Redeemed Codes" status list from `profile.redeemedCodes`.

---

### T11. JourneyMap Tab (21-Island Nautical Chart)
- **Score:** **6.9 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (5.8/10):** `SAIL TO` button (`HudAndMenus.luau:946`) is **`28px` tall** (`21px` at 0.75x). Worse, `lbl` (`HudAndMenus.luau:918-942`) does **NOT** set `TextWrapped = true` or `TextTruncate = AtEnd`! On `800x360`, `#2 Gull-Cry Lighthouse (Lv 25-60) · 1420 studs [HOME] [!] (2/4) [TAROT+ALEMBIC SANCTUM]` overflows horizontally behind/over the `SAIL TO` button.
- **Desktop (1920x1080) Readability (8.0/10):** Rich metadata per island (level range, live stud distance, `[HOME]`, `[CAVES]`, `[!] (done/total)` quest completion badge, and `#2 [TAROT+ALEMBIC SANCTUM]` gold callout), though it is a text list rather than a visual 2D nautical chart.
- **2026 Styling/Input Compliance (6.9/10):** `sail` button (`HudAndMenus.luau:944-953`) omits `TextStrokeTransparency = 1`; zero `TarosStyleSheet` tags; `StateSync` resets scroll position (`HudAndMenus.luau:3568`).
- **Strengths:** Live stud distance calculation, 20-day clock + phenomenon header, quest completion progress per island, and one-tap fast-sail.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:946`: `SAIL TO` button is `28px` tall (`< 44px`).
  - `HudAndMenus.luau:918-942`: Missing `TextWrapped = true` causes text overflow into `SAIL TO` on 800x360.
  - `HudAndMenus.luau:3568`: `StateSync` resets scroll position to top.
- **Repair Blueprint:**
  1. Increase island row height to `58px`, split island info into 2 clean lines (`Title + Lv + Distance` on line 1, badges on line 2 with `TextTruncate.AtEnd`), and raise `SAIL TO` to `44px` tall.
  2. Preserve `CanvasPosition` on `StateSync` and add a lightweight 2D mini-chart header plotting the 21 island pins + player dot.

---

### T12. Settings Tab (UI Scale 75–125%, Theme Switcher, Fast Mode)
- **Score:** **7.9 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (7.6/10):** Scale buttons (`40px`, `HudAndMenus.luau:2724`) and Theme/FastMode/Preview toggles (`42px`, `HudAndMenus.luau:2747, 2769, 2790`) are just shy of the `44px` minimum (only `2–4px` short!). More importantly, changing `UI Scale (75%–125%)` ONLY updates `TarosHud`'s `uiScaleObj` (`HudAndMenus.luau:2735`) — it does **NOT** scale `NavalHelmHud` or `TarosTitleBannerGui`!
- **Desktop (1920x1080) Readability (8.4/10):** Clear active-state highlighting, server-persisted settings (`SaveSettings`), and Studio Mobile Preview toggle.
- **2026 Styling/Input Compliance (7.7/10):** Wires `TarosStyleSheet.applyTheme(uiTheme)`, **BUT** `TarosStyleSheet.luau:245` runs `applyFallbackColors(tokens)` unconditionally, overriding `StyleRule` precedence, and only 4 UI containers change color when switching to `HighContrastPvP`!
- **Strengths:** Profile-persisted UI Scale (75–125%), 8GB-RAM Fast Mode toggle, and live theme toggle.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:2724, 2747, 2769, 2790`: Buttons are `40px`/`42px` (`< 44px`).
  - `HudAndMenus.luau:2735`: `UIScale` does not propagate to `NavalHelmHud` or `TarosTitleBannerGui`.
  - `TarosStyleSheet.luau:245`: `applyFallbackColors` blocks `StyleRule` precedence; 90% of HUD/modal elements ignore theme swaps.
- **Repair Blueprint:**
  1. Bump all Settings buttons to `44px` height and arrange the 5 UI Scale presets in a single horizontal 5-column row (`44px` tall) so all Settings fit without scrolling on 800x360.
  2. Gate `applyFallbackColors` in `TarosStyleSheet.luau:245` behind `if not styleEngineAvailable then applyFallbackColors(tokens) end` and broadcast `mobileScale` via a `Player:SetAttribute("UiScale", mobileScale)` listener in `NavalTurretHUD` and `ChatAndOverheadTitleController`.

---

### T13. Quest Giver Dialog (63-Island Atlas Modal)
- **Score:** **8.1 / 10.0** — **POLISH UPGRADE**
- **Mobile (800x360) Ergonomics (7.6/10):** Clean `74px` cards with wrapped title/subtitle (`QuestAndApothecaryUI.luau:232-253`). `ACCEPT` button is `38px` tall (`QuestAndApothecaryUI.luau:259` — `6px` below `44px`).
- **Desktop (1920x1080) Readability (8.8/10):** Outstanding visual hierarchy: gold border + `[RECOMMENDED FOR YOUR LEVEL]` highlight, crimson Boss Warrant cards, `[CLEARED xN]` badges, and `V| / EXP / Tarots / Reagent Pouch` reward pills.
- **2026 Styling/Input Compliance (7.9/10):** Strict `TextStrokeTransparency = 1` and `ApplyStrokeMode.Border`; lacks `TarosStyleSheet` tags and `UIStroke` on `makeButton`.
- **Strengths:** Level-recommended auto-highlight, clears onboarding pier beam on accept, and zero clutter.
- **Exact Weaknesses:**
  - `QuestAndApothecaryUI.luau:259`: `ACCEPT` button is `38px` tall (`< 44px`).
  - `QuestAndApothecaryUI.luau:63-75`: `makeButton` omits `TextWrapped = true` and `UIStroke`.
- **Polish Blueprint:**
  1. Raise `ACCEPT` button height from `38px` to `44px` (`Position = UDim2.new(0.75, 0, 0.5, -22)`) and add `UIStroke` (`ApplyStrokeMode.Border`) in `makeButton`.

---

### T14. #2 Sanctum (Madame Daly / Council of Six / Geppo) & Apothecary Cauldron UI
- **Score:** **7.4 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (6.6/10):**
  - **#2 Sanctum:** `AWAKEN SEQUENCE 9` is `44px` (`QuestAndApothecaryUI.luau:309` — PASS), but Reroll buttons are `42px` (`314, 318`), and `SEA 2 SEAL`, `LEARN GEPPO`, and all 6 Council Mentor buttons are **`32px` tall** (`346, 359, 374`, `24px` at 0.75x)!
  - **Apothecary Cauldron:** 3-Tab Bar (`1. CONCOCT & DRINK`, `2. 3:1 TRANSMUTE`, `3. COMPENDIUM & PITY`) is **`34px` tall** (`QuestAndApothecaryUI.luau:415`) with `TextWrapped` unset — on `800x360` (`424px * 0.325 = 138px` per tab), `3. COMPENDIUM & PITY` clips horizontally! `CONCOCT`/`DRINK` are `42px` (`508, 511`) and Transmute rows are `38px` (`527`).
- **Desktop (1920x1080) Readability (8.5/10):** Awesome spinning 3D Oklab potion vial `ViewportFrame` (`QuestAndApothecaryUI.luau:441-490`), clear reagent checklist (`Have X`), and Boss Full-Potion Pity Ledger.
- **2026 Styling/Input Compliance (7.1/10):** Strict `TextStrokeTransparency = 1` and `ApplyStrokeMode.Border`, clean `stopVialSpin()` disconnect on close/rerender; zero `TarosStyleSheet` tags; `StateSync` resets scroll position (`HudAndMenus.luau:3572-3574`).
- **Strengths:** 3D spinning Oklab Vial preview, 3:1 off-family transmutation UX, and consolidated #2 Gull-Cry Lighthouse progression hub.
- **Exact Weaknesses:**
  - `QuestAndApothecaryUI.luau:346, 359, 374, 415, 508, 511, 527`: Seven button groups below `44px` (`32px–42px`).
  - `QuestAndApothecaryUI.luau:418-433`: 3-Tab bar labels clip on `800x360` due to missing `TextWrapped = true`.
- **Repair Blueprint:**
  1. Raise all Sanctum & Apothecary buttons and the 3-Tab bar to `44px` height, shorten mobile tab labels (`1. BREW`, `2. TRANSMUTE`, `3. PITY`), and enable `TextWrapped = true` in `makeButton`.
  2. Cap `ViewportFrame` height to `92px` in compact mode so reagent requirements stay visible above the fold on 800x360.

---

### T15. Naval Boat Dealer Showroom (14 Collector Vessels)
- **Score:** **8.4 / 10.0** — **POLISH UPGRADE**
- **Mobile (800x360) Ergonomics (8.2/10):** Every vessel card is a `62px`-tall full-width `TextButton` (`HudAndMenus.luau:1648`) with `TextWrapped = true` — comfortably exceeds `44px` even at `0.75x` UIScale (`46.5px`!).
- **Desktop (1920x1080) Readability (8.8/10):** Clean separation between `FIRST SEA FLEET (9 VESSELS)` and `SECOND & THIRD SEA HORIZON (5 VESSELS)`, displaying speed (`s/s`), Hull HP, armor %, seats, turret count, kinetic feature, and `0 V|` launch vs unlock pricing.
- **2026 Styling/Input Compliance (8.2/10):** Strict `TextStrokeTransparency = 1` and `ApplyStrokeMode.Border`; minor gap: no `TarosStyleSheet` tags and `BoatDealer` is omitted from `updateState` refresh (`HudAndMenus.luau:3571-3585`).
- **Strengths:** Best mobile touch-target ergonomics in the entire codebase (`62px` cards), matte-ink RGB `<= 217` palette, and clear Horizon roadmap framing.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:1660-1663`: Dense 2-line single string inside `TextButton` (could separate stats into structured pills).
  - `HudAndMenus.luau:1616-1693`: No `TarosStyleSheet` tagging.
- **Polish Blueprint:**
  1. Tag vessel cards with `.TarosCard` and add a small `Owned` badge pill + Sea 1/2/3 filter chips for fast fleet switching.

---

### T16. `NavalTurretHUD` (Seated Helm/Gunner Panel + `InputContext` 2500 & Aiming Arc)
- **Score:** **6.7 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (5.2/10):** **WORST MOBILE COLLISION IN THE AUDIT:**
  - `HelmPanel` (`292x134`, `NavalTurretHUD.luau:263-264`) sits at `(1, -18, 1, -110)`, overlapping `skillStackFrame` by **`164x110px` (`18,040 px²`)** AND `mobileCluster` by **`186x70px` (`13,020 px²`)** on `712x324` SafeArea!
  - `FireBtn`, `AmmoBtn`, `RepairBtn` are `38px` tall (`NavalTurretHUD.luau:335, 338, 341`).
  - `SlipBtn` (`[Z] PHASE-SLIP`) is **`110x22px`** (`NavalTurretHUD.luau:344` — **22px tall**, half the 44px minimum!).
  - Does NOT inherit `UIScale` from Settings.
- **Desktop (1920x1080) Readability (8.4/10):** Clean non-glowing helm panel that appears only while seated, parabolic `Beam` aiming arc preview, dynamic Hull HP color thresholds, and Sea Danger + Weather badge.
- **2026 Styling/Input Compliance (6.5/10):** Only module using 2026 `InputContext` (`Priority = 2500, Sink = true`) with Keyboard/Gamepad/Mobile `UIButton` leaves — great foundation! **HOWEVER:**
  - **Double-Fire Bug:** `FireBtn`, `AmmoBtn`, and `RepairBtn` bind BOTH `InputBinding.UIButton` (`NavalTurretHUD.luau:178-211`) AND `MouseButton1Click` (`336, 339, 342`), risking duplicate `FireSalvo`/`SwitchAmmo` calls on mobile tap!
  - **Missing `[Z]` Binding:** `SlipBtn` says `[Z] PHASE-SLIP`, yet `bindContextualInputs` (`161-217`) creates NO `InputAction` for `Enum.KeyCode.Z` or `slipBtn`!
  - `sg.IgnoreGuiInset = false` (`257`) without `ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets`; no `StyleLink`.
- **Strengths:** Real 2026 `InputContext` architecture, 420-stud culled `PreRender` kinetic ship driver, parabolic aiming `Beam`, and leaves personal 1–4 hotbar untouched.
- **Exact Weaknesses:**
  - `NavalTurretHUD.luau:263-264`: Massive overlap with `skillStackFrame` and `mobileCluster` on 800x360.
  - `NavalTurretHUD.luau:178-213, 335-346`: Dual-fire (`UIButton` + `MouseButton1Click`) + missing `[Z] PHASE-SLIP` `InputAction`.
  - `NavalTurretHUD.luau:335-344`: `38px` and `22px` buttons (`< 44px`).
- **Repair Blueprint:**
  1. When seated on compact mobile, dock `HelmPanel` top-center (below `clockBanner`, `Y = 46`, width `310px`) or hide `skillStackFrame` while seated so there is ZERO overlap with `mobileCluster`.
  2. Remove duplicate `MouseButton1Click` connections when `inputCtxInst ~= nil` (keep `MouseButton1Click` only as fallback when `InputContext` is unavailable) and add a `NavalPhaseSlip` `InputAction` (`KeyCode.Z`, `ButtonL1`, `UIButton = slipBtn`).
  3. Raise all 4 helm buttons to `44px` tall, set `sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets`, and bind `UIScale` to `Player:GetAttribute("UiScale")`.

---

### T17. Secret Order / Aura Bounty / PvP Mercy / #0 DPS Dummy Modal
- **Score:** **6.9 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (6.2/10):** Every single button in `SocialAndCodexUI.renderSecretOrderModal` is `< 44px`: Heraldry swatches (`34px`, `SocialAndCodexUI.luau:113`), Invite buttons (`34px`, `130`), Leave Order (`36px`, `144`), Order Name `TextBox` (`38px`, `152`), Mercy Clear (`38px`, `206`), Dummy Mode (`38px`, `223`), Bounty Contract (`40px`, `192`), Accept Invite & Found Order (`42px`, `94, 173`).
- **Desktop (1920x1080) Readability (7.8/10):** Clean matte-ink palette (`RGB <= 217`), well-structured sections for Order founding/heraldry, Bounty contracts, 15m Mercy Shield, and #0 Dummy mode.
- **2026 Styling/Input Compliance (6.7/10):** Strict `TextStrokeTransparency = 1` and `ApplyStrokeMode.Border`, **BUT** `SocialCodexSync` (`Main.client.luau:203-205`) only updates `latestSync` and NEVER refreshes the open modal — clicking Heraldry, Dummy Mode, or Create Order gives zero immediate visual update! Zero `TarosStyleSheet` tags.
- **Strengths:** Complete social/PvP control surface in one modal, clean `RGB <= 217` matte ink, and explicit 15m PvP Mercy countdown.
- **Exact Weaknesses:**
  - `SocialAndCodexUI.luau:94, 113, 130, 144, 152, 173, 192, 206, 223`: All 9 interactive controls are `34px–42px` (`< 44px`).
  - `Main.client.luau:203-205` & `HudAndMenus.luau:3571-3585`: Open `SecretOrder` modal never auto-refreshes when `SocialCodexSync` arrives.
- **Repair Blueprint:**
  1. Set minimum button/`TextBox` height to `44px` across `SocialAndCodexUI.luau` and arrange Ship Heraldry swatches in a compact 2-column grid (`44px` cells).
  2. Wire `SocialCodexSync` in `Main.client.luau` to invoke `HudAndMenus.refreshSocialCodexModal()` when `activeModalName == "SecretOrder" or activeModalName == "Codex"`.

---

### T18. 8-Tab Discovery Codex Modal
- **Score:** **5.8 / 10.0** — **MANDATORY REPAIR (Lowest-Rated Surface)**
- **Mobile (800x360) Ergonomics (5.6/10):** Both Milestone claim buttons (`36px`, `SocialAndCodexUI.luau:260`) and the 8 Category selector buttons (`36px`, `SocialAndCodexUI.luau:279`) are `< 44px` (`27px` at 0.75x).
- **Desktop (1920x1080) Readability (6.2/10):** **FUNCTIONAL UX DEFECT:** Clicking any of the 8 Codex category tabs (`SocialAndCodexUI.luau:271-285`) sets `selectedCodexTab = cat.id` and calls `reopenFn()`, which ONLY puts a `▶` prefix on the selected category button — it **NEVER renders the individual unlocked/locked entries** inside that category! Players cannot see *which* Islands, Fruits, Weapons, Bosses, Relics, or Titles they are missing!
- **2026 Styling/Input Compliance (5.6/10):** Same `SocialCodexSync` non-refresh bug as T17; `reopenFn()` calls `HudAndMenus.openModal("Codex")` (`HudAndMenus.luau:1699-1701`), which triggers the toggle-close check at `HudAndMenus.luau:2828-2831` (`if activeModalName == name and modalBackdrop.Visible then HudAndMenus.closeModal(); return end`)! **CLICKING ANY CODEX TAB LITERALLY CLOSES THE CODEX MODAL!!**
- **Strengths:** Displays overall completion percentage and 25/50/75/100% Tarot milestone claim states.
- **Exact Weaknesses:**
  - `HudAndMenus.luau:1699-1701, 2828-2831`: **CRITICAL BUG** — `reopenFn` calls `openModal("Codex")` while `"Codex"` is already open, hitting the toggle-close branch and closing the modal on every tab click!
  - `SocialAndCodexUI.luau:270-285`: Never renders the actual entries of `selectedCodexTab`.
  - `SocialAndCodexUI.luau:260, 279`: All buttons are `36px` tall (`< 44px`).
- **Repair Blueprint:**
  1. Fix `HudAndMenus.luau:1699-1701` so `reopenFn` calls `renderStationModal("Codex", activeModalMeta)` instead of `HudAndMenus.openModal("Codex")`.
  2. Render the actual entry checklist (unlocked vs locked with hint) for `selectedCodexTab` below the 8-tab bar.
  3. Convert the 8-tab selector into a 4x2 grid of `44px`-tall pills and raise Milestone buttons to `44px`.

---

### T19. Overhead Titles & `TextChatService` Prefix UI
- **Score:** **7.2 / 10.0** — **MANDATORY REPAIR**
- **Mobile (800x360) Ergonomics (6.6/10):** `TarosTitleBannerGui` (`ChatAndOverheadTitleController.luau:208-217`) does NOT set `ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets` and uses a fixed `480x62` banner (`67%` of `712px` SafeArea width!) sliding to `Y = 44`, where it overlaps `bossFrame` (`Y = 44`) and ignores Settings `UIScale`.
- **Desktop (1920x1080) Readability (8.6/10):** Crisp `TextChatService.OnIncomingMessage` + `OnChatWindowAdded` gradient prefix shimmer with a bounded 40-entry ring buffer, 140-stud distance-culled `BillboardGui`, and non-vocal crystalline chime SFX.
- **2026 Styling/Input Compliance (6.4/10):** **CRITICAL ZERO-GLOW DRIFT:** `ChatAndOverheadTitleController.luau:109` sets **`lbl.TextStrokeTransparency = 0.25`** (`< 1`) on `OverheadTitleGui.TitleLabel`! (Secondary note: `VfxController.luau:796` also sets `TextStrokeTransparency = 0.65` on damage/callout text.)
- **Strengths:** Single unified `TextChatService` binding, 40-entry ring buffer preventing memory leaks, 140-stud overhead shimmer culling, and clean slide-in banner tween.
- **Exact Weaknesses:**
  - `ChatAndOverheadTitleController.luau:109`: `lbl.TextStrokeTransparency = 0.25` violates the strict `TextStrokeTransparency = 1` zero-glow law.
  - `ChatAndOverheadTitleController.luau:208-217, 264`: `TarosTitleBannerGui` lacks `ScreenInsets.DeviceSafeInsets`, `UISizeConstraint`, and `UIScale`; `480px` wide at `Y = 44` collides with `bossFrame` on mobile.
- **Repair Blueprint:**
  1. Change `ChatAndOverheadTitleController.luau:109` to `lbl.TextStrokeTransparency = 1` (and wrap `TitleLabel` in a subtle matte-dark pill `Frame` with `BackgroundTransparency = 0.35`, `UICorner`, and `UIStroke` `ApplyStrokeMode.Border` for contrast without text stroke glow).
  2. Set `gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets` on `TarosTitleBannerGui`, size `banner` responsively (`UDim2.new(0.62, 0, 0, 56)` with `UISizeConstraint` `MinSize (260, 48)`, `MaxSize (460, 62)`), and bind `UIScale` to `Player:GetAttribute("UiScale")`.

---

## Cross-Cutting Audit Notes (Remaining Inspected Files & Sub-Modals)

1. **`TarosStyleSheet.luau`:** Clean `StyleSheet`/`StyleDerive`/`StyleLink` token architecture, but line `245` (`applyFallbackColors(tokens)`) runs unconditionally and overrides `StyleRule` precedence. Also `VictorianTarotGold` (`246, 244, 234`) and `HighContrastPvP` (`255, 255, 255`, `0, 229, 255`) exceed the matte-ink `RGB <= 217` cap used in `ItemTooltipComponent.luau`.
2. **`GrappleController.luau`:** Zero UI surfaces; 7-segment pooled cable (`BulkMoveTo`) and `Spherecast` magnet are clean, but lines `394-422` use raw `UserInputService.InputBegan`/`InputEnded` instead of `InputContext`/`InputAction`.
3. **`PbrMaterialInit.client.luau`:** Pure 3D `EditableImage` micro-grain overlay (5x 64x64 textures, ~80KB VRAM, strictly `<= 217` luminance, pcall-guarded). **PASS** — zero UI/UX regressions.
4. **`Main.client.luau`:** Core input layer (`293-381`) lacks `InputContext`, `setStasisInputSink` (`39-53`) uses legacy `CAS`, and `F`/`G` combat keys lack a seated-boat guard.
5. **Additional Modals in `HudAndMenus.luau`:**
   - **Race & Sealed Relics (`2550-2716`):** `ornBtn` (`Position = 312, Width = 210` -> right edge `522px`, lines `2608-2609`) **CLIPS OFF THE RIGHT EDGE by `98.1px` raw / `142.6px` SafeArea** inside `modalContent` (`423.9px` / `379.4px` usable width on `800x360`!). Action buttons (`28px` / `34px`) are `< 44px`.
   - **Trading Table (`1175-1535`):** `itemBtn` (`24px`, line `1417`), `addBtn` (`28px`, line `1484`), and `readyBtn`/`cancelBtn` (`34px`, lines `1506, 1523`) are `< 44px`, and `tradeInviteBanner` `ACCEPT`/`DECLINE` (`3862, 3882`) are `64x24px`.

---

## Programmatic Verification Output (`w6_ui_ux_audit.luau`)

```text
COMPILE_OK
SUMMARY: 19 Tabs Audited | Overall Avg: 7.21/10 | MANDATORY REPAIR (<8.0): 16 | POLISH UPGRADE (8.0-9.9): 3
FINDINGS: 20 Geometry Collisions/Clips | 29/42 Cramped Touch Targets (<44px) | 1 CRITICAL, 8 HIGH Compliance Drifts
```
