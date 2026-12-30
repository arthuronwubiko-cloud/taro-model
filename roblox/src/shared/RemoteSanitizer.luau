--!strict
-- Centralized Remote Input Sanitizer, Rate Limiter & Per-Player Atomic Transaction Mutex
-- Leaf module (zero internal requires) usable by any server service without require cycles.

local RemoteSanitizer = {}

type RateBucket = {
	count: number,
	resetAt: number,
}

local rateBuckets: { [string]: { [number]: RateBucket } } = {}
local playerTxLocks: { [number]: string } = {}

local DEFAULT_MAX_DEPTH = 5
local DEFAULT_MAX_KEYS = 64
local DEFAULT_MAX_BYTES = 16384

function RemoteSanitizer.isFiniteNumber(v: any): boolean return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

function RemoteSanitizer.intRange(v: any, minVal: number, maxVal: number): number?
	if not RemoteSanitizer.isFiniteNumber(v) then return nil end
	local n = math.floor(v :: number)
	if n < minVal or n > maxVal then return nil end
	return n
end

function RemoteSanitizer.cleanString(v: any, maxBytes: number): string?
	if type(v) ~= "string" then return nil end
	if maxBytes <= 0 then return nil end
	-- Reject invalid UTF-8 byte strings before manipulation
	if utf8.len(v) == nil then return nil end
	-- Strip ASCII control characters (0x00..0x1F, 0x7F)
	local stripped = string.gsub(v, "[%z\1-\31\127]", "")
	if #stripped == 0 then return nil end
	if #stripped > maxBytes then
		-- Truncate cleanly at a UTF-8 codepoint boundary
		local cut = maxBytes
		while cut > 0 and utf8.len(string.sub(stripped, 1, cut)) == nil do
			cut -= 1
		end
		stripped = string.sub(stripped, 1, cut)
		if #stripped == 0 then return nil end
	end
	if utf8.len(stripped) == nil then return nil end
	return stripped
end

local function isSafeVector3(v: any): boolean
	local t = typeof(v)
	if t ~= "Vector3" then return false end
	return RemoteSanitizer.isFiniteNumber(v.X) and RemoteSanitizer.isFiniteNumber(v.Y) and RemoteSanitizer.isFiniteNumber(v.Z)
end

local function isSafeColor3(v: any): boolean
	if typeof(v) ~= "Color3" then return false end
	return RemoteSanitizer.isFiniteNumber(v.R) and RemoteSanitizer.isFiniteNumber(v.G) and RemoteSanitizer.isFiniteNumber(v.B)
end

local function readCFrameComponents(cf: any): (boolean, { [number]: number, n: number }?)
	if typeof(cf) ~= "CFrame" then return false, nil end
	local ok, comps = pcall(function(): { [number]: number, n: number }?
		local cfVal = cf :: CFrame
		if type(cfVal.GetComponents) == "function" then return table.pack(cfVal:GetComponents()) end
		return nil
	end)
	if ok and type(comps) == "table" then return true, comps end
	return false, nil
end

local function isSafeCFrame(v: any): boolean
	if typeof(v) ~= "CFrame" then return false end
	local ok, comps = readCFrameComponents(v)
	if ok and comps and comps.n >= 1 then
		for i = 1, comps.n do
			if not RemoteSanitizer.isFiniteNumber(comps[i]) then return false end
		end
		return true
	end
	-- Fallback for minimal headless mocks without GetComponents()
	if not (RemoteSanitizer.isFiniteNumber(v.X) and RemoteSanitizer.isFiniteNumber(v.Y) and RemoteSanitizer.isFiniteNumber(v.Z)) then return false end
	if v.Position ~= nil and not isSafeVector3(v.Position) then return false end
	return true
end

