--!strict
-- Compact Binary Packet Codec (leaf module, < 64B per payload).
-- Uses Luau buffer primitives (writef32/readf32, writeu16/readu16, writeu32/readu32)
-- with pcall-guarded buffer.writebits/readbits and automatic byte-packing fallback
-- for older Luau builds that lack bitfield helpers.

local BinaryPacketCodec = {}

-- Feature-detect late-2026 buffer bit-packing helpers once at module load
local HAS_BIT_PACKING = (function(): boolean
	local ok, result = pcall(function(): boolean
		local wb = (buffer :: any).writebits
		local rb = (buffer :: any).readbits
		if type(wb) ~= "function" or type(rb) ~= "function" then return false end
		local testBuf = buffer.create(1)
		local wbFn = wb :: (buffer, number, number, number) -> ()
		local rbFn = rb :: (buffer, number, number) -> number
		wbFn(testBuf, 0, 4, 11)
		return rbFn(testBuf, 0, 4) == 11
	end)
	return ok and result == true
end)()

local TWO_PI = math.pi * 2
local INV_TWO_PI = 1.0 / TWO_PI
local U16_MAX = 65535

local function isFinite(v: number): boolean return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

local function sanitizeFloat(v: number): number return if isFinite(v) then v else 0 end

local function sanitizeUint(v: number, maxVal: number): number
	if not isFinite(v) then return 0 end
	return math.clamp(math.floor(v), 0, maxVal)
end

-- Quantize an angle (radians) into an unsigned 16-bit integer [0..65535]
local function quantizeYawU16(yawRad: number): number
	if not isFinite(yawRad) then return 0 end
	local wrapped = yawRad % TWO_PI
	if wrapped < 0 then
		wrapped += TWO_PI
	end
	return math.clamp(math.floor(wrapped * INV_TWO_PI * U16_MAX + 0.5), 0, U16_MAX)
end

local function dequantizeYawU16(q: number): number return (q / U16_MAX) * TWO_PI end

local function writeBitsSafe(buf: buffer, bitOffset: number, bitCount: number, value: number)
	local clamped = math.clamp(math.floor(value), 0, bit32.lshift(1, bitCount) - 1)
	if HAS_BIT_PACKING then
		local ok = pcall(function()
			local wb = (buffer :: any).writebits
			wb(buf, bitOffset, bitCount, clamped)
		end)
		if ok then return end
	end
	-- Byte-aligned fallback (preserves lower bits cleanly within byte boundary)
	local byteOffset = math.floor(bitOffset / 8)
	local intraShift = bitOffset % 8
	local existing = buffer.readu8(buf, byteOffset)
	local mask = bit32.lshift(bit32.lshift(1, bitCount) - 1, intraShift)
	local merged = bit32.bor(bit32.band(existing, bit32.bnot(mask)), bit32.band(bit32.lshift(clamped, intraShift), mask))
	buffer.writeu8(buf, byteOffset, bit32.band(merged, 0xFF))
end

local function readBitsSafe(buf: buffer, bitOffset: number, bitCount: number): number
	if HAS_BIT_PACKING then
		local ok, val = pcall(function(): number return (buffer :: any).readbits(buf, bitOffset, bitCount) end)
		if ok and type(val) == "number" then return val end
	end
	local byteOffset = math.floor(bitOffset / 8)
	local intraShift = bitOffset % 8
	local raw = buffer.readu8(buf, byteOffset)
	local mask = bit32.lshift(1, bitCount) - 1
	return bit32.band(bit32.rshift(raw, intraShift), mask)
end

-- =========================================================================
-- 1. Lag Compensation Snapshot — 24 bytes (< 64B)
--    [0..3]   f32 serverTime (relative or modulo-friendly float32)
--    [4..7]   u32 userId (clamped to u32)
--    [8..11]  f32 x
--    [12..15] f32 y
--    [16..19] f32 z
--    [20..21] u16 yaw (quantized [0..2pi))
--    [22]     u8  flags (bit-packed 8 flags)
--    [23]     u8  packet version tag (0x01)
-- =========================================================================
export type LagCompSnapshot = {
	serverTime: number,
	userId: number,
	x: number,
	y: number,
	z: number,
	yaw: number,
	flags: number,
}

BinaryPacketCodec.LAG_COMP_SIZE = 24
BinaryPacketCodec.TURRET_FIRE_SIZE = 24
BinaryPacketCodec.COOLDOWN_SYNC_SIZE = 10
BinaryPacketCodec.VFX_PULSE_SIZE = 16
BinaryPacketCodec.CHANNEL_MAX_PACKETS_900B = {
	CooldownSync = 89,
	VfxPulse = 56,
	LagComp = 49,
	TurretFire = 37,
}

