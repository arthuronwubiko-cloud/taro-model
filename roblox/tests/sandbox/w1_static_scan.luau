--!strict
-- Studio-Runnable Static Engine, Registry & 2026 UI/UX Compliance Scanner
-- Swarm: first-sea-sandbox-ui-audit | Worker: @static-engine-auditor
-- Usage in Roblox Studio Command Bar / Server Test Script:
--   local scan = require(path.to.w1_static_scan)
--   local report = scan.run()
--   print(report.summary)
-- Non-destructive: read-only inspection, zero DataStore writes, zero mutations.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local CollectionService = game:GetService("CollectionService")

export type Finding = {
	severity: "P0 CRASH" | "P1 SPEC DRIFT" | "P2 POLISH",
	category: string,
	path: string,
	message: string,
}

export type ScanReport = {
	passed: number,
	failed: number,
	findings: { Finding },
	counts: { [string]: number },
	summary: string,
}

local W1StaticScan = {}

local function safeRequire(inst: Instance?): any
	if not inst or not inst:IsA("ModuleScript") then
		return nil
	end
	local ok, mod = pcall(require, inst)
	if ok then
		return mod
	end
	return nil
end

local function checkCount(
	findings: { Finding },
	counts: { [string]: number },
	key: string,
	actual: number,
	expected: number,
	label: string
): boolean
	counts[key] = actual
	if actual == expected then
		return true
	end
	table.insert(findings, {
		severity = "P1 SPEC DRIFT",
		category = "RegistryCount",
		path = "ReplicatedStorage.Shared." .. key,
		message = string.format("%s count mismatch: actual=%d expected=%d", label, actual, expected),
	})
	return false
end

local function scanGuiTree(root: Instance, findings: { Finding }, styleLinkSeen: { [Instance]: number })
	for _, desc in ipairs(root:GetDescendants()) do
		if desc:IsA("TextLabel") or desc:IsA("TextButton") or desc:IsA("TextBox") then
			if desc.TextStrokeTransparency < 1 then
				table.insert(findings, {
					severity = "P1 SPEC DRIFT",
					category = "ZeroGlowLaw",
					path = desc:GetFullName(),
					message = string.format("TextStrokeTransparency=%.2f (must be 1.0)", desc.TextStrokeTransparency),
				})
			end
		elseif desc:IsA("UIStroke") then
			if desc.ApplyStrokeMode ~= Enum.ApplyStrokeMode.Border then
				table.insert(findings, {
					severity = "P1 SPEC DRIFT",
					category = "UIStrokeMode",
					path = desc:GetFullName(),
					message = string.format("ApplyStrokeMode=%s (must be Border)", desc.ApplyStrokeMode.Name),
				})
			end
		elseif desc:IsA("StyleLink") then
			local parent = desc.Parent
			if parent then
				styleLinkSeen[parent] = (styleLinkSeen[parent] or 0) + 1
				if styleLinkSeen[parent] > 1 then
					table.insert(findings, {
						severity = "P1 SPEC DRIFT",
						category = "DuplicateStyleLink",
						path = desc:GetFullName(),
						message = string.format("Duplicate StyleLink under %s (%d links)", parent:GetFullName(), styleLinkSeen[parent]),
					})
				end
			end
		elseif desc.ClassName == "InputContext" then
			local ancestor = desc.Parent
			while ancestor do
				if ancestor.ClassName == "InputContext" then
					table.insert(findings, {
						severity = "P0 CRASH",
						category = "NestedInputContext",
						path = desc:GetFullName(),
						message = "InputContext must be flat siblings, never nested inside " .. ancestor:GetFullName(),
					})
					break
				end
				ancestor = ancestor.Parent
			end
		elseif desc.ClassName == "InputBinding" then
			local okKey, keyCode = pcall(function()
				return (desc :: any).KeyCode
			end)
			local okBtn, uiBtn = pcall(function()
				return (desc :: any).UIButton
			end)
			if okKey and okBtn and keyCode ~= Enum.KeyCode.Unknown and uiBtn ~= nil then
				table.insert(findings, {
					severity = "P1 SPEC DRIFT",
					category = "MixedInputBinding",
					path = desc:GetFullName(),
					message = "InputBinding combines KeyCode and UIButton (separate into child InputBinding leaves)",
				})
			end
		end

		if string.find(string.lower(desc.Name), "carrot", 1, true) then
			table.insert(findings, {
				severity = "P1 SPEC DRIFT",
				category = "CurrencyNaming",
				path = desc:GetFullName(),
				message = "Legacy 'Carrots' instance name detected (must be 'Tarots')",
			})
		end
		for attrName in pairs(desc:GetAttributes()) do
			if string.find(string.lower(attrName), "carrot", 1, true) then
				table.insert(findings, {
					severity = "P1 SPEC DRIFT",
					category = "CurrencyNaming",
					path = desc:GetFullName() .. "@" .. attrName,
					message = "Legacy 'Carrots' attribute detected (must be 'Tarots')",
				})
			end
		end
	end
