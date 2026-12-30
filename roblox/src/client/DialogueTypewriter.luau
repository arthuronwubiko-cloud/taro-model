--!strict
-- Tag-stripped utf8.graphemes / MaxVisibleGraphemes Dialogue Typewriter.
--   * Parses inline pause tokens like {p=0.35}
--   * Strips <[^<>]-> RichText markup solely to count visible utf8.graphemes
--     and compute punctuation delays ([,;:] = 0.12s, [.!?] = 0.27s)
--   * Assigns full RichText string ONCE with MaxVisibleGraphemes = 0
--   * Steps 1..totalGraphemes with instant skip/cancel support
--   * Emits odd-grapheme non-vocal parchment/clockwork ticks (0 vocals)
--   * Finishes cleanly at MaxVisibleGraphemes = -1

export type TypewriterPlan = {
	displayText: string,
	plainText: string,
	totalGraphemes: number,
	graphemeChars: { string },
	delays: { number },
	pauses: { [number]: number },
	totalDurationSec: number,
}

export type TypewriterOpts = {
	charDelaySec: number?,
	onTick: ((graphemeIndex: number, cueId: string) -> ())?,
	onComplete: (() -> ())?,
	useSpatialAudio: boolean?,
}

export type TypewriterController = {
	play: (rawText: string) -> TypewriterPlan,
	skip: () -> (),
	cancel: () -> (),
	isPlaying: () -> boolean,
	getVisibleGraphemes: () -> number,
	getPlan: () -> TypewriterPlan?,
	step: (dt: number) -> boolean,
}

local DialogueTypewriter = {}

DialogueTypewriter.DEFAULT_CHAR_DELAY_SEC = 0.022
DialogueTypewriter.COMMA_DELAY_SEC = 0.12
DialogueTypewriter.PERIOD_DELAY_SEC = 0.27
DialogueTypewriter.MAX_INLINE_PAUSE_SEC = 2.5

local function tryLoadSpatialAudioPool(): any?
	local okParent, parentInst = pcall(function() return script.Parent end)
	if not okParent or not parentInst then return nil end
	local mod = parentInst:FindFirstChild("SpatialAudioPool")
	if not mod then return nil end
	local ok, pool = pcall(require, mod)
	if ok then return pool end
	return nil
end

local function isCommaLike(ch: string): boolean return ch == "," or ch == ";" or ch == ":" end

local function isPeriodLike(ch: string): boolean return ch == "." or ch == "!" or ch == "?" end

local function collectGraphemes(text: string): { string }
	local out: { string } = {}
	if type(utf8) == "table" and type(utf8.graphemes) == "function" then
		local ok = pcall(function()
			for first, last in utf8.graphemes(text) do
				table.insert(out, string.sub(text, first, last))
			end
		end)
		if ok then return out end
	end
	-- Minimal headless fallback when utf8.graphemes is unavailable
	if type(utf8) == "table" and type(utf8.codes) == "function" then
		local ok = pcall(function()
			for _, cp in utf8.codes(text) do
				table.insert(out, utf8.char(cp))
			end
		end)
		if ok then return out end
	end
	for i = 1, #text do
		table.insert(out, string.sub(text, i, i))
	end
	return out
end

-- Parses {p=0.35} inline pauses while preserving RichText tags in displayText
-- and stripping <[^<>]-> markup ONLY to compute visible grapheme counts & delays.
function DialogueTypewriter.parseText(rawText: string, charDelaySec: number?): TypewriterPlan
	local baseDelay = if type(charDelaySec) == "number" and charDelaySec >= 0 then charDelaySec else DialogueTypewriter.DEFAULT_CHAR_DELAY_SEC
	local safeRaw = if type(rawText) == "string" then rawText else ""

	local displayBuf: { string } = {}
	local plainBuf: { string } = {}
	local pauses: { [number]: number } = {}
	local visibleCount = 0

	local pos = 1
	local len = #safeRaw
	while pos <= len do
		local pStart, pEnd, pauseStr = string.find(safeRaw, "{p=([%d%.]+)}", pos)
		local tagStart, tagEnd = string.find(safeRaw, "<[^<>]->", pos)

		-- Pick whichever token appears earliest at/after pos
		local nextKind: "none" | "pause" | "tag" = "none"
		local nextStart = len + 1
		if pStart ~= nil and pStart < nextStart then
			nextKind = "pause"
			nextStart = pStart
		end
		if tagStart ~= nil and tagStart < nextStart then
			nextKind = "tag"
			nextStart = tagStart
		end

		if nextKind == "none" then
			local chunk = string.sub(safeRaw, pos, len)
			table.insert(displayBuf, chunk)
			table.insert(plainBuf, chunk)
			visibleCount += #collectGraphemes(chunk)
			break
		end

		if nextStart > pos then
			local before = string.sub(safeRaw, pos, nextStart - 1)
			table.insert(displayBuf, before)
			table.insert(plainBuf, before)
			visibleCount += #collectGraphemes(before)
		end

		if nextKind == "pause" and pEnd ~= nil and pauseStr ~= nil then
			local parsed = tonumber(pauseStr)
			if parsed ~= nil and parsed > 0 and parsed == parsed then
				local clamped = math.min(DialogueTypewriter.MAX_INLINE_PAUSE_SEC, parsed)
				pauses[visibleCount] = (pauses[visibleCount] or 0) + clamped
			end
			pos = pEnd + 1
		elseif nextKind == "tag" and tagEnd ~= nil then
			-- Retain markup in displayText, omit from plain visible count
			table.insert(displayBuf, string.sub(safeRaw, nextStart, tagEnd))
			pos = tagEnd + 1
		else
			pos = nextStart + 1
		end
	end

	local displayText = table.concat(displayBuf)
	local plainText = table.concat(plainBuf)
	local graphemeChars = collectGraphemes(plainText)
	local totalGraphemes = #graphemeChars
	local delays: { number } = table.create(totalGraphemes, baseDelay)
	local totalDuration = pauses[0] or 0

	for i = 1, totalGraphemes do
		local ch = graphemeChars[i]
		local d = baseDelay
		if isPeriodLike(ch) then
			d = DialogueTypewriter.PERIOD_DELAY_SEC
		elseif isCommaLike(ch) then
			d = DialogueTypewriter.COMMA_DELAY_SEC
		end
		local inlinePause = pauses[i]
		if inlinePause ~= nil then
			d += inlinePause
		end
		delays[i] = d
		totalDuration += d
	end

	return {
		displayText = displayText,
		plainText = plainText,
		totalGraphemes = totalGraphemes,
		graphemeChars = graphemeChars,
		delays = delays,
		pauses = pauses,
		totalDurationSec = totalDuration,
	}