local function checkTableRecursive(node: any, depth: number, maxDepth: number, maxKeys: number, maxBytes: number, visited: { [any]: boolean }, counter: { count: number, bytes: number }): boolean
	if depth > maxDepth then return false end
	if visited[node] then return false end
	visited[node] = true

	local hasNumericKey = false
	local hasStringKey = false

	for k, v in pairs(node) do
		counter.count += 1
		if counter.count > maxKeys then return false end

		local kt = type(k)
		if kt == "number" then
			if not RemoteSanitizer.isFiniteNumber(k) then return false end
			hasNumericKey = true
		elseif kt == "string" then
			local kLen = #k
			if kLen > maxBytes or (counter.bytes + kLen) > maxBytes then return false end
			if utf8.len(k) == nil then return false end
			counter.bytes += kLen
			hasStringKey = true
		else
			return false
		end

		if hasNumericKey and hasStringKey then return false end

		local vt = type(v)
		local vTypeOf = typeof(v)
		if vTypeOf == "Instance" then
			return false
		elseif vTypeOf == "Vector3" then
			if not isSafeVector3(v) then return false end
		elseif vTypeOf == "Color3" then
			if not isSafeColor3(v) then return false end
		elseif vTypeOf == "CFrame" then
			if not isSafeCFrame(v) then return false end
		elseif vt == "number" then
			if not RemoteSanitizer.isFiniteNumber(v) then return false end
		elseif vt == "string" then
			local vLen = #v
			if vLen > maxBytes or (counter.bytes + vLen) > maxBytes then return false end
			if utf8.len(v) == nil then return false end
			counter.bytes += vLen
		elseif vt == "function" or vt == "thread" then
			return false
		elseif vt == "table" then
			if not checkTableRecursive(v, depth + 1, maxDepth, maxKeys, maxBytes, visited, counter) then return false end
		elseif vt ~= "boolean" and vt ~= "nil" then
			return false
		end
	end

	visited[node] = nil
	return true
end

function RemoteSanitizer.assertSafeTable(t: any, maxDepth: number?, maxKeys: number?, maxBytes: number?): boolean
	if type(t) ~= "table" then return false end
	local depthLimit = if RemoteSanitizer.isFiniteNumber(maxDepth) and (maxDepth :: number) >= 1 then math.floor(maxDepth :: number) else DEFAULT_MAX_DEPTH
	local keyLimit = if RemoteSanitizer.isFiniteNumber(maxKeys) and (maxKeys :: number) >= 1 then math.floor(maxKeys :: number) else DEFAULT_MAX_KEYS
	local byteLimit = if RemoteSanitizer.isFiniteNumber(maxBytes) and (maxBytes :: number) >= 1 then math.floor(maxBytes :: number) else DEFAULT_MAX_BYTES
	local visited: { [any]: boolean } = {}
	local counter = { count = 0, bytes = 0 }
	return checkTableRecursive(t, 1, depthLimit, keyLimit, byteLimit, visited, counter)
end

function RemoteSanitizer.checkRateLimit(bucketName: string, userId: number, maxCalls: number, windowSec: number): boolean
	if type(bucketName) ~= "string" or not RemoteSanitizer.isFiniteNumber(userId) then return false end
	local safeMax = if RemoteSanitizer.isFiniteNumber(maxCalls) and maxCalls >= 1 then math.floor(maxCalls) else 1
	local safeWin = if RemoteSanitizer.isFiniteNumber(windowSec) and windowSec > 0 then windowSec else 1.0

	local byUser = rateBuckets[bucketName]
	if not byUser then
		byUser = {}
		rateBuckets[bucketName] = byUser
	end

	local now = os.clock()
	local bucket = byUser[userId]
	if not bucket or now >= bucket.resetAt then
		byUser[userId] = {
			count = 1,
			resetAt = now + safeWin,
		}
		return true
	end

	if bucket.count >= safeMax then return false end
	bucket.count += 1
	return true
end

function RemoteSanitizer.withPlayerTxLock(userId: number, txName: string, fn: () -> ...any): (boolean, ...any)
	if not RemoteSanitizer.isFiniteNumber(userId) then return false, "INVALID_USER" end
	if playerTxLocks[userId] ~= nil then return false, "BUSY:" .. tostring(playerTxLocks[userId]) end
	playerTxLocks[userId] = txName
	local packed = table.pack(pcall(fn))
	playerTxLocks[userId] = nil
	if packed[1] == true then return true, table.unpack(packed, 2, packed.n) end
	return false, packed[2]
