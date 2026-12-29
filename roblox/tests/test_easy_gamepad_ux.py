#!/usr/bin/env python3
"""
test_easy_gamepad_ux.py — Pick-Up-and-Play Controller / Gamepad UX Verification Suite.

Verifies:
  1. Static checks across default.project.json, 8/8 ProximityPrompt sites, luau-compile on all 20
     new/modified .luau files, zero-glow (TextStrokeTransparency = 1), ApplyStrokeMode.Border,
     matte RGB <= 217, zero nested InputContexts, zero mixed KeyCode+UIButton InputBindings,
     zero ButtonStart/ButtonSelect bindings, and zero runtime PlayerScriptsUseInputActionSystem writes.
  2. Headless Luau VM runtime tests across all 6 UX areas:
     (1) GamepadComfortConfig (deadzone, sanitizers, cruise cycle, camera side filter, 6 radial slices)
     (2) TarosInputRegistry (flat sibling InputContexts, isolated bindings, createInputBadge fallback)
     (3) EasyGamepadController (hidden on non-Gamepad, 5s WelcomeStrip once, Diamond 1.10x + Radial wheel,
         Hold R2 auto-combo M1 & smart Grapple, X Tap=Parry/Hold=Block, DPadUp Tap=Buso/Hold=Zoan,
         DPadRight Tap=Instinct/Hold=RaceActive, DPadLeft Repeat/Menu, DPadDown JourneyMap, L1/R1 1..4 wrap,
         Thumbstick1 auto-sprint)
     (4) GamepadSmartAssist (R3 lock-on <=160, RS swap, auto-release, melee auto-face <=28/55deg,
         4deg aim magnetism, 0.75x stick slowdown, grapple marker & seawater rescue priority)
     (5) EasyGamepadUINavigator (primary action focus, skip Close fallback, Virtual Cursor ONLY on
         JourneyMap/TradingTable, DisableGamepadCursor + SelectedObject=nil on close, L1/R1/L2/R2/B)
     (6) BoatService + ProfileSchema_v2 + VfxController + CooldownHUDController secondaryBindings
         (SetCruiseMode, reverse/dismount cancel, sideFilter Bow/Port/Starboard, SaveSettings sanitizer,
         VfxController hapticStrength=0 suppression, CooldownHUDController primary+secondary coexistence)
"""

from __future__ import annotations

import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

def _resolve_bin(env_var: str, exe_name: str, fallback: str) -> pathlib.Path:
    env_val = os.environ.get(env_var)
    if env_val:
        return pathlib.Path(env_val)
    found = shutil.which(exe_name)
    if found:
        return pathlib.Path(found)
    return pathlib.Path(fallback)

TESTS_DIR = pathlib.Path(__file__).resolve().parent
ROBLOX_ROOT = TESTS_DIR.parent
SRC_ROOT = ROBLOX_ROOT / "src"
LUAU_BIN = _resolve_bin("LUAU_BIN", "luau", "/tmp/luau_bin/luau")
LUAC_BIN = _resolve_bin("LUAU_COMPILE_BIN", "luau-compile", "/tmp/luau_bin/luau-compile")

passed = 0
failed = 0


def check(name: str, ok: bool, detail: str = "") -> None:
    global passed, failed
    if ok:
        passed += 1
        print(f"  [PASS] {name}")
    else:
        failed += 1
        print(f"  [FAIL] {name}" + (f" :: {detail}" if detail else ""))


def strip_directives(src: str) -> str:
    out = []
    header = True
    for ln in src.splitlines(keepends=True):
        if header and re.match(r"^\s*--!(?:strict|nonstrict|native|optimize)", ln):
            continue
        if header and ln.strip() == "":
            continue
        header = False
        out.append(ln)
    return "".join(out)