function BinaryPacketCodec.hasNativeBitPacking(): boolean return HAS_BIT_PACKING end

function BinaryPacketCodec.packLagCompSnapshot(serverTime: number, userId: number, x: number, y: number, z: number, yaw: number, flags: number): buffer
	local buf = buffer.create(BinaryPacketCodec.LAG_COMP_SIZE)
	buffer.writef32(buf, 0, sanitizeFloat(serverTime))
	buffer.writeu32(buf, 4, sanitizeUint(userId, 0xFFFFFFFF))
	buffer.writef32(buf, 8, sanitizeFloat(x))
	buffer.writef32(buf, 12, sanitizeFloat(y))
	buffer.writef32(buf, 16, sanitizeFloat(z))
	buffer.writeu16(buf, 20, quantizeYawU16(yaw))
	-- Pack 8-bit flags via bitfield helper (safe fallback on older builds)
	local safeFlags = if isFinite(flags) then bit32.band(math.floor(flags), 0xFF) else 0
	writeBitsSafe(buf, 22 * 8, 8, safeFlags)
	buffer.writeu8(buf, 23, 1)
	return buf
end

function BinaryPacketCodec.unpackLagCompSnapshot(buf: buffer): LagCompSnapshot?
	if typeof(buf) ~= "buffer" or buffer.len(buf) ~= BinaryPacketCodec.LAG_COMP_SIZE then return nil end
	if buffer.readu8(buf, 23) ~= 1 then return nil end
	local serverTime = buffer.readf32(buf, 0)
	local userId = buffer.readu32(buf, 4)
	local x = buffer.readf32(buf, 8)
	local y = buffer.readf32(buf, 12)
	local z = buffer.readf32(buf, 16)
	local yaw = dequantizeYawU16(buffer.readu16(buf, 20))
	local flags = readBitsSafe(buf, 22 * 8, 8)
	if not (isFinite(serverTime) and isFinite(x) and isFinite(y) and isFinite(z) and isFinite(yaw)) then return nil end
	return {
		serverTime = serverTime,
		userId = userId,
		x = x,
		y = y,
		z = z,
		yaw = yaw,
		flags = flags,
	}
end

-- =========================================================================
-- 2. Turret Fire Packet — 24 bytes (< 64B)
--    [0..3]   u32 shipId
--    [4..5]   u16 turretIdx
--    [6]      bit-packed: ammoType (4 bits, 0..15) | version (4 bits, 0x01)
--    [7]      u8  reserved (0)
--    [8..11]  f32 aimX
--    [12..15] f32 aimY
--    [16..19] f32 aimZ
--    [20..23] f32 serverTime
-- =========================================================================
export type TurretFirePacket = {
	shipId: number,
	turretIdx: number,
	ammoType: number,
	aimX: number,
	aimY: number,
	aimZ: number,
	serverTime: number,
}

function BinaryPacketCodec.packTurretFire(shipId: number, turretIdx: number, ammoType: number, aimX: number, aimY: number, aimZ: number, serverTime: number): buffer
	local buf = buffer.create(BinaryPacketCodec.TURRET_FIRE_SIZE)
	buffer.writeu32(buf, 0, sanitizeUint(shipId, 0xFFFFFFFF))
	buffer.writeu16(buf, 4, sanitizeUint(turretIdx, U16_MAX))
	-- Pack ammoType (low 4 bits) and packet version 1 (high 4 bits) into byte 6
	local safeAmmo = if isFinite(ammoType) then bit32.band(math.floor(ammoType), 0x0F) else 0
	buffer.writeu8(buf, 6, 0)
	writeBitsSafe(buf, 6 * 8, 4, safeAmmo)
	writeBitsSafe(buf, 6 * 8 + 4, 4, 1)
	buffer.writeu8(buf, 7, 0)
	buffer.writef32(buf, 8, sanitizeFloat(aimX))
	buffer.writef32(buf, 12, sanitizeFloat(aimY))
	buffer.writef32(buf, 16, sanitizeFloat(aimZ))
	buffer.writef32(buf, 20, sanitizeFloat(serverTime))
	return buf
end

function BinaryPacketCodec.unpackTurretFire(buf: buffer): TurretFirePacket?
	if typeof(buf) ~= "buffer" or buffer.len(buf) ~= BinaryPacketCodec.TURRET_FIRE_SIZE then return nil end
	if readBitsSafe(buf, 6 * 8 + 4, 4) ~= 1 then return nil end
	local shipId = buffer.readu32(buf, 0)
	local turretIdx = buffer.readu16(buf, 4)
	local ammoType = readBitsSafe(buf, 6 * 8, 4)
	local aimX = buffer.readf32(buf, 8)
	local aimY = buffer.readf32(buf, 12)
	local aimZ = buffer.readf32(buf, 16)
	local serverTime = buffer.readf32(buf, 20)
	if not (isFinite(aimX) and isFinite(aimY) and isFinite(aimZ) and isFinite(serverTime)) then return nil end
	return {
		shipId = shipId,
		turretIdx = turretIdx,
		ammoType = ammoType,
		aimX = aimX,
		aimY = aimY,
		aimZ = aimZ,
		serverTime = serverTime,
	}
