--!strict
-- Runtime Filmic 3D LUT Generator (1024x32 EditableImage -> ColorCorrectionEffect.ColorLutContent)
-- Generates a 32x32x32 unwrapped horizontal strip LUT matching the matte dark-Victorian envelope:
--   * Subtle ACES-inspired S-curve toe (crisp deep slate shadows, gentle roll-off)
--   * Split-tone grade: cool slate-indigo shadows, slightly warm parchment highlights
--   * Hard sRGB output ceiling at 217/255 (0.851) so post-LUT highlights never clip matte PBR
--   * 100% pcall-guarded for headless Lune/Studio mocks and older engine versions without EditableImage/ColorLutContent

local AssetService = game:GetService("AssetService")

local RuntimeFilmicLut = {}

RuntimeFilmicLut.LUT_SIZE = 32
RuntimeFilmicLut.LUT_WIDTH = 1024 -- 32 slices * 32 texels
RuntimeFilmicLut.LUT_HEIGHT = 32
RuntimeFilmicLut.SRGB_CEILING = 217 / 255

local _cachedImage: any = nil
local _cachedContent: any = nil
local _initAttempted = false

local function srgbToLinear(c: number): number
	if c <= 0.04045 then return c / 12.92 end
	return ((c + 0.055) / 1.055) ^ 2.4
end

local function linearToSrgb(c: number): number
	local v = math.clamp(c, 0, 1)
	if v <= 0.0031308 then return 12.92 * v end
	return 1.055 * (v ^ (1 / 2.4)) - 0.055
end

-- Subtle filmic shoulder/toe curve (Narkowicz ACES approximation blended 35% with linear for natural PBR response)
local function filmicCurve(x: number): number
	local v = math.max(0, x)
	local a = 2.51
	local b = 0.03
	local c = 2.43
	local d = 0.59
	local e = 0.14
	local aces = math.clamp((v * (a * v + b)) / (v * (c * v + d) + e), 0, 1)
	return v * 0.65 + aces * 0.35
end

-- Evaluates the dark-Victorian filmic grade for a normalized sRGB triplet (0..1)
function RuntimeFilmicLut.sampleFilmicRgb(sr: number, sg: number, sb: number): (number, number, number)
	local r = srgbToLinear(math.clamp(sr, 0, 1))
	local g = srgbToLinear(math.clamp(sg, 0, 1))
	local b = srgbToLinear(math.clamp(sb, 0, 1))

	local luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
	local shadowWeight = math.clamp(1.0 - luma * 1.85, 0, 1)
	local hiWeight = math.clamp((luma - 0.35) * 1.45, 0, 1)

	-- Split-tone: cool slate-indigo shadows, subtle antique-brass parchment highlights
	r = r * (1.0 - 0.04 * shadowWeight + 0.035 * hiWeight)
	g = g * (1.0 - 0.01 * shadowWeight + 0.012 * hiWeight)
	b = b * (1.0 + 0.065 * shadowWeight - 0.045 * hiWeight)

	-- Gentle filmic desaturation (-6%) matching TarosColorCorrection baseline
	local gradedLuma = 0.2126 * r + 0.7152 * g + 0.0722 * b
	r = gradedLuma + (r - gradedLuma) * 0.94
	g = gradedLuma + (g - gradedLuma) * 0.94
	b = gradedLuma + (b - gradedLuma) * 0.94

	r = filmicCurve(r)
	g = filmicCurve(g)
	b = filmicCurve(b)

	local ceil = RuntimeFilmicLut.SRGB_CEILING
	return math.clamp(linearToSrgb(r), 0, ceil), math.clamp(linearToSrgb(g), 0, ceil), math.clamp(linearToSrgb(b), 0, ceil)
end