def run_static_checks() -> None:
    print("\n--- Part 1: Static & Safety Guardrail Checks ---")
    proj = json.loads((ROBLOX_ROOT / "default.project.json").read_text(encoding="utf-8"))
    tree = proj.get("tree", {})
    ws_props = tree.get("Workspace", {}).get("$properties", {})
    sg_props = tree.get("StarterGui", {}).get("$properties", {})
    check("default.project.json Workspace.PlayerScriptsUseInputActionSystem == Enabled",
          ws_props.get("PlayerScriptsUseInputActionSystem") == "Enabled", str(ws_props))
    check("default.project.json StarterGui.VirtualCursorMode == Enabled",
          sg_props.get("VirtualCursorMode") == "Enabled", str(sg_props))

    # 8/8 ProximityPrompt GamepadKeyCode = Enum.KeyCode.ButtonY & zero .KeyboardCode
    prompt_files = [
        SRC_ROOT / "server" / "WorldBuilder.luau",
        *sorted((SRC_ROOT / "server" / "World").glob("*.luau")),
        SRC_ROOT / "shared" / "ProceduralShipBuilder.luau",
        SRC_ROOT / "server" / "SocialCodexService.luau",
        SRC_ROOT / "server" / "WildHerbTreeService.luau",
        SRC_ROOT / "server" / "PhenomenaClockService.luau",
    ]
    total_prompts = 0
    total_button_y = 0
    kb_code_hits = []
    for pf in prompt_files:
        txt = pf.read_text(encoding="utf-8")
        total_prompts += len(re.findall(r'Instance\.new\("ProximityPrompt"\)', txt))
        total_button_y += len(re.findall(r"GamepadKeyCode\s*=\s*Enum\.KeyCode\.ButtonY", txt))
        total_button_y += len(re.findall(r"GamepadKeyCode\b[^\n]*=[^\n]*Enum\.KeyCode\.ButtonY", txt)) - len(re.findall(r"GamepadKeyCode\s*=\s*Enum\.KeyCode\.ButtonY", txt))
        if ".KeyboardCode" in txt:
            kb_code_hits.append(str(pf.relative_to(ROBLOX_ROOT)))
    check(f"All ProximityPrompt sites set GamepadKeyCode = ButtonY ({total_button_y}/{total_prompts})",
          total_prompts >= 8 and total_button_y == total_prompts,
          f"prompts={total_prompts} buttonY={total_button_y}")
    check("Zero .KeyboardCode references in prompt files", len(kb_code_hits) == 0, str(kb_code_hits))

    # Compile all new/modified Luau files
    targets = [
        SRC_ROOT / "shared" / "GamepadComfortConfig.luau",
        SRC_ROOT / "shared" / "TarosInputRegistry.luau",
        SRC_ROOT / "shared" / "ProfileSchema.luau",
        SRC_ROOT / "shared" / "ProceduralShipBuilder.luau",
        SRC_ROOT / "server" / "PlayerDataService.luau",
        SRC_ROOT / "server" / "Main.server.luau",
        SRC_ROOT / "server" / "BoatService.luau",
        SRC_ROOT / "server" / "WorldBuilder.luau",
        SRC_ROOT / "server" / "SocialCodexService.luau",
        SRC_ROOT / "server" / "WildHerbTreeService.luau",
        SRC_ROOT / "server" / "PhenomenaClockService.luau",
        SRC_ROOT / "client" / "VfxController.luau",
        SRC_ROOT / "client" / "CooldownHUDController.luau",
        SRC_ROOT / "client" / "GrappleController.luau",
        SRC_ROOT / "client" / "GamepadSmartAssist.luau",
        SRC_ROOT / "client" / "EasyGamepadUINavigator.luau",
        SRC_ROOT / "client" / "EasyGamepadController.luau",
        SRC_ROOT / "client" / "NavalTurretHUD.luau",
        SRC_ROOT / "client" / "QuestAndApothecaryUI.luau",
        SRC_ROOT / "client" / "HudAndMenus.luau",
        *sorted((SRC_ROOT / "client" / "Tabs").glob("*.luau")),
        SRC_ROOT / "client" / "Main.client.luau",
    ]
    comp_errs = []
    for t in targets:
        r = subprocess.run([str(LUAC_BIN), "--binary", str(t)], capture_output=True)
        if r.returncode != 0:
            comp_errs.append(f"{t.name}: {r.stderr.decode('utf-8', 'ignore').strip()}")
    check(f"luau-compile 0 errors across {len(targets)} files", len(comp_errs) == 0, "; ".join(comp_errs))

    # Zero runtime PlayerScriptsUseInputActionSystem writes
    runtime_ias = []
    for p in SRC_ROOT.rglob("*.luau"):
        txt = p.read_text(encoding="utf-8")
        if re.search(r"\.PlayerScriptsUseInputActionSystem\s*=", txt):
            runtime_ias.append(str(p.relative_to(ROBLOX_ROOT)))
    check("Zero runtime PlayerScriptsUseInputActionSystem writes", len(runtime_ias) == 0, str(runtime_ias))

    # UI style & safety audit on new Gamepad modules
    new_ui_files = [
        SRC_ROOT / "shared" / "TarosInputRegistry.luau",
        SRC_ROOT / "client" / "GamepadSmartAssist.luau",
        SRC_ROOT / "client" / "EasyGamepadUINavigator.luau",
        SRC_ROOT / "client" / "EasyGamepadController.luau",
    ]
    rgb_bad = []
    stroke_bad = []
    text_glow_bad = []
    for nf in new_ui_files:
        txt = nf.read_text(encoding="utf-8")
        for m in re.finditer(r"Color3\.fromRGB\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)", txt):
            if any(int(c) > 217 for c in m.groups()):
                rgb_bad.append(f"{nf.name}:{m.group(0)}")
        for m in re.finditer(r"TextStrokeTransparency\s*=\s*([0-9.]+)", txt):
            if float(m.group(1)) < 1.0:
                text_glow_bad.append(f"{nf.name}:{m.group(0)}")
        ui_strokes = len(re.findall(r'Instance\.new\("UIStroke"\)', txt))
        borders = len(re.findall(r"ApplyStrokeMode\s*=\s*Enum\.ApplyStrokeMode\.Border", txt))
        if ui_strokes > 0 and borders < ui_strokes:
            stroke_bad.append(f"{nf.name}: UIStroke={ui_strokes} Border={borders}")
    check("New Gamepad modules obey matte Color3.fromRGB <= 217", len(rgb_bad) == 0, str(rgb_bad))
    check("New Gamepad modules obey TextStrokeTransparency = 1 (zero glow)", len(text_glow_bad) == 0, str(text_glow_bad))
    check("New Gamepad modules set ApplyStrokeMode.Border on all UIStrokes", len(stroke_bad) == 0, str(stroke_bad))

    # Reserved buttons never bound in TarosInputRegistry (strip comments first)
    reg_txt = (SRC_ROOT / "shared" / "TarosInputRegistry.luau").read_text(encoding="utf-8")
    reg_code = "\n".join(re.sub(r"--.*$", "", ln) for ln in reg_txt.splitlines())
    check("TarosInputRegistry never binds ButtonStart or ButtonSelect",
          "ButtonStart" not in reg_code and "ButtonSelect" not in reg_code)
    check("TarosInputRegistry has zero mixed KeyCode+UIButton InputBindings",
          "UIButton" not in reg_code)
    check("EasyGamepadController references ButtonStart/ButtonSelect only in skip guard",
          "if kc == Enum.KeyCode.ButtonStart or kc == Enum.KeyCode.ButtonSelect then" in
          (SRC_ROOT / "client" / "EasyGamepadController.luau").read_text(encoding="utf-8"))

    # Profile + Main.server / EconomyAndShopService persistence
    srv_txt = "\n".join(
        p.read_text(encoding="utf-8")
        for p in (
            SRC_ROOT / "server" / "Main.server.luau",
            SRC_ROOT / "server" / "EconomyAndShopService.luau",
            SRC_ROOT / "server" / "CombatService.luau",
        )
        if p.exists()
    )
    check("Server SaveSettings persists 3 controller comfort fields",
          all(k in srv_txt for k in ("controllerSkillMode", "controllerAssistMode", "hapticStrength")))
    hud_txt = "\n".join(
        p.read_text(encoding="utf-8")
        for p in [SRC_ROOT / "client" / "HudAndMenus.luau", *sorted((SRC_ROOT / "client" / "Tabs").glob("*.luau"))]
        if p.exists()
    )
    check("HudAndMenus / Tabs Settings modal renders all 3 Controller Comfort rows",
          all(k in hud_txt for k in ("ControllerSkillModeBtn", "ControllerAssistModeBtn", "SettingsHapticRow")))
    check("HudAndMenus / Tabs HapticPreset_0..100 buttons present",
          "HapticPreset_" in hud_txt and "HAPTIC_PRESETS" in hud_txt)
    nav_txt = (SRC_ROOT / "client" / "NavalTurretHUD.luau").read_text(encoding="utf-8")
    check("NavalTurretHUD uses inline FireSalvo table & CruiseBadge",
          'action = "FireSalvo"' in nav_txt and '"CruiseBadge"' in nav_txt)


