--!strict
-- Client Modal Renderer for Checkpoint 5:
--   * Secret Orders (Crews): 5,000 V| founding, 30 members, ship heraldry tint swatches, invites,
--     15m PvP Mercy Shield status/clear, 10% Aura Bounty Contracts & #0 DPS Dummy Mode toggle
--   * Full 8-Tab Discovery Codex with 25% / 50% / 75% / 100% Tarot Milestone claim buttons
-- Zero glowing text (TextStrokeTransparency = 1); every UIStroke uses ApplyStrokeMode.Border.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local SecretOrderConfig = require(Shared:WaitForChild("SecretOrderConfig"))
local DiscoveryCodexConfig = require(Shared:WaitForChild("DiscoveryCodexConfig"))

local SocialAndCodexUI = {}

local latestSync: any = nil
local selectedCodexTab = "Islands"

local function styleCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function styleBorder(parent: GuiObject, col: Color3, thickness: number)
	local st = Instance.new("UIStroke")
	st.Color = col
	st.Thickness = thickness
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = parent
end

local function addHeader(sc: Instance, txt: string, col: Color3)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -8, 0, 22)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextStrokeTransparency = 1
	lbl.TextColor3 = col
	lbl.Text = txt
	lbl.Parent = sc
end

local function addButton(sc: Instance, txt: string, bg: Color3, fg: Color3, borderCol: Color3, h: number, onClick: () -> ())
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -8, 0, h)
	btn.BackgroundColor3 = bg
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.TextWrapped = true
	btn.TextStrokeTransparency = 1
	btn.TextColor3 = fg
	btn.Text = txt
	btn.Parent = sc
	styleCorner(btn, 6)
	styleBorder(btn, borderCol, 1)
	btn.MouseButton1Click:Connect(onClick)
	return btn
end

function SocialAndCodexUI.updateSync(snap: any)
	if typeof(snap) == "table" then
		latestSync = snap
	end
end

function SocialAndCodexUI.renderSecretOrderModal(
	sc: ScrollingFrame,
	modalTitle: TextLabel,
	modalSub: TextLabel,
	profile: any,
	_closeFn: () -> ()
)
	modalTitle.Text = "SECRET ORDERS, AURA CONTRACTS & PVP MERCY"
	modalSub.Text = "5,000 V| founding · Up to 30 members · Auto-ally & Ship Heraldry tinting."

	local ev = Remotes.getEvent("SocialCodexAction")
	local snap = latestSync or {}
	local ord = snap.order

	-- Pending invite banner
	if typeof(snap.pendingInviteOrder) == "string" and snap.pendingInviteOrder ~= "" then
		addButton(
			sc,
			string.format("ACCEPT INVITE: Join [%s] (from %s)", snap.pendingInviteOrder, tostring(snap.pendingInviteFrom or "Leader")),
			Color3.fromRGB(36, 78, 56),
			Color3.fromRGB(186, 216, 194),
			Color3.fromRGB(98, 204, 142),
			42,
			function()
				ev:FireServer({ action = "AcceptOrder" })
			end
		)
	end

	-- 1. Secret Order Section
	if ord then
		addHeader(sc, string.format("ACTIVE ORDER: [%s] (%d/%d Members · %d Aura)", ord.name, ord.memberCount or 1, ord.maxMembers or 30, ord.totalAura or 0), Color3.fromRGB(214, 186, 98))
		addHeader(sc, "SHIP HERALDRY COLOR (TINTS ALL ORDER VESSELS):", Color3.fromRGB(178, 194, 212))
		for _, h in ipairs(SecretOrderConfig.HERALDRY_COLORS) do
			local active = ord.colorId == h.id
			addButton(
				sc,
				string.format("%s%s", h.name, if active then " [ACTIVE]" else ""),
				if active then Color3.fromRGB(48, 56, 38) else Color3.fromRGB(28, 34, 46),
				h.color,
				h.color,
				34,
				function()
					ev:FireServer({ action = "SetOrderColor", colorId = h.id })
				end
			)
		end

		addHeader(sc, "INVITE ONLINE PLAYERS:", Color3.fromRGB(142, 198, 214))
		local lp = Players.LocalPlayer
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= lp then
				addButton(
					sc,
					"Invite " .. plr.Name .. " to " .. ord.name,
					Color3.fromRGB(30, 44, 62),
					Color3.fromRGB(206, 214, 216),
					Color3.fromRGB(96, 148, 196),
					34,
					function()
						ev:FireServer({ action = "InviteOrder", targetUserId = plr.UserId })
					end
				)
			end
		end

		addButton(
			sc,
			"LEAVE SECRET ORDER",
			Color3.fromRGB(78, 32, 36),
			Color3.fromRGB(216, 178, 178),
			Color3.fromRGB(196, 76, 86),
			36,
			function()
				ev:FireServer({ action = "LeaveOrder" })
			end
		)
	else
		addHeader(sc, "FOUND A SECRET ORDER (5,000 V| — 30 MEMBERS MAX)", Color3.fromRGB(214, 186, 98))
		local box = Instance.new("TextBox")
		box.Size = UDim2.new(1, -8, 0, 38)
		box.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
		box.BorderSizePixel = 0
		box.Font = Enum.Font.GothamBold
		box.TextSize = 13
		box.TextStrokeTransparency = 1
		box.TextColor3 = Color3.fromRGB(216, 214, 206)
		box.PlaceholderText = "Enter Secret Order Name (3-24 chars)..."
		box.PlaceholderColor3 = Color3.fromRGB(132, 142, 156)
		box.Text = ""
		box.ClearTextOnFocus = false
		box.Parent = sc
		styleCorner(box, 6)
		styleBorder(box, Color3.fromRGB(196, 162, 78), 1)

		addButton(
			sc,
			"FOUND SECRET ORDER (5,000 V|)",
			Color3.fromRGB(48, 62, 42),
			Color3.fromRGB(214, 216, 196),
			Color3.fromRGB(208, 176, 82),
			42,
			function()
				local nm = if #box.Text >= 3 then box.Text else "Tarot Club"
				ev:FireServer({ action = "CreateOrder", name = nm, colorId = "tarot_gold" })
			end
		)
	end

	-- 2. Aura Bounty Contracts & 15m PvP Mercy Shield
	addHeader(sc, "AURA BOUNTY CONTRACTS & 15m PVP MERCY SHIELD", Color3.fromRGB(206, 138, 82))
	local bountyText = if typeof(snap.activeBountyTargetName) == "string" and snap.activeBountyTargetName ~= ""
		then ("ACTIVE CONTRACT: Hunt " .. snap.activeBountyTargetName .. " (+10% Aura + 1,800 V|)")
		else "ACCEPT AURA BOUNTY CONTRACT (+10% Aura + 1,800 V|)"
	addButton(
		sc,
		bountyText,
		Color3.fromRGB(68, 38, 42),
		Color3.fromRGB(216, 198, 178),
		Color3.fromRGB(204, 86, 86),
		40,
		function()
			ev:FireServer({ action = "AcceptBounty" })
		end
	)

	local mercySec = tonumber(snap.mercyRemainingSec) or math.max(0, (tonumber(profile and profile.pvpMercyUntil) or 0) - os.time())
	if mercySec > 0 then
		addButton(
			sc,
			string.format("PVP MERCY SHIELD ACTIVE (%dm %ds) — CLICK TO CLEAR EARLY", math.floor(mercySec / 60), mercySec % 60),
			Color3.fromRGB(32, 62, 78),
			Color3.fromRGB(178, 214, 216),
			Color3.fromRGB(98, 188, 208),
			38,
			function()
				ev:FireServer({ action = "ClearMercyShield" })
			end
		)
	else
		addHeader(sc, "PvP Mercy Shield: Inactive (Grants 15m protection automatically on PvP death).", Color3.fromRGB(152, 168, 182))
	end

	-- 3. #0 DPS Training Dummy Mode Switcher
	local dMode = tostring(snap.dummyMode or "Unarmored")
	addButton(
		sc,
		string.format("#0 DPS DUMMY MODE: %s (Click to Cycle)", dMode),
		Color3.fromRGB(42, 46, 62),
		Color3.fromRGB(214, 198, 148),
		Color3.fromRGB(186, 158, 78),
		38,
		function()
			ev:FireServer({ action = "ToggleDummyMode" })
		end
	)