end

-- =========================================================================
-- 3. Cooldown Sync Packet — 10 bytes (< 64B)
--    [0..3] u32 skillHash
--    [4..7] f32 endTime
--    [8..9] u16 flags (bit-packed via writebits/readbits safe wrapper)
-- =========================================================================
export type CooldownSyncPacket = {
	skillHash: number,
	endTime: number,
	flags: number,
}

function BinaryPacketCodec.packCooldownSync(skillHash: number, endTime: number, flags: number): buffer
	local buf = buffer.create(BinaryPacketCodec.COOLDOWN_SYNC_SIZE)
	buffer.writeu32(buf, 0, sanitizeUint(skillHash, 0xFFFFFFFF))
	buffer.writef32(buf, 4, sanitizeFloat(endTime))
	local clampedFlags = if isFinite(flags) then bit32.band(math.floor(flags), U16_MAX) else 0
	buffer.writeu16(buf, 8, 0)
	writeBitsSafe(buf, 8 * 8, 8, bit32.band(clampedFlags, 0xFF))
	writeBitsSafe(buf, 9 * 8, 8, bit32.band(bit32.rshift(clampedFlags, 8), 0xFF))
	return buf
end

function BinaryPacketCodec.unpackCooldownSync(buf: buffer): CooldownSyncPacket?
	if typeof(buf) ~= "buffer" or buffer.len(buf) ~= BinaryPacketCodec.COOLDOWN_SYNC_SIZE then return nil end
	local skillHash = buffer.readu32(buf, 0)
	local endTime = buffer.readf32(buf, 4)
	if not isFinite(endTime) then return nil end
	local lo = readBitsSafe(buf, 8 * 8, 8)
	local hi = readBitsSafe(buf, 9 * 8, 8)
	local flags = bit32.bor(lo, bit32.lshift(hi, 8))
	return {
		skillHash = skillHash,
		endTime = endTime,
		flags = flags,
	}
end

-- =========================================================================
-- 3b. VFX Pulse Packet — 16 bytes (< 64B, matte sRGB <= 217)
--     [0]     u8  kindCode (0..255)
--     [1..3]  u8  r, g, b (clamped 0..217)
--     [4..7]  f32 x
--     [8..11] f32 y
--     [12..15] f32 z
-- =========================================================================
export type VfxPulsePacket = {
	kindCode: number,
	r: number,
	g: number,
	b: number,
	x: number,
	y: number,
	z: number,
}

function BinaryPacketCodec.packVfxPulse(kindCode: number, r: number, g: number, b: number, x: number, y: number, z: number): buffer
	local buf = buffer.create(BinaryPacketCodec.VFX_PULSE_SIZE)
	buffer.writeu8(buf, 0, sanitizeUint(kindCode, 255))
	buffer.writeu8(buf, 1, sanitizeUint(r, 217))
	buffer.writeu8(buf, 2, sanitizeUint(g, 217))
	buffer.writeu8(buf, 3, sanitizeUint(b, 217))
	buffer.writef32(buf, 4, sanitizeFloat(x))
	buffer.writef32(buf, 8, sanitizeFloat(y))
	buffer.writef32(buf, 12, sanitizeFloat(z))
	return buf
end

function BinaryPacketCodec.unpackVfxPulse(buf: buffer): VfxPulsePacket?
	if typeof(buf) ~= "buffer" or buffer.len(buf) ~= BinaryPacketCodec.VFX_PULSE_SIZE then return nil end
	local x = buffer.readf32(buf, 4)
	local y = buffer.readf32(buf, 8)
	local z = buffer.readf32(buf, 12)
	if not (isFinite(x) and isFinite(y) and isFinite(z)) then return nil end
	return {
		kindCode = buffer.readu8(buf, 0),
		r = buffer.readu8(buf, 1),
		g = buffer.readu8(buf, 2),
		b = buffer.readu8(buf, 3),
		x = x,
		y = y,
		z = z,
	}
end

