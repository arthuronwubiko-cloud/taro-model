--!strict
-- 10-Stat Allocation Modal (9 Pts / Level + 2,500 Tarots Refund)
-- Tagged purely via TarosStyleSheet classes for instant live re-skinning.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local StatsTabUI = {}

function StatsTabUI.render(ctx: any)
	local refs = ctx.getModalRefs()
	local modalContent = refs.modalContent
	local modalTitle = refs.modalTitle
	local modalSub = refs.modalSub

	ctx.clearChildren(modalContent)
	local state = ctx.getLatestState()
	local p = state and state.profile
	if not p then return end

	modalTitle.Text = "CHARACTER STATS (9 POINTS / LEVEL)"
	modalSub.Text = string.format("Points: %d · Lv %d/1,850 · Tarots: %d · Soft-Caps: 1-800 (1.00x) · 801-2,000 (0.72x) · 2,001+ (0.48x)", p.statPoints, p.level, p.tarots)

	local sc = ctx.makeScroller(modalContent)
	local metaMap = StatConfig.META :: { [string]: any }
	for _, key in ipairs(StatConfig.ORDER) do
		local meta = metaMap[key]
		local val = (p.stats :: any)[key] or 1
		local effTxt = if val > (StatConfig.SOFT_CAP_TIER1 + 1) then string.format(" (Eff %.0f)", StatConfig.getEffectiveStatPoints(val) + 1) else ""
		local statCol = ctx.clampMatteInk(meta.color)

		local row = Instance.new("Frame")
		row.Name = "StatRow_" .. key
		row.Size = UDim2.new(1, -8, 0, 56)
		row.Parent = sc
		ctx.styleCorner(row, 6)
		ctx.styleStroke(row, statCol, 1.2)
		ctx.tag(row, "TarosCard")

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(10, 6)
		lbl.Size = UDim2.new(1, -174, 0, 22)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.TextSize = 13
		lbl.TextStrokeTransparency = 1
		lbl.Text = string.format("[%s] %s — Lv.%d%s", meta.category, meta.label, val, effTxt)
		lbl.Parent = row
		ctx.tag(lbl, "TarosTitle")
		local okSs, ss = pcall(function()
			local root = script and script.Parent and script.Parent.Parent
			local ssMod = root and root:FindFirstChild("TarosStyleSheet")
			return if ssMod and ssMod:IsA("ModuleScript") then (require :: (ModuleScript) -> any)(ssMod) else nil
		end)
		local setInk = if okSs and ss then ss.setSemanticInk else nil
		if setInk then
			setInk(lbl, statCol)
		else
			lbl.TextColor3 = statCol
		end

		local desc = Instance.new("TextLabel")
		desc.Position = UDim2.fromOffset(10, 28)
		desc.Size = UDim2.new(1, -174, 0, 22)
		desc.BackgroundTransparency = 1
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextWrapped = true
		desc.TextTruncate = Enum.TextTruncate.AtEnd
		desc.TextSize = 11
		desc.TextStrokeTransparency = 1
		desc.Text = meta.desc
		desc.Parent = row
		ctx.tag(desc, "TarosCaption")

		for idx, amt in ipairs({ 1, 9, 50 }) do
			local canAfford = p.statPoints >= amt
			local b = Instance.new("TextButton")
			b.Name = string.format("StatAdd_%s_%d", key, amt)
			b.Position = UDim2.new(1, -158 + (idx - 1) * 52, 0.5, -22)
			b.Size = UDim2.fromOffset(48, 44)
			b.TextSize = 12
			b.TextStrokeTransparency = 1
			b.Text = "+" .. tostring(amt)
			b.Parent = row
			ctx.styleCorner(b, 5)
			ctx.styleStroke(b, Color3.fromRGB(28, 32, 46), 1.0)
			ctx.tag(b, if canAfford then "TarosButtonPrimary" else "TarosButton")
			b.MouseButton1Click:Connect(function() Remotes.getEvent("StatAction"):FireServer({ action = "Allocate", statKey = key, amount = amt }) end)
		end
	end

	local refundBtn = Instance.new("TextButton")
	refundBtn.Name = "StatRefundBtn"
	refundBtn.Size = UDim2.new(1, -8, 0, 44)
	refundBtn.TextSize = 13
	refundBtn.TextWrapped = true
	refundBtn.TextStrokeTransparency = 1
	refundBtn.Text = "REFUND ALL STAT POINTS (2,500 TAROTS)"
	refundBtn.Parent = sc
	ctx.styleCorner(refundBtn, 7)
	ctx.styleStroke(refundBtn, Color3.fromRGB(198, 92, 128), 1.1)
	ctx.tag(refundBtn, "TarosButtonDanger")
	refundBtn.MouseButton1Click:Connect(function() Remotes.getEvent("StatAction"):FireServer({ action = "Refund" }) end)
end

return StatsTabUI