end

function SocialAndCodexUI.renderDiscoveryCodexModal(
	sc: ScrollingFrame,
	modalTitle: TextLabel,
	modalSub: TextLabel,
	profile: any,
	reopenFn: () -> ()
)
	local summary = if latestSync and latestSync.codex then latestSync.codex else DiscoveryCodexConfig.computeSummary(profile)
	local claimed = if latestSync and latestSync.claimedMilestones then latestSync.claimedMilestones else (profile and profile.claimedCodexMilestones or {})

	modalTitle.Text = string.format("BEYONDER DISCOVERY CODEX (%.1f%%)", summary.overallPct)
	modalSub.Text = string.format("%d / %d Total Entries across 8 Categories · Claim 25/50/75/100%% Tarot Milestones!", summary.totalUnlocked, summary.totalEntries)

	local ev = Remotes.getEvent("SocialCodexAction")

	-- Milestone claim row
	addHeader(sc, "TAROT COMPLETION MILESTONES:", Color3.fromRGB(214, 186, 98))
	for _, m in ipairs(DiscoveryCodexConfig.MILESTONES) do
		local isClaimed = claimed[m.id] == true
		local ready = (not isClaimed) and summary.overallPct >= m.pctReq
		local txt = if isClaimed
			then (m.label .. " — CLAIMED")
			elseif ready then ("CLAIM NOW: " .. m.label)
			else string.format("LOCKED (%d%% req): %s", m.pctReq, m.label)
		addButton(
			sc,
			txt,
			if isClaimed then Color3.fromRGB(32, 38, 34) elseif ready then Color3.fromRGB(48, 72, 42) else Color3.fromRGB(28, 32, 44),
			if ready then Color3.fromRGB(216, 214, 142) else Color3.fromRGB(178, 186, 198),
			if ready then Color3.fromRGB(212, 184, 82) else Color3.fromRGB(82, 92, 112),
			36,
			function()
				if ready then
					ev:FireServer({ action = "ClaimCodexMilestone", milestoneId = m.id })
				end
			end
		)
	end

	-- 8-Tab Category Selector
	addHeader(sc, "8 CODEX CATEGORIES (SELECT TAB):", Color3.fromRGB(148, 196, 214))
	for _, cat in ipairs(summary.categories) do
		local isSel = cat.id == selectedCodexTab
		addButton(
			sc,
			string.format("%s%s — %d / %d (%d%%)", if isSel then "▶ " else "", cat.label, cat.unlocked, cat.total, cat.pct),
			if isSel then Color3.fromRGB(44, 58, 78) else Color3.fromRGB(26, 32, 46),
			if isSel then Color3.fromRGB(216, 202, 138) else Color3.fromRGB(198, 206, 214),
			if isSel then Color3.fromRGB(208, 176, 82) else Color3.fromRGB(78, 92, 112),
			36,
			function()
				selectedCodexTab = cat.id
				reopenFn()
			end
		)
	end
end

return SocialAndCodexUI
