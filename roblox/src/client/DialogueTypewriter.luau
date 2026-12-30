--!strict
-- Tag-safe Dialogue Typewriter Controller
-- Supports {p=0.35} inline pause tags, RichText tag stripping for exact
-- utf8.graphemes counting, MaxVisibleGraphemes stepping, punctuation delays,
-- skip/cancel, and odd-grapheme non-vocal tick callbacks (0 voices, 0 Sound).

local RunService = game:GetService("RunService")

export type ParsedDialogueText = {
	displayText: string,
	plainText: string,
	graphemeCount: number,
	pauses: { [number]: number },
	punctDelays: { [number]: number },
}

export type TypewriterState = {
	parsed: ParsedDialogueText,
	charsPerSec: number,
	audioTickId: string?,
	visibleGraphemes: number,
	accumulator: number,
	pauseRemaining: number,
	done: boolean,
	cancelled: boolean,
}

export type TickCallback = (graphemeIndex: number, isOdd: boolean, tickId: string?) -> ()

export type TypewriterHandle = {
	skip: () -> (),
	cancel: () -> (),
	destroy: () -> (),
	isDone: () -> boolean,
}

local DialogueTypewriter = {}

local DEFAULT_CHARS_PER_SEC = 42
local MIN_PAUSE_SEC = 0.05
local MAX_PAUSE_SEC = 3.0

local PUNCTUATION_DELAYS: { [string]: number } = {
	["."] = 0.18,
	["!"] = 0.18,
	["?"] = 0.18,
	[","] = 0.09,
	[";"] = 0.10,
	[":"] = 0.10,
	["—"] = 0.14,
}

local function stripRichTextTags(text: string): string return (string.gsub(text, "<[^>]->", "")) end

local function countUtf8Graphemes(plain: string): number
	local count = 0
	for _ in utf8.graphemes(plain) do
		count += 1
	end
	return count
end

function DialogueTypewriter.parse(rawText: string): ParsedDialogueText
	local displayParts: { string } = {}
	local plainParts: { string } = {}
	local pauses: { [number]: number } = {}
	local punctDelays: { [number]: number } = {}

	local plainSoFar = ""
	local cursor = 1
	local len = #rawText

	while cursor <= len do
		local pStart, pEnd, pValStr = string.find(rawText, "{p=([%d%.]+)}", cursor)
		if pStart ~= nil and pEnd ~= nil then
			if pStart > cursor then
				local chunk = string.sub(rawText, cursor, pStart - 1)
				table.insert(displayParts, chunk)
				local stripped = stripRichTextTags(chunk)
				table.insert(plainParts, stripped)
				plainSoFar ..= stripped
			end
			local parsedSec = tonumber(pValStr)
			if parsedSec ~= nil then
				local clamped = math.clamp(parsedSec, MIN_PAUSE_SEC, MAX_PAUSE_SEC)
				local gIdx = countUtf8Graphemes(plainSoFar)
				pauses[gIdx] = (pauses[gIdx] or 0) + clamped
			end
			cursor = pEnd + 1
		else
			local tail = string.sub(rawText, cursor)
			table.insert(displayParts, tail)
			local stripped = stripRichTextTags(tail)
			table.insert(plainParts, stripped)
			plainSoFar ..= stripped
			break
		end
	end

	local displayText = table.concat(displayParts)
	local plainText = table.concat(plainParts)
	local graphemeCount = 0
	for first, last in utf8.graphemes(plainText) do
		graphemeCount += 1
		local glyph = string.sub(plainText, first, last)
		local pDelay = PUNCTUATION_DELAYS[glyph]
		if pDelay ~= nil then punctDelays[graphemeCount] = pDelay end
	end

	return {
		displayText = displayText,
		plainText = plainText,
		graphemeCount = graphemeCount,
		pauses = pauses,
		punctDelays = punctDelays,
	}
end

