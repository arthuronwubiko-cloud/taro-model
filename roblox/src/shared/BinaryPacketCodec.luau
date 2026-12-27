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
		if type(wb) ~= "function" or type(rb) ~= "function" then
			return false
		end
		local testBuf = buffer.create(1)
		wb(testBuf, 0, 4, 11)
		return rb(testBuf, 0, 4) == 11
	end)
	return ok and result == true
end)()

local TWO_PI = math.pi * 2
local INV_TWO_PI = 1.0 / TWO_PI
local U16_MAX = 65535

local function isFinite(v: number): boolean
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function sanitizeFloat(v: number): number
	return if isFinite(v) then v else 0
end

local function sanitizeUint(v: number, maxVal: number): number
	if not isFinite(v) then
		return 0
	end
	return math.clamp(math.floor(v), 0, maxVal)
end

-- Quantize an angle (radians) into an unsigned 16-bit integer [0..65535]
local function quantizeYawU16(yawRad: number): number
	if not isFinite(yawRad) then
		return 0
	end
	local wrapped = yawRad % TWO_PI
	if wrapped < 0 then
		wrapped += TWO_PI
	end
	return math.clamp(math.floor(wrapped * INV_TWO_PI * U16_MAX + 0.5), 0, U16_MAX)
end

local function dequantizeYawU16(q: number): number
	return (q / U16_MAX) * TWO_PI
end

local function writeBitsSafe(buf: buffer, bitOffset: number, bitCount: number, value: number)
	local clamped = math.clamp(math.floor(value), 0, bit32.lshift(1, bitCount) - 1)
	if HAS_BIT_PACKING then
		local ok = pcall(function()
			local wb = (buffer :: any).writebits
			wb(buf, bitOffset, bitCount, clamped)
		end)
		if ok then
			return
		end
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
		local ok, val = pcall(function(): number
			return (buffer :: any).readbits(buf, bitOffset, bitCount)
		end)
		if ok and type(val) == "number" then
			return val
		end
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

function BinaryPacketCodec.hasNativeBitPacking(): boolean
	return HAS_BIT_PACKING
end

function BinaryPacketCodec.packLagCompSnapshot(
	serverTime: number,
	userId: number,
	x: number,
	y: number,
	z: number,
	yaw: number,
	flags: number
): buffer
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
	if typeof(buf) ~= "buffer" or buffer.len(buf) ~= BinaryPacketCodec.LAG_COMP_SIZE then
		return nil
	end
	if buffer.readu8(buf, 23) ~= 1 then
		return nil
	end
	local serverTime = buffer.readf32(buf, 0)
	local userId = buffer.readu32(buf, 4)
	local x = buffer.readf32(buf, 8)
	local y = buffer.readf32(buf, 12)
	local z = buffer.readf32(buf, 16)
	local yaw = dequantizeYawU16(buffer.readu16(buf, 20))
	local flags = readBitsSafe(buf, 22 * 8, 8)
	if not (isFinite(serverTime) and isFinite(x) and isFinite(y) and isFinite(z) and isFinite(yaw)) then
		return nil
	end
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

function BinaryPacketCodec.packTurretFire(
	shipId: number,
	turretIdx: number,
	ammoType: number,
	aimX: number,
	aimY: number,
	aimZ: number,
	serverTime: number
): buffer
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
	if typeof(buf) ~= "buffer" or buffer.len(buf) ~= BinaryPacketCodec.TURRET_FIRE_SIZE then
		return nil
	end
	if readBitsSafe(buf, 6 * 8 + 4, 4) ~= 1 then
		return nil
	end
	local shipId = buffer.readu32(buf, 0)
	local turretIdx = buffer.readu16(buf, 4)
	local ammoType = readBitsSafe(buf, 6 * 8, 4)
	local aimX = buffer.readf32(buf, 8)
	local aimY = buffer.readf32(buf, 12)
	local aimZ = buffer.readf32(buf, 16)
	local serverTime = buffer.readf32(buf, 20)
	if not (isFinite(aimX) and isFinite(aimY) and isFinite(aimZ) and isFinite(serverTime)) then
		return nil
	end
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
	if typeof(buf) ~= "buffer" or buffer.len(buf) ~= BinaryPacketCodec.COOLDOWN_SYNC_SIZE then
		return nil
	end
	local skillHash = buffer.readu32(buf, 0)
	local endTime = buffer.readf32(buf, 4)
	if not isFinite(endTime) then
		return nil
	end
	local lo = readBitsSafe(buf, 8 * 8, 8)
	local hi = readBitsSafe(buf, 9 * 8, 8)
	local flags = bit32.bor(lo, bit32.lshift(hi, 8))
	return {
		skillHash = skillHash,
		endTime = endTime,
		flags = flags,
	}
end

return BinaryPacketCodec
