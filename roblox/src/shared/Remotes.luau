--!strict
-- Centralized RemoteEvent registry under ReplicatedStorage/TarosRemotes

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "TarosRemotes"

local EVENT_NAMES = {
	"ClientReady",        -- Client -> Server: Request immediate StateSync & BossState after listeners connect
	"CombatAction",       -- Client -> Server: Melee, Parry, Dodge, SprintStart/Stop, ToggleAura, SkillZ/X/C
	"CombatFeedback",     -- Server -> Client: VFX, hit numbers, parry flash, stagger
	"StateSync",          -- Server -> Client: Full player profile & resource snapshot
	"BossState",          -- Server -> Client: Boss HP bar & phase state
	"OpenStation",        -- Server -> Client: { station = "Pathways" | "SkillTree" | "Forge" | "Kiln" | "Harbor", stationPos = Vector3? }
	"PathwayAction",      -- Client -> Server: { action = "Select" | "Ascend", pathway = string? }
	"SkillTreeAction",    -- Client -> Server: { action = "Unlock" | "RefundLeaf" | "FullRespec", nodeId = string? }
	"ForgeAction",        -- Client -> Server: { action = "Forge" | "Equip", weaponId = string }
	"KilnAction",         -- Client -> Server: { action = "Smelt", recipeId = string }
	"HarborAction",       -- Client -> Server: { action = "SpawnBoat" | "WarpIsland", islandId = string }
	"ToastMessage",       -- Server -> Client: { text = string, color = Color3? }
}

local Remotes = {}

function Remotes.getFolder(): Folder
	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = FOLDER_NAME
			folder.Parent = ReplicatedStorage
		end
		for _, eventName in ipairs(EVENT_NAMES) do
			if not folder:FindFirstChild(eventName) then
				local ev = Instance.new("RemoteEvent")
				ev.Name = eventName
				ev.Parent = folder
			end
		end
		return folder :: Folder
	else
		return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
	end
end

function Remotes.getEvent(name: string): RemoteEvent
	local folder = Remotes.getFolder()
	if RunService:IsServer() then
		local ev = folder:FindFirstChild(name)
		if not ev then
			ev = Instance.new("RemoteEvent")
			ev.Name = name
			ev.Parent = folder
		end
		return ev :: RemoteEvent
	else
		return folder:WaitForChild(name) :: RemoteEvent
	end
end

return Remotes
