--!strict
-- Server-Authoritative 10-Stat Allocation Service (9 Stat Points / Level) & Roblox leaderstats

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

local StatService = {}

function StatService.ensureLeaderstats(player: Player, level: number, aura: number, verits: number)
	local ls: Instance? = player:FindFirstChild("leaderstats")
	if not ls then
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
		ls = folder
	end
	local lsFolder: Instance = ls :: Instance

	local function setInt(name: string, val: number)
		local v = lsFolder:FindFirstChild(name) :: IntValue?
		local intVal: IntValue
		if v then
			intVal = v
		else
			intVal = Instance.new("IntValue")
			intVal.Name = name
			intVal.Parent = lsFolder
		end
		local safeVal = if RemoteSanitizer.isFiniteNumber(val) then math.max(0, math.floor(val)) else 0
		intVal.Value = safeVal
	end

	setInt("Level", level)
	setInt("Aura", aura)
	setInt("Verits", verits)
end

function StatService.allocate(stats: StatConfig.StatAllocation, availablePoints: number, statKey: string, amount: number): (boolean, number, string)
	local metaMap: { [string]: any } = StatConfig.META :: any
	local meta = if type(statKey) == "string" then metaMap[statKey] else nil
	if not meta then return false, availablePoints, "Unknown stat: " .. tostring(statKey) end
	local add = RemoteSanitizer.intRange(amount, 1, StatConfig.STAT_CAP)
	if not add then return false, availablePoints, "Invalid allocation amount." end
	if not RemoteSanitizer.isFiniteNumber(availablePoints) or availablePoints < add then return false, availablePoints, string.format("Need %d Stat Points (have %d).", add, math.floor(availablePoints)) end
	local statsAny: any = stats
	local current = statsAny[statKey] or 1
	local maxAdd = math.max(0, StatConfig.STAT_CAP - current)
	local actualAdd = math.min(add, maxAdd)
	if actualAdd <= 0 then return false, availablePoints, meta.label .. " is already at cap (" .. tostring(StatConfig.STAT_CAP) .. ")." end
	statsAny[statKey] = current + actualAdd
	return true, availablePoints - actualAdd, string.format("+%d %s (now %d)", actualAdd, meta.label, current + actualAdd)
end

function StatService.refundAll(level: number, _stats: StatConfig.StatAllocation): (StatConfig.StatAllocation, number)
	local fresh = StatConfig.createDefaultAllocation()
	local safeLevel = if RemoteSanitizer.isFiniteNumber(level) then math.max(1, math.floor(level)) else 1
	local totalPoints = math.max(0, (safeLevel - 1) * StatConfig.POINTS_PER_LEVEL)
	return fresh, totalPoints
end

return StatService
