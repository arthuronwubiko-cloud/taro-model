--!strict
-- Server-Authoritative 10-Stat Allocation Service (9 Stat Points / Level) & Roblox leaderstats

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

local StatService = {}

function StatService.ensureLeaderstats(player: Player, level: number, aura: number, verits: number)
	local existingLs = player:FindFirstChild("leaderstats")
	local ls: Folder
	if existingLs and existingLs:IsA("Folder") then
		ls = existingLs
	else
		local created = Instance.new("Folder")
		created.Name = "leaderstats"
		created.Parent = player
		ls = created
	end

	local function setInt(name: string, val: number)
		local existingVal = ls:FindFirstChild(name)
		local v: IntValue
		if existingVal and existingVal:IsA("IntValue") then
			v = existingVal
		else
			local createdVal = Instance.new("IntValue")
			createdVal.Name = name
			createdVal.Parent = ls
			v = createdVal
		end
		local safeVal = if RemoteSanitizer.isFiniteNumber(val) then math.max(0, math.floor(val)) else 0
		v.Value = safeVal
	end

	setInt("Level", level)
	setInt("Aura", aura)
	setInt("Verits", verits)
end

local STAT_META_MAP = StatConfig.META :: { [string]: StatConfig.StatMeta }

function StatService.allocate(stats: StatConfig.StatAllocation, availablePoints: number, statKey: string, amount: number): (boolean, number, string)
	local meta = if type(statKey) == "string" then STAT_META_MAP[statKey] else nil
	if not meta then return false, availablePoints, "Unknown stat: " .. tostring(statKey) end
	local add = RemoteSanitizer.intRange(amount, 1, StatConfig.STAT_CAP)
	if not add then return false, availablePoints, "Invalid allocation amount." end
	if not RemoteSanitizer.isFiniteNumber(availablePoints) or availablePoints < add then return false, availablePoints, string.format("Need %d Stat Points (have %d).", add, math.floor(availablePoints)) end
	local statsMap = stats :: { [string]: number }
	local current = statsMap[statKey] or 1
	local maxAdd = math.max(0, StatConfig.STAT_CAP - current)
	local actualAdd = math.min(add, maxAdd)
	if actualAdd <= 0 then return false, availablePoints, meta.label .. " is already at cap (" .. tostring(StatConfig.STAT_CAP) .. ")." end
	statsMap[statKey] = current + actualAdd
	return true, availablePoints - actualAdd, string.format("+%d %s (now %d)", actualAdd, meta.label, current + actualAdd)
end

function StatService.refundAll(level: number, _stats: StatConfig.StatAllocation): (StatConfig.StatAllocation, number)
	local fresh = StatConfig.createDefaultAllocation()
	local safeLevel = if RemoteSanitizer.isFiniteNumber(level) then math.max(1, math.floor(level)) else 1
	local totalPoints = math.max(0, (safeLevel - 1) * StatConfig.POINTS_PER_LEVEL)
	return fresh, totalPoints
end

return StatService