-- Generates the raw 1024x32 RGBA8 pixel buffer (131,072 bytes) for headless testing or EditableImage:WritePixelsBuffer
function RuntimeFilmicLut.buildLutBuffer(): buffer
	local size = RuntimeFilmicLut.LUT_SIZE
	local width = RuntimeFilmicLut.LUT_WIDTH
	local height = RuntimeFilmicLut.LUT_HEIGHT
	local buf = buffer.create(width * height * 4)
	local inv = 1.0 / (size - 1)

	for bIdx = 0, size - 1 do
		local sb = bIdx * inv
		local sliceOffsetX = bIdx * size
		for gIdx = 0, size - 1 do
			local sg = gIdx * inv
			local rowOffset = gIdx * width
			for rIdx = 0, size - 1 do
				local sr = rIdx * inv
				local outR, outG, outB = RuntimeFilmicLut.sampleFilmicRgb(sr, sg, sb)
				local px = (rowOffset + sliceOffsetX + rIdx) * 4
				buffer.writeu8(buf, px, math.floor(outR * 255 + 0.5))
				buffer.writeu8(buf, px + 1, math.floor(outG * 255 + 0.5))
				buffer.writeu8(buf, px + 2, math.floor(outB * 255 + 0.5))
				buffer.writeu8(buf, px + 3, 255)
			end
		end
	end

	return buf
end

function RuntimeFilmicLut.getLutDimensions(): (number, number, number) return RuntimeFilmicLut.LUT_WIDTH, RuntimeFilmicLut.LUT_HEIGHT, RuntimeFilmicLut.LUT_SIZE end

-- Attempts to construct and cache the 1024x32 EditableImage via AssetService:CreateEditableImage.
-- Returns nil safely on headless runtimes or older engines.
function RuntimeFilmicLut.getOrCreateEditableImage(): any?
	if _initAttempted then return _cachedImage end
	_initAttempted = true

	local ok, img = pcall(function()
		local asAny: any = AssetService
		if type(asAny.CreateEditableImage) ~= "function" then return nil end
		local dim = Vector2.new(RuntimeFilmicLut.LUT_WIDTH, RuntimeFilmicLut.LUT_HEIGHT)
		local editable = (asAny.CreateEditableImage :: (any, any) -> any)(asAny, { Size = dim })
		if not editable then return nil end
		local buf = RuntimeFilmicLut.buildLutBuffer()
		if type(editable.WritePixelsBuffer) == "function" then
			editable:WritePixelsBuffer(Vector2.zero, dim, buf)
		elseif type(editable.WritePixels) == "function" then
			local pixels = table.create(RuntimeFilmicLut.LUT_WIDTH * RuntimeFilmicLut.LUT_HEIGHT * 4)
			local total = RuntimeFilmicLut.LUT_WIDTH * RuntimeFilmicLut.LUT_HEIGHT
			for i = 0, total - 1 do
				local o = i * 4
				pixels[o + 1] = buffer.readu8(buf, o) / 255
				pixels[o + 2] = buffer.readu8(buf, o + 1) / 255
				pixels[o + 3] = buffer.readu8(buf, o + 2) / 255
				pixels[o + 4] = 1
			end
			(editable.WritePixels :: (any, Vector2, Vector2, any) -> ())(editable, Vector2.zero, dim, pixels)
		else
			return nil
		end
		return editable
	end)

	if ok and img ~= nil then
		_cachedImage = img
		pcall(function()
			local contentLib: any = Content
			if type(contentLib) == "table" and type(contentLib.fromObject) == "function" then _cachedContent = (contentLib.fromObject :: (any) -> any)(img) end
		end)
	end

	return _cachedImage
end

-- Assigns the cached 1024x32 EditableImage 3D LUT to ColorCorrectionEffect.ColorLutContent (pcall-guarded).
function RuntimeFilmicLut.applyToColorCorrection(cc: ColorCorrectionEffect?): boolean
	if not cc then return false end
	local img = RuntimeFilmicLut.getOrCreateEditableImage()
	if not img then return false end
	local ok = pcall(function()
		local ccAny: any = cc
		if _cachedContent ~= nil then
			ccAny.ColorLutContent = _cachedContent
		else
			ccAny.ColorLutContent = img
		end
	end)
	return ok
end

function RuntimeFilmicLut.destroy()
	if _cachedImage then pcall(function() _cachedImage:Destroy() end) end
	_cachedImage = nil
	_cachedContent = nil
	_initAttempted = false
end

return RuntimeFilmicLut
