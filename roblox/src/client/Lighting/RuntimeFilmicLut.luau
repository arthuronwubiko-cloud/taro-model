--!strict
-- Runtime Filmic 3D LUT Generator (1024x32 RGBA8 = 131,072 bytes)
-- Prussian-slate shadows / warm-parchment highlight roll-off, matching the matte dark-Victorian envelope.
-- Coordinate packing: x = b * 32 + r, y = g (standard Roblox 32^3 strip LUT layout).
-- Safely pcall-guarded for headless Luau VMs and devices without EditableImage support.

local AssetService = game:GetService("AssetService")
local Workspace = game:GetService("Workspace")

export type LutMetadata = {
	width: number,
	height: number,
	sliceSize: number,
	byteLength: number,
	profile: string,
	bound: boolean,
}

local RuntimeFilmicLut = {}

local LUT_SIZE = 32
local LUT_WIDTH = LUT_SIZE * LUT_SIZE -- 1024
local LUT_HEIGHT = LUT_SIZE -- 32
local LUT_BYTES = LUT_WIDTH * LUT_HEIGHT * 4 -- 131,072 B

RuntimeFilmicLut.LUT_SIZE = LUT_SIZE
RuntimeFilmicLut.WIDTH = LUT_WIDTH
RuntimeFilmicLut.HEIGHT = LUT_HEIGHT
RuntimeFilmicLut.BYTE_LENGTH = LUT_BYTES

-- Prussian-slate shadow tint & warm-parchment highlight tone (normalized linear offsets)
local SHADOW_BIAS_R = -0.022
local SHADOW_BIAS_G = -0.006
local SHADOW_BIAS_B = 0.028

local HIGHLIGHT_BIAS_R = 0.026
local HIGHLIGHT_BIAS_G = 0.009
local HIGHLIGHT_BIAS_B = -0.024

-- Subtle midtone filmic S-curve parameters (no clipped blacks, soft shoulder)
local TOE_STRENGTH = 0.14
local SHOULDER_SOFT = 0.96
local SATURATION_BIAS = 0.94

local _cachedBuffer: buffer? = nil
local _cachedImage: any? = nil
local _bound = false

local function filmicCurve(x: number): number
	local v = math.clamp(x, 0, 1)
	-- Gentle S-curve blending linear with smoothstep to deepen Prussian shadows while holding midtones
	local smooth = v * v * (3 - 2 * v)
	local curved = v + (smooth - v) * TOE_STRENGTH
	-- Soft highlight shoulder to prevent harsh specular clipping beneath Bloom.Threshold = 2.40
	return curved * (SHOULDER_SOFT + (1 - SHOULDER_SOFT) * (1 - curved))
end

local function srgbToLinear(c: number): number
	if c <= 0.04045 then return c / 12.92 end
	return ((c + 0.055) / 1.055) ^ 2.4
end

local function linearToSrgb(c: number): number
	local v = math.clamp(c, 0, 1)
	if v <= 0.0031308 then return 12.92 * v end
	return 1.055 * (v ^ (1 / 2.4)) - 0.055
end

-- Maps an sRGB triplet in [0, 1] through the Prussian-slate / warm-parchment filmic grade.
function RuntimeFilmicLut.sampleFilmicRgb(rIn: number, gIn: number, bIn: number): (number, number, number)
	local lr = srgbToLinear(math.clamp(rIn, 0, 1))
	local lg = srgbToLinear(math.clamp(gIn, 0, 1))
	local lb = srgbToLinear(math.clamp(bIn, 0, 1))

	local luma = 0.2126 * lr + 0.7152 * lg + 0.0722 * lb
	-- Slight saturation restraint for Victorian painterly cohesion
	lr = luma + (lr - luma) * SATURATION_BIAS
	lg = luma + (lg - luma) * SATURATION_BIAS
	lb = luma + (lb - luma) * SATURATION_BIAS

	-- Smooth shadow/highlight weights from luminance
	local shadowW = (1 - luma) * (1 - luma) * 0.65
	local highlightW = (luma * luma) * 0.70

	lr = lr + SHADOW_BIAS_R * shadowW + HIGHLIGHT_BIAS_R * highlightW
	lg = lg + SHADOW_BIAS_G * shadowW + HIGHLIGHT_BIAS_G * highlightW
	lb = lb + SHADOW_BIAS_B * shadowW + HIGHLIGHT_BIAS_B * highlightW

	-- Apply subtle warm-parchment shoulder roll-off before filmic S-curve so highlights remain R > G > B
	local sr = filmicCurve(linearToSrgb(lr * 0.96))
	local sg = filmicCurve(linearToSrgb(lg * 0.96))
	local sb = filmicCurve(linearToSrgb(lb * 0.96))

	-- Soft matte lift strictly on deep shadows (decays to 0 in highlights to preserve warm parchment whites)
	local liftW = (1 - luma) * (1 - luma)
	sr = math.clamp(sr + 0.012 * liftW + 0.016 * highlightW, 0, 1)
	sg = math.clamp(sg + 0.016 * liftW + 0.006 * highlightW, 0, 1)
	sb = math.clamp(sb + 0.026 * liftW - 0.018 * highlightW, 0, 1)

	return sr, sg, sb