-- =========================================================================
-- 4. Chunked Batch Framing — strictly <= 900 bytes per chunk
--    Header (5 bytes):
--      [0]    u8  magic/version (0xB1)
--      [1]    u8  kindTag (0..255)
--      [2]    u8  recordCount (0..255)
--      [3..4] u16 totalBytes (header + records, <= 900)
--    Each record:
--      [0..1] u16 payloadLen
--      [2..]  raw payload bytes
-- =========================================================================
local CHUNK_MAGIC = 0xB1
local CHUNK_HEADER_SIZE = 5
local RECORD_LEN_SIZE = 2
local MAX_CHUNKED_BATCH_BYTES = 900

BinaryPacketCodec.MAX_CHUNKED_BATCH_BYTES = MAX_CHUNKED_BATCH_BYTES
BinaryPacketCodec.CHUNK_HEADER_SIZE = CHUNK_HEADER_SIZE

local function finalizeChunk(records: { buffer }, totalBytes: number, kindTag: number): buffer
	local chunk = buffer.create(totalBytes)
	buffer.writeu8(chunk, 0, CHUNK_MAGIC)
	buffer.writeu8(chunk, 1, bit32.band(math.floor(kindTag), 0xFF))
	buffer.writeu8(chunk, 2, bit32.band(#records, 0xFF))
	buffer.writeu16(chunk, 3, totalBytes)
	local offset = CHUNK_HEADER_SIZE
	for i = 1, #records do
		local rec = records[i]
		local recLen = buffer.len(rec)
		buffer.writeu16(chunk, offset, recLen)
		offset += RECORD_LEN_SIZE
		buffer.copy(chunk, offset, rec, 0, recLen)
		offset += recLen
	end
	return chunk
end

function BinaryPacketCodec.packChunkedBatch(packets: { buffer }, kindTag: number?, maxBytes: number?): { buffer }
	local limit = math.clamp(math.floor(maxBytes or MAX_CHUNKED_BATCH_BYTES), CHUNK_HEADER_SIZE + RECORD_LEN_SIZE + 1, MAX_CHUNKED_BATCH_BYTES)
	local safeKind = if kindTag ~= nil and isFinite(kindTag) then kindTag else 0
	local chunks: { buffer } = {}
	local current: { buffer } = {}
	local curSize = CHUNK_HEADER_SIZE

	for i = 1, #packets do
		local pkt = packets[i]
		if typeof(pkt) == "buffer" then
			local pLen = buffer.len(pkt)
			local framedLen = RECORD_LEN_SIZE + pLen
			if CHUNK_HEADER_SIZE + framedLen <= limit then
				if #current > 0 and (curSize + framedLen > limit or #current >= 255) then
					table.insert(chunks, finalizeChunk(current, curSize, safeKind))
					current = {}
					curSize = CHUNK_HEADER_SIZE
				end
				table.insert(current, pkt)
				curSize += framedLen
			end
		end
	end
	if #current > 0 then table.insert(chunks, finalizeChunk(current, curSize, safeKind)) end
	return chunks
end

function BinaryPacketCodec.unpackChunkedBatch(chunk: buffer): ({ buffer }?, number?)
	if typeof(chunk) ~= "buffer" then return nil, nil end
	local len = buffer.len(chunk)
	if len < CHUNK_HEADER_SIZE or len > MAX_CHUNKED_BATCH_BYTES then return nil, nil end
	if buffer.readu8(chunk, 0) ~= CHUNK_MAGIC then return nil, nil end
	local kindTag = buffer.readu8(chunk, 1)
	local count = buffer.readu8(chunk, 2)
	local totalBytes = buffer.readu16(chunk, 3)
	if totalBytes ~= len then return nil, nil end
	local out: { buffer } = table.create(count) :: { buffer }
	local offset = CHUNK_HEADER_SIZE
	for _ = 1, count do
		if offset + RECORD_LEN_SIZE > len then return nil, nil end
		local recLen = buffer.readu16(chunk, offset)
		offset += RECORD_LEN_SIZE
		if offset + recLen > len then return nil, nil end
		local rec = buffer.create(recLen)
		buffer.copy(rec, 0, chunk, offset, recLen)
		offset += recLen
		table.insert(out, rec)
	end
	if offset ~= len then return nil, nil end
	return out, kindTag
end

-- Flushes any of the 4 UnreliableRemoteEvent channels in <= 900 B chunks.
function BinaryPacketCodec.flushChannelBatch(channel: string, packets: { buffer }, kindTag: number?, flushFn: ((buffer, number) -> ())?): { buffer }
	local chunks = BinaryPacketCodec.packChunkedBatch(packets, kindTag, MAX_CHUNKED_BATCH_BYTES)
	if flushFn then
		local resolvedKind = if kindTag ~= nil and isFinite(kindTag) then kindTag else 0
		for i = 1, #chunks do
			pcall(flushFn, chunks[i], resolvedKind)
		end
	end
	return chunks
end

return BinaryPacketCodec