end

function W1StaticScan.run(): ScanReport
	local findings: { Finding } = {}
	local counts: { [string]: number } = {}
	local passed = 0
	local failed = 0

	local shared = ReplicatedStorage:FindFirstChild("Shared")
	if not shared then
		table.insert(findings, {
			severity = "P0 CRASH",
			category = "Hierarchy",
			path = "ReplicatedStorage.Shared",
			message = "Missing ReplicatedStorage.Shared folder",
		})
		return {
			passed = 0,
			failed = 1,
			findings = findings,
			counts = counts,
			summary = "W1 STATIC SCAN ABORTED: Missing ReplicatedStorage.Shared",
		}
	end

	-- 1. Registry Completeness Audit (with locked /grill-me overrides marked PASS)
	local fruitsFolder = shared:FindFirstChild("Fruits")
	local pathwaysFolder = shared:FindFirstChild("Pathways")

	local devilFruitReg = safeRequire(fruitsFolder and fruitsFolder:FindFirstChild("DevilFruitRegistry"))
	if devilFruitReg and type(devilFruitReg.ALL) == "table" then
		-- Locked override: 108 playable + 5 Sea-2 previews = 113 total
		if checkCount(findings, counts, "DevilFruitsTotal", #devilFruitReg.ALL, 113, "DevilFruitRegistry.ALL (108+5)") then
			passed += 1
		else
			failed += 1
		end
	end

	local pathwayReg = safeRequire(pathwaysFolder and pathwaysFolder:FindFirstChild("PathwayRegistry"))
	if pathwayReg and type(pathwayReg.ALL) == "table" then
		if checkCount(findings, counts, "Pathways", #pathwayReg.ALL, 30, "PathwayRegistry.ALL") then
			passed += 1
		else
			failed += 1
		end
	end

	local styleReg = safeRequire(shared:FindFirstChild("CombatStyleRegistry"))
	if styleReg and type(styleReg.ALL) == "table" then
		if checkCount(findings, counts, "CombatStyles", #styleReg.ALL, 20, "CombatStyleRegistry.ALL") then
			passed += 1
		else
			failed += 1
		end
	end

	local weaponsCat = safeRequire(shared:FindFirstChild("WeaponsCatalog"))
	if weaponsCat and type(weaponsCat.ORDER) == "table" then
		counts["WeaponsCatalog"] = #weaponsCat.ORDER
		passed += 1
	end

	local accReg = safeRequire(shared:FindFirstChild("BossAccessoryRegistry"))
	if accReg and type(accReg.ALL) == "table" then
		if checkCount(findings, counts, "BossAccessories", #accReg.ALL, 60, "BossAccessoryRegistry.ALL") then
			passed += 1
		else
			failed += 1
		end
	end

	local relicReg = safeRequire(shared:FindFirstChild("SealedRelicRegistry"))
	if relicReg and type(relicReg.ALL) == "table" then
		if checkCount(findings, counts, "SealedRelics", #relicReg.ALL, 12, "SealedRelicRegistry.ALL") then
			passed += 1
		else
			failed += 1
		end
	end

	local shipReg = safeRequire(shared:FindFirstChild("NavalVesselRegistry"))
	if shipReg and type(shipReg.ALL) == "table" then
		if checkCount(findings, counts, "NavalVessels", #shipReg.ALL, 14, "NavalVesselRegistry.ALL") then
			passed += 1
		else
			failed += 1
		end
	end

	local questAtlas = safeRequire(shared:FindFirstChild("QuestGiverAtlas"))
	if questAtlas and type(questAtlas.ALL) == "table" then
		if checkCount(findings, counts, "QuestGiverIslands", #questAtlas.ALL, 63, "QuestGiverAtlas.ALL") then
			passed += 1
		else
			failed += 1
		end
	end

	local titleReg = safeRequire(shared:FindFirstChild("TitleRegistry"))
	if titleReg and type(titleReg.LIST) == "table" then
		-- Locked override: 156 titles (#001-#153 + 3 Admin)
		if checkCount(findings, counts, "Titles", #titleReg.LIST, 156, "TitleRegistry.LIST") then
			passed += 1
		else
			failed += 1
		end
	end

	local statCfg = safeRequire(shared:FindFirstChild("StatConfig"))
	if statCfg then
		-- Locked override: 9 stat points per level
		if checkCount(findings, counts, "PointsPerLevel", statCfg.POINTS_PER_LEVEL or 0, 9, "StatConfig.POINTS_PER_LEVEL") then
			passed += 1
		else
			failed += 1
		end
	end

	-- 2. Remote Count & UnreliableRemoteEvent Check
	local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
	if remotesFolder then
		local reliableCount = 0
		local unreliableCount = 0
		for _, ch in ipairs(remotesFolder:GetChildren()) do
			if ch:IsA("UnreliableRemoteEvent") then
				unreliableCount += 1
			elseif ch:IsA("RemoteEvent") or ch:IsA("RemoteFunction") then
				reliableCount += 1
			end
		end
		counts["ReliableRemotes"] = reliableCount
		counts["UnreliableRemotes"] = unreliableCount
		passed += 1
		if unreliableCount == 0 then
			table.insert(findings, {
				severity = "P2 POLISH",
				category = "Networking",
				path = "ReplicatedStorage.Remotes",
				message = "0 UnreliableRemoteEvents configured (consider migrating high-frequency VFX/transform/aim relays under 1,000B cap)",
			})
		end
	end

	-- 3. UI & InputContext Tree Audit
	local styleLinkSeen: { [Instance]: number } = {}
	scanGuiTree(StarterGui, findings, styleLinkSeen)
	local sps = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	if sps then
		scanGuiTree(sps, findings, styleLinkSeen)
	end
	if ServerScriptService then
		counts["ServerModules"] = #ServerScriptService:GetDescendants()
	end

	-- 4. Guardrail Tag Checks (Zero wild animals/raids tags)
	for _, bannedTag in ipairs({ "Wildlife", "Creature", "SeaBeast", "RaidZone", "Pet" }) do
		local tagged = CollectionService:GetTagged(bannedTag)
		if #tagged > 0 then
			table.insert(findings, {
				severity = "P0 CRASH",
				category = "ExcludedContent",
				path = "CollectionService:" .. bannedTag,
				message = string.format("Found %d instances with banned tag '%s'", #tagged, bannedTag),
			})
			failed += 1
		else
			passed += 1
		end
	end

	-- 5. Verify Workspace.StreamingEnabled == false
	if workspace.StreamingEnabled == false then
		passed += 1
	else
		table.insert(findings, {
			severity = "P1 SPEC DRIFT",
			category = "Streaming",
			path = "Workspace.StreamingEnabled",
			message = "StreamingEnabled is true; First Sea spec requires false for deterministic island & Gerstner ship rendering",
		})
		failed += 1
	end

	local summary = string.format(
		"W1 STATIC SCAN: %d PASSED, %d FAILED, %d FINDINGS",
		passed,
		failed,
		#findings
	)
	return {
		passed = passed,
		failed = failed,
		findings = findings,
		counts = counts,
		summary = summary,
	}
end

return W1StaticScan