end

-- Packs all 32x32x32 LUT texels into a 1024x32 RGBA8 buffer (131,072 bytes).
-- Layout: x = b * 32 + r, y = g.
function RuntimeFilmicLut.buildLutBuffer(): buffer
	local buf = buffer.create(LUT_BYTES)
	local inv = 1 / (LUT_SIZE - 1)
	for g = 0, LUT_SIZE - 1 do
		local gf = g * inv
		local rowBase = g * LUT_WIDTH
		for b = 0, LUT_SIZE - 1 do
			local bf = b * inv
			local sliceBase = rowBase + b * LUT_SIZE
			for r = 0, LUT_SIZE - 1 do
				local rf = r * inv
				local outR, outG, outB = RuntimeFilmicLut.sampleFilmicRgb(rf, gf, bf)
				local off = (sliceBase + r) * 4
				buffer.writeu8(buf, off, math.clamp(math.floor(outR * 255 + 0.5), 0, 255))
				buffer.writeu8(buf, off + 1, math.clamp(math.floor(outG * 255 + 0.5), 0, 255))
				buffer.writeu8(buf, off + 2, math.clamp(math.floor(outB * 255 + 0.5), 0, 255))
				buffer.writeu8(buf, off + 3, 255)
			end
		end
	end
	return buf
end

function RuntimeFilmicLut.getLutBuffer(): buffer
	local existing = _cachedBuffer
	if existing then return existing end
	local built = RuntimeFilmicLut.buildLutBuffer()
	_cachedBuffer = built
	return built
end

function RuntimeFilmicLut.createEditableImage(): any?
	if _cachedImage ~= nil then return _cachedImage end
	local ok, img = pcall(function(): any
		local svc = AssetService :: any
		local createFn: ((any, { Size: Vector2 }) -> any)? = if type(svc.CreateEditableImage) == "function" then svc.CreateEditableImage else nil
		if not createFn then return nil end
		local created = createFn(svc, { Size = Vector2.new(LUT_WIDTH, LUT_HEIGHT) })
		if not created then return nil end
		local buf = RuntimeFilmicLut.getLutBuffer()
		local writeFn: ((any, Vector2, Vector2, buffer) -> ())? = if type(created.WritePixelsBuffer) == "function" then created.WritePixelsBuffer else nil
		if writeFn then writeFn(created, Vector2.zero, Vector2.new(LUT_WIDTH, LUT_HEIGHT), buf) end
		return created
	end)
	if ok and img ~= nil then
		_cachedImage = img
		return img
	end
	return nil
end

-- Binds the runtime 1024x32 filmic 3D LUT onto a ColorCorrectionEffect via v750 ColorLutContent.
-- Falls back to Workspace attribute TarosColorLutUri when EditableImage is unavailable.
function RuntimeFilmicLut.bindToColorCorrection(cc: ColorCorrectionEffect): boolean
	if not cc then return false end

	-- Primary path: runtime EditableImage -> Content.fromObject -> ColorLutContent
	local img = RuntimeFilmicLut.createEditableImage()
	if img ~= nil then
		local ok = pcall(function()
			local contentLib = Content :: any
			local fromObj = if type(contentLib) == "table" then contentLib.fromObject else nil
			local ccTarget = cc :: any
			if type(fromObj) == "function" then
				ccTarget.ColorLutContent = fromObj(img)
			else
				ccTarget.ColorLutContent = img
			end
		end)
		if ok then
			_bound = true
			return true
		end
	end

	-- Fallback path: explicit pre-uploaded asset URI override
	local okFallback = pcall(function()
		local lutAttr = Workspace:GetAttribute("TarosColorLutUri")
		if typeof(lutAttr) == "string" and lutAttr ~= "" then
			local contentLib = Content :: any
			local fromUri = if type(contentLib) == "table" then contentLib.fromUri else nil
			local ccTarget = cc :: any
			if type(fromUri) == "function" then
				ccTarget.ColorLutContent = fromUri(lutAttr)
			else
				ccTarget.ColorLutContent = lutAttr
			end
			_bound = true
		end
	end)
	return okFallback and _bound
end

function RuntimeFilmicLut.getMetadata(): LutMetadata
	return {
		width = LUT_WIDTH,
		height = LUT_HEIGHT,
		sliceSize = LUT_SIZE,
		byteLength = LUT_BYTES,
		profile = "PrussianSlateWarmParchment",
		bound = _bound,
	}
end

function RuntimeFilmicLut.destroy()
	if _cachedImage ~= nil then
		pcall(function() _cachedImage:Destroy() end)
		_cachedImage = nil
	end
	_cachedBuffer = nil
	_bound = false
end

return RuntimeFilmicLut