end

function RemoteSanitizer.assertBinaryBuffer(buf: any, maxBytes: number, minBytes: number?): boolean
	if not RemoteSanitizer.isFiniteNumber(maxBytes) or maxBytes <= 0 then return false end
	local maxLen = math.floor(maxBytes)
	if maxLen <= 0 then return false end
	local minLen = 1
	if minBytes ~= nil then
		if not RemoteSanitizer.isFiniteNumber(minBytes) or minBytes < 0 then return false end
		minLen = math.floor(minBytes)
	end
	if minLen > maxLen then return false end
	if typeof(buf) ~= "buffer" then return false end
	local ok, byteLen = pcall(function() return buffer.len(buf) end)
	if not ok or not RemoteSanitizer.isFiniteNumber(byteLen) then return false end
	return byteLen >= minLen and byteLen <= maxLen
end

function RemoteSanitizer.checkUnreliableLimit(channel: string, userId: number, maxPerSec: number): boolean
	local cap = if RemoteSanitizer.isFiniteNumber(maxPerSec) and maxPerSec >= 1 then math.floor(maxPerSec) else 1
	return RemoteSanitizer.checkRateLimit("unrel:" .. tostring(channel), userId, cap, 1.0)
end

RemoteSanitizer.MAX_PAYLOAD_BYTES = DEFAULT_MAX_BYTES
RemoteSanitizer.MATTE_COLOR3_MAX = 0.851
RemoteSanitizer.HZ60_WINDOW_SEC = 1 / 60

-- Validates all 12 CFrame components as finite numbers and returns an orthonormalized CFrame.
function RemoteSanitizer.sanitizeCFrameOrthonormal(v: any): CFrame?
	if typeof(v) ~= "CFrame" then return nil end
	local ok, comps = readCFrameComponents(v)
	if not ok or not comps or comps.n ~= 12 then return nil end
	for i = 1, 12 do
		if not RemoteSanitizer.isFiniteNumber(comps[i]) then return nil end
	end
	local okOrtho, ortho = pcall(function(): CFrame
		local cfVal = v :: CFrame
		return cfVal:Orthonormalize()
	end)
	if okOrtho and typeof(ortho) == "CFrame" then return ortho end
	return v
end

-- Validates finite Color3 channels and clamps each channel to [0, 0.851] matte PBR ceiling.
function RemoteSanitizer.sanitizeColor3Matte(v: any): Color3?
	if typeof(v) ~= "Color3" then return nil end
	if not (RemoteSanitizer.isFiniteNumber(v.R) and RemoteSanitizer.isFiniteNumber(v.G) and RemoteSanitizer.isFiniteNumber(v.B)) then return nil end
	return Color3.new(math.clamp(v.R, 0, RemoteSanitizer.MATTE_COLOR3_MAX), math.clamp(v.G, 0, RemoteSanitizer.MATTE_COLOR3_MAX), math.clamp(v.B, 0, RemoteSanitizer.MATTE_COLOR3_MAX))
end

-- 60 Hz per-player rate-bucket helper (1/60s window) for high-frequency physics/aim remotes.
function RemoteSanitizer.check60HzRateBucket(bucketName: string, userId: number, maxPerTick: number?): boolean
	local cap = if RemoteSanitizer.isFiniteNumber(maxPerTick) and (maxPerTick :: number) >= 1 then math.floor(maxPerTick :: number) else 1
	return RemoteSanitizer.checkRateLimit("hz60:" .. tostring(bucketName), userId, cap, RemoteSanitizer.HZ60_WINDOW_SEC)
end

function RemoteSanitizer.clearPlayer(userId: number)
	playerTxLocks[userId] = nil
	for _, byUser in pairs(rateBuckets) do
		byUser[userId] = nil
	end
end

return RemoteSanitizer