function DialogueTypewriter.newState(rawText: string, charsPerSec: number?, audioTickId: string?): TypewriterState
	local parsed = DialogueTypewriter.parse(rawText)
	local rate = if charsPerSec ~= nil and charsPerSec > 0 then charsPerSec else DEFAULT_CHARS_PER_SEC
	local initialPause = parsed.pauses[0] or 0
	return {
		parsed = parsed,
		charsPerSec = rate,
		audioTickId = audioTickId,
		visibleGraphemes = 0,
		accumulator = 0,
		pauseRemaining = initialPause,
		done = parsed.graphemeCount == 0,
		cancelled = false,
	}
end

function DialogueTypewriter.step(state: TypewriterState, dt: number, onTick: TickCallback?): (boolean, number)
	if state.done or state.cancelled then return state.done, state.visibleGraphemes end
	if dt <= 0 then return false, state.visibleGraphemes end

	local remaining = dt
	if state.pauseRemaining > 0 then
		if remaining < state.pauseRemaining then
			state.pauseRemaining -= remaining
			return false, state.visibleGraphemes
		end
		remaining -= state.pauseRemaining
		state.pauseRemaining = 0
	end

	local secPerChar = 1.0 / state.charsPerSec
	state.accumulator += remaining

	while state.accumulator >= secPerChar and state.visibleGraphemes < state.parsed.graphemeCount do
		state.accumulator -= secPerChar
		state.visibleGraphemes += 1

		-- Non-vocal tick strictly on odd graphemes (0 voices)
		local isOdd = (state.visibleGraphemes % 2) == 1
		if onTick ~= nil and isOdd then onTick(state.visibleGraphemes, true, state.audioTickId) end

		local inlinePause = state.parsed.pauses[state.visibleGraphemes] or 0
		local punctPause = state.parsed.punctDelays[state.visibleGraphemes] or 0
		local totalPause = inlinePause + punctPause
		if totalPause > 0 then
			if state.accumulator >= totalPause then
				state.accumulator -= totalPause
			else
				state.pauseRemaining = totalPause - state.accumulator
				state.accumulator = 0
				break
			end
		end
	end

	if state.visibleGraphemes >= state.parsed.graphemeCount then
		state.visibleGraphemes = state.parsed.graphemeCount
		state.done = true
	end

	return state.done, state.visibleGraphemes
end

function DialogueTypewriter.skip(state: TypewriterState): number
	state.pauseRemaining = 0
	state.accumulator = 0
	state.visibleGraphemes = state.parsed.graphemeCount
	state.done = true
	return state.visibleGraphemes
end

function DialogueTypewriter.cancel(state: TypewriterState)
	state.cancelled = true
	state.done = true
	state.pauseRemaining = 0
end

function DialogueTypewriter.bindLabel(state: TypewriterState, label: TextLabel, onTick: TickCallback?, onComplete: (() -> ())?): TypewriterHandle
	label.RichText = true
	label.Text = state.parsed.displayText
	label.MaxVisibleGraphemes = state.visibleGraphemes

	local conn: RBXScriptConnection? = nil
	local destroyed = false

	local function disconnect()
		if conn ~= nil then
			conn:Disconnect()
			conn = nil
		end
	end

	local function finish()
		disconnect()
		if onComplete ~= nil and not destroyed then onComplete() end
	end

	local signal = RunService.RenderStepped
	conn = signal:Connect(function(dt: number)
		if state.cancelled or destroyed then
			disconnect()
			return
		end
		local done, visible = DialogueTypewriter.step(state, dt, onTick)
		label.MaxVisibleGraphemes = visible
		if done then finish() end
	end)

	return {
		skip = function()
			if destroyed then return end
			local visible = DialogueTypewriter.skip(state)
			label.MaxVisibleGraphemes = visible
			finish()
		end,
		cancel = function()
			DialogueTypewriter.cancel(state)
			disconnect()
		end,
		destroy = function()
			destroyed = true
			DialogueTypewriter.cancel(state)
			disconnect()
		end,
		isDone = function(): boolean return state.done end,
	}
end

return DialogueTypewriter