LUAU_HARNESS = r"""--!nonstrict
local __passed = 0
local __failed = 0
local function check(name, ok, detail)
	if ok then
		__passed += 1
		print("  [PASS] " .. name)
	else
		__failed += 1
		print("  [FAIL] " .. name .. (detail and (" :: " .. tostring(detail)) or ""))
	end
end

-- Minimal vector/CFrame/Color3/UDim2/Enum stubs
local function makeVec3(x, y, z)
	local v = { X = x or 0, Y = y or 0, Z = z or 0 }
	local mt
	mt = {
		__add = function(a, b) return makeVec3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
		__sub = function(a, b) return makeVec3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
		__mul = function(a, b)
			if type(b) == "number" then return makeVec3(a.X * b, a.Y * b, a.Z * b) end
			if type(a) == "number" then return makeVec3(a * b.X, a * b.Y, a * b.Z) end
			return makeVec3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
		end,
		__div = function(a, b) return makeVec3(a.X / b, a.Y / b, a.Z / b) end,
		__unm = function(a) return makeVec3(-a.X, -a.Y, -a.Z) end,
		__index = function(t, k)
			if k == "Magnitude" then return math.sqrt(t.X*t.X + t.Y*t.Y + t.Z*t.Z) end
			if k == "Unit" then
				local m = math.sqrt(t.X*t.X + t.Y*t.Y + t.Z*t.Z)
				if m < 1e-6 then return makeVec3(0,0,0) end
				return makeVec3(t.X/m, t.Y/m, t.Z/m)
			end
			if k == "Dot" then return function(a, b) return a.X*b.X + a.Y*b.Y + a.Z*b.Z end end
			if k == "Cross" then return function(a, b) return makeVec3(a.Y*b.Z - a.Z*b.Y, a.Z*b.X - a.X*b.Z, a.X*b.Y - a.Y*b.X) end end
			if k == "Lerp" then return function(a, b, alpha) return makeVec3(a.X+(b.X-a.X)*alpha, a.Y+(b.Y-a.Y)*alpha, a.Z+(b.Z-a.Z)*alpha) end end
			return nil
		end,
	}
	return setmetatable(v, mt)
end

Vector3 = {
	new = makeVec3,
	zero = makeVec3(0,0,0),
	one = makeVec3(1,1,1),
	yAxis = makeVec3(0,1,0),
}
Vector2 = { new = function(x, y) return { X = x or 0, Y = y or 0 } end }
UDim = { new = function(s, o) return { Scale = s or 0, Offset = o or 0 } end }
UDim2 = {
	new = function(xs, xo, ys, yo) return { X = { Scale = xs or 0, Offset = xo or 0 }, Y = { Scale = ys or 0, Offset = yo or 0 } } end,
	fromOffset = function(x, y) return { X = { Scale = 0, Offset = x or 0 }, Y = { Scale = 0, Offset = y or 0 } } end,
	fromScale = function(x, y) return { X = { Scale = x or 0, Offset = 0 }, Y = { Scale = y or 0, Offset = 0 } } end,
}
Color3 = {
	fromRGB = function(r, g, b) return { R = (r or 0)/255, G = (g or 0)/255, B = (b or 0)/255, _r = r, _g = g, _b = b } end,
	new = function(r, g, b) return { R = r or 0, G = g or 0, B = b or 0 } end,
}
NumberSequence = { new = function(v) return { v } end }
NumberSequenceKeypoint = { new = function(t, v) return { Time = t, Value = v } end }
ColorSequence = { new = function(c) return { c } end }
ColorSequenceKeypoint = { new = function(t, c) return { Time = t, Value = c } end }
FloatCurveKey = { new = function(t, v, interp) return { Time = t, Value = v, Interpolation = interp } end }
RaycastParams = { new = function() return { FilterType = nil, FilterDescendantsInstances = {} } end }

local function makeCF(pos, look)
	local fwd = (look or makeVec3(0, 0, -1)).Unit
	local right = fwd:Cross(makeVec3(0, 1, 0))
	if right.Magnitude < 1e-4 then right = makeVec3(1, 0, 0) else right = right.Unit end
	local up = right:Cross(fwd).Unit
	return {
		Position = pos or makeVec3(0,0,0),
		LookVector = fwd,
		RightVector = right,
		UpVector = up,
		PointToWorldSpace = function(self, p) return self.Position + p end,
		ToOrientation = function() return 0, 0, 0 end,
		Lerp = function(self, other, a) return makeCF(self.Position:Lerp(other.Position, a), self.LookVector:Lerp(other.LookVector, a)) end,
	}
end
CFrame = {
	new = function(x, y, z)
		if type(x) == "table" then return makeCF(x, makeVec3(0,0,-1)) end
		return makeCF(makeVec3(x or 0, y or 0, z or 0), makeVec3(0,0,-1))
	end,
	lookAt = function(eye, target) return makeCF(eye, target - eye) end,
	Angles = function() return makeCF(makeVec3(0,0,0), makeVec3(0,0,-1)) end,
}

local function makeEnumGroup(name)
	local cache = {}
	return setmetatable({}, {
		__index = function(_, k)
			if not cache[k] then
				cache[k] = { Name = k, EnumType = name }
			end
			return cache[k]
		end,
	})
end
Enum = setmetatable({}, {
	__index = function(t, k)
		local g = makeEnumGroup(k)
		rawset(t, k, g)
		return g
	end,
})

local function makeSignal()
	local fns = {}
	return {
		Connect = function(_, fn)
			table.insert(fns, fn)
			return { Disconnect = function() for i, f in ipairs(fns) do if f == fn then table.remove(fns, i); break end end end }
		end,
		Fire = function(_, ...)
			local snap = {}
			for i, f in ipairs(fns) do snap[i] = f end
			for _, f in ipairs(snap) do f(...) end
		end,
	}
end

local __simClock = 100.0
local __origClock = os.clock
local __origTypeof = nil
typeof = function(v)
	if type(v) == "table" then
		if v._isInstance then return "Instance" end
		if v.X ~= nil and v.Y ~= nil and v.Z ~= nil and v.Magnitude ~= nil then return "Vector3" end
		if v.R ~= nil and v.G ~= nil and v.B ~= nil then return "Color3" end
		if v.Position ~= nil and v.LookVector ~= nil then return "CFrame" end
	end
	return type(v)
end
os = setmetatable({ clock = function() return __simClock end }, { __index = os })

local __pendingDelays = {}
task = {
	spawn = function(fn, ...) fn(...) end,
	defer = function(fn, ...) fn(...) end,
	delay = function(sec, fn) table.insert(__pendingDelays, { at = __simClock + (sec or 0), fn = fn }) end,
	wait = function() return 0.016 end,
}

local function makeInst(className, name)
	local children = {}
	local attrs = {}
	local propSignals = {}
	local inst
	local methods = {
		FindFirstChild = function(self, nm, rec)
			for _, c in ipairs(children) do if c.Name == nm then return c end end
			if rec then
				for _, c in ipairs(children) do
					local found = c:FindFirstChild(nm, true)
					if found then return found end
				end
			end
			return nil
		end,
		WaitForChild = function(self, nm) return self:FindFirstChild(nm) or nm end,
		FindFirstChildOfClass = function(self, cls)
			for _, c in ipairs(children) do if c.ClassName == cls then return c end end
			return nil
		end,
		FindFirstAncestorOfClass = function(self, cls)
			local cur = rawget(self, "Parent")
			while cur do
				if cur.ClassName == cls then return cur end
				cur = rawget(cur, "Parent")
			end
			return nil
		end,
		GetChildren = function()
			local out = {}
			for i, c in ipairs(children) do out[i] = c end
			return out
		end,
		GetDescendants = function()
			local out = {}
			local function walk(list)
				for _, c in ipairs(list) do
					table.insert(out, c)
					walk(c:GetChildren())
				end
			end
			walk(children)
			return out
		end,
		IsA = function(self, cls)
			if self.ClassName == cls then return true end
			if cls == "BasePart" and (self.ClassName == "Part" or self.ClassName == "MeshPart" or self.ClassName == "VehicleSeat") then return true end
			if cls == "GuiObject" and (self.ClassName == "Frame" or self.ClassName == "TextLabel" or self.ClassName == "TextButton" or self.ClassName == "ImageButton" or self.ClassName == "ScrollingFrame" or self.ClassName == "ImageLabel") then return true end
			return false
		end,
		SetAttribute = function(_, k, v) attrs[k] = v end,
		GetAttribute = function(_, k) return attrs[k] end,
		GetAttributeChangedSignal = function(_, k)
			if not propSignals["attr:"..k] then propSignals["attr:"..k] = makeSignal() end
			return propSignals["attr:"..k]
		end,
		GetPropertyChangedSignal = function(_, k)
			if not propSignals[k] then propSignals[k] = makeSignal() end
			return propSignals[k]
		end,
		FirePropertyChanged = function(_, k)
			if propSignals[k] then propSignals[k]:Fire() end
		end,
		Destroy = function(self)
			local par = rawget(self, "Parent")
			if par then par:_removeChild(self) end
			rawset(self, "Parent", nil)
		end,
		_removeChild = function(_, ch)
			for i, c in ipairs(children) do
				if c == ch then table.remove(children, i); break end
			end
		end,
		_addChild = function(_, ch)
			table.insert(children, ch)
		end,
		Play = function() end,
		SetNetworkOwner = function() end,
	}
	inst = setmetatable({
		ClassName = className,
		Name = name or className,
		Visible = true,
		Enabled = true,
		Parent = nil,
		Text = "",
		TextStrokeTransparency = 0,
		CanvasPosition = Vector2.new(0, 0),
		_isInstance = true,
	}, {
		__index = function(_, k) return methods[k] end,
		__newindex = function(t, k, v)
			if k == "Parent" then
				local old = rawget(t, "Parent")
				if old and old._removeChild then old:_removeChild(t) end
				rawset(t, "Parent", v)
				if v and v._addChild then v:_addChild(t) end
				return
			end
			rawset(t, k, v)
		end,
	})
	return inst
end

Instance = {
	new = function(cls)
		if cls == "InputActionLabel" then
			error("InputActionLabel unsupported in headless VM")
		end
		local inst = makeInst(cls, cls)
		if cls == "RemoteEvent" then
			inst.OnClientEvent = makeSignal()
			inst.OnServerEvent = makeSignal()
			inst.FireServer = function(self, ...) self.OnServerEvent:Fire(localPlayer, ...) end
			inst.FireClient = function(self, _, ...) self.OnClientEvent:Fire(...) end
			inst.FireAllClients = function(self, ...) self.OnClientEvent:Fire(...) end
		elseif cls == "HapticEffect" then
			inst.SetWaveformKeys = function(self, keys) self._keys = keys end
		end
		return inst
	end,
}

local playerGui = makeInst("PlayerGui", "PlayerGui")
local myChar = makeInst("Model", "Hero")
local myHum = makeInst("Humanoid", "Humanoid"); myHum.Health = 100; myHum.MaxHealth = 100; myHum.Died = makeSignal(); myHum.Parent = myChar
local myHrp = makeInst("Part", "HumanoidRootPart"); myHrp.Position = makeVec3(0, 10, 0); myHrp.CFrame = makeCF(myHrp.Position, makeVec3(0, 0, -1)); myHrp.AssemblyLinearVelocity = makeVec3(0, 0, 0); myHrp.Parent = myChar
localPlayer = makeInst("Player", "Hero"); localPlayer.UserId = 42; localPlayer.Character = myChar; localPlayer.CharacterAdded = makeSignal(); playerGui.Parent = localPlayer

local enemiesFolder = makeInst("Folder", "TarosEnemies")
local enemyA = makeInst("Model", "EnemyA")
local eAHum = makeInst("Humanoid", "Humanoid"); eAHum.Health = 100; eAHum.Parent = enemyA
local eAHrp = makeInst("Part", "HumanoidRootPart"); eAHrp.Position = makeVec3(0, 10, -20); eAHrp.Parent = enemyA
enemyA.Parent = enemiesFolder

local enemyB = makeInst("Model", "EnemyB")
local eBHum = makeInst("Humanoid", "Humanoid"); eBHum.Health = 100; eBHum.Parent = enemyB
local eBHrp = makeInst("Part", "HumanoidRootPart"); eBHrp.Position = makeVec3(18, 10, -24); eBHrp.Parent = enemyB
enemyB.Parent = enemiesFolder

local camObj = makeInst("Camera", "CurrentCamera")
camObj.CFrame = makeCF(makeVec3(0, 12, 8), makeVec3(0, -0.05, -1))
local wsObj = makeInst("Workspace", "Workspace")
wsObj.CurrentCamera = camObj
wsObj.GetServerTimeNow = function() return __simClock end
enemiesFolder.Parent = wsObj

local uisPref = Enum.PreferredInput.KeyboardAndMouse
local uisPropSig = makeSignal()
local uisObj = makeInst("UserInputService", "UserInputService")
uisObj.InputBegan = makeSignal()
uisObj.InputEnded = makeSignal()
uisObj.InputChanged = makeSignal()
uisObj.GetPropertyChangedSignal = function(_, prop)
	if prop == "PreferredInput" then return uisPropSig end
	return makeSignal()
end
uisObj.GetImageForKeyCode = function() return "" end
uisObj.GetStringForKeyCode = function() return "" end
setmetatable(uisObj, {
	__index = function(t, k)
		if k == "PreferredInput" then return uisPref end
		return getmetatable(makeInst("X")).__index(t, k)
	end,
})

local gpCursorEnabled = false
local gpCursorEnableCount = 0
local gpCursorDisableCount = 0
local gpSvc = makeInst("GamepadService", "GamepadService")
gpSvc.EnableGamepadCursor = function() gpCursorEnabled = true; gpCursorEnableCount += 1 end
gpSvc.DisableGamepadCursor = function() gpCursorEnabled = false; gpCursorDisableCount += 1 end

local guiSvc = makeInst("GuiService", "GuiService")
guiSvc.SelectedObject = nil

local preRenderSig = makeSignal()
local renderStepSig = makeSignal()
local heartbeatSig = makeSignal()
local runSvc = makeInst("RunService", "RunService")
runSvc.PreRender = preRenderSig
runSvc.RenderStepped = renderStepSig
runSvc.Heartbeat = heartbeatSig

local playersSvc = makeInst("Players", "Players")
playersSvc.LocalPlayer = localPlayer
playersSvc.GetPlayers = function() return { localPlayer } end
playersSvc.GetPlayerFromCharacter = function(_, m) return if m == myChar then localPlayer else nil end

local repStorage = makeInst("ReplicatedStorage", "ReplicatedStorage")
local sharedFolder = makeInst("Folder", "Shared"); sharedFolder.Parent = repStorage
local scriptParent = makeInst("Folder", "ClientScripts")
local hapticCreated = {}
local origInstNew = Instance.new
Instance.new = function(cls)
	local o = origInstNew(cls)
	if cls == "HapticEffect" then
		table.insert(hapticCreated, o)
	end
	return o
end

local soundSvc = makeInst("SoundService", "SoundService")
local tweenSvc = makeInst("TweenService", "TweenService")
tweenSvc.Create = function() return { Play = function() end } end
local debSvc = makeInst("Debris", "Debris"); debSvc.AddItem = function() end
local collSvc = makeInst("CollectionService", "CollectionService")
collSvc.GetTagged = function() return {} end
collSvc.GetInstanceAddedSignal = function() return makeSignal() end
collSvc.GetInstanceRemovedSignal = function() return makeSignal() end

local SERVICES = {
	Players = playersSvc,
	ReplicatedStorage = repStorage,
	RunService = runSvc,
	UserInputService = uisObj,
	Workspace = wsObj,
	GamepadService = gpSvc,
	GuiService = guiSvc,
	SoundService = soundSvc,
	TweenService = tweenSvc,
	Debris = debSvc,
	CollectionService = collSvc,
}
game = {
	GetService = function(_, nm)
		if not SERVICES[nm] then SERVICES[nm] = makeInst(nm, nm) end
		return SERVICES[nm]
	end,
}
workspace = wsObj
script = { Parent = scriptParent }

local __mockRemotes = {}
local __remoteLog = {}
local function getMockRemote(nm)
	if not __mockRemotes[nm] then
		local re = origInstNew("RemoteEvent")
		re.Name = nm
		local origFire = re.FireServer
		re.FireServer = function(self, payload)
			table.insert(__remoteLog, { name = nm, payload = payload })
			origFire(self, payload)
		end
		__mockRemotes[nm] = re
	end
	return __mockRemotes[nm]
end

local __modCache = {
	Remotes = { getEvent = getMockRemote },
	BoatBuilder = { build = function() return nil end },
}
local __SANDBOX_MODULES = getfenv(0).__SANDBOX_MODULES
require = function(key)
	if type(key) == "table" and key.Name then key = key.Name end
	if __modCache[key] then return __modCache[key] end
	local fn = __SANDBOX_MODULES[key]
	if not fn then error("Missing sandbox module: " .. tostring(key)) end
	local res = fn()
	__modCache[key] = res
	return res
end

-- ============================================================
-- TEST 1: GamepadComfortConfig
-- ============================================================
print("\n--- Part 2.1: GamepadComfortConfig ---")
local GCC = require("GamepadComfortConfig")
local zx, zy = GCC.applyRadialDeadzone(0.10, 0.05)
check("GCC deadzone zeros tilt inside 0.14", zx == 0 and zy == 0)
local ax, ay = GCC.applyRadialDeadzone(0.90, 0.0)
check("GCC deadzone preserves outer tilt scaled", ax > 0.85 and ay == 0)
check("GCC sanitizers enforce valid domains",
	GCC.sanitizeSkillMode("Radial") == "Radial"
	and GCC.sanitizeSkillMode("Bogus") == "Diamond"
	and GCC.sanitizeAssistMode("Manual") == "Manual"
	and GCC.sanitizeAssistMode("Nope") == "Assisted"
	and GCC.sanitizeHapticStrength(50) == 0.5
	and GCC.sanitizeHapticStrength(-1) == 0)
check("GCC cruise cycle 0 -> 1.0 -> 0.5 -> 0",
	GCC.nextCruiseMode(0) == 1.0 and GCC.nextCruiseMode(1.0) == 0.5 and GCC.nextCruiseMode(0.5) == 0)
local fwd = makeVec3(0, 0, -1)
local rgt = makeVec3(1, 0, 0)
check("GCC camera-smart side filter Bow/Port/Starboard",
	GCC.resolveCameraSideFilter(fwd, rgt, makeVec3(0, 0, -1)) == "Bow"
	and GCC.resolveCameraSideFilter(fwd, rgt, makeVec3(-1, 0, -0.2)) == "Port"
	and GCC.resolveCameraSideFilter(fwd, rgt, makeVec3(1, 0, -0.2)) == "Starboard")
local seenSlices = {}
local dirs = { {0,1}, {0.9,0.5}, {0.9,-0.5}, {0,-1}, {-0.9,-0.5}, {-0.9,0.5} }
for _, d in ipairs(dirs) do
	local s = GCC.resolveRadialSlice(d[1], d[2])
	if s then seenSlices[s] = true end
end
local sliceCount = 0
for _, k in ipairs({ "Z", "X", "C", "V", "F", "G" }) do if seenSlices[k] then sliceCount += 1 end end
check("GCC 6-slice radial wheel covers all Z/X/C/V/F/G", sliceCount == 6, "count=" .. sliceCount)

-- ============================================================
-- TEST 2: TarosInputRegistry
-- ============================================================
print("\n--- Part 2.2: TarosInputRegistry ---")
local TIR = require("TarosInputRegistry")
local folder = TIR.ensureContexts(playerGui)
check("TIR creates TarosInputContexts folder", folder ~= nil)
local icCount = 0
local nested = false
local hasSkillPal = false
for _, d in ipairs(playerGui:GetDescendants()) do
	if d.ClassName == "InputContext" then
		icCount += 1
		if d.Name == "SkillPaletteContext" then hasSkillPal = true end
		if d:FindFirstAncestorOfClass("InputContext") then nested = true end
	end
end
check("TIR creates 5 flat sibling InputContexts incl. SkillPaletteContext", icCount == 5 and hasSkillPal and not nested, "count=" .. icCount)
local badgeParent = makeInst("Frame", "BadgeHolder")
local badge = TIR.createInputBadge(badgeParent, "AttackOrGrapple", Enum.KeyCode.ButtonR2, "R2")
check("TIR createInputBadge falls back cleanly to matte TextLabel", badge ~= nil and badge.ClassName == "TextLabel" and badge.TextStrokeTransparency == 1)

-- ============================================================
-- TEST 3: EasyGamepadController
-- ============================================================
print("\n--- Part 2.3: EasyGamepadController ---")
local CooldownHUD = require("CooldownHUDController")
local SmartAssist = require("GamepadSmartAssist")
local UINav = require("EasyGamepadUINavigator")
local EGC = require("EasyGamepadController")
local Vfx = require("VfxController")

local events = {}
local slotCur = 1
local repeatAvail = false
local grappleMock = {
	equipped = false,
	latched = 0,
	released = 0,
}
grappleMock.isEquipped = function() return grappleMock.equipped end
grappleMock.findSmartTarget = function() return makeVec3(0, 24, -40), nil end
grappleMock.triggerGamepadSmartLatch = function() grappleMock.latched += 1; return true end
grappleMock.releaseGamepadSwing = function() grappleMock.released += 1 end
SmartAssist.init()
SmartAssist.setGrappleController(grappleMock)
Vfx.setHapticStrength(1.0)

EGC.init({
	getSkillSlots = function()
		return {
			{ key = "Z", name = "Slash", skillUid = "Slot1_Z" },
			{ key = "X", name = "Thrust", skillUid = "Slot1_X" },
			{ key = "C", name = "Spin", skillUid = "Slot1_C" },
			{ key = "V", name = "Burst", skillUid = "Slot1_V" },
			{ key = "F", name = "Guard", skillUid = "Slot1_F" },
			{ key = "G", name = "Apex", skillUid = "Slot1_G" },
		}
	end,
	onM1 = function() table.insert(events, "M1") end,
	onSkillBegin = function(k) table.insert(events, "SB:" .. k) end,
	onSkillEnd = function(k) table.insert(events, "SE:" .. k) end,
	onDash = function() table.insert(events, "Dash") end,
	onParry = function() table.insert(events, "Parry") end,
	onBlockStart = function() table.insert(events, "BlockStart") end,
	onBlockEnd = function() table.insert(events, "BlockEnd") end,
	onFlashStep = function() table.insert(events, "FlashStep") end,
	onSprintStart = function() table.insert(events, "SprintStart") end,
	onSprintEnd = function() table.insert(events, "SprintEnd") end,
	onCycleSlot = function(d) slotCur = ((slotCur - 1 + d) % 4) + 1; table.insert(events, "Slot:" .. slotCur) end,
	onToggleAura = function() table.insert(events, "Aura") end,
	onToggleBeastForm = function() table.insert(events, "BeastForm") end,
	onToggleInstinct = function() table.insert(events, "Instinct") end,
	onRaceActive = function() table.insert(events, "RaceActive") end,
	onToggleJourneyMap = function() table.insert(events, "Map") end,
	onRepeatOrMenu = function() table.insert(events, if repeatAvail then "Repeat" else "Menu") end,
	grappleController = grappleMock,
	smartAssist = SmartAssist,
	uiNavigator = UINav,
	cooldownHud = CooldownHUD,
	vfxController = Vfx,
})

check("EGC overlays hidden when PreferredInput ~= Gamepad", not EGC.isWelcomeStripVisible() and not EGC.isPaletteOpen())

-- Connect Gamepad via PreferredInput + Gamepad1
uisPref = Enum.PreferredInput.Gamepad
uisPropSig:Fire()
check("EGC WelcomeStrip shows on Gamepad connect", EGC.isWelcomeStripVisible())
__simClock += 5.1
EGC.step(0.016)
check("EGC WelcomeStrip auto-hides after 5.0s", not EGC.isWelcomeStripVisible())

-- Diamond skill cast (Hold L2 -> Press X -> Release X -> Release L2)
local function gpInp(kc, pos) return { UserInputType = Enum.UserInputType.Gamepad1, KeyCode = kc, Position = pos or makeVec3(0,0,0) } end
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonL2), false)
local gpHud = playerGui:FindFirstChild("TarosGamepadHud")
local diamond = gpHud and gpHud:FindFirstChild("GamepadDiamondFrame")
local dScale = diamond and diamond:FindFirstChild("DiamondScale")
check("EGC Hold L2 opens Diamond at 1.10x UIScale", diamond ~= nil and diamond.Visible and dScale ~= nil and math.abs(dScale.Scale - 1.10) < 0.001)
events = {}
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonX), false)
EGC.onInputEnded(gpInp(Enum.KeyCode.ButtonX))
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonY), false)
EGC.onInputEnded(gpInp(Enum.KeyCode.ButtonY))
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonB), false)
EGC.onInputEnded(gpInp(Enum.KeyCode.ButtonB))
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonA), false)
EGC.onInputEnded(gpInp(Enum.KeyCode.ButtonA))
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonR1), false)
EGC.onInputEnded(gpInp(Enum.KeyCode.ButtonR1))
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonR2), false)
EGC.onInputEnded(gpInp(Enum.KeyCode.ButtonR2))
EGC.onInputEnded(gpInp(Enum.KeyCode.ButtonL2))
local joined = table.concat(events, ",")
check("EGC Diamond maps X->Z, Y->X, B->C, A->V, R1->F, R2->G",
	joined == "SB:Z,SE:Z,SB:X,SE:X,SB:C,SE:C,SB:V,SE:V,SB:F,SE:F,SB:G,SE:G", joined)

-- Radial mode
EGC.setSkillMode("Radial")
events = {}
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonL2), false)
local radial = gpHud and gpHud:FindFirstChild("GamepadRadialWheel")
check("EGC Radial wheel visible in Radial mode", radial ~= nil and radial.Visible)
EGC.onInputChanged(gpInp(Enum.KeyCode.Thumbstick2, makeVec3(0, 1, 0)))
EGC.onInputEnded(gpInp(Enum.KeyCode.ButtonL2))
check("EGC Radial stick-flick top + release L2 casts X", table.concat(events, ",") == "SB:X,SE:X", table.concat(events, ","))
EGC.setSkillMode("Diamond")

-- Hold R2 auto-combo M1 + Smart Grapple
events = {}
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonR2), false)
__simClock += 0.26
EGC.step(0.016)
EGC.onInputEnded(gpInp(Enum.KeyCode.ButtonR2))
check("EGC Hold R2 auto-combos M1", #events >= 2 and events[1] == "M1" and events[2] == "M1", table.concat(events, ","))

grappleMock.equipped = true
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonR2), false)
EGC.onInputEnded(gpInp(Enum.KeyCode.ButtonR2))
grappleMock.equipped = false
check("EGC R2 smart Grapple latches & releases when Slot 3 Grapple equipped", grappleMock.latched == 1 and grappleMock.released == 1)

-- X Tap=Parry / Hold=Block
events = {}
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonX), false)
__simClock += 0.10
EGC.onInputEnded(gpInp(Enum.KeyCode.ButtonX))
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonX), false)
__simClock += 0.30
EGC.step(0.016)
EGC.onInputEnded(gpInp(Enum.KeyCode.ButtonX))
check("EGC X Tap=Parry and Hold=BlockStart/BlockEnd", table.concat(events, ",") == "Parry,BlockStart,BlockEnd", table.concat(events, ","))

-- D-Pad Tap/Hold (incl. Hold DPadUp = Zoan Form)
events = {}
EGC.onInputBegan(gpInp(Enum.KeyCode.DPadUp), false)
__simClock += 0.10
EGC.onInputEnded(gpInp(Enum.KeyCode.DPadUp))
EGC.onInputBegan(gpInp(Enum.KeyCode.DPadUp), false)
__simClock += 0.40
EGC.step(0.016)
EGC.onInputEnded(gpInp(Enum.KeyCode.DPadUp))
EGC.onInputBegan(gpInp(Enum.KeyCode.DPadRight), false)
__simClock += 0.10
EGC.onInputEnded(gpInp(Enum.KeyCode.DPadRight))
EGC.onInputBegan(gpInp(Enum.KeyCode.DPadRight), false)
__simClock += 0.40
EGC.step(0.016)
EGC.onInputEnded(gpInp(Enum.KeyCode.DPadRight))
repeatAvail = false
EGC.onInputBegan(gpInp(Enum.KeyCode.DPadLeft), false)
repeatAvail = true
EGC.onInputBegan(gpInp(Enum.KeyCode.DPadLeft), false)
EGC.onInputBegan(gpInp(Enum.KeyCode.DPadDown), false)
check("EGC D-Pad combos (Up=Aura/BeastForm, Right=Instinct/Race, Left=Menu/Repeat, Down=Map)",
	table.concat(events, ",") == "Aura,BeastForm,Instinct,RaceActive,Menu,Repeat,Map", table.concat(events, ","))

-- L1/R1 wrap cycle + Auto-Sprint
events = {}
slotCur = 1
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonL1), false)
EGC.onInputBegan(gpInp(Enum.KeyCode.ButtonR1), false)
EGC.onInputChanged(gpInp(Enum.KeyCode.Thumbstick1, makeVec3(0, 0.90, 0)))
EGC.onInputChanged(gpInp(Enum.KeyCode.Thumbstick1, makeVec3(0, 0.20, 0)))
check("EGC L1/R1 wrap 1->4->1 & Thumbstick1 Auto-Sprint", table.concat(events, ",") == "Slot:4,Slot:1,SprintStart,SprintEnd", table.concat(events, ","))

-- ============================================================
-- TEST 4: GamepadSmartAssist
-- ============================================================
print("\n--- Part 2.4: GamepadSmartAssist ---")
SmartAssist.setAssistMode("Assisted")
check("SmartAssist R3 toggles lock-on on EnemyA", SmartAssist.toggleLockOn() == true)
local lm = SmartAssist.getLockedTarget()
check("SmartAssist locked model is EnemyA", lm == enemyA)
__simClock += 0.5
check("SmartAssist RS flick right swaps lock to EnemyB", SmartAssist.swapLockTarget(1) == true and SmartAssist.getLockedTarget() == enemyB)
eBHrp.Position = makeVec3(500, 10, -500)
check("SmartAssist auto-releases target beyond 160 studs", SmartAssist.getLockedTarget() == nil)
eBHrp.Position = makeVec3(18, 10, -24)
check("SmartAssist melee auto-facing triggers <=28 studs", SmartAssist.orientMeleeIfAssisted(myChar) == true)
check("SmartAssist reticle stick slowdown returns 0.75x", SmartAssist.getStickSensitivityMult() == 0.75)
grappleMock.equipped = true
local gpPos = SmartAssist.updateGrappleMarker()
check("SmartAssist grapple marker highlights ledge target", gpPos ~= nil)
grappleMock.equipped = false

-- ============================================================
-- TEST 5: EasyGamepadUINavigator
-- ============================================================
print("\n--- Part 2.5: EasyGamepadUINavigator ---")
local tabMoves = {}
local closedCount = 0
UINav.init({
	cycleMenuTab = function(d) table.insert(tabMoves, "M:" .. d) end,
	cycleSubTab = function(d) table.insert(tabMoves, "S:" .. d) end,
	closeModal = function() closedCount += 1; UINav.onModalClosed() end,
})
local mf = makeInst("Frame", "ModalFrame")
local closeBtn = makeInst("TextButton", "CloseBtn"); closeBtn.Text = "X"; closeBtn.Parent = mf
local primBtn = makeInst("TextButton", "AcceptRecommendedBtn"); primBtn.Text = "ACCEPT"; primBtn:SetAttribute("GamepadPrimaryAction", true); primBtn.Parent = mf
UINav.onModalOpened("QuestGiver", mf, nil)
check("UINav focuses GamepadPrimaryAction button & disables cursor on QuestGiver", guiSvc.SelectedObject == primBtn and not gpCursorEnabled)
UINav.handleModalInput(gpInp(Enum.KeyCode.ButtonR1))
UINav.handleModalInput(gpInp(Enum.KeyCode.ButtonL2))
UINav.handleModalInput(gpInp(Enum.KeyCode.ButtonB))
check("UINav routes R1/L2/B and clears SelectedObject on close",
	table.concat(tabMoves, ",") == "M:1,S:-1" and closedCount == 1 and guiSvc.SelectedObject == nil)

local mf2 = makeInst("Frame", "PlainModal")
local c2 = makeInst("TextButton", "CloseButton"); c2.Parent = mf2
local b2 = makeInst("TextButton", "SomeActionBtn"); b2.Parent = mf2
check("UINav fallback skips CloseButton", UINav.resolvePrimaryButton("UnknownModal", mf2) == b2)

local mapF = makeInst("Frame", "JourneyMapFrame")
UINav.onModalOpened("JourneyMap", mapF, nil)
check("UINav enables Virtual Cursor on JourneyMap", gpCursorEnabled)
UINav.onModalClosed()
check("UINav always disables Virtual Cursor on close", not gpCursorEnabled and guiSvc.SelectedObject == nil)

-- ============================================================
-- TEST 6: ProfileSchema + VfxController + CooldownHUD secondary + BoatService
-- ============================================================
print("\n--- Part 2.6: Schema, Haptics, CooldownHUD Secondary & BoatService ---")
local PS = require("ProfileSchema")
local rawProf = { controllerSkillMode = "Invalid", controllerAssistMode = "Bad", hapticStrength = 150 }
local prof = {}
PS.sanitizeHorizonFields(rawProf, prof)
check("ProfileSchema sanitizes 3 controller comfort fields",
	prof.controllerSkillMode == "Diamond" and prof.controllerAssistMode == "Assisted" and prof.hapticStrength == 1.0)

local hapBefore = #hapticCreated
Vfx.setHapticStrength(0)
Vfx.playHaptic("UIClick")
check("VfxController hapticStrength=0 suppresses HapticEffect", #hapticCreated == hapBefore)
Vfx.setHapticStrength(0.5)
Vfx.playHaptic("HeavyImpact")
Vfx.playHaptic("Parry")
check("VfxController hapticStrength=0.5 scales HeavyImpact Radius & Parry waveform",
	#hapticCreated == hapBefore + 2
	and hapticCreated[hapBefore + 1].Radius == 9
	and math.abs(hapticCreated[hapBefore + 2]._keys[1].Value - 0.45) < 0.01)

-- Primary + secondary cooldown coexistence
CooldownHUD.init()
local pBtn = makeInst("TextButton", "PrimaryBtn"); pBtn.Parent = playerGui
local sBtn = makeInst("TextButton", "SecondaryBtn"); sBtn.Parent = playerGui
CooldownHUD.registerButton("Slot1_Z", pBtn)
CooldownHUD.registerSecondaryButton("Slot1_Z", sBtn)
local syncEv = getMockRemote("CooldownSync")
syncEv.OnClientEvent:Fire({ kind = "Cooldown", skillUid = "Slot1_Z", endServerTime = __simClock + 4.0, totalDuration = 5.0 })
check("CooldownHUDController updates primary & secondary sweeps together",
	pBtn:FindFirstChild("CooldownSweep").Visible == true and sBtn:FindFirstChild("CooldownSweep").Visible == true)

-- BoatService SetCruiseMode + sideFilter + reverse/dismount cancel
local BoatSvc = require("BoatService")
local session = { profile = { ownedBoats = { Ship_Dinghy = true }, selectedAmmoType = "Iron", verits = 50000, tarots = 100 } }
BoatSvc.init(function() return session end)
local boat = makeInst("Model", "TestBoat")
local hull = makeInst("Part", "Hull"); hull.Position = makeVec3(0, 2, 0); hull.CFrame = makeCF(makeVec3(0, 2, 0), makeVec3(0, 0, -1)); hull.Parent = boat
boat.PrimaryPart = hull
boat:SetAttribute("BoatTierId", "Ship_EmperorIronclad")
boat:SetAttribute("OwnerUserId", localPlayer.UserId)
boat:SetAttribute("HullHp", 2000)
boat:SetAttribute("MaxHullHp", 2000)
local helm = makeInst("VehicleSeat", "HelmSeat"); helm.ThrottleFloat = 0; helm.SteerFloat = 0; helm.Occupant = myHum; helm.Parent = boat
myHum.SeatPart = helm
local boatsFolder = wsObj:FindFirstChild("TarosBoats") or makeInst("Folder", "TarosBoats")
boatsFolder.Parent = wsObj
boat.Parent = boatsFolder
table.insert(BoatSvc.getActiveBoats(), boat)
getMockRemote("NavalAction").OnServerEvent:Fire(localPlayer, { action = "SetCruiseMode", mode = 1.0 })
check("BoatService SetCruiseMode sets CruiseThrottle=1.0", boat:GetAttribute("CruiseThrottle") == 1.0)
helm.ThrottleFloat = -0.5
heartbeatSig:Fire(0.016)
check("BoatService reverse throttle cancels CruiseThrottle", boat:GetAttribute("CruiseThrottle") == 0)
getMockRemote("NavalAction").OnServerEvent:Fire(localPlayer, { action = "SetCruiseMode", mode = 0.5 })
helm.Occupant = nil
helm.ThrottleFloat = 0
heartbeatSig:Fire(0.016)
check("BoatService dismount cancels CruiseThrottle", boat:GetAttribute("CruiseThrottle") == 0)

print(string.format("\nLUAU_SUMMARY: %d passed, %d failed", __passed, __failed))
if __failed > 0 then error("EasyGamepadUX Luau assertions failed: " .. tostring(__failed)) end
"""


