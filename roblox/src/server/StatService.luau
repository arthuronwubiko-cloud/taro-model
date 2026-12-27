--!strict
-- Server-Authoritative 10-Stat Allocation Service (9 Stat Points / Level) & Roblox leaderstats

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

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
		local safeVal = if RemoteSanitizer.isFiniteNumber(val) then math.max(0, math.floor(val)) else 0
		v.Value = safeVal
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
	if type(statKey) ~= "string" or not StatConfig.META[statKey] then
		return false, availablePoints, "Unknown stat: " .. tostring(statKey)
	end
	local add = RemoteSanitizer.intRange(amount, 1, StatConfig.STAT_CAP)
	if not add then
		return false, availablePoints, "Invalid allocation amount."
	end
	if not RemoteSanitizer.isFiniteNumber(availablePoints) or availablePoints < add then
		return false, availablePoints, string.format("Need %d Stat Points (have %d).", add, math.floor(availablePoints))
	end
	local statsAny: any = stats
	local current = statsAny[statKey] or 1
	local maxAdd = math.max(0, StatConfig.STAT_CAP - current)
	local actualAdd = math.min(add, maxAdd)
	if actualAdd <= 0 then
		return false, availablePoints, StatConfig.META[statKey].label .. " is already at cap (" .. tostring(StatConfig.STAT_CAP) .. ")."
	end
	statsAny[statKey] = current + actualAdd
	return true, availablePoints - actualAdd, string.format("+%d %s (now %d)", actualAdd, StatConfig.META[statKey].label, current + actualAdd)
end

function StatService.refundAll(
	level: number,
	_stats: StatConfig.StatAllocation
): (StatConfig.StatAllocation, number)
	local fresh = StatConfig.createDefaultAllocation()
	local safeLevel = if RemoteSanitizer.isFiniteNumber(level) then math.max(1, math.floor(level)) else 1
	local totalPoints = math.max(0, (safeLevel - 1) * StatConfig.POINTS_PER_LEVEL)
	return fresh, totalPoints
end

return StatService
