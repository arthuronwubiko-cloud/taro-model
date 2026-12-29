--!strict
-- Server-Only Zero-Trust Developer Whitelist Configuration (Leaf module).
-- Seed additional Owner/LeadDev UserIds or a Roblox Group ID here when deploying to live servers.
-- game.CreatorId is always auto-authorized as Owner in AdminRBACService.

local AdminWhitelist = {
	OWNER_USER_IDS = { [3696431759] = true } :: { [number]: boolean },
	LEAD_DEV_USER_IDS = {} :: { [number]: boolean },
	ROLE_BY_USER_ID = {} :: { [number]: string },
	GROUP_ID = 0,
	GROUP_ROLE_THRESHOLDS = {
		Owner = 255,
		LeadDev = 240,
		GameModerator = 200,
		QA = 150,
	},
	-- Keep Studio local solo playtest Owner fallback enabled
	STUDIO_LOCAL_OWNER_FALLBACK = true,
	-- Live non-Studio servers warn on boot if GROUP_ID == 0 and OWNER_USER_IDS is empty (CreatorId stays auto-Owner)
	WARN_IF_UNCONFIGURED_ON_LIVE = true,
}

return AdminWhitelist