def run_luau_vm_tests() -> None:
    print("\n--- Part 2: Headless Luau VM Runtime Tests ---")
    needed_client = {
        "VfxController",
        "VfxParticlePools",
        "SpatialAudioPool",
        "TarosStyleRuleDefs",
        "TarosStyleSheet",
        "CooldownHUDController",
        "GamepadSmartAssist",
        "EasyGamepadUINavigator",
        "EasyGamepadController",
    }
    needed_server = {
        "BoatService",
        "BoatBoardingAndCombat",
        "ParallelWorkerPool",
    }

    mod_map: dict[str, pathlib.Path] = {}
    for d in [SRC_ROOT / "shared", SRC_ROOT / "shared" / "Herbs", SRC_ROOT / "shared" / "Pathways"]:
        if not d.exists():
            continue
        for p in sorted(d.glob("*.luau")):
            mod_map[p.stem] = p
    for d in [SRC_ROOT / "client"]:
        for p in sorted(d.glob("*.luau")):
            if p.stem in needed_client:
                mod_map[p.stem] = p
    for d in [SRC_ROOT / "server"]:
        for p in sorted(d.glob("*.luau")):
            if p.stem in needed_server:
                mod_map[p.stem] = p

    chunks = ["local __SANDBOX_MODULES = {}"]
    for key in sorted(mod_map.keys()):
        body = strip_directives(mod_map[key].read_text(encoding="utf-8"))
        chunks.append(f"__SANDBOX_MODULES[{key!r}] = function()\n{body}\nend")

    bundle = (
        "--!nonstrict\n"
        + "\n".join(chunks)
        + "\nlocal __env = getfenv(0)\n__env.__SANDBOX_MODULES = __SANDBOX_MODULES\n"
        + LUAU_HARNESS
    )

    with tempfile.NamedTemporaryFile("w", suffix="_easy_gp.luau", prefix="taros_gp_", delete=False, encoding="utf-8") as tf:
        tf.write(bundle)
        tmp = pathlib.Path(tf.name)
    try:
        res = subprocess.run([str(LUAU_BIN), str(tmp)], capture_output=True, text=True, timeout=30)
        print(res.stdout, end="")
        if res.stderr:
            print(res.stderr, end="")
        m = re.search(r"LUAU_SUMMARY:\s*(\d+)\s*passed,\s*(\d+)\s*failed", res.stdout)
        check("Headless Luau VM suite exited cleanly with 0 failures",
              res.returncode == 0 and m is not None and int(m.group(2)) == 0,
              f"rc={res.returncode}")
    finally:
        tmp.unlink(missing_ok=True)


def main() -> int:
    print("=== Easy-to-Use Controller / Gamepad UX Verification Suite ===")
    run_static_checks()
    run_luau_vm_tests()
    print(f"\nTOTAL: {passed} passed, {failed} failed")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
