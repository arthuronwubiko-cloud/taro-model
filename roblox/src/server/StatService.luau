--!strict
-- Server-Authoritative 10-Stat Allocation Service (9 Stat Points / Level) & Roblox leaderstats

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StatConfig = require(Shared:WaitForChild("StatConfig"))

local StatService = {}

function StatService.ensureLeaderstats(player: Player, level: number, aura: number, verits: number)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
	end

	local function setInt(name: string, val: number)
		local v = ls:FindFirstChild(name) :: IntValue?
		if not v then
			v = Instance.new("IntValue")
			v.Name = name
			v.Parent = ls
		end
		v.Value = math.floor(val)
	end

	setInt("Level", level)
	setInt("Aura", aura)
	setInt("Verits", verits)
end

function StatService.allocate(
	stats: StatConfig.StatAllocation,
	availablePoints: number,
	statKey: string,
	amount: number
): (boolean, number, string)
	if not StatConfig.META[statKey] then
		return false, availablePoints, "Unknown stat: " .. tostring(statKey)
	end
	local add = math.floor(amount)
	if add <= 0 then
		return false, availablePoints, "Invalid allocation amount."
	end
	if availablePoints < add then
		return false, availablePoints, string.format("Need %d Stat Points (have %d).", add, availablePoints)
	end
	local current = (stats :: any)[statKey] or 1
	local maxAdd = math.max(0, StatConfig.STAT_CAP - current)
	local actualAdd = math.min(add, maxAdd)
	if actualAdd <= 0 then
		return false, availablePoints, StatConfig.META[statKey].label .. " is already at cap (" .. tostring(StatConfig.STAT_CAP) .. ")."
	end
	(stats :: any)[statKey] = current + actualAdd
	return true, availablePoints - actualAdd, string.format("+%d %s (now %d)", actualAdd, StatConfig.META[statKey].label, current + actualAdd)
end

function StatService.refundAll(
	level: number,
	stats: StatConfig.StatAllocation
): (StatConfig.StatAllocation, number)
	local fresh = StatConfig.createDefaultAllocation()
	local totalPoints = math.max(0, (level - 1) * StatConfig.POINTS_PER_LEVEL)
	return fresh, totalPoints
end

return StatService