end

function DialogueTypewriter.newController(textLabel: any?, opts: TypewriterOpts?): TypewriterController
	local charDelay = if opts and type(opts.charDelaySec) == "number" then opts.charDelaySec else DialogueTypewriter.DEFAULT_CHAR_DELAY_SEC
	local onTick = if opts then opts.onTick else nil
	local onComplete = if opts then opts.onComplete else nil
	local allowSpatialAudio = if opts and opts.useSpatialAudio ~= nil then opts.useSpatialAudio else true

	local token = 0
	local playing = false
	local currentPlan: TypewriterPlan? = nil
	local currentIndex = 0
	local waitRemaining = 0
	local audioPool: any? = nil
	local audioLoaded = false

	local function setMaxVisible(val: number)
		if textLabel == nil then return end
		pcall(function() (textLabel :: any).MaxVisibleGraphemes = val end)
	end

	local function emitNonVocalTick(idx: number)
		if idx % 2 ~= 1 then return end
		local cueId = if idx % 4 == 1 then "clockwork_tick_1" else "ui_tick"
		if onTick ~= nil then
			pcall(onTick, idx, cueId)
			return
		end
		if allowSpatialAudio then
			if not audioLoaded then
				audioLoaded = true
				audioPool = tryLoadSpatialAudioPool()
			end
			if audioPool and type(audioPool.playCue) == "function" then pcall(audioPool.playCue, cueId, nil, 0.25) end
		end
	end

	local function finishInternal(myToken: number)
		if token ~= myToken then return end
		playing = false
		waitRemaining = 0
		if currentPlan then currentIndex = currentPlan.totalGraphemes end
		setMaxVisible(-1)
		if onComplete ~= nil then pcall(onComplete) end
	end

	local controller: TypewriterController
	controller = {
		play = function(rawText: string): TypewriterPlan
			token += 1
			local myToken = token
			local plan = DialogueTypewriter.parseText(rawText, charDelay)
			currentPlan = plan
			currentIndex = 0
			waitRemaining = plan.pauses[0] or 0
			playing = plan.totalGraphemes > 0

			-- Assign full RichText once with MaxVisibleGraphemes = 0
			if textLabel ~= nil then
				local lbl: any = textLabel
				pcall(function()
					lbl.RichText = true
					lbl.Text = plan.displayText
					lbl.MaxVisibleGraphemes = 0
				end)
			end

			if plan.totalGraphemes == 0 then
				finishInternal(myToken)
				return plan
			end

			if type(task) == "table" and type(task.spawn) == "function" and type(task.wait) == "function" then
				task.spawn(function()
					if (plan.pauses[0] or 0) > 0 then task.wait(plan.pauses[0]) end
					for i = 1, plan.totalGraphemes do
						if token ~= myToken or not playing then return end
						currentIndex = i
						setMaxVisible(i)
						emitNonVocalTick(i)
						local stepWait = plan.delays[i] or charDelay
						if stepWait > 0 then task.wait(stepWait) end
					end
					finishInternal(myToken)
				end)
			end

			return plan
		end,

		-- Deterministic manual advance helper for tests & custom PreRender drivers.
		step = function(dt: number): boolean
			local plan = currentPlan
			if not playing or not plan then return false end
			local budget = math.max(0, dt)
			while playing and currentIndex < plan.totalGraphemes do
				if waitRemaining > budget then
					waitRemaining -= budget
					return true
				end
				budget -= waitRemaining
				currentIndex += 1
				setMaxVisible(currentIndex)
				emitNonVocalTick(currentIndex)
				waitRemaining = plan.delays[currentIndex] or charDelay
			end
			if currentIndex >= plan.totalGraphemes then finishInternal(token) end
			return playing
		end,

		skip = function()
			if not playing and currentPlan == nil then return end
			local myToken = token
			finishInternal(myToken)
		end,

		cancel = function()
			token += 1
			playing = false
			waitRemaining = 0
		end,

		isPlaying = function(): boolean return playing end,

		getVisibleGraphemes = function(): number
			if not playing and currentPlan ~= nil and currentIndex >= currentPlan.totalGraphemes then return -1 end
			return currentIndex
		end,

		getPlan = function(): TypewriterPlan? return currentPlan end,
	}

	return controller
end

return DialogueTypewriter
