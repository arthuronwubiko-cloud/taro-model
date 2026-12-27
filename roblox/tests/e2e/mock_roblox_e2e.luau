--!nonstrict
-- Headless Roblox VM Runtime, Strict Crash Traps & Recursive GUI Layout Engine
-- Strictly RAM-only (zero cloud/disk writes). Built for opaque-box E2E verification.

local rootEnv = getfenv(0)

local MockEnv = {}

-- ============================================================================
-- 1. Pure Datatypes & Math (Vector2, Vector3, CFrame, Color3, UDim, UDim2, Enum)
-- ============================================================================
local function buildDatatypes()
	local DT = {}

	-- typeof wrapper honoring __rbxType
	local nativeType = type
	function DT.typeof(v)
		if nativeType(v) == "table" then
			local rt = rawget(v, "__rbxType")
			if rt ~= nil then
				return rt
			end
		end
		return nativeType(v)
	end

	-- Enum metatable with canonical numeric Values + memoized EnumItems
	local CANONICAL_ENUM_VALUES = {
		RenderPriority = { First = 0, Input = 100, Camera = 200, Character = 300, Last = 2000 },
		ApplyStrokeMode = { Contextual = 0, Border = 1 },
		ScreenInsets = { None = 0, DeviceSafeInsets = 1, CoreUISafeInsets = 2, TopbarSafeInsets = 3 },
		PreferredInput = { KeyboardAndMouse = 0, Touch = 1, Gamepad = 2 },
		SortOrder = { Name = 0, Custom = 1, LayoutOrder = 2 },
		FillDirection = { Horizontal = 0, Vertical = 1 },
		HorizontalAlignment = { Center = 0, Left = 1, Right = 2 },
		VerticalAlignment = { Center = 0, Top = 1, Bottom = 2 },
		AspectType = { FitWithinMaxSize = 0, ScaleWithParentSize = 1 },
		DominantAxis = { Width = 0, Height = 1 },
		KeyCode = { Unknown = 0 },
		InputActionType = { Bool = 0, Direction1D = 1, Direction2D = 2, Direction3D = 3, ViewportPosition = 4 },
		CameraType = { Fixed = 0, Attach = 1, Watch = 2, Track = 3, Follow = 4, Custom = 5, Scriptable = 6, Orbital = 7 },
		Technology = { Legacy = 0, Voxel = 1, Compatibility = 2, ShadowMap = 3, Future = 4, Unified = 5 },
		AutomaticSize = { None = 0, X = 1, Y = 2, XY = 3 },
		RaycastFilterType = { Exclude = 0, Include = 1, Blacklist = 0, Whitelist = 1 },
		ModelStreamingMode = { Default = 0, Atomic = 1, Persistent = 2, PersistentPerPlayer = 3, Nonatomic = 4 },
		HumanoidStateType = {
			FallingDown = 0, Ragdoll = 1, GettingUp = 2, Jumping = 3, Swimming = 4,
			Freefall = 5, Flying = 6, Landed = 7, Running = 8, RunningNoPhysics = 10,
			StrafingNoPhysics = 11, Climbing = 12, Seated = 13, PlatformStanding = 14,
			Dead = 15, Physics = 16, None = 18,
		},
		UserInputType = {
			MouseButton1 = 0, MouseButton2 = 1, MouseButton3 = 2, MouseWheel = 3,
			MouseMovement = 4, Touch = 7, Keyboard = 8, Focus = 9, Gamepad1 = 12, None = 21,
		},
		UserInputState = { Begin = 0, Change = 1, End = 2, Cancel = 3, None = 4 },
		PathStatus = { Success = 0, NoPath = 5, ClosestNoPath = 1, ClosestOutOfRange = 2, FailStartNotEmpty = 3, FailFinishNotEmpty = 4 },
		ProductPurchaseDecision = { NotProcessedYet = 0, PurchaseGranted = 1 },
	}

	local enumFamilies = {}
	local EnumRoot = setmetatable({}, {
		__index = function(_, famName)
			local fam = enumFamilies[famName]
			if fam then
				return fam
			end
			local items = {}
			local nextVal = 100
			local knownVals = CANONICAL_ENUM_VALUES[famName] or {}
			fam = {
				_name = famName,
				__rbxType = "Enum",
				GetEnumItems = function()
					local out = {}
					for _, item in pairs(items) do
						table.insert(out, item)
					end
					return out
				end,
			}
			setmetatable(fam, {
				__tostring = function()
					return "Enum." .. famName
				end,
				__index = function(_, itemName)
					local it = items[itemName]
					if it then
						return it
					end
					local v = knownVals[itemName]
					if v == nil then
						nextVal += 1
						v = nextVal
					end
					it = setmetatable({
						Name = itemName,
						Value = v,
						EnumType = fam,
						__rbxType = "EnumItem",
					}, {
						__tostring = function()
							return "Enum." .. famName .. "." .. itemName
						end,
					})
					items[itemName] = it
					return it
				end,
			})
			enumFamilies[famName] = fam
			return fam
		end,
	})
	DT.Enum = EnumRoot

	-- Vector2
	local Vector2 = {}
	local Vector2MT = {}
	local function newV2(x, y)
		return setmetatable({ X = x or 0, Y = y or 0, __rbxType = "Vector2" }, Vector2MT)
	end
	Vector2MT.__index = function(self, k)
		if k == "Magnitude" then
			return math.sqrt(self.X * self.X + self.Y * self.Y)
		elseif k == "Unit" then
			local m = math.sqrt(self.X * self.X + self.Y * self.Y)
			if m < 1e-9 then
				return newV2(0, 0)
			end
			return newV2(self.X / m, self.Y / m)
		elseif k == "Dot" then
			return function(a, b) return a.X * b.X + a.Y * b.Y end
		elseif k == "Cross" then
			return function(a, b) return a.X * b.Y - a.Y * b.X end
		elseif k == "Lerp" then
			return function(a, b, t) return newV2(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t) end
		elseif k == "FuzzyEq" then
			return function(a, b, eps)
				eps = eps or 1e-5
				return math.abs(a.X - b.X) <= eps and math.abs(a.Y - b.Y) <= eps
			end
		end
		return nil
	end
	Vector2MT.__add = function(a, b) return newV2(a.X + b.X, a.Y + b.Y) end
	Vector2MT.__sub = function(a, b) return newV2(a.X - b.X, a.Y - b.Y) end
	Vector2MT.__unm = function(a) return newV2(-a.X, -a.Y) end
	Vector2MT.__mul = function(a, b)
		if type(a) == "number" then return newV2(a * b.X, a * b.Y) end
		if type(b) == "number" then return newV2(a.X * b, a.Y * b) end
		return newV2(a.X * b.X, a.Y * b.Y)
	end
	Vector2MT.__div = function(a, b)
		if type(b) == "number" then return newV2(a.X / b, a.Y / b) end
		return newV2(a.X / b.X, a.Y / b.Y)
	end
	Vector2MT.__eq = function(a, b)
		return type(a) == "table" and type(b) == "table" and a.X == b.X and a.Y == b.Y
	end
	Vector2MT.__tostring = function(a)
		return string.format("%g, %g", a.X, a.Y)
	end
	Vector2.new = newV2
	Vector2.zero = newV2(0, 0)
	Vector2.one = newV2(1, 1)
	Vector2.xAxis = newV2(1, 0)
	Vector2.yAxis = newV2(0, 1)
	DT.Vector2 = Vector2

	-- Vector3
	local Vector3 = {}
	local Vector3MT = {}
	local function newV3(x, y, z)
		return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __rbxType = "Vector3" }, Vector3MT)
	end
	Vector3MT.__index = function(self, k)
		if k == "Magnitude" then
			return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
		elseif k == "Unit" then
			local m = math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
			if m < 1e-9 then
				return newV3(0, 0, 0)
			end
			return newV3(self.X / m, self.Y / m, self.Z / m)
		elseif k == "Dot" then
			return function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
		elseif k == "Cross" then
			return function(a, b)
				return newV3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
			end
		elseif k == "Lerp" then
			return function(a, b, t)
				return newV3(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t)
			end
		elseif k == "FuzzyEq" then
			return function(a, b, eps)
				eps = eps or 1e-5
				return math.abs(a.X - b.X) <= eps and math.abs(a.Y - b.Y) <= eps and math.abs(a.Z - b.Z) <= eps
			end
		elseif k == "Abs" then
			return function(a) return newV3(math.abs(a.X), math.abs(a.Y), math.abs(a.Z)) end
		elseif k == "Max" then
			return function(a, b) return newV3(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z)) end
		elseif k == "Min" then
			return function(a, b) return newV3(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z)) end
		end
		return nil
	end
	Vector3MT.__add = function(a, b) return newV3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
	Vector3MT.__sub = function(a, b) return newV3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
	Vector3MT.__unm = function(a) return newV3(-a.X, -a.Y, -a.Z) end
	Vector3MT.__mul = function(a, b)
		if type(a) == "number" then return newV3(a * b.X, a * b.Y, a * b.Z) end
		if type(b) == "number" then return newV3(a.X * b, a.Y * b, a.Z * b) end
		return newV3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
	end
	Vector3MT.__div = function(a, b)
		if type(b) == "number" then return newV3(a.X / b, a.Y / b, a.Z / b) end
		return newV3(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
	end
	Vector3MT.__eq = function(a, b)
		return type(a) == "table" and type(b) == "table" and a.X == b.X and a.Y == b.Y and a.Z == b.Z
	end
	Vector3MT.__tostring = function(a)
		return string.format("%g, %g, %g", a.X, a.Y, a.Z)
	end
	Vector3.new = newV3
	Vector3.zero = newV3(0, 0, 0)
	Vector3.one = newV3(1, 1, 1)
	Vector3.xAxis = newV3(1, 0, 0)
	Vector3.yAxis = newV3(0, 1, 0)
	Vector3.zAxis = newV3(0, 0, 1)
	DT.Vector3 = Vector3

	-- CFrame (exact 3x3 rotation matrix + translation)
	local CFrame = {}
	local CFrameMT = {}
	local function makeCF(x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22)
		return setmetatable({
			X = x or 0, Y = y or 0, Z = z or 0,
			r00 = r00 or 1, r01 = r01 or 0, r02 = r02 or 0,
			r10 = r10 or 0, r11 = r11 or 1, r12 = r12 or 0,
			r20 = r20 or 0, r21 = r21 or 0, r22 = r22 or 1,
			__rbxType = "CFrame",
		}, CFrameMT)
	end

	local function cfMulCF(a, b)
		local nx = a.X + a.r00 * b.X + a.r01 * b.Y + a.r02 * b.Z
		local ny = a.Y + a.r10 * b.X + a.r11 * b.Y + a.r12 * b.Z
		local nz = a.Z + a.r20 * b.X + a.r21 * b.Y + a.r22 * b.Z
		return makeCF(
			nx, ny, nz,
			a.r00 * b.r00 + a.r01 * b.r10 + a.r02 * b.r20,
			a.r00 * b.r01 + a.r01 * b.r11 + a.r02 * b.r21,
			a.r00 * b.r02 + a.r01 * b.r12 + a.r02 * b.r22,
			a.r10 * b.r00 + a.r11 * b.r10 + a.r12 * b.r20,
			a.r10 * b.r01 + a.r11 * b.r11 + a.r12 * b.r21,
			a.r10 * b.r02 + a.r11 * b.r12 + a.r12 * b.r22,
			a.r20 * b.r00 + a.r21 * b.r10 + a.r22 * b.r20,
			a.r20 * b.r01 + a.r21 * b.r11 + a.r22 * b.r21,
			a.r20 * b.r02 + a.r21 * b.r12 + a.r22 * b.r22
		)
	end

	local function cfMulV3(a, v)
		return newV3(
			a.X + a.r00 * v.X + a.r01 * v.Y + a.r02 * v.Z,
			a.Y + a.r10 * v.X + a.r11 * v.Y + a.r12 * v.Z,
			a.Z + a.r20 * v.X + a.r21 * v.Y + a.r22 * v.Z
		)
	end

	local function cfInverse(a)
		local r00, r01, r02 = a.r00, a.r10, a.r20
		local r10, r11, r12 = a.r01, a.r11, a.r21
		local r20, r21, r22 = a.r02, a.r12, a.r22
		local tx = -(r00 * a.X + r01 * a.Y + r02 * a.Z)
		local ty = -(r10 * a.X + r11 * a.Y + r12 * a.Z)
		local tz = -(r20 * a.X + r21 * a.Y + r22 * a.Z)
		return makeCF(tx, ty, tz, r00, r01, r02, r10, r11, r12, r20, r21, r22)
	end

	local function cfLookAt(at, target, up)
		up = up or newV3(0, 1, 0)
		local diff = target - at
		if diff.Magnitude < 1e-6 then
			return makeCF(at.X, at.Y, at.Z)
		end
		local back = (at - target).Unit
		local right = up:Cross(back)
		if right.Magnitude < 1e-6 then
			right = newV3(1, 0, 0):Cross(back)
			if right.Magnitude < 1e-6 then
				right = newV3(0, 0, 1):Cross(back)
			end
		end
		right = right.Unit
		local trueUp = back:Cross(right).Unit
		return makeCF(
			at.X, at.Y, at.Z,
			right.X, trueUp.X, back.X,
			right.Y, trueUp.Y, back.Y,
			right.Z, trueUp.Z, back.Z
		)
	end

	local function cfAngles(rx, ry, rz)
		rx, ry, rz = rx or 0, ry or 0, rz or 0
		local cx, sx = math.cos(rx), math.sin(rx)
		local cy, sy = math.cos(ry), math.sin(ry)
		local cz, sz = math.cos(rz), math.sin(rz)
		local mx = makeCF(0, 0, 0, 1, 0, 0, 0, cx, -sx, 0, sx, cx)
		local my = makeCF(0, 0, 0, cy, 0, sy, 0, 1, 0, -sy, 0, cy)
		local mz = makeCF(0, 0, 0, cz, -sz, 0, sz, cz, 0, 0, 0, 1)
		return cfMulCF(cfMulCF(mx, my), mz)
	end

	local function cfFromOrientation(rx, ry, rz)
		rx, ry, rz = rx or 0, ry or 0, rz or 0
		local cx, sx = math.cos(rx), math.sin(rx)
		local cy, sy = math.cos(ry), math.sin(ry)
		local cz, sz = math.cos(rz), math.sin(rz)
		local my = makeCF(0, 0, 0, cy, 0, sy, 0, 1, 0, -sy, 0, cy)
		local mx = makeCF(0, 0, 0, 1, 0, 0, 0, cx, -sx, 0, sx, cx)
		local mz = makeCF(0, 0, 0, cz, -sz, 0, sz, cz, 0, 0, 0, 1)
		return cfMulCF(cfMulCF(my, mx), mz)
	end

	CFrameMT.__index = function(self, k)
		if k == "Position" or k == "p" then
			return newV3(self.X, self.Y, self.Z)
		elseif k == "LookVector" then
			return newV3(-self.r02, -self.r12, -self.r22)
		elseif k == "RightVector" then
			return newV3(self.r00, self.r10, self.r20)
		elseif k == "UpVector" then
			return newV3(self.r01, self.r11, self.r21)
		elseif k == "Rotation" then
			return makeCF(0, 0, 0, self.r00, self.r01, self.r02, self.r10, self.r11, self.r12, self.r20, self.r21, self.r22)
		elseif k == "Inverse" then
			return cfInverse
		elseif k == "ToWorldSpace" then
			return function(a, b) return cfMulCF(a, b) end
		elseif k == "ToObjectSpace" then
			return function(a, b) return cfMulCF(cfInverse(a), b) end
		elseif k == "PointToWorldSpace" then
			return function(a, v) return cfMulV3(a, v) end
		elseif k == "VectorToWorldSpace" then
			return function(a, v)
				return newV3(
					a.r00 * v.X + a.r01 * v.Y + a.r02 * v.Z,
					a.r10 * v.X + a.r11 * v.Y + a.r12 * v.Z,
					a.r20 * v.X + a.r21 * v.Y + a.r22 * v.Z
				)
			end
		elseif k == "PointToObjectSpace" then
			return function(a, v) return cfMulV3(cfInverse(a), v) end
		elseif k == "VectorToObjectSpace" then
			return function(a, v)
				local inv = cfInverse(a)
				return newV3(
					inv.r00 * v.X + inv.r01 * v.Y + inv.r02 * v.Z,
					inv.r10 * v.X + inv.r11 * v.Y + inv.r12 * v.Z,
					inv.r20 * v.X + inv.r21 * v.Y + inv.r22 * v.Z
				)
			end
		elseif k == "Lerp" then
			return function(a, b, alpha)
				local px = a.X + (b.X - a.X) * alpha
				local py = a.Y + (b.Y - a.Y) * alpha
				local pz = a.Z + (b.Z - a.Z) * alpha
				if alpha >= 0.5 then
					return makeCF(px, py, pz, b.r00, b.r01, b.r02, b.r10, b.r11, b.r12, b.r20, b.r21, b.r22)
				end
				return makeCF(px, py, pz, a.r00, a.r01, a.r02, a.r10, a.r11, a.r12, a.r20, a.r21, a.r22)
			end
		elseif k == "GetComponents" then
			return function(a)
				return a.X, a.Y, a.Z, a.r00, a.r01, a.r02, a.r10, a.r11, a.r12, a.r20, a.r21, a.r22
			end
		elseif k == "ToOrientation" or k == "ToEulerAnglesYXZ" then
			return function(a)
				local rx = math.asin(math.clamp(-a.r12, -1, 1))
				local ry = math.atan2(a.r02, a.r22)
				local rz = math.atan2(a.r10, a.r11)
				return rx, ry, rz
			end
		elseif k == "ToEulerAnglesXYZ" then
			return function(a)
				local ry = math.asin(math.clamp(a.r02, -1, 1))
				local rx = math.atan2(-a.r12, a.r22)
				local rz = math.atan2(-a.r01, a.r00)
				return rx, ry, rz
			end
		end
		return nil
	end
	CFrameMT.__mul = function(a, b)
		if DT.typeof(b) == "Vector3" then
			return cfMulV3(a, b)
		end
		return cfMulCF(a, b)
	end
	CFrameMT.__add = function(a, v)
		return makeCF(a.X + v.X, a.Y + v.Y, a.Z + v.Z, a.r00, a.r01, a.r02, a.r10, a.r11, a.r12, a.r20, a.r21, a.r22)
	end
	CFrameMT.__sub = function(a, v)
		return makeCF(a.X - v.X, a.Y - v.Y, a.Z - v.Z, a.r00, a.r01, a.r02, a.r10, a.r11, a.r12, a.r20, a.r21, a.r22)
	end
	CFrameMT.__tostring = function(a)
		return string.format("CFrame(%g, %g, %g)", a.X, a.Y, a.Z)
	end
	function CFrame.new(...)
		local n = select("#", ...)
		if n == 0 then
			return makeCF(0, 0, 0)
		elseif n == 1 then
			local v = ...
			return makeCF(v.X, v.Y, v.Z)
		elseif n == 2 then
			local a, b = ...
			return cfLookAt(a, b)
		elseif n == 3 then
			local x, y, z = ...
			return makeCF(x, y, z)
		elseif n == 12 then
			return makeCF(...)
		elseif n == 7 then
			local x, y, z, qx, qy, qz, qw = ...
			local xx, yy, zz = qx * qx, qy * qy, qz * qz
			local xy, xz, yz = qx * qy, qx * qz, qy * qz
			local wx, wy, wz = qw * qx, qw * qy, qw * qz
			return makeCF(
				x, y, z,
				1 - 2 * (yy + zz), 2 * (xy - wz), 2 * (xz + wy),
				2 * (xy + wz), 1 - 2 * (xx + zz), 2 * (yz - wx),
				2 * (xz - wy), 2 * (yz + wx), 1 - 2 * (xx + yy)
			)
		end
		return makeCF(0, 0, 0)
	end
	CFrame.identity = makeCF(0, 0, 0)
	CFrame.Angles = cfAngles
	CFrame.fromEulerAnglesXYZ = cfAngles
	CFrame.fromOrientation = cfFromOrientation
	CFrame.fromEulerAnglesYXZ = cfFromOrientation
	CFrame.lookAt = cfLookAt
	function CFrame.fromAxisAngle(axis, angle)
		local u = axis.Unit
		local c, s = math.cos(angle), math.sin(angle)
		local t = 1 - c
		return makeCF(
			0, 0, 0,
			t * u.X * u.X + c, t * u.X * u.Y - s * u.Z, t * u.X * u.Z + s * u.Y,
			t * u.X * u.Y + s * u.Z, t * u.Y * u.Y + c, t * u.Y * u.Z - s * u.X,
			t * u.X * u.Z - s * u.Y, t * u.Y * u.Z + s * u.X, t * u.Z * u.Z + c
		)
	end
	DT.CFrame = CFrame

	-- Color3
	local Color3 = {}
	local Color3MT = {}
	local function newColor3(r, g, b)
		return setmetatable({ R = r or 0, G = g or 0, B = b or 0, __rbxType = "Color3" }, Color3MT)
	end
	Color3MT.__index = {
		Lerp = function(a, b, t)
			return newColor3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
		end,
		ToHSV = function(c)
			local maxc = math.max(c.R, c.G, c.B)
			local minc = math.min(c.R, c.G, c.B)
			local d = maxc - minc
			local h = 0
			if d > 1e-6 then
				if maxc == c.R then
					h = ((c.G - c.B) / d) % 6
				elseif maxc == c.G then
					h = (c.B - c.R) / d + 2
				else
					h = (c.R - c.G) / d + 4
				end
				h /= 6
			end
			local s = if maxc > 1e-6 then d / maxc else 0
			return h, s, maxc
		end,
		ToHex = function(c)
			return string.format(
				"%02x%02x%02x",
				math.clamp(math.floor(c.R * 255 + 0.5), 0, 255),
				math.clamp(math.floor(c.G * 255 + 0.5), 0, 255),
				math.clamp(math.floor(c.B * 255 + 0.5), 0, 255)
			)
		end,
	}
	Color3MT.__eq = function(a, b)
		return type(a) == "table" and type(b) == "table"
			and math.abs((a.R or 0) - (b.R or 0)) < 1e-5
			and math.abs((a.G or 0) - (b.G or 0)) < 1e-5
			and math.abs((a.B or 0) - (b.B or 0)) < 1e-5
	end
	Color3MT.__tostring = function(c)
		return string.format("Color3(%g, %g, %g)", c.R, c.G, c.B)
	end
	Color3.new = newColor3
	function Color3.fromRGB(r, g, b)
		return newColor3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
	end
	function Color3.fromHSV(h, s, v)
		h = (h or 0) % 1
		s = s or 0
		v = v or 0
		local i = math.floor(h * 6)
		local f = h * 6 - i
		local p = v * (1 - s)
		local q = v * (1 - f * s)
		local t = v * (1 - (1 - f) * s)
		local m = i % 6
		if m == 0 then return newColor3(v, t, p)
		elseif m == 1 then return newColor3(q, v, p)
		elseif m == 2 then return newColor3(p, v, t)
		elseif m == 3 then return newColor3(p, q, v)
		elseif m == 4 then return newColor3(t, p, v)
		else return newColor3(v, p, q) end
	end
	function Color3.fromHex(hex)
		local clean = tostring(hex or "000000"):gsub("^#", "")
		local r = tonumber(clean:sub(1, 2), 16) or 0
		local g = tonumber(clean:sub(3, 4), 16) or 0
		local b = tonumber(clean:sub(5, 6), 16) or 0
		return newColor3(r / 255, g / 255, b / 255)
	end
	DT.Color3 = Color3

	-- BrickColor
	DT.BrickColor = {
		new = function(arg)
			if DT.typeof(arg) == "Color3" then
				return { Name = "Custom", Color = arg, __rbxType = "BrickColor" }
			end
			return { Name = tostring(arg or "Medium stone grey"), Color = Color3.fromRGB(163, 162, 165), __rbxType = "BrickColor" }
		end,
	}

	-- UDim & UDim2
	local UDim = {}
	local UDimMT = {
		__add = function(a, b) return UDim.new(a.Scale + b.Scale, a.Offset + b.Offset) end,
		__sub = function(a, b) return UDim.new(a.Scale - b.Scale, a.Offset - b.Offset) end,
		__eq = function(a, b) return a.Scale == b.Scale and a.Offset == b.Offset end,
	}
	function UDim.new(s, o)
		return setmetatable({ Scale = s or 0, Offset = o or 0, __rbxType = "UDim" }, UDimMT)
	end
	DT.UDim = UDim

	local UDim2 = {}
	local UDim2MT = {
		__add = function(a, b)
			return UDim2.new(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset)
		end,
		__sub = function(a, b)
			return UDim2.new(a.X.Scale - b.X.Scale, a.X.Offset - b.X.Offset, a.Y.Scale - b.Y.Scale, a.Y.Offset - b.Y.Offset)
		end,
		__eq = function(a, b)
			return a.X == b.X and a.Y == b.Y
		end,
		__index = function(self, k)
			if k == "Width" then return self.X
			elseif k == "Height" then return self.Y
			elseif k == "Lerp" then
				return function(a, b, t)
					return UDim2.new(
						a.X.Scale + (b.X.Scale - a.X.Scale) * t,
						a.X.Offset + (b.X.Offset - a.X.Offset) * t,
						a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t,
						a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t
					)
				end
			end
			return nil
		end,
	}
	function UDim2.new(a, b, c, d)
		if type(a) == "table" and a.__rbxType == "UDim" then
			return setmetatable({ X = a, Y = b or UDim.new(0, 0), __rbxType = "UDim2" }, UDim2MT)
		end
		return setmetatable({ X = UDim.new(a or 0, b or 0), Y = UDim.new(c or 0, d or 0), __rbxType = "UDim2" }, UDim2MT)
	end
	function UDim2.fromScale(xs, ys) return UDim2.new(xs or 0, 0, ys or 0, 0) end
	function UDim2.fromOffset(xo, yo) return UDim2.new(0, xo or 0, 0, yo or 0) end
	DT.UDim2 = UDim2

	-- Auxiliary Roblox structs
	DT.Rect = { new = function(x0, y0, x1, y1) return { Min = newV2(x0, y0), Max = newV2(x1, y1), __rbxType = "Rect" } end }
	DT.NumberRange = { new = function(a, b) return { Min = a or 0, Max = b or a or 0, __rbxType = "NumberRange" } end }
	DT.NumberSequenceKeypoint = { new = function(t, v, env) return { Time = t, Value = v, Envelope = env or 0, __rbxType = "NumberSequenceKeypoint" } end }
	DT.NumberSequence = {
		new = function(a, b)
			if type(a) == "table" then return { Keypoints = a, __rbxType = "NumberSequence" } end
			return { Keypoints = { DT.NumberSequenceKeypoint.new(0, a or 0), DT.NumberSequenceKeypoint.new(1, b or a or 0) }, __rbxType = "NumberSequence" }
		end,
	}
	DT.ColorSequenceKeypoint = { new = function(t, c) return { Time = t, Value = c, __rbxType = "ColorSequenceKeypoint" } end }
	DT.ColorSequence = {
		new = function(a, b)
			if type(a) == "table" and a.__rbxType ~= "Color3" then return { Keypoints = a, __rbxType = "ColorSequence" } end
			return { Keypoints = { DT.ColorSequenceKeypoint.new(0, a), DT.ColorSequenceKeypoint.new(1, b or a) }, __rbxType = "ColorSequence" }
		end,
	}
	DT.TweenInfo = {
		new = function(t, style, dir, rep, rev, del)
			return {
				Time = t or 1, EasingStyle = style or EnumRoot.EasingStyle.Quad,
				EasingDirection = dir or EnumRoot.EasingDirection.Out,
				RepeatCount = rep or 0, Reverses = rev or false, DelayTime = del or 0,
				__rbxType = "TweenInfo",
			}
		end,
	}
	DT.RaycastParams = {
		new = function()
			return {
				FilterDescendantsInstances = {},
				FilterType = EnumRoot.RaycastFilterType.Exclude,
				IgnoreWater = false,
				CollisionGroup = "Default",
				__rbxType = "RaycastParams",
			}
		end,
	}
	DT.OverlapParams = {
		new = function()
			return {
				FilterDescendantsInstances = {},
				FilterType = EnumRoot.RaycastFilterType.Exclude,
				MaxParts = 0,
				CollisionGroup = "Default",
				__rbxType = "OverlapParams",
			}
		end,
	}
	DT.PhysicalProperties = {
		new = function(d, f, e, fw, ew)
			return { Density = d or 1, Friction = f or 0.3, Elasticity = e or 0.5, FrictionWeight = fw or 1, ElasticityWeight = ew or 1, __rbxType = "PhysicalProperties" }
		end,
	}
	DT.Font = {
		new = function(family, weight, style)
			return { Family = family or "", Weight = weight or EnumRoot.FontWeight.Regular, Style = style or EnumRoot.FontStyle.Normal, __rbxType = "Font" }
		end,
		fromEnum = function(e) return { Family = tostring(e), Weight = EnumRoot.FontWeight.Regular, Style = EnumRoot.FontStyle.Normal, __rbxType = "Font" } end,
		fromName = function(n, w, s) return { Family = tostring(n), Weight = w or EnumRoot.FontWeight.Regular, Style = s or EnumRoot.FontStyle.Normal, __rbxType = "Font" } end,
		fromId = function(id, w, s) return { Family = "rbxassetid://" .. tostring(id), Weight = w or EnumRoot.FontWeight.Regular, Style = s or EnumRoot.FontStyle.Normal, __rbxType = "Font" } end,
	}
	DT.FloatCurveKey = {
		new = function(t, v, interp)
			return { Time = t or 0, Value = v or 0, Interpolation = interp, __rbxType = "FloatCurveKey" }
		end,
	}
	DT.Content = {
		fromObject = function(obj) return { Object = obj, __rbxType = "Content" } end,
		fromUri = function(uri) return { Uri = uri, __rbxType = "Content" } end,
		none = { __rbxType = "Content" },
	}

	return DT
end

local DT = buildDatatypes()

-- ============================================================================
-- 2. Signal & JSON Utilities
-- ============================================================================
local function createSignal()
	local conns = {}
	local sig = {}
	function sig:Connect(fn)
		local c = { Connected = true, _fn = fn }
		function c:Disconnect()
			c.Connected = false
			for i = #conns, 1, -1 do
				if conns[i] == c then
					table.remove(conns, i)
					break
				end
			end
		end
		table.insert(conns, c)
		return c
	end
	function sig:Once(fn)
		local c
		c = sig:Connect(function(...)
			c:Disconnect()
			fn(...)
		end)
		return c
	end
	function sig:Wait()
		return nil
	end
	function sig:Fire(...)
		local snap = {}
		for i = 1, #conns do
			snap[i] = conns[i]
		end
		for i = 1, #snap do
			local c = snap[i]
			if c.Connected and c._fn then
				c._fn(...)
			end
		end
	end
	function sig:DisconnectAll()
		for i = 1, #conns do
			conns[i].Connected = false
		end
		table.clear(conns)
	end
	sig._conns = conns
	return sig
end

local function jsonEncode(val)
	local t = type(val)
	if val == nil then
		return "null"
	elseif t == "boolean" then
		return if val then "true" else "false"
	elseif t == "number" then
		if val ~= val or val == math.huge or val == -math.huge then
			return "0"
		end
		return tostring(val)
	elseif t == "string" then
		local esc = val:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t")
		return '"' .. esc .. '"'
	elseif t == "table" then
		local isArr = true
		local maxI = 0
		local count = 0
		for k in pairs(val) do
			count += 1
			if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
				isArr = false
				break
			end
			if k > maxI then
				maxI = k
			end
		end
		if isArr and maxI == count then
			local out = {}
			for i = 1, maxI do
				out[i] = jsonEncode(val[i])
			end
			return "[" .. table.concat(out, ",") .. "]"
		else
			local out = {}
			for k, v in pairs(val) do
				table.insert(out, jsonEncode(tostring(k)) .. ":" .. jsonEncode(v))
			end
			return "{" .. table.concat(out, ",") .. "}"
		end
	end
	return "null"
end

local function jsonDecode(str)
	if type(str) ~= "string" then
		return nil
	end
	local pos = 1
	local len = #str
	local function skipWs()
		while pos <= len do
			local c = str:sub(pos, pos)
			if c == " " or c == "\t" or c == "\n" or c == "\r" then
				pos += 1
			else
				break
			end
		end
	end
	local parseVal
	local function parseStr()
		pos += 1 -- skip opening "
		local buf = {}
		while pos <= len do
			local c = str:sub(pos, pos)
			if c == '"' then
				pos += 1
				return table.concat(buf)
			elseif c == "\\" then
				pos += 1
				local esc = str:sub(pos, pos)
				if esc == "n" then table.insert(buf, "\n")
				elseif esc == "r" then table.insert(buf, "\r")
				elseif esc == "t" then table.insert(buf, "\t")
				else table.insert(buf, esc) end
				pos += 1
			else
				table.insert(buf, c)
				pos += 1
			end
		end
		return table.concat(buf)
	end
	parseVal = function()
		skipWs()
		local c = str:sub(pos, pos)
		if c == '"' then
			return parseStr()
		elseif c == "{" then
			pos += 1
			local obj = {}
			skipWs()
			if str:sub(pos, pos) == "}" then
				pos += 1
				return obj
			end
			while pos <= len do
				skipWs()
				local k = parseStr()
				skipWs()
				if str:sub(pos, pos) == ":" then pos += 1 end
				obj[k] = parseVal()
				skipWs()
				local sep = str:sub(pos, pos)
				if sep == "," then
					pos += 1
				elseif sep == "}" then
					pos += 1
					break
				else
					break
				end
			end
			return obj
		elseif c == "[" then
			pos += 1
			local arr = {}
			skipWs()
			if str:sub(pos, pos) == "]" then
				pos += 1
				return arr
			end
			while pos <= len do
				table.insert(arr, parseVal())
				skipWs()
				local sep = str:sub(pos, pos)
				if sep == "," then
					pos += 1
				elseif sep == "]" then
					pos += 1
					break
				else
					break
				end
			end
			return arr
		elseif str:sub(pos, pos + 3) == "true" then
			pos += 4
			return true
		elseif str:sub(pos, pos + 4) == "false" then
			pos += 5
			return false
		elseif str:sub(pos, pos + 3) == "null" then
			pos += 4
			return nil
		else
			local s, e = str:find("^-?%d+%.?%d*[eE]?[+-]?%d*", pos)
			if s then
				local num = tonumber(str:sub(s, e))
				pos = e + 1
				return num
			end
			return nil
		end
	end
	return parseVal()
end

-- ============================================================================
-- 3. Class Inheritance & Strict Crash-Trap Tables
-- ============================================================================
local PARENT_CLASS = {
	Part = "BasePart", WedgePart = "BasePart", MeshPart = "BasePart",
	Seat = "BasePart", VehicleSeat = "BasePart", SpawnLocation = "BasePart",
	CornerWedgePart = "BasePart", TrussPart = "BasePart", UnionOperation = "BasePart",
	BasePart = "PVInstance", Model = "PVInstance", PVInstance = "Instance",
	ScreenGui = "LayerCollector", BillboardGui = "LayerCollector", SurfaceGui = "LayerCollector",
	LayerCollector = "GuiBase2d",
	Frame = "GuiObject", ScrollingFrame = "GuiObject", CanvasGroup = "GuiObject",
	TextLabel = "GuiObject", ImageLabel = "GuiObject", ViewportFrame = "GuiObject",
	TextBox = "GuiObject", TextButton = "GuiButton", ImageButton = "GuiButton",
	GuiButton = "GuiObject", GuiObject = "GuiBase2d", GuiBase2d = "Instance",
	PointLight = "Light", SpotLight = "Light", SurfaceLight = "Light", Light = "Instance",
	IntValue = "ValueBase", NumberValue = "ValueBase", StringValue = "ValueBase",
	BoolValue = "ValueBase", ObjectValue = "ValueBase", ValueBase = "Instance",
	Script = "BaseScript", LocalScript = "BaseScript", BaseScript = "LuaSourceContainer",
	ModuleScript = "LuaSourceContainer", LuaSourceContainer = "Instance",
	UIListLayout = "UIGridStyleLayout", UIGridLayout = "UIGridStyleLayout",
	UIGridStyleLayout = "UILayout", UILayout = "UIComponent",
	UIStroke = "UIComponent", UICorner = "UIComponent", UIGradient = "UIComponent",
	UIScale = "UIComponent", UISizeConstraint = "UIComponent",
	UIAspectRatioConstraint = "UIComponent", UIPadding = "UIComponent",
	UIComponent = "Instance",
	Motor6D = "JointInstance", Weld = "JointInstance", JointInstance = "Instance",
}

local function classIsA(cls, target)
	if cls == target or target == "Instance" then
		return true
	end
	local cur = PARENT_CLASS[cls]
	while cur do
		if cur == target then
			return true
		end
		cur = PARENT_CLASS[cur]
	end
	return false
end

local FORBIDDEN_BASEPART_MATERIALS = {
	Rock = true,
	Mud = true,
	Ground = true,
	Water = true,
}

-- ============================================================================
-- 4. Runtime State Factory (`MockEnv.reset`)
-- ============================================================================
local persistedDataStores = {} -- optional persistence across reset({ keepDataStore = true })
local currentState = nil

local function buildState(opts)
	opts = opts or {}
	local proj = rootEnv.__E2E_PROJECT_JSON or {}

	local S = {
		virtualClock = 1000.0,
		virtualUnixBase = 1767225600,
		isServer = if opts.isServer ~= nil then opts.isServer else true,
		isClient = if opts.isClient ~= nil then opts.isClient else true,
		isStudio = if opts.isStudio ~= nil then opts.isStudio else true,
		editableMeshMode = opts.editableMeshMode or "Enabled",
		styleEngineAvailable = if opts.styleEngineAvailable ~= nil then opts.styleEngineAvailable else true,
		dataStoreFailMode = opts.dataStoreFailMode == true,
		queueDefer = false,
		deferFlushing = false,

		-- Viewport & SafeInsets (default 1920x1080 Desktop)
		viewportW = 1920,
		viewportH = 1080,
		safeInsets = { left = 0, top = 0, right = 0, bottom = 0 },

		-- Scheduler queues
		spawnedSet = {},
		scheduledCoroutines = {},
		scheduledDelays = {},
		deferredQueue = {},
		renderStepBindings = {},
		spawnErrors = {},

		-- Spy logs & counters
		remoteLog = {},
		teleportLog = {},
		hapticLog = {},
		soundLog = {},
		analyticsLog = {},
		terrainFillLog = {},
		defaultLoadingScreenRemoved = false,
		editableMeshCalls = 0,
		editableMeshPartCalls = 0,
		editableImageCalls = 0,
		dataStoreWrites = 0,
		dataStoreReads = 0,
		preloadedCount = 0,
		guidSeq = 0,
		raycastOverride = nil,
		fixedRandom = nil, -- deterministic [0,1) override via MockEnv.setFixedRandom(val); auto-resets on MockEnv.reset()

		-- Violation write-time trackers
		violations = {
			glowingText = {},
			nonBorderStroke = {},
			rgbOver217 = {},
		},

		-- Stores
		dataStores = if opts.keepDataStore then persistedDataStores else {},
		memoryStores = {},
		collectionTags = {}, -- [tag] = { [inst] = true }
		tagAddedSignals = {},
		tagRemovedSignals = {},
		contextActions = {},
		moduleCache = {},
		playersList = {},
		bindToCloseFns = {},
		keyDownMap = {},
		services = {},
	}
	if not opts.keepDataStore then
		persistedDataStores = S.dataStores
	end

	-- Forward declarations
	local makeInstance
	local computeLayoutForScreenGui
	local Lighting

	-- Helpers for InputContext nesting trap
	local function hasInputContextAncestor(inst)
		local cur = inst
		while cur do
			if rawget(cur, "ClassName") == "InputContext" then
				return true
			end
			cur = rawget(cur, "_parent")
		end
		return false
	end

	local function containsInputContext(inst)
		if rawget(inst, "ClassName") == "InputContext" then
			return true
		end
		local ch = rawget(inst, "_children")
		if ch then
			for i = 1, #ch do
				if containsInputContext(ch[i]) then
					return true
				end
			end
		end
		return false
	end

	local function colorMaxChannel(c)
		if type(c) ~= "table" then return 0 end
		return math.max(c.R or 0, c.G or 0, c.B or 0)
	end

	local function getFullName(inst)
		local parts = {}
		local cur = inst
		local guard = 0
		while cur and guard < 64 do
			guard += 1
			local p = rawget(cur, "_props")
			table.insert(parts, 1, (p and p.Name) or rawget(cur, "ClassName") or "?")
			cur = rawget(cur, "_parent")
		end
		return table.concat(parts, ".")
	end

	local function findAncestorScreenGui(inst)
		local cur = inst
		while cur do
			if rawget(cur, "ClassName") == "ScreenGui" then
				return cur
			end
			cur = rawget(cur, "_parent")
		end
		return nil
	end

	-- Instance method table
	local InstanceMethods = {}
	function InstanceMethods:IsA(target)
		return classIsA(rawget(self, "ClassName"), target)
	end
	function InstanceMethods:GetFullName()
		return getFullName(self)
	end
	function InstanceMethods:GetChildren()
		local ch = rawget(self, "_children")
		local out = {}
		for i = 1, #ch do
			out[i] = ch[i]
		end
		return out
	end
	function InstanceMethods:GetDescendants()
		local out = {}
		local function walk(node)
			local ch = rawget(node, "_children")
			for i = 1, #ch do
				local c = ch[i]
				table.insert(out, c)
				walk(c)
			end
		end
		walk(self)
		return out
	end
	function InstanceMethods:FindFirstChild(name, recursive)
		local ch = rawget(self, "_children")
		for i = 1, #ch do
			local c = ch[i]
			if rawget(c, "_props").Name == name then
				return c
			end
		end
		if recursive then
			for i = 1, #ch do
				local found = ch[i]:FindFirstChild(name, true)
				if found then
					return found
				end
			end
		end
		return nil
	end
	function InstanceMethods:WaitForChild(name, _timeout)
		return self:FindFirstChild(name, false)
	end
	function InstanceMethods:FindFirstChildOfClass(cls)
		local ch = rawget(self, "_children")
		for i = 1, #ch do
			if rawget(ch[i], "ClassName") == cls then
				return ch[i]
			end
		end
		return nil
	end
	function InstanceMethods:FindFirstChildWhichIsA(cls, recursive)
		local ch = rawget(self, "_children")
		for i = 1, #ch do
			if classIsA(rawget(ch[i], "ClassName"), cls) then
				return ch[i]
			end
		end
		if recursive then
			for i = 1, #ch do
				local found = ch[i]:FindFirstChildWhichIsA(cls, true)
				if found then
					return found
				end
			end
		end
		return nil
	end
	function InstanceMethods:FindFirstAncestor(name)
		local cur = rawget(self, "_parent")
		while cur do
			if rawget(cur, "_props").Name == name then
				return cur
			end
			cur = rawget(cur, "_parent")
		end
		return nil
	end
	function InstanceMethods:FindFirstAncestorOfClass(cls)
		local cur = rawget(self, "_parent")
		while cur do
			if rawget(cur, "ClassName") == cls then
				return cur
			end
			cur = rawget(cur, "_parent")
		end
		return nil
	end
	function InstanceMethods:FindFirstAncestorWhichIsA(cls)
		local cur = rawget(self, "_parent")
		while cur do
			if classIsA(rawget(cur, "ClassName"), cls) then
				return cur
			end
			cur = rawget(cur, "_parent")
		end
		return nil
	end
	function InstanceMethods:IsDescendantOf(anc)
		local cur = rawget(self, "_parent")
		while cur do
			if cur == anc then
				return true
			end
			cur = rawget(cur, "_parent")
		end
		return false
	end
	function InstanceMethods:SetAttribute(k, v)
		local attrs = rawget(self, "_attrs")
		attrs[k] = v
		local sigs = rawget(self, "_attrSignals")
		if sigs[k] then
			sigs[k]:Fire()
		end
		local anyChanged = rawget(self, "_attrChangedAny")
		if anyChanged then
			anyChanged:Fire(k)
		end
	end
	function InstanceMethods:GetAttribute(k)
		return rawget(self, "_attrs")[k]
	end
	function InstanceMethods:GetAttributes()
		local out = {}
		for k, v in pairs(rawget(self, "_attrs")) do
			out[k] = v
		end
		return out
	end
	function InstanceMethods:GetAttributeChangedSignal(k)
		local sigs = rawget(self, "_attrSignals")
		if not sigs[k] then
			sigs[k] = createSignal()
		end
		return sigs[k]
	end
	function InstanceMethods:GetPropertyChangedSignal(k)
		local sigs = rawget(self, "_propSignals")
		if not sigs[k] then
			sigs[k] = createSignal()
		end
		return sigs[k]
	end
	function InstanceMethods:ClearAllChildren()
		local ch = rawget(self, "_children")
		for i = #ch, 1, -1 do
			ch[i]:Destroy()
		end
	end
	function InstanceMethods:Destroy()
		local destroying = rawget(self, "_destroying")
		if destroying then
			destroying:Fire()
		end
		-- Remove collection tags
		for tag, map in pairs(S.collectionTags) do
			if map[self] then
				map[self] = nil
				if S.tagRemovedSignals[tag] then
					S.tagRemovedSignals[tag]:Fire(self)
				end
			end
		end
		-- Destroy children first
		local ch = rawget(self, "_children")
		for i = #ch, 1, -1 do
			if ch[i] then
				ch[i]:Destroy()
			end
		end
		self.Parent = nil
	end
	function InstanceMethods:Clone()
		local cls = rawget(self, "ClassName")
		local clone = makeInstance(cls)
		local srcProps = rawget(self, "_props")
		local dstProps = rawget(clone, "_props")
		for k, v in pairs(srcProps) do
			dstProps[k] = v
		end
		local srcAttrs = rawget(self, "_attrs")
		local dstAttrs = rawget(clone, "_attrs")
		for k, v in pairs(srcAttrs) do
			dstAttrs[k] = v
		end
		rawset(clone, "_explicitTextStrokeSet", rawget(self, "_explicitTextStrokeSet"))
		rawset(clone, "_bgColorExplicit", rawget(self, "_bgColorExplicit"))
		local ch = rawget(self, "_children")
		for i = 1, #ch do
			local cc = ch[i]:Clone()
			cc.Parent = clone
		end
		if cls == "Model" and srcProps.PrimaryPart then
			dstProps.PrimaryPart = clone:FindFirstChild(srcProps.PrimaryPart.Name)
		end
		return clone
	end

	-- Model methods
	function InstanceMethods:GetPivot()
		local props = rawget(self, "_props")
		if rawget(self, "ClassName") == "Model" then
			local pp = props.PrimaryPart or self:FindFirstChild("HumanoidRootPart") or self:FindFirstChildWhichIsA("BasePart")
			if pp then
				return pp.CFrame
			end
			return props._pivot or DT.CFrame.identity
		elseif classIsA(rawget(self, "ClassName"), "BasePart") then
			return props.CFrame or DT.CFrame.identity
		end
		return DT.CFrame.identity
	end
	function InstanceMethods:PivotTo(cf)
		local props = rawget(self, "_props")
		if rawget(self, "ClassName") == "Model" then
			local oldPivot = self:GetPivot()
			local delta = cf * oldPivot:Inverse()
			props._pivot = cf
			local parts = self:GetDescendants()
			for i = 1, #parts do
				local d = parts[i]
				if classIsA(rawget(d, "ClassName"), "BasePart") then
					local dp = rawget(d, "_props")
					local ncf = delta * (dp.CFrame or DT.CFrame.identity)
					dp.CFrame = ncf
					dp.Position = ncf.Position
				end
			end
			local pp = props.PrimaryPart or self:FindFirstChild("HumanoidRootPart")
			if pp then
				local ppp = rawget(pp, "_props")
				ppp.CFrame = cf
				ppp.Position = cf.Position
			end
		elseif classIsA(rawget(self, "ClassName"), "BasePart") then
			props.CFrame = cf
			props.Position = cf.Position
		end
	end
	function InstanceMethods:MoveTo(pos)
		self:PivotTo(DT.CFrame.new(pos.X, pos.Y, pos.Z))
	end
	function InstanceMethods:SetPrimaryPartCFrame(cf)
		self:PivotTo(cf)
	end
	function InstanceMethods:GetBoundingBox()
		return self:GetPivot(), DT.Vector3.new(8, 8, 8)
	end
	function InstanceMethods:GetExtentsSize()
		return DT.Vector3.new(8, 8, 8)
	end
	function InstanceMethods:AddTag(tag)
		S.services.CollectionService:AddTag(self, tag)
	end
	function InstanceMethods:RemoveTag(tag)
		S.services.CollectionService:RemoveTag(self, tag)
	end
	function InstanceMethods:HasTag(tag)
		return S.services.CollectionService:HasTag(self, tag)
	end

	-- Instance metatable
	local InstanceMT = {}
	function InstanceMT.__index(self, k)
		if k == "Parent" then
			return rawget(self, "_parent")
		elseif k == "Destroying" then
			local d = rawget(self, "_destroying")
			if not d then d = createSignal(); rawset(self, "_destroying", d) end
			return d
		elseif k == "AncestryChanged" then
			local s = rawget(self, "_ancestryChanged")
			if not s then s = createSignal(); rawset(self, "_ancestryChanged", s) end
			return s
		elseif k == "ChildAdded" then
			local s = rawget(self, "_childAdded")
			if not s then s = createSignal(); rawset(self, "_childAdded", s) end
			return s
		elseif k == "ChildRemoved" then
			local s = rawget(self, "_childRemoved")
			if not s then s = createSignal(); rawset(self, "_childRemoved", s) end
			return s
		elseif k == "AttributeChanged" then
			local s = rawget(self, "_attrChangedAny")
			if not s then s = createSignal(); rawset(self, "_attrChangedAny", s) end
			return s
		elseif k == "Technology" and self == Lighting then
			return rawget(self, "_technology")
		elseif k == "AbsolutePosition" or k == "AbsoluteSize" then
			local cls = rawget(self, "ClassName")
			if classIsA(cls, "GuiBase2d") then
				local sg = findAncestorScreenGui(self)
				if sg then
					computeLayoutForScreenGui(sg)
				end
				if k == "AbsolutePosition" then
					return rawget(self, "_absPos") or DT.Vector2.zero
				else
					return rawget(self, "_absSize") or DT.Vector2.zero
				end
			end
		elseif k == "AbsoluteContentSize" then
			local cls = rawget(self, "ClassName")
			if cls == "UIListLayout" or cls == "UIGridLayout" then
				local sg = findAncestorScreenGui(self)
				if sg then
					computeLayoutForScreenGui(sg)
				end
				return rawget(self, "_absContentSize") or DT.Vector2.zero
			end
		end

		local special = rawget(self, "_special")
		if special and special[k] ~= nil then
			return special[k]
		end

		local props = rawget(self, "_props")
		if props[k] ~= nil then
			return props[k]
		end

		if InstanceMethods[k] ~= nil then
			return InstanceMethods[k]
		end

		-- Child lookup fallback (Roblox `parent.ChildName` access)
		local ch = rawget(self, "_children")
		for i = 1, #ch do
			if rawget(ch[i], "_props").Name == k then
				return ch[i]
			end
		end
		return nil
	end

	function InstanceMT.__newindex(self, k, v)
		local cls = rawget(self, "ClassName")
		local props = rawget(self, "_props")

		-- ====================================================================
		-- 5 MANDATORY STRICT CRASH TRAPS (MUST throw error immediately!)
		-- ====================================================================
		-- Trap 1: Invalid ProximityPrompt.KeyboardCode
		if cls == "ProximityPrompt" and k == "KeyboardCode" then
			error("KeyboardCode is not a valid member of ProximityPrompt; use KeyboardKeyCode", 2)
		end

		-- Trap 2: Runtime Lighting.Technology write (PluginSecurity)
		if self == Lighting and k == "Technology" then
			error("Cannot assign Lighting.Technology at runtime (PluginSecurity); configure in default.project.json", 2)
		end

		-- Trap 3: Forbidden Terrain-only BasePart.Material
		if classIsA(cls, "BasePart") and k == "Material" and v ~= nil then
			local matName = if type(v) == "table" then tostring(v.Name) else tostring(v)
			matName = matName:gsub("^Enum%.Material%.", "")
			if FORBIDDEN_BASEPART_MATERIALS[matName] then
				error(
					"Forbidden Terrain-only Material '" .. tostring(matName) .. "' on BasePart '" .. tostring(props.Name) .. "'",
					2
				)
			end
		end

		-- Trap 4: Nested InputContext forbidden
		if k == "Parent" and v ~= nil then
			if containsInputContext(self) and hasInputContextAncestor(v) then
				error("Nested InputContext is forbidden; keep all InputContexts as flat siblings", 2)
			end
		end

		-- Trap 5: Mixed KeyCode + UIButton on same InputBinding
		if cls == "InputBinding" then
			if k == "KeyCode" and v ~= nil and v ~= DT.Enum.KeyCode.Unknown then
				if props.UIButton ~= nil then
					error("InputBinding cannot combine KeyCode and UIButton on the same binding", 2)
				end
			elseif k == "UIButton" and v ~= nil then
				if props.KeyCode ~= nil and props.KeyCode ~= DT.Enum.KeyCode.Unknown then
					error("InputBinding cannot combine UIButton and KeyCode on the same binding", 2)
				end
			end
		end

		-- Handle Parent reparenting
		if k == "Parent" then
			local oldParent = rawget(self, "_parent")
			if oldParent == v then
				return
			end
			if oldParent then
				local och = rawget(oldParent, "_children")
				for i = #och, 1, -1 do
					if och[i] == self then
						table.remove(och, i)
						break
					end
				end
				local remSig = rawget(oldParent, "_childRemoved")
				if remSig then remSig:Fire(self) end
			end
			rawset(self, "_parent", v)
			if v then
				local nch = rawget(v, "_children")
				table.insert(nch, self)
				local addSig = rawget(v, "_childAdded")
				if addSig then addSig:Fire(self) end
			end
			local ps = rawget(self, "_propSignals")["Parent"]
			if ps then ps:Fire() end
			return
		end

		-- Bidirectional CFrame <-> Position sync on BasePart
		if classIsA(cls, "BasePart") then
			if k == "CFrame" and DT.typeof(v) == "CFrame" then
				props.CFrame = v
				props.Position = v.Position
				local ps = rawget(self, "_propSignals")
				if ps.CFrame then ps.CFrame:Fire() end
				if ps.Position then ps.Position:Fire() end
				return
			elseif k == "Position" and DT.typeof(v) == "Vector3" then
				local curCf = props.CFrame or DT.CFrame.identity
				props.Position = v
				props.CFrame = DT.CFrame.new(
					v.X, v.Y, v.Z,
					curCf.r00, curCf.r01, curCf.r02,
					curCf.r10, curCf.r11, curCf.r12,
					curCf.r20, curCf.r21, curCf.r22
				)
				local ps = rawget(self, "_propSignals")
				if ps.Position then ps.Position:Fire() end
				if ps.CFrame then ps.CFrame:Fire() end
				return
			elseif k == "Color" and DT.typeof(v) == "Color3" then
				props.Color = v
				if colorMaxChannel(v) > 217 / 255 + 1e-4 then
					table.insert(S.violations.rgbOver217, {
						path = getFullName(self),
						class = cls,
						prop = "Color",
						maxRgb = math.floor(colorMaxChannel(v) * 255 + 0.5),
					})
				end
				return
			end
		end

		-- Track violation writes (non-throwing, audited alongside final-state scanTreeViolations)
		if (cls == "TextLabel" or cls == "TextButton" or cls == "TextBox") and k == "TextStrokeTransparency" then
			rawset(self, "_explicitTextStrokeSet", true)
			if type(v) == "number" and v < 1 then
				table.insert(S.violations.glowingText, {
					path = getFullName(self),
					value = v,
					text = tostring(props.Text or ""),
				})
			end
		elseif cls == "UIStroke" and k == "ApplyStrokeMode" then
			if v ~= DT.Enum.ApplyStrokeMode.Border then
				table.insert(S.violations.nonBorderStroke, {
					path = getFullName(self),
					mode = tostring(v),
				})
			end
		elseif classIsA(cls, "GuiObject") and (k == "BackgroundColor3" or k == "TextColor3") then
			if k == "BackgroundColor3" then
				rawset(self, "_bgColorExplicit", true)
			end
			if DT.typeof(v) == "Color3" and colorMaxChannel(v) > 217 / 255 + 1e-4 then
				table.insert(S.violations.rgbOver217, {
					path = getFullName(self),
					class = cls,
					prop = k,
					maxRgb = math.floor(colorMaxChannel(v) * 255 + 0.5),
				})
			end
		end

		-- Humanoid health change & Died signal
		if cls == "Humanoid" and k == "Health" then
			local prev = props.Health or 100
			local maxH = props.MaxHealth or 100
			local nv = math.clamp(tonumber(v) or 0, 0, maxH)
			props.Health = nv
			local sp = rawget(self, "_special")
			if nv ~= prev and sp.HealthChanged then
				sp.HealthChanged:Fire(nv)
			end
			if prev > 0 and nv <= 0 and sp.Died then
				sp.Died:Fire()
			end
			return
		elseif cls == "Humanoid" and k == "SeatPart" then
			props.SeatPart = v
			props.Sit = (v ~= nil)
			local sp = rawget(self, "_special")
			if sp.Seated then
				sp.Seated:Fire(v ~= nil, v)
			end
			local ps = rawget(self, "_propSignals")[k]
			if ps then ps:Fire() end
			return
		end

		-- Assign property & fire GetPropertyChangedSignal
		local oldVal = props[k]
		props[k] = v
		if oldVal ~= v then
			local ps = rawget(self, "_propSignals")[k]
			if ps then
				ps:Fire()
			end
		end
	end

	function InstanceMT.__tostring(self)
		return tostring(rawget(self, "_props").Name or rawget(self, "ClassName"))
	end

	-- Instance constructor
	makeInstance = function(cls, parent)
		if (cls == "StyleSheet" or cls == "StyleRule" or cls == "StyleDerive" or cls == "StyleLink")
			and not S.styleEngineAvailable
		then
			error("StyleSheet engine is unavailable in this environment", 2)
		end

		local props = { Name = cls }
		local special = {}

		if classIsA(cls, "BasePart") then
			props.Size = DT.Vector3.new(4, 1, 2)
			props.CFrame = DT.CFrame.identity
			props.Position = DT.Vector3.zero
			props.Color = DT.Color3.fromRGB(163, 162, 165)
			props.BrickColor = DT.BrickColor.new("Medium stone grey")
			props.Material = DT.Enum.Material.Plastic
			props.MaterialVariant = ""
			props.Transparency = 0
			props.Reflectance = 0
			props.Anchored = false
			props.CanCollide = true
			props.CanQuery = true
			props.CanTouch = true
			props.CastShadow = true
			props.Massless = false
			props.Shape = DT.Enum.PartType.Block
			props.TopSurface = DT.Enum.SurfaceType.Smooth
			props.BottomSurface = DT.Enum.SurfaceType.Smooth
			props.AssemblyMass = 10
			props.AssemblyLinearVelocity = DT.Vector3.zero
			props.AssemblyAngularVelocity = DT.Vector3.zero
			props.Velocity = DT.Vector3.zero
			special.SetNetworkOwner = function() end
			special.GetVelocityAtPosition = function() return DT.Vector3.zero end
			special.ApplyImpulse = function() end
			special.Touched = createSignal()
			special.TouchEnded = createSignal()
			if cls == "Seat" or cls == "VehicleSeat" then
				props.Occupant = nil
				props.Throttle = 0
				props.Steer = 0
				props.ThrottleFloat = 0
				props.SteerFloat = 0
				props.MaxSpeed = 40
				props.Torque = 10
				props.TurnSpeed = 1
				special.Sit = function(seatSelf, hum)
					if hum then
						seatSelf.Occupant = hum
						hum.SeatPart = seatSelf
					end
				end
			end
		elseif cls == "Model" then
			props.PrimaryPart = nil
			props.ModelStreamingMode = DT.Enum.ModelStreamingMode.Default
			props.WorldPivot = DT.CFrame.identity
		elseif cls == "Humanoid" then
			props.Health = 100
			props.MaxHealth = 100
			props.WalkSpeed = 16
			props.JumpPower = 50
			props.JumpHeight = 7.2
			props.UseJumpPower = false
			props.Sit = false
			props.SeatPart = nil
			props.DisplayName = ""
			props.AutoRotate = true
			props.PlatformStand = false
			props.MoveDirection = DT.Vector3.zero
			props.RigType = DT.Enum.HumanoidRigType.R6
			props.DisplayDistanceType = DT.Enum.HumanoidDisplayDistanceType.Viewer
			props.HealthDisplayType = DT.Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
			props._state = DT.Enum.HumanoidStateType.Running
			special.HealthChanged = createSignal()
			special.Died = createSignal()
			special.StateChanged = createSignal()
			special.Seated = createSignal()
			special.MoveToFinished = createSignal()
			special.TakeDamage = function(hSelf, dmg)
				if dmg > 0 then
					hSelf.Health = math.max(0, (hSelf.Health or 0) - dmg)
				end
			end
			special.ChangeState = function(hSelf, st)
				local old = rawget(hSelf, "_props")._state
				rawget(hSelf, "_props")._state = st
				special.StateChanged:Fire(old, st)
			end
			special.GetState = function(hSelf) return rawget(hSelf, "_props")._state end
			special.MoveTo = function() end
			special.GetPlayingAnimationTracks = function() return {} end
			special.LoadAnimation = function()
				return { Play = function() end, Stop = function() end, AdjustSpeed = function() end, IsPlaying = false }
			end
		elseif cls == "ScreenGui" then
			props.Enabled = true
			props.ResetOnSpawn = true
			props.IgnoreGuiInset = false
			props.ScreenInsets = DT.Enum.ScreenInsets.CoreUISafeInsets
			props.DisplayOrder = 0
			props.ZIndexBehavior = DT.Enum.ZIndexBehavior.Sibling
		elseif cls == "BillboardGui" then
			props.Enabled = true
			props.Size = DT.UDim2.fromOffset(100, 40)
			props.StudsOffset = DT.Vector3.zero
			props.MaxDistance = math.huge
			props.AlwaysOnTop = false
			props.Adornee = nil
			props.Active = false
		elseif cls == "SurfaceGui" then
			props.Enabled = true
			props.Face = DT.Enum.NormalId.Front
			props.Adornee = nil
		elseif classIsA(cls, "GuiObject") then
			props.Visible = true
			props.Active = false
			props.AnchorPoint = DT.Vector2.zero
			props.Position = DT.UDim2.new(0, 0, 0, 0)
			props.Size = DT.UDim2.new(0, 0, 0, 0)
			props.BackgroundColor3 = DT.Color3.fromRGB(255, 255, 255)
			props.BackgroundTransparency = 0
			props.BorderSizePixel = 0
			props.BorderColor3 = DT.Color3.fromRGB(27, 42, 53)
			props.LayoutOrder = 0
			props.ZIndex = 1
			props.ClipsDescendants = false
			props.AutomaticSize = DT.Enum.AutomaticSize.None
			props.Rotation = 0
			special.InputBegan = createSignal()
			special.InputEnded = createSignal()
			special.MouseEnter = createSignal()
			special.MouseLeave = createSignal()
			if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
				props.Text = ""
				props.TextSize = 14
				props.TextScaled = false
				props.TextWrapped = false
				props.RichText = false
				props.TextColor3 = DT.Color3.fromRGB(27, 42, 53)
				props.TextTransparency = 0
				props.TextStrokeTransparency = 1 -- Roblox default
				props.TextStrokeColor3 = DT.Color3.fromRGB(0, 0, 0)
				props.Font = DT.Enum.Font.SourceSans
				props.FontFace = DT.Font.fromEnum(DT.Enum.Font.SourceSans)
				props.TextXAlignment = DT.Enum.TextXAlignment.Center
				props.TextYAlignment = DT.Enum.TextYAlignment.Center
				props.TextTruncate = DT.Enum.TextTruncate.None
				if cls == "TextBox" then
					props.PlaceholderText = ""
					props.PlaceholderColor3 = DT.Color3.fromRGB(150, 150, 150)
					props.ClearTextOnFocus = true
					special.FocusLost = createSignal()
					special.Focused = createSignal()
				end
			end
			if cls == "TextButton" or cls == "ImageButton" then
				props.AutoButtonColor = true
				props.Modal = false
				special.MouseButton1Click = createSignal()
				special.MouseButton1Down = createSignal()
				special.MouseButton1Up = createSignal()
				special.MouseButton2Click = createSignal()
				special.Activated = createSignal()
			end
			if cls == "ImageLabel" or cls == "ImageButton" then
				props.Image = ""
				props.ImageColor3 = DT.Color3.fromRGB(255, 255, 255)
				props.ImageTransparency = 0
				props.ScaleType = DT.Enum.ScaleType.Stretch
			end
			if cls == "ScrollingFrame" then
				props.CanvasSize = DT.UDim2.new(0, 0, 2, 0)
				props.CanvasPosition = DT.Vector2.zero
				props.AutomaticCanvasSize = DT.Enum.AutomaticSize.None
				props.ScrollBarThickness = 12
				props.ScrollBarImageColor3 = DT.Color3.fromRGB(140, 140, 140)
				props.ScrollBarImageTransparency = 0
				props.ScrollingDirection = DT.Enum.ScrollingDirection.XY
				props.ElasticBehavior = DT.Enum.ElasticBehavior.WhenScrollable
			end
			if cls == "ViewportFrame" then
				props.CurrentCamera = nil
				props.Ambient = DT.Color3.fromRGB(180, 180, 180)
				props.LightColor = DT.Color3.fromRGB(180, 180, 180)
				props.LightDirection = DT.Vector3.new(-1, -1, -1)
			end
		elseif cls == "UIStroke" then
			props.ApplyStrokeMode = DT.Enum.ApplyStrokeMode.Contextual -- exact Roblox default!
			props.Thickness = 1
			props.Color = DT.Color3.fromRGB(0, 0, 0)
			props.Transparency = 0
			props.Enabled = true
		elseif cls == "UICorner" then
			props.CornerRadius = DT.UDim.new(0, 8)
		elseif cls == "UIScale" then
			props.Scale = 1.0
		elseif cls == "UISizeConstraint" then
			props.MinSize = DT.Vector2.new(0, 0)
			props.MaxSize = DT.Vector2.new(math.huge, math.huge)
		elseif cls == "UIAspectRatioConstraint" then
			props.AspectRatio = 1.0
			props.AspectType = DT.Enum.AspectType.FitWithinMaxSize
			props.DominantAxis = DT.Enum.DominantAxis.Width
		elseif cls == "UIPadding" then
			props.PaddingLeft = DT.UDim.new(0, 0)
			props.PaddingRight = DT.UDim.new(0, 0)
			props.PaddingTop = DT.UDim.new(0, 0)
			props.PaddingBottom = DT.UDim.new(0, 0)
		elseif cls == "UIListLayout" then
			props.FillDirection = DT.Enum.FillDirection.Vertical
			props.HorizontalAlignment = DT.Enum.HorizontalAlignment.Left
			props.VerticalAlignment = DT.Enum.VerticalAlignment.Top
			props.SortOrder = DT.Enum.SortOrder.LayoutOrder
			props.Padding = DT.UDim.new(0, 0)
			props.Wraps = false
		elseif cls == "UIGridLayout" then
			props.CellSize = DT.UDim2.fromOffset(100, 100)
			props.CellPadding = DT.UDim2.fromOffset(5, 5)
			props.FillDirection = DT.Enum.FillDirection.Horizontal
			props.FillDirectionMaxCells = 0
			props.HorizontalAlignment = DT.Enum.HorizontalAlignment.Left
			props.VerticalAlignment = DT.Enum.VerticalAlignment.Top
			props.SortOrder = DT.Enum.SortOrder.LayoutOrder
		elseif cls == "UIGradient" then
			props.Color = DT.ColorSequence.new(DT.Color3.fromRGB(200, 200, 200))
			props.Transparency = DT.NumberSequence.new(0)
			props.Rotation = 0
			props.Offset = DT.Vector2.zero
			props.Enabled = true
		elseif cls == "ProximityPrompt" then
			props.ActionText = "Interact"
			props.ObjectText = ""
			props.KeyboardKeyCode = DT.Enum.KeyCode.E
			props.GamepadKeyCode = DT.Enum.KeyCode.ButtonX
			props.MaxActivationDistance = 10
			props.HoldDuration = 0
			props.RequiresLineOfSight = true
			props.Enabled = true
			props.Exclusivity = DT.Enum.ProximityPromptExclusivity.OnePerButton
			special.Triggered = createSignal()
			special.PromptShown = createSignal()
			special.PromptHidden = createSignal()
		elseif cls == "RemoteEvent" or cls == "UnreliableRemoteEvent" then
			local onSrv = createSignal()
			local onCli = createSignal()
			special.OnServerEvent = onSrv
			special.OnClientEvent = onCli
			special.IsUnreliable = (cls == "UnreliableRemoteEvent")
			special.FireServer = function(reSelf, ...)
				local args = { ... }
				table.insert(S.remoteLog, {
					dir = "C2S",
					name = reSelf.Name,
					player = S.services.Players.LocalPlayer,
					args = args,
					time = S.virtualClock,
				})
				onSrv:Fire(S.services.Players.LocalPlayer, ...)
			end
			special.FireClient = function(reSelf, plr, ...)
				local args = { ... }
				table.insert(S.remoteLog, {
					dir = "S2C",
					name = reSelf.Name,
					player = plr,
					args = args,
					time = S.virtualClock,
				})
				if plr == S.services.Players.LocalPlayer then
					onCli:Fire(...)
				end
			end
			special.FireAllClients = function(reSelf, ...)
				local args = { ... }
				table.insert(S.remoteLog, {
					dir = "S2All",
					name = reSelf.Name,
					args = args,
					time = S.virtualClock,
				})
				onCli:Fire(...)
			end
		elseif cls == "RemoteFunction" then
			props.OnServerInvoke = nil
			props.OnClientInvoke = nil
			special.InvokeServer = function(rfSelf, ...)
				if rfSelf.OnServerInvoke then
					return rfSelf.OnServerInvoke(S.services.Players.LocalPlayer, ...)
				end
				return nil
			end
		elseif cls == "BindableEvent" then
			local ev = createSignal()
			special.Event = ev
			special.Fire = function(_, ...) ev:Fire(...) end
		elseif cls == "InputContext" then
			props.Enabled = true
			props.Priority = 1000
			props.Sink = false
		elseif cls == "InputAction" then
			props.Type = DT.Enum.InputActionType.Bool
			props.Enabled = true
			local pressed = createSignal()
			local released = createSignal()
			local stateChanged = createSignal()
			special.Pressed = pressed
			special.Released = released
			special.StateChanged = stateChanged
			special.Fire = function(_, state)
				if state == nil or state == true then
					pressed:Fire()
					stateChanged:Fire(true)
				else
					released:Fire()
					stateChanged:Fire(false)
				end
			end
			special.GetState = function() return false end
		elseif cls == "InputBinding" then
			props.KeyCode = DT.Enum.KeyCode.Unknown
			props.UIButton = nil
		elseif cls == "StyleSheet" then
			props._tokens = {}
			special.SetAttribute = function(ssSelf, k, v)
				rawget(ssSelf, "_attrs")[k] = v
			end
			special.GetAttribute = function(ssSelf, k)
				return rawget(ssSelf, "_attrs")[k]
			end
		elseif cls == "StyleRule" then
			props.Selector = ""
			props.Priority = 1
			local ruleProps = {}
			special.SetProperties = function(_, tbl)
				if type(tbl) == "table" then
					for rk, rv in pairs(tbl) do
						ruleProps[rk] = rv
					end
				end
			end
			special.SetProperty = function(_, rk, rv)
				ruleProps[rk] = rv
			end
			special.GetProperties = function()
				local copy = {}
				for rk, rv in pairs(ruleProps) do copy[rk] = rv end
				return copy
			end
			special.GetProperty = function(_, rk) return ruleProps[rk] end
		elseif cls == "StyleDerive" or cls == "StyleLink" then
			props.StyleSheet = nil
			props.Priority = 1
		elseif cls == "HapticEffect" then
			props.Type = DT.Enum.HapticEffectType.Custom
			props.Radius = 0
			props.Looped = false
			props.Position = DT.Vector3.zero
			props._waveform = {}
			special.SetWaveformKeys = function(hSelf, keys)
				rawget(hSelf, "_props")._waveform = keys or {}
			end
			special.Play = function(hSelf)
				table.insert(S.hapticLog, {
					name = hSelf.Name,
					type = hSelf.Type,
					waveformCount = #(rawget(hSelf, "_props")._waveform or {}),
					time = S.virtualClock,
				})
			end
			special.Stop = function() end
		elseif cls == "Sound" or cls == "AudioPlayer" then
			props.SoundId = ""
			props.AssetId = ""
			props.Volume = 0.5
			props.PlaybackSpeed = 1
			props.Looped = false
			props.IsPlaying = false
			props.RollOffMaxDistance = 100
			props.RollOffMinDistance = 10
			special.Play = function(sSelf)
				rawget(sSelf, "_props").IsPlaying = true
				table.insert(S.soundLog, {
					name = sSelf.Name,
					soundId = sSelf.SoundId ~= "" and sSelf.SoundId or sSelf.AssetId,
					time = S.virtualClock,
				})
			end
			special.Stop = function(sSelf) rawget(sSelf, "_props").IsPlaying = false end
			special.Ended = createSignal()
		elseif cls == "TeleportOptions" then
			props.ShouldReserveServer = false
			props._teleportData = nil
			special.SetTeleportData = function(tSelf, data) rawget(tSelf, "_props")._teleportData = data end
			special.GetTeleportData = function(tSelf) return rawget(tSelf, "_props")._teleportData end
		elseif cls == "Camera" then
			props.CFrame = DT.CFrame.new(0, 20, 40)
			props.Focus = DT.CFrame.identity
			props.CameraType = DT.Enum.CameraType.Custom
			props.FieldOfView = 70
			props.ViewportSize = DT.Vector2.new(S.viewportW, S.viewportH)
			props.CameraSubject = nil
		elseif cls == "Atmosphere" then
			props.Density = 0.3
			props.Offset = 0.25
			props.Color = DT.Color3.fromRGB(199, 170, 107)
			props.Decay = DT.Color3.fromRGB(92, 60, 13)
			props.Glare = 0
			props.Haze = 0
		elseif cls == "ColorCorrectionEffect" then
			props.Enabled = true
			props.Brightness = 0
			props.Contrast = 0
			props.Saturation = 0
			props.TintColor = DT.Color3.fromRGB(255, 255, 255)
		elseif cls == "BloomEffect" then
			props.Enabled = true
			props.Intensity = 0.4
			props.Size = 24
			props.Threshold = 0.95
		elseif cls == "Highlight" then
			props.Enabled = true
			props.Adornee = nil
			props.FillColor = DT.Color3.fromRGB(200, 180, 120)
			props.FillTransparency = 0.8
			props.OutlineColor = DT.Color3.fromRGB(200, 180, 120)
			props.OutlineTransparency = 0
			props.DepthMode = DT.Enum.HighlightDepthMode.Occluded
		elseif cls == "Motor6D" or cls == "Weld" or cls == "WeldConstraint" then
			props.Part0 = nil
			props.Part1 = nil
			props.C0 = DT.CFrame.identity
			props.C1 = DT.CFrame.identity
			props.Enabled = true
		elseif cls == "Attachment" then
			props.CFrame = DT.CFrame.identity
			props.Position = DT.Vector3.zero
			props.WorldPosition = DT.Vector3.zero
		elseif cls == "LinearVelocity" then
			props.VectorVelocity = DT.Vector3.zero
			props.MaxForce = 1e6
			props.Attachment0 = nil
			props.Enabled = true
		elseif cls == "AlignOrientation" then
			props.CFrame = DT.CFrame.identity
			props.MaxTorque = 1e6
			props.Responsiveness = 50
			props.Attachment0 = nil
			props.Enabled = true
		elseif cls == "ParticleEmitter" then
			props.Enabled = true
			props.Rate = 20
			props.Color = DT.ColorSequence.new(DT.Color3.fromRGB(200, 200, 200))
			special.Emit = function() end
			special.Clear = function() end
		elseif cls == "Trail" or cls == "Beam" then
			props.Enabled = true
			props.Attachment0 = nil
			props.Attachment1 = nil
			props.Color = DT.ColorSequence.new(DT.Color3.fromRGB(200, 200, 200))
		elseif cls == "Light" or classIsA(cls, "Light") then
			props.Enabled = true
			props.Brightness = 1
			props.Range = 16
			props.Color = DT.Color3.fromRGB(200, 190, 160)
		elseif classIsA(cls, "ValueBase") then
			if cls == "IntValue" or cls == "NumberValue" then props.Value = 0
			elseif cls == "StringValue" then props.Value = ""
			elseif cls == "BoolValue" then props.Value = false
			else props.Value = nil end
			special.Changed = createSignal()
		elseif cls == "TextChatMessageProperties" or cls == "ChatWindowMessageProperties" then
			props.PrefixText = ""
			props.Text = ""
			props.TextColor3 = DT.Color3.fromRGB(200, 200, 200)
			props.FontFace = DT.Font.fromEnum(DT.Enum.Font.SourceSans)
		end

		local inst = setmetatable({
			ClassName = cls,
			__rbxType = "Instance",
			_props = props,
			_special = special,
			_children = {},
			_parent = nil,
			_attrs = {},
			_attrSignals = {},
			_propSignals = {},
			_absPos = DT.Vector2.zero,
			_absSize = DT.Vector2.zero,
			_absContentSize = DT.Vector2.zero,
			_explicitTextStrokeSet = false,
			_bgColorExplicit = false,
		}, InstanceMT)

		if parent ~= nil then
			inst.Parent = parent
		end
		return inst
	end

	-- ========================================================================
	-- 5. Real Recursive GUI Layout & Geometry Engine
	-- ========================================================================
	local function getScreenGuiRect(sg)
		local vpW, vpH = S.viewportW, S.viewportH
		local ins = S.safeInsets
		if sg.IgnoreGuiInset == true or sg.ScreenInsets == DT.Enum.ScreenInsets.None then
			return { x = 0, y = 0, w = vpW, h = vpH }
		elseif sg.ScreenInsets == DT.Enum.ScreenInsets.DeviceSafeInsets then
			return {
				x = ins.left,
				y = ins.top,
				w = math.max(1, vpW - ins.left - ins.right),
				h = math.max(1, vpH - ins.top - ins.bottom),
			}
		else
			-- CoreUISafeInsets / TopbarSafeInsets
			return {
				x = 0,
				y = ins.top,
				w = vpW,
				h = math.max(1, vpH - ins.top),
			}
		end
	end

	local function measureGuiObject(obj, parentRect, parentCumScale)
		local uiScale = obj:FindFirstChildOfClass("UIScale")
		local localScale = if uiScale then (uiScale.Scale or 1.0) else 1.0
		local scale = parentCumScale * localScale
		local sz = obj.Size or DT.UDim2.new(0, 0, 0, 0)
		local w = (parentRect.w * sz.X.Scale + sz.X.Offset * parentCumScale) * localScale
		local h = (parentRect.h * sz.Y.Scale + sz.Y.Offset * parentCumScale) * localScale

		-- AutomaticSize heuristic when explicit dimension is 0
		local autoSz = obj.AutomaticSize
		if autoSz == DT.Enum.AutomaticSize.X or autoSz == DT.Enum.AutomaticSize.XY then
			if w <= 1 then
				local txt = tostring(obj.Text or "")
				local ts = (obj.TextSize or 14) * scale
				w = math.max(w, #txt * ts * 0.55 + 16 * scale)
			end
		end
		if autoSz == DT.Enum.AutomaticSize.Y or autoSz == DT.Enum.AutomaticSize.XY then
			if h <= 1 then
				local ts = (obj.TextSize or 14) * scale
				local lines = 1
				local txt = tostring(obj.Text or "")
				for _ in txt:gmatch("\n") do lines += 1 end
				h = math.max(h, lines * (ts * 1.35) + 8 * scale)
			end
		end

		local sc = obj:FindFirstChildOfClass("UISizeConstraint")
		if sc then
			local minX = (sc.MinSize and sc.MinSize.X or 0) * scale
			local minY = (sc.MinSize and sc.MinSize.Y or 0) * scale
			local maxX = if sc.MaxSize and sc.MaxSize.X < 1e8 then sc.MaxSize.X * scale else math.huge
			local maxY = if sc.MaxSize and sc.MaxSize.Y < 1e8 then sc.MaxSize.Y * scale else math.huge
			w = math.clamp(w, minX, maxX)
			h = math.clamp(h, minY, maxY)
		end

		local ar = obj:FindFirstChildOfClass("UIAspectRatioConstraint")
		if ar and (ar.AspectRatio or 0) > 0 then
			local r = ar.AspectRatio
			if ar.AspectType == DT.Enum.AspectType.FitWithinMaxSize then
				if w / math.max(1e-4, h) > r then
					w = h * r
				else
					h = w / r
				end
			else
				if ar.DominantAxis == DT.Enum.DominantAxis.Height then
					w = h * r
				else
					h = w / r
				end
			end
		end
		return w, h, scale
	end

	local function sortGuiChildren(list, sortOrder)
		local indexed = {}
		for i = 1, #list do
			indexed[i] = { obj = list[i], idx = i }
		end
		if sortOrder == DT.Enum.SortOrder.Name then
			table.sort(indexed, function(a, b)
				if a.obj.Name ~= b.obj.Name then
					return a.obj.Name < b.obj.Name
				end
				return a.idx < b.idx
			end)
		else
			table.sort(indexed, function(a, b)
				local la = a.obj.LayoutOrder or 0
				local lb = b.obj.LayoutOrder or 0
				if la ~= lb then
					return la < lb
				end
				return a.idx < b.idx
			end)
		end
		local out = {}
		for i = 1, #indexed do
			out[i] = indexed[i].obj
		end
		return out
	end

	local function layoutNode(obj, parentRect, parentCumScale, overridePos, overrideSize)
		local w, h, scale = measureGuiObject(obj, parentRect, parentCumScale)
		if overrideSize then
			w, h = overrideSize.X, overrideSize.Y
		end

		local x, y
		if overridePos then
			x, y = overridePos.X, overridePos.Y
		else
			local pos = obj.Position or DT.UDim2.new(0, 0, 0, 0)
			local ap = obj.AnchorPoint or DT.Vector2.zero
			local px = parentRect.x + parentRect.w * pos.X.Scale + pos.X.Offset * parentCumScale
			local py = parentRect.y + parentRect.h * pos.Y.Scale + pos.Y.Offset * parentCumScale
			x = px - w * ap.X
			y = py - h * ap.Y
		end

		rawset(obj, "_absPos", DT.Vector2.new(x, y))
		rawset(obj, "_absSize", DT.Vector2.new(w, h))

		-- Inner content rect (UIPadding + ScrollingFrame scrollbar)
		local pad = obj:FindFirstChildOfClass("UIPadding")
		local padL, padR, padT, padB = 0, 0, 0, 0
		if pad then
			padL = w * pad.PaddingLeft.Scale + pad.PaddingLeft.Offset * scale
			padR = w * pad.PaddingRight.Scale + pad.PaddingRight.Offset * scale
			padT = h * pad.PaddingTop.Scale + pad.PaddingTop.Offset * scale
			padB = h * pad.PaddingBottom.Scale + pad.PaddingBottom.Offset * scale
		end
		local innerW = math.max(0, w - padL - padR)
		local innerH = math.max(0, h - padT - padB)
		local scrollOffX, scrollOffY = 0, 0
		if rawget(obj, "ClassName") == "ScrollingFrame" then
			innerW = math.max(0, innerW - (obj.ScrollBarThickness or 12) * scale)
			local cp = obj.CanvasPosition or DT.Vector2.zero
			scrollOffX = -cp.X
			scrollOffY = -cp.Y
		end
		local inner = { x = x + padL, y = y + padT, w = innerW, h = innerH }

		-- Collect visible GuiObject children
		local rawChildren = rawget(obj, "_children")
		local guiChildren = {}
		local listLayout = nil
		local gridLayout = nil
		for i = 1, #rawChildren do
			local c = rawChildren[i]
			local cc = rawget(c, "ClassName")
			if cc == "UIListLayout" then
				listLayout = c
			elseif cc == "UIGridLayout" then
				gridLayout = c
			elseif classIsA(cc, "GuiObject") then
				if c.Visible ~= false then
					table.insert(guiChildren, c)
				end
			end
		end

		if listLayout then
			local sorted = sortGuiChildren(guiChildren, listLayout.SortOrder)
			local isHoriz = (listLayout.FillDirection == DT.Enum.FillDirection.Horizontal)
			local padUDim = listLayout.Padding or DT.UDim.new(0, 0)
			local padPx = (if isHoriz then inner.w else inner.h) * padUDim.Scale + padUDim.Offset * scale

			local measured = {}
			local totalMain = 0
			local maxCross = 0
			for i = 1, #sorted do
				local cw, ch = measureGuiObject(sorted[i], inner, scale)
				measured[i] = { obj = sorted[i], w = cw, h = ch }
				if isHoriz then
					totalMain += cw + (if i > 1 then padPx else 0)
					if ch > maxCross then maxCross = ch end
				else
					totalMain += ch + (if i > 1 then padPx else 0)
					if cw > maxCross then maxCross = cw end
				end
			end

			if isHoriz then
				rawset(listLayout, "_absContentSize", DT.Vector2.new(totalMain, maxCross))
			else
				rawset(listLayout, "_absContentSize", DT.Vector2.new(maxCross, totalMain))
			end

			local startMain = 0
			if isHoriz then
				if listLayout.HorizontalAlignment == DT.Enum.HorizontalAlignment.Center then
					startMain = (inner.w - totalMain) * 0.5
				elseif listLayout.HorizontalAlignment == DT.Enum.HorizontalAlignment.Right then
					startMain = inner.w - totalMain
				end
			else
				if listLayout.VerticalAlignment == DT.Enum.VerticalAlignment.Center then
					startMain = (inner.h - totalMain) * 0.5
				elseif listLayout.VerticalAlignment == DT.Enum.VerticalAlignment.Bottom then
					startMain = inner.h - totalMain
				end
			end

			local cursor = startMain
			for i = 1, #measured do
				local m = measured[i]
				local cx, cy
				if isHoriz then
					cx = inner.x + cursor + scrollOffX
					if listLayout.VerticalAlignment == DT.Enum.VerticalAlignment.Center then
						cy = inner.y + (inner.h - m.h) * 0.5 + scrollOffY
					elseif listLayout.VerticalAlignment == DT.Enum.VerticalAlignment.Bottom then
						cy = inner.y + (inner.h - m.h) + scrollOffY
					else
						cy = inner.y + scrollOffY
					end
					cursor += m.w + padPx
				else
					cy = inner.y + cursor + scrollOffY
					if listLayout.HorizontalAlignment == DT.Enum.HorizontalAlignment.Center then
						cx = inner.x + (inner.w - m.w) * 0.5 + scrollOffX
					elseif listLayout.HorizontalAlignment == DT.Enum.HorizontalAlignment.Right then
						cx = inner.x + (inner.w - m.w) + scrollOffX
					else
						cx = inner.x + scrollOffX
					end
					cursor += m.h + padPx
				end
				layoutNode(m.obj, inner, scale, DT.Vector2.new(cx, cy), DT.Vector2.new(m.w, m.h))
			end
		elseif gridLayout then
			local sorted = sortGuiChildren(guiChildren, gridLayout.SortOrder)
			local cs = gridLayout.CellSize or DT.UDim2.fromOffset(100, 100)
			local cp = gridLayout.CellPadding or DT.UDim2.fromOffset(5, 5)
			local cellW = inner.w * cs.X.Scale + cs.X.Offset * scale
			local cellH = inner.h * cs.Y.Scale + cs.Y.Offset * scale
			local padX = inner.w * cp.X.Scale + cp.X.Offset * scale
			local padY = inner.h * cp.Y.Scale + cp.Y.Offset * scale
			local isVert = (gridLayout.FillDirection == DT.Enum.FillDirection.Vertical)
			local maxCells = gridLayout.FillDirectionMaxCells or 0
			local usedCols, usedRows
			if isVert then
				if maxCells <= 0 then
					maxCells = math.max(1, math.floor((inner.h + padY) / math.max(1, cellH + padY)))
				end
				usedRows = math.min(#sorted, maxCells)
				usedCols = if #sorted > 0 then math.ceil(#sorted / maxCells) else 0
			else
				if maxCells <= 0 then
					maxCells = math.max(1, math.floor((inner.w + padX) / math.max(1, cellW + padX)))
				end
				usedCols = math.min(#sorted, maxCells)
				usedRows = if #sorted > 0 then math.ceil(#sorted / maxCells) else 0
			end
			local contentW = if usedCols > 0 then usedCols * cellW + (usedCols - 1) * padX else 0
			local contentH = if usedRows > 0 then usedRows * cellH + (usedRows - 1) * padY else 0
			rawset(gridLayout, "_absContentSize", DT.Vector2.new(contentW, contentH))

			local rowOffsetX = 0
			if gridLayout.HorizontalAlignment == DT.Enum.HorizontalAlignment.Center then
				rowOffsetX = (inner.w - contentW) * 0.5
			elseif gridLayout.HorizontalAlignment == DT.Enum.HorizontalAlignment.Right then
				rowOffsetX = inner.w - contentW
			end
			local colOffsetY = 0
			if gridLayout.VerticalAlignment == DT.Enum.VerticalAlignment.Center then
				colOffsetY = (inner.h - contentH) * 0.5
			elseif gridLayout.VerticalAlignment == DT.Enum.VerticalAlignment.Bottom then
				colOffsetY = inner.h - contentH
			end

			for i = 1, #sorted do
				local idx0 = i - 1
				local col, row
				if isVert then
					row = idx0 % maxCells
					col = math.floor(idx0 / maxCells)
				else
					col = idx0 % maxCells
					row = math.floor(idx0 / maxCells)
				end
				local cx = inner.x + rowOffsetX + col * (cellW + padX) + scrollOffX
				local cy = inner.y + colOffsetY + row * (cellH + padY) + scrollOffY
				layoutNode(sorted[i], inner, scale, DT.Vector2.new(cx, cy), DT.Vector2.new(cellW, cellH))
			end
		else
			local childRect = { x = inner.x + scrollOffX, y = inner.y + scrollOffY, w = inner.w, h = inner.h }
			for i = 1, #guiChildren do
				layoutNode(guiChildren[i], childRect, scale, nil, nil)
			end
		end
	end

	computeLayoutForScreenGui = function(sg)
		local rootRect = getScreenGuiRect(sg)
		rawset(sg, "_absPos", DT.Vector2.new(rootRect.x, rootRect.y))
		rawset(sg, "_absSize", DT.Vector2.new(rootRect.w, rootRect.h))
		local sgScaleInst = sg:FindFirstChildOfClass("UIScale")
		local baseScale = if sgScaleInst then (sgScaleInst.Scale or 1.0) else 1.0
		local ch = rawget(sg, "_children")
		for i = 1, #ch do
			local c = ch[i]
			if classIsA(rawget(c, "ClassName"), "GuiObject") and c.Visible ~= false then
				layoutNode(c, rootRect, baseScale, nil, nil)
			end
		end
		return rootRect
	end
	S.computeLayoutForScreenGui = computeLayoutForScreenGui

	-- ========================================================================
	-- 6. Coroutine-Backed Task Scheduler & Virtual Clock
	-- ========================================================================
	local function flushDeferred()
		if S.deferFlushing then
			return
		end
		S.deferFlushing = true
		local guard = 0
		while #S.deferredQueue > 0 and guard < 500 do
			guard += 1
			local item = table.remove(S.deferredQueue, 1)
			if item and item.fn then
				item.fn(table.unpack(item.args))
			end
		end
		S.deferFlushing = false
	end
	S.flushDeferred = flushDeferred

	local function resumeSpawned(entry)
		if entry.cancelled then
			return
		end
		if coroutine.status(entry.co) ~= "suspended" then
			return
		end
		local ok, res = coroutine.resume(entry.co)
		if not ok then
			table.insert(S.spawnErrors, { err = tostring(res), tb = debug.traceback(entry.co) })
		elseif coroutine.status(entry.co) == "suspended" then
			local dt = math.max(0.001, tonumber(res) or 0.016)
			entry.wakeAt = S.virtualClock + dt
			table.insert(S.scheduledCoroutines, entry)
		end
	end

	local mockTask = {}
	function mockTask.spawn(fn, ...)
		local co
		if type(fn) == "thread" then
			co = fn
		else
			co = coroutine.create(fn)
		end
		S.spawnedSet[co] = true
		local ok, res = coroutine.resume(co, ...)
		if not ok then
			table.insert(S.spawnErrors, { err = tostring(res), tb = debug.traceback(co) })
		elseif coroutine.status(co) == "suspended" then
			local dt = math.max(0.001, tonumber(res) or 0.016)
			table.insert(S.scheduledCoroutines, { co = co, wakeAt = S.virtualClock + dt, cancelled = false })
		end
		return co
	end
	function mockTask.wait(sec)
		local co = coroutine.running()
		local dt = tonumber(sec) or 0.016
		if co and S.spawnedSet[co] then
			local t0 = S.virtualClock
			coroutine.yield(dt)
			return S.virtualClock - t0
		else
			S.virtualClock += math.max(0, dt)
			return dt
		end
	end
	function mockTask.delay(sec, fn, ...)
		local entry = {
			wakeAt = S.virtualClock + math.max(0, tonumber(sec) or 0),
			fn = fn,
			args = { ... },
			cancelled = false,
		}
		table.insert(S.scheduledDelays, entry)
		return entry
	end
	function mockTask.defer(fn, ...)
		table.insert(S.deferredQueue, { fn = fn, args = { ... } })
		if not S.queueDefer then
			flushDeferred()
		end
	end
	function mockTask.cancel(handle)
		if type(handle) == "table" then
			handle.cancelled = true
		elseif type(handle) == "thread" then
			for i = 1, #S.scheduledCoroutines do
				if S.scheduledCoroutines[i].co == handle then
					S.scheduledCoroutines[i].cancelled = true
				end
			end
		end
	end
	function mockTask.desynchronize() end
	function mockTask.synchronize() end
	S.task = mockTask

	local mockOs = {
		clock = function() return S.virtualClock end,
		time = function(tbl)
			if tbl then return os.time(tbl) end
			return math.floor(S.virtualUnixBase + (S.virtualClock - 1000.0))
		end,
		date = os.date,
		difftime = os.difftime,
	}
	S.os = mockOs

	-- ========================================================================
	-- 7. Construct All 24 Roblox Services & Pre-Populated Rojo DataModel
	-- ========================================================================
	local Workspace = makeInstance("Workspace")
	Workspace.Name = "Workspace"
	Workspace.StreamingEnabled = if proj.streamingEnabled ~= nil then proj.streamingEnabled else false
	Workspace.Gravity = 196.2
	Workspace.UseFixedSimulation = false

	local CurrentCamera = makeInstance("Camera", Workspace)
	CurrentCamera.Name = "Camera"
	Workspace.CurrentCamera = CurrentCamera

	local Terrain = makeInstance("Terrain", Workspace)
	Terrain.Name = "Terrain"
	local terrainSp = rawget(Terrain, "_special")
	terrainSp.Clear = function() table.clear(S.terrainFillLog) end
	terrainSp.FillBall = function(_, center, radius, mat)
		table.insert(S.terrainFillLog, { kind = "Ball", center = center, radius = radius, material = mat })
	end
	terrainSp.FillCylinder = function(_, cf, h, r, mat)
		table.insert(S.terrainFillLog, { kind = "Cylinder", cframe = cf, height = h, radius = r, material = mat })
	end
	terrainSp.FillBlock = function(_, cf, sz, mat)
		table.insert(S.terrainFillLog, { kind = "Block", cframe = cf, size = sz, material = mat })
	end
	terrainSp.WaterWaveSize = 0.15
	terrainSp.WaterWaveSpeed = 10
	terrainSp.WaterReflectance = 0.5
	terrainSp.WaterTransparency = 0.3
	Workspace.Terrain = Terrain

	local wsSp = rawget(Workspace, "_special")
	wsSp.GetServerTimeNow = function()
		return S.virtualUnixBase + (S.virtualClock - 1000.0)
	end
	wsSp.BulkMoveTo = function(_, parts, cframes)
		if parts and cframes then
			for i = 1, math.min(#parts, #cframes) do
				parts[i].CFrame = cframes[i]
			end
		end
	end

	local function isFilteredOut(part, filterList, filterType)
		if not filterList or #filterList == 0 then
			return false
		end
		local matched = false
		for i = 1, #filterList do
			local f = filterList[i]
			if f == part or part:IsDescendantOf(f) then
				matched = true
				break
			end
		end
		if filterType == DT.Enum.RaycastFilterType.Include then
			return not matched
		end
		return matched
	end

	local function intersectRayAABB(origin, dir, boxCenter, halfSize)
		local tmin, tmax = 0.0, 1.0
		local axes = { "X", "Y", "Z" }
		local hitAxis = "Y"
		local hitSign = 1
		for i = 1, 3 do
			local a = axes[i]
			local o = origin[a]
			local d = dir[a]
			local bmin = boxCenter[a] - halfSize[a]
			local bmax = boxCenter[a] + halfSize[a]
			if math.abs(d) < 1e-8 then
				if o < bmin or o > bmax then
					return nil
				end
			else
				local t1 = (bmin - o) / d
				local t2 = (bmax - o) / d
				local sgn = -1
				if t1 > t2 then
					t1, t2 = t2, t1
					sgn = 1
				end
				if t1 > tmin then
					tmin = t1
					hitAxis = a
					hitSign = sgn
				end
				if t2 < tmax then
					tmax = t2
				end
				if tmin > tmax then
					return nil
				end
			end
		end
		local norm = DT.Vector3.new(
			if hitAxis == "X" then hitSign else 0,
			if hitAxis == "Y" then hitSign else 0,
			if hitAxis == "Z" then hitSign else 0
		)
		return tmin, norm
	end

	wsSp.Raycast = function(_, origin, direction, params)
		if S.raycastOverride then
			return S.raycastOverride(origin, direction, params)
		end
		local filterList = params and params.FilterDescendantsInstances or nil
		local filterType = params and params.FilterType or DT.Enum.RaycastFilterType.Exclude
		local bestT = math.huge
		local bestPart = nil
		local bestNorm = DT.Vector3.yAxis
		local ox, oy, oz = origin.X, origin.Y, origin.Z
		local ex, ey, ez = ox + direction.X, oy + direction.Y, oz + direction.Z
		local rminX, rmaxX = (if ox < ex then ox else ex), (if ox > ex then ox else ex)
		local rminY, rmaxY = (if oy < ey then oy else ey), (if oy > ey then oy else ey)
		local rminZ, rmaxZ = (if oz < ez then oz else ez), (if oz > ez then oz else ez)
		local desc = Workspace:GetDescendants()
		for i = 1, #desc do
			local d = desc[i]
			if classIsA(rawget(d, "ClassName"), "BasePart") then
				local dp = rawget(d, "_props")
				if dp and dp.CanQuery ~= false then
					local pos = dp.Position
					local sz = dp.Size
					if pos and sz then
						local hx, hy, hz = sz.X * 0.5, sz.Y * 0.5, sz.Z * 0.5
						if pos.X + hx >= rminX and pos.X - hx <= rmaxX
							and pos.Y + hy >= rminY and pos.Y - hy <= rmaxY
							and pos.Z + hz >= rminZ and pos.Z - hz <= rmaxZ
						then
							if not isFilteredOut(d, filterList, filterType) then
								local t, norm = intersectRayAABB(origin, direction, pos, DT.Vector3.new(hx, hy, hz))
								if t and t < bestT then
									bestT = t
									bestPart = d
									bestNorm = norm
								end
							end
						end
					end
				end
			end
		end
		if bestPart then
			local hitPos = origin + direction * bestT
			return {
				Instance = bestPart,
				Position = hitPos,
				Normal = bestNorm,
				Distance = (hitPos - origin).Magnitude,
				Material = bestPart.Material,
			}
		end
		return nil
	end
	wsSp.Spherecast = function(_, origin, _radius, direction, params)
		return wsSp.Raycast(Workspace, origin, direction, params)
	end
	wsSp.GetPartBoundsInRadius = function(_, center, radius, params)
		local filterList = params and params.FilterDescendantsInstances or nil
		local filterType = params and params.FilterType or DT.Enum.RaycastFilterType.Exclude
		local hits = {}
		local desc = Workspace:GetDescendants()
		for i = 1, #desc do
			local d = desc[i]
			if classIsA(rawget(d, "ClassName"), "BasePart") and d.CanQuery ~= false then
				if not isFilteredOut(d, filterList, filterType) then
					local half = d.Size.Magnitude * 0.5
					if (d.Position - center).Magnitude <= radius + half then
						table.insert(hits, d)
					end
				end
			end
		end
		return hits
	end

	-- Lighting (with strict runtime Technology crash trap!)
	Lighting = makeInstance("Lighting")
	Lighting.Name = "Lighting"
	rawset(Lighting, "_technology", DT.Enum.Technology[proj.technology or "Future"])
	Lighting.Ambient = DT.Color3.new(0.16, 0.14, 0.22)
	Lighting.OutdoorAmbient = DT.Color3.new(0.28, 0.26, 0.36)
	Lighting.Brightness = proj.brightness or 2.4
	Lighting.ClockTime = proj.clockTime or 14.5
	Lighting.FogColor = DT.Color3.fromRGB(160, 170, 190)
	Lighting.FogStart = 0
	Lighting.FogEnd = proj.fogEnd or 6000
	Lighting.GlobalShadows = if proj.globalShadows ~= nil then proj.globalShadows else true

	-- ReplicatedStorage, ReplicatedFirst, ServerScriptService, ServerStorage, StarterPlayer
	local ReplicatedStorage = makeInstance("ReplicatedStorage")
	ReplicatedStorage.Name = "ReplicatedStorage"
	local ReplicatedFirst = makeInstance("ReplicatedFirst")
	ReplicatedFirst.Name = "ReplicatedFirst"
	rawget(ReplicatedFirst, "_special").RemoveDefaultLoadingScreen = function()
		S.defaultLoadingScreenRemoved = true
	end
	local ServerScriptService = makeInstance("ServerScriptService")
	ServerScriptService.Name = "ServerScriptService"
	local ServerStorage = makeInstance("ServerStorage")
	ServerStorage.Name = "ServerStorage"
	local StarterPlayer = makeInstance("StarterPlayer")
	StarterPlayer.Name = "StarterPlayer"
	local StarterPlayerScripts = makeInstance("Folder", StarterPlayer)
	StarterPlayerScripts.Name = "StarterPlayerScripts"

	-- Pre-populate Rojo DataModel folders & scripts from __E2E_MODULE_META
	local SharedFolder = makeInstance("Folder", ReplicatedStorage)
	SharedFolder.Name = "Shared"
	local FruitsFolder = makeInstance("Folder", SharedFolder)
	FruitsFolder.Name = "Herbs"
	local PathwaysFolder = makeInstance("Folder", SharedFolder)
	PathwaysFolder.Name = "Pathways"
	local ServerFolder = makeInstance("Folder", ServerScriptService)
	ServerFolder.Name = "Server"
	local WorldFolder = makeInstance("Folder", ServerFolder)
	WorldFolder.Name = "World"
	local ClientFolder = makeInstance("Folder", StarterPlayerScripts)
	ClientFolder.Name = "Client"
	local TabsFolder = makeInstance("Folder", ClientFolder)
	TabsFolder.Name = "Tabs"

	local dirToFolder = {
		shared = SharedFolder,
		["shared/Herbs"] = FruitsFolder,
		["shared/Pathways"] = PathwaysFolder,
		server = ServerFolder,
		["server/World"] = WorldFolder,
		client = ClientFolder,
		["client/Tabs"] = TabsFolder,
		replicatedFirst = ReplicatedFirst,
	}
	local modMeta = rootEnv.__E2E_MODULE_META or {}
	local modInstancesByKey = {}
	for key, meta in pairs(modMeta) do
		local parentFolder = dirToFolder[meta.dir]
		if parentFolder then
			local node = makeInstance(meta.kind or "ModuleScript", parentFolder)
			node.Name = meta.name
			rawset(node, "_modKey", key)
			modInstancesByKey[key] = node
		end
	end
	S.modInstancesByKey = modInstancesByKey

	-- Players Service + Player/Character builder
	local Players = makeInstance("Players")
	Players.Name = "Players"
	local playersSp = rawget(Players, "_special")
	playersSp.PlayerAdded = createSignal()
	playersSp.PlayerRemoving = createSignal()

	local function buildCharacterModel(name, pos)
		pos = pos or DT.Vector3.new(0, 6, 0)
		local char = makeInstance("Model", Workspace)
		char.Name = name or "Character"
		local hrp = makeInstance("Part", char)
		hrp.Name = "HumanoidRootPart"
		hrp.Size = DT.Vector3.new(2, 2, 1)
		hrp.CFrame = DT.CFrame.new(pos.X, pos.Y, pos.Z)
		local head = makeInstance("Part", char)
		head.Name = "Head"
		head.Size = DT.Vector3.new(1.5, 1.5, 1.5)
		head.CFrame = DT.CFrame.new(pos.X, pos.Y + 2.5, pos.Z)
		local torso = makeInstance("Part", char)
		torso.Name = "Torso"
		torso.Size = DT.Vector3.new(2, 2, 1)
		torso.CFrame = DT.CFrame.new(pos.X, pos.Y, pos.Z)
		for _, limb in ipairs({ "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do
			local p = makeInstance("Part", char)
			p.Name = limb
			p.Size = DT.Vector3.new(1, 2, 1)
			p.CFrame = DT.CFrame.new(pos.X, pos.Y, pos.Z)
		end
		local hum = makeInstance("Humanoid", char)
		hum.Name = "Humanoid"
		hum.MaxHealth = 100
		hum.Health = 100
		char.PrimaryPart = hrp
		return char
	end
	S.buildCharacterModel = buildCharacterModel

	local function createMockPlayer(userId, name, pOpts)
		pOpts = pOpts or {}
		local plr = makeInstance("Player", Players)
		plr.Name = name or ("Player_" .. tostring(userId))
		plr.DisplayName = pOpts.displayName or plr.Name
		plr.UserId = userId or 1001
		plr.Team = nil
		plr._networkPing = pOpts.ping or 0.04
		plr._groupRanks = pOpts.groupRanks or {}
		local pGui = makeInstance("PlayerGui", plr)
		pGui.Name = "PlayerGui"
		local bp = makeInstance("Backpack", plr)
		bp.Name = "Backpack"

		local pSp = rawget(plr, "_special")
		pSp.CharacterAdded = createSignal()
		pSp.CharacterRemoving = createSignal()
		pSp.GetNetworkPing = function(pSelf) return rawget(pSelf, "_props")._networkPing or 0.04 end
		pSp.GetRankInGroup = function(pSelf, gid) return (rawget(pSelf, "_props")._groupRanks or {})[gid] or 0 end
		pSp.RequestStreamAroundAsync = function() end
		pSp.Kick = function(pSelf, msg) rawget(pSelf, "_props")._kickedReason = tostring(msg or "") end
		pSp.LoadCharacter = function(pSelf, spawnPos)
			if pSelf.Character then
				pSp.CharacterRemoving:Fire(pSelf.Character)
				pSelf.Character:Destroy()
			end
			local ch = buildCharacterModel(pSelf.Name, spawnPos)
			pSelf.Character = ch
			pSp.CharacterAdded:Fire(ch)
			flushDeferred()
			return ch
		end

		if pOpts.withCharacter ~= false then
			local ch = buildCharacterModel(plr.Name, pOpts.position)
			plr.Character = ch
		end

		table.insert(S.playersList, plr)
		if pOpts.fireAdded then
			playersSp.PlayerAdded:Fire(plr)
		end
		return plr
	end
	S.createMockPlayer = createMockPlayer

	playersSp.GetPlayers = function()
		local out = {}
		for i = 1, #S.playersList do out[i] = S.playersList[i] end
		return out
	end
	playersSp.GetPlayerByUserId = function(_, uid)
		for i = 1, #S.playersList do
			if S.playersList[i].UserId == uid then
				return S.playersList[i]
			end
		end
		return nil
	end
	playersSp.GetPlayerFromCharacter = function(_, char)
		if not char then return nil end
		for i = 1, #S.playersList do
			if S.playersList[i].Character == char then
				return S.playersList[i]
			end
		end
		return nil
	end
	playersSp.BanAsync = function() end
	playersSp.UnbanAsync = function() end
	playersSp.GetBanHistoryAsync = function() return { GetCurrentPage = function() return {} end } end

	local defaultLocal = createMockPlayer(1001, "TestTarotPlayer", { withCharacter = true })
	Players.LocalPlayer = defaultLocal

	-- RunService
	local RunService = makeInstance("RunService")
	RunService.Name = "RunService"
	local rsSp = rawget(RunService, "_special")
	rsSp.IsServer = function() return S.isServer end
	rsSp.IsClient = function() return S.isClient end
	rsSp.IsStudio = function() return S.isStudio end
	rsSp.Heartbeat = createSignal()
	rsSp.RenderStepped = createSignal()
	rsSp.PreRender = createSignal()
	rsSp.Stepped = createSignal()
	rsSp.PreSimulation = createSignal()
	rsSp.PostSimulation = createSignal()
	rsSp.BindToRenderStep = function(_, name, prio, fn)
		S.renderStepBindings[name] = { name = name, prio = tonumber(prio) or 0, fn = fn }
	end
	rsSp.UnbindFromRenderStep = function(_, name)
		S.renderStepBindings[name] = nil
	end
	rsSp.BindToSimulation = function(_, fn)
		return rsSp.PreSimulation:Connect(fn)
	end

	-- CollectionService (live tag signals!)
	local CollectionService = makeInstance("CollectionService")
	CollectionService.Name = "CollectionService"
	local csSp = rawget(CollectionService, "_special")
	csSp.AddTag = function(_, inst, tag)
		if not S.collectionTags[tag] then S.collectionTags[tag] = {} end
		if not S.collectionTags[tag][inst] then
			S.collectionTags[tag][inst] = true
			if S.tagAddedSignals[tag] then
				S.tagAddedSignals[tag]:Fire(inst)
			end
		end
	end
	csSp.RemoveTag = function(_, inst, tag)
		if S.collectionTags[tag] and S.collectionTags[tag][inst] then
			S.collectionTags[tag][inst] = nil
			if S.tagRemovedSignals[tag] then
				S.tagRemovedSignals[tag]:Fire(inst)
			end
		end
	end
	csSp.HasTag = function(_, inst, tag)
		return (S.collectionTags[tag] ~= nil) and (S.collectionTags[tag][inst] == true)
	end
	csSp.GetTagged = function(_, tag)
		local out = {}
		local map = S.collectionTags[tag]
		if map then
			for inst in pairs(map) do
				table.insert(out, inst)
			end
		end
		return out
	end
	csSp.GetInstanceAddedSignal = function(_, tag)
		if not S.tagAddedSignals[tag] then S.tagAddedSignals[tag] = createSignal() end
		return S.tagAddedSignals[tag]
	end
	csSp.GetInstanceRemovedSignal = function(_, tag)
		if not S.tagRemovedSignals[tag] then S.tagRemovedSignals[tag] = createSignal() end
		return S.tagRemovedSignals[tag]
	end

	-- MaterialService
	local MaterialService = makeInstance("MaterialService")
	MaterialService.Name = "MaterialService"

	-- DataStoreService (strictly RAM-only in-memory store!)
	local function deepCopy(v)
		if type(v) ~= "table" then return v end
		local out = {}
		for k, val in pairs(v) do
			out[k] = deepCopy(val)
		end
		return out
	end
	local DataStoreService = makeInstance("DataStoreService")
	DataStoreService.Name = "DataStoreService"
	rawget(DataStoreService, "_special").GetDataStore = function(_, name)
		if not S.dataStores[name] then S.dataStores[name] = {} end
		local store = S.dataStores[name]
		return {
			GetAsync = function(_, key)
				S.dataStoreReads += 1
				if S.dataStoreFailMode then
					error("Mock DataStore fault injection: GetAsync failed")
				end
				return deepCopy(store[key])
			end,
			SetAsync = function(_, key, val)
				S.dataStoreWrites += 1
				if S.dataStoreFailMode then
					error("Mock DataStore fault injection: SetAsync failed")
				end
				store[key] = deepCopy(val)
			end,
			UpdateAsync = function(_, key, transformFn)
				S.dataStoreReads += 1
				if S.dataStoreFailMode then
					error("Mock DataStore fault injection: UpdateAsync failed")
				end
				local oldVal = deepCopy(store[key])
				local newVal = transformFn(oldVal)
				if newVal ~= nil then
					S.dataStoreWrites += 1
					store[key] = deepCopy(newVal)
				end
				return deepCopy(store[key])
			end,
			RemoveAsync = function(_, key)
				local old = store[key]
				store[key] = nil
				return deepCopy(old)
			end,
		}
	end

	-- MemoryStoreService
	local MemoryStoreService = makeInstance("MemoryStoreService")
	MemoryStoreService.Name = "MemoryStoreService"
	rawget(MemoryStoreService, "_special").GetHashMap = function(_, name)
		if not S.memoryStores[name] then S.memoryStores[name] = {} end
		local hm = S.memoryStores[name]
		return {
			SetAsync = function(_, key, val, ttl)
				hm[key] = { value = deepCopy(val), expiresAt = S.virtualClock + (ttl or 60) }
				return true
			end,
			GetAsync = function(_, key)
				local entry = hm[key]
				if not entry or S.virtualClock > entry.expiresAt then
					hm[key] = nil
					return nil
				end
				return deepCopy(entry.value)
			end,
			RemoveAsync = function(_, key)
				hm[key] = nil
			end,
		}
	end

	-- TeleportService
	local TeleportService = makeInstance("TeleportService")
	TeleportService.Name = "TeleportService"
	rawget(TeleportService, "_special").TeleportAsync = function(_, placeId, players, teleportOptions)
		local td = nil
		if teleportOptions and teleportOptions.GetTeleportData then
			td = teleportOptions:GetTeleportData()
		end
		local rec = {
			placeId = placeId,
			players = players,
			teleportData = deepCopy(td),
			time = S.virtualClock,
		}
		table.insert(S.teleportLog, rec)
		return { PrivateServerId = "", ReservedServerAccessCode = "" }
	end

	-- HttpService
	local HttpService = makeInstance("HttpService")
	HttpService.Name = "HttpService"
	local httpSp = rawget(HttpService, "_special")
	httpSp.GenerateGUID = function(_, wrap)
		S.guidSeq += 1
		local raw = string.format("00000000-0000-4000-8000-%012d", S.guidSeq)
		return if wrap == false then raw else ("{" .. raw .. "}")
	end
	httpSp.JSONEncode = function(_, val) return jsonEncode(val) end
	httpSp.JSONDecode = function(_, str) return jsonDecode(str) end

	-- UserInputService
	local UserInputService = makeInstance("UserInputService")
	UserInputService.Name = "UserInputService"
	UserInputService.PreferredInput = DT.Enum.PreferredInput.KeyboardAndMouse
	UserInputService.TouchEnabled = false
	UserInputService.KeyboardEnabled = true
	UserInputService.GamepadEnabled = false
	UserInputService.MouseEnabled = true
	local uisSp = rawget(UserInputService, "_special")
	uisSp.InputBegan = createSignal()
	uisSp.InputEnded = createSignal()
	uisSp.InputChanged = createSignal()
	uisSp.JumpRequest = createSignal()
	uisSp.TouchTapInWorld = createSignal()
	uisSp.IsKeyDown = function(_, kc) return S.keyDownMap[kc] == true end
	uisSp.GetFocusedTextBox = function() return nil end
	uisSp.GetMouseLocation = function() return DT.Vector2.new(S.viewportW * 0.5, S.viewportH * 0.5) end

	-- ContextActionService
	local ContextActionService = makeInstance("ContextActionService")
	ContextActionService.Name = "ContextActionService"
	local casSp = rawget(ContextActionService, "_special")
	casSp.BindAction = function(_, name, fn, touchBtn, ...)
		S.contextActions[name] = { fn = fn, touch = touchBtn, inputs = { ... } }
	end
	casSp.BindActionAtPriority = function(_, name, fn, touchBtn, prio, ...)
		S.contextActions[name] = { fn = fn, touch = touchBtn, prio = prio, inputs = { ... } }
	end
	casSp.UnbindAction = function(_, name) S.contextActions[name] = nil end
	casSp.SetTitle = function() end
	casSp.SetPosition = function() end

	-- TweenService
	local TweenService = makeInstance("TweenService")
	TweenService.Name = "TweenService"
	rawget(TweenService, "_special").Create = function(_, inst, _info, goal)
		local completed = createSignal()
		return {
			Completed = completed,
			Play = function()
				if inst and type(goal) == "table" then
					for gk, gv in pairs(goal) do
						pcall(function() inst[gk] = gv end)
					end
				end
				completed:Fire(DT.Enum.PlaybackState.Completed)
			end,
			Cancel = function()
				completed:Fire(DT.Enum.PlaybackState.Cancelled)
			end,
			Pause = function() end,
		}
	end

	-- ContentProvider
	local ContentProvider = makeInstance("ContentProvider")
	ContentProvider.Name = "ContentProvider"
	rawget(ContentProvider, "_special").PreloadAsync = function(_, list, cb)
		if type(list) == "table" then
			S.preloadedCount += #list
			if type(cb) == "function" then
				for i = 1, #list do
					cb(tostring(list[i]), DT.Enum.AssetFetchStatus.Success)
				end
			end
		end
	end

	-- GuiService
	local GuiService = makeInstance("GuiService")
	GuiService.Name = "GuiService"
	rawget(GuiService, "_special").GetGuiInset = function()
		return DT.Vector2.new(0, S.safeInsets.top), DT.Vector2.new(0, S.safeInsets.bottom)
	end

	-- AnalyticsService
	local AnalyticsService = makeInstance("AnalyticsService")
	AnalyticsService.Name = "AnalyticsService"
	local anSp = rawget(AnalyticsService, "_special")
	for _, fnName in ipairs({
		"LogEconomyEvent", "LogOnboardingFunnelStepEvent", "LogFunnelStepEvent",
		"LogProgressionStartEvent", "LogProgressionCompleteEvent", "LogJourneyEvent", "LogCustomEvent",
	}) do
		anSp[fnName] = function(_, ...)
			table.insert(S.analyticsLog, { kind = fnName, args = { ... }, time = S.virtualClock })
		end
	end

	-- AssetService (with Enabled vs NilBudget mode + call counters!)
	local AssetService = makeInstance("AssetService")
	AssetService.Name = "AssetService"
	local assetSp = rawget(AssetService, "_special")
	assetSp.CreateEditableMesh = function()
		S.editableMeshCalls += 1
		if S.editableMeshMode == "NilBudget" then
			return nil
		end
		local verts, tris, colors = 0, 0, 0
		return {
			AddVertex = function(_, _v) verts += 1; return verts end,
			AddTriangle = function(_, _a, _b, _c) tris += 1; return tris end,
			AddColor = function(_, _c, _alpha) colors += 1; return colors end,
			SetFaceColors = function() end,
			GetVertices = function() return {} end,
			GetTriangles = function() return {} end,
			Destroy = function() end,
		}
	end
	assetSp.CreateEditableImage = function(_, _opts)
		S.editableImageCalls += 1
		if S.editableMeshMode == "NilBudget" then
			return nil
		end
		return {
			Size = DT.Vector2.new(64, 64),
			WritePixelsBuffer = function() end,
			DrawRectangle = function() end,
			Destroy = function() end,
		}
	end
	assetSp.CreateMeshPartAsync = function(_, _content)
		S.editableMeshPartCalls += 1
		local mp = makeInstance("MeshPart")
		mp.Name = "EditableMeshPart"
		rawset(mp, "_isEditableMeshTemplate", true)
		return mp
	end

	-- Remaining 5 services: SoundService, TextChatService, MarketplaceService, MessagingService, PathfindingService
	local SoundService = makeInstance("SoundService")
	SoundService.Name = "SoundService"
	local TextChatService = makeInstance("TextChatService")
	TextChatService.Name = "TextChatService"
	TextChatService.OnIncomingMessage = nil
	TextChatService.OnChatWindowAdded = nil
	local textChannels = makeInstance("Folder", TextChatService)
	textChannels.Name = "TextChannels"
	local rbxGeneral = makeInstance("Folder", textChannels)
	rbxGeneral.Name = "RBXGeneral"
	rawget(rbxGeneral, "_special").DisplaySystemMessage = function() end

	local MarketplaceService = makeInstance("MarketplaceService")
	MarketplaceService.Name = "MarketplaceService"
	MarketplaceService.ProcessReceipt = nil
	local mktSp = rawget(MarketplaceService, "_special")
	mktSp.PromptProductPurchase = function() end
	mktSp.PromptGamePassPurchase = function() end
	mktSp.UserOwnsGamePassAsync = function() return false end

	local MessagingService = makeInstance("MessagingService")
	MessagingService.Name = "MessagingService"
	local msgSp = rawget(MessagingService, "_special")
	local msgSubs = {}
	msgSp.PublishAsync = function(_, topic, msg)
		local list = msgSubs[topic]
		if list then
			for i = 1, #list do list[i]({ Data = msg, Sent = S.virtualClock }) end
		end
	end
	msgSp.SubscribeAsync = function(_, topic, fn)
		if not msgSubs[topic] then msgSubs[topic] = {} end
		table.insert(msgSubs[topic], fn)
		return { Disconnect = function() end }
	end

	local PathfindingService = makeInstance("PathfindingService")
	PathfindingService.Name = "PathfindingService"
	rawget(PathfindingService, "_special").CreatePath = function()
		return {
			Status = DT.Enum.PathStatus.Success,
			Blocked = createSignal(),
			ComputeAsync = function() end,
			GetWaypoints = function() return {} end,
		}
	end

	-- Register all 27 services
	S.services = {
		Workspace = Workspace,
		Lighting = Lighting,
		ReplicatedStorage = ReplicatedStorage,
		ReplicatedFirst = ReplicatedFirst,
		ServerScriptService = ServerScriptService,
		ServerStorage = ServerStorage,
		StarterPlayer = StarterPlayer,
		Players = Players,
		RunService = RunService,
		CollectionService = CollectionService,
		MaterialService = MaterialService,
		DataStoreService = DataStoreService,
		MemoryStoreService = MemoryStoreService,
		TeleportService = TeleportService,
		HttpService = HttpService,
		UserInputService = UserInputService,
		ContextActionService = ContextActionService,
		TweenService = TweenService,
		ContentProvider = ContentProvider,
		GuiService = GuiService,
		AnalyticsService = AnalyticsService,
		AssetService = AssetService,
		SoundService = SoundService,
		TextChatService = TextChatService,
		MarketplaceService = MarketplaceService,
		MessagingService = MessagingService,
		PathfindingService = PathfindingService,
	}

	-- `game` DataModel object
	local gameObj = setmetatable({
		JobId = "e2e-mock-job-0001",
		PlaceId = 0,
		GameId = 0,
		CreatorId = 1001,
		Workspace = Workspace,
		Players = Players,
		Lighting = Lighting,
		ReplicatedStorage = ReplicatedStorage,
		ReplicatedFirst = ReplicatedFirst,
		ServerScriptService = ServerScriptService,
		ServerStorage = ServerStorage,
		StarterPlayer = StarterPlayer,
		__rbxType = "Instance",
		GetService = function(_, svcName)
			local svc = S.services[svcName]
			if svc then
				return svc
			end
			local fallback = makeInstance(svcName)
			fallback.Name = svcName
			S.services[svcName] = fallback
			return fallback
		end,
		FindService = function(_, svcName)
			return S.services[svcName]
		end,
		BindToClose = function(_, fn)
			table.insert(S.bindToCloseFns, fn)
		end,
		IsLoaded = function() return true end,
	}, {
		__index = function(_, k)
			return S.services[k]
		end,
	})
	S.game = gameObj

	-- Build isolated Luau sandbox environment for modules
	local env = {}
	env.game = gameObj
	env.workspace = Workspace
	env.Instance = { new = makeInstance }
	env.Enum = DT.Enum
	env.Vector2 = DT.Vector2
	env.Vector3 = DT.Vector3
	env.CFrame = DT.CFrame
	env.Color3 = DT.Color3
	env.BrickColor = DT.BrickColor
	env.UDim = DT.UDim
	env.UDim2 = DT.UDim2
	env.Rect = DT.Rect
	env.NumberRange = DT.NumberRange
	env.NumberSequence = DT.NumberSequence
	env.NumberSequenceKeypoint = DT.NumberSequenceKeypoint
	env.ColorSequence = DT.ColorSequence
	env.ColorSequenceKeypoint = DT.ColorSequenceKeypoint
	env.TweenInfo = DT.TweenInfo
	env.RaycastParams = DT.RaycastParams
	env.OverlapParams = DT.OverlapParams
	env.PhysicalProperties = DT.PhysicalProperties
	env.Font = DT.Font
	env.FloatCurveKey = DT.FloatCurveKey
	env.Content = DT.Content
	env.typeof = DT.typeof
	env.task = mockTask
	env.os = mockOs
	local realMath = math
	local mockMath = setmetatable({
		random = function(m, n)
			local fv = S.fixedRandom
			if fv == nil then
				if n ~= nil then
					return realMath.random(m, n)
				elseif m ~= nil then
					return realMath.random(m)
				else
					return realMath.random()
				end
			end
			local u = realMath.clamp(tonumber(fv) or 0.5, 0, 0.9999999)
			if m == nil and n == nil then
				return u
			elseif n == nil then
				local upper = realMath.floor(tonumber(m) or 1)
				if upper < 1 then
					error("bad argument #1 to 'random' (interval is empty)", 2)
				end
				return realMath.clamp(1 + realMath.floor(u * upper), 1, upper)
			else
				local lo = realMath.floor(tonumber(m) or 1)
				local hi = realMath.floor(tonumber(n) or lo)
				if hi < lo then
					error("bad argument #2 to 'random' (interval is empty)", 2)
				end
				return realMath.clamp(lo + realMath.floor(u * (hi - lo + 1)), lo, hi)
			end
		end,
	}, { __index = realMath })
	env.math = mockMath
	env.tick = function() return S.virtualClock end
	env.time = function() return S.virtualClock end
	env.delay = function(sec, fn) return mockTask.delay(sec, fn) end
	env.spawn = function(fn) return mockTask.spawn(fn) end
	env.wait = function(sec) return mockTask.wait(sec) end
	env.warn = function(...) end -- silence noisy game warns; tests assert return values/events
	env.print = function(...) end -- keep game module print() out of structured E2E stdout!
	env._G = {}
	env.shared = {}

	-- Module loader resolving ModuleScript instances or string keys
	local modulesTable = rootEnv.__E2E_MODULES or {}
	local function loadModuleByKey(key, bypassCache)
		if not bypassCache and S.moduleCache[key] ~= nil then
			return S.moduleCache[key]
		end
		local fn = modulesTable[key]
		if not fn then
			error("E2E MockEnv: module not found: " .. tostring(key), 2)
		end
		local modNode = modInstancesByKey[key]
		local modEnv = setmetatable({ script = modNode }, {
			__index = function(_, k)
				if env[k] ~= nil then return env[k] end
				return rootEnv[k]
			end,
			__newindex = env,
		})
		setfenv(fn, modEnv)
		local res = fn()
		if not bypassCache then
			S.moduleCache[key] = res
		end
		return res
	end

	env.require = function(target)
		if type(target) == "string" then
			return loadModuleByKey(target, false)
		elseif type(target) == "table" then
			local mk = rawget(target, "_modKey")
			if mk then
				return loadModuleByKey(mk, false)
			end
		end
		error("E2E MockEnv: cannot require target " .. tostring(target), 2)
	end

	S.env = env
	S.loadModuleByKey = loadModuleByKey
	S.makeInstance = makeInstance

	return S
end

-- ============================================================================
-- 8. Public MockEnv API
-- ============================================================================
function MockEnv.reset(opts)
	currentState = buildState(opts)
	return currentState
end

function MockEnv.get()
	if not currentState then
		MockEnv.reset()
	end
	return currentState
end

function MockEnv.getGame() return MockEnv.get().game end
function MockEnv.getService(name) return MockEnv.get().game:GetService(name) end
function MockEnv.getEnv() return MockEnv.get().env end
function MockEnv.getDatatypes() return DT end

function MockEnv.setRunContext(isServer, isClient, isStudio)
	local S = MockEnv.get()
	S.isServer = isServer
	S.isClient = isClient
	if isStudio ~= nil then S.isStudio = isStudio end
end

function MockEnv.setEditableMeshMode(mode)
	MockEnv.get().editableMeshMode = mode
end

function MockEnv.setStyleEngineAvailable(flag)
	MockEnv.get().styleEngineAvailable = flag
end

function MockEnv.setDataStoreFailMode(flag)
	MockEnv.get().dataStoreFailMode = flag
end

function MockEnv.setFixedRandom(val)
	MockEnv.get().fixedRandom = val
end

function MockEnv.setViewport(w, h, insets, preferredInput, touchEnabled)
	local S = MockEnv.get()
	S.viewportW = w
	S.viewportH = h
	if insets then
		S.safeInsets = insets
	elseif w <= 900 and h <= 450 then
		S.safeInsets = { left = 44, top = 36, right = 44, bottom = 0 }
	else
		S.safeInsets = { left = 0, top = 0, right = 0, bottom = 0 }
	end
	local uis = S.services.UserInputService
	if touchEnabled ~= nil then
		uis.TouchEnabled = touchEnabled
	elseif preferredInput ~= nil then
		uis.TouchEnabled = (preferredInput == DT.Enum.PreferredInput.Touch)
	end
	if preferredInput ~= nil then
		uis.PreferredInput = preferredInput
	end
	local cam = S.services.Workspace.CurrentCamera
	cam.ViewportSize = DT.Vector2.new(w, h)
end

function MockEnv.getSafeRect(screenGui)
	local S = MockEnv.get()
	if screenGui then
		return S.computeLayoutForScreenGui(screenGui)
	end
	local ins = S.safeInsets
	return {
		x = ins.left,
		y = ins.top,
		w = math.max(1, S.viewportW - ins.left - ins.right),
		h = math.max(1, S.viewportH - ins.top - ins.bottom),
	}
end

function MockEnv.computeLayout(screenGui)
	return MockEnv.get().computeLayoutForScreenGui(screenGui)
end

function MockEnv.requireModule(key)
	return MockEnv.get().loadModuleByKey(key, false)
end

function MockEnv.requireFresh(key)
	return MockEnv.get().loadModuleByKey(key, true)
end

function MockEnv.runScript(key)
	return MockEnv.get().loadModuleByKey(key, true)
end

function MockEnv.createPlayer(userId, name, opts)
	return MockEnv.get().createMockPlayer(userId, name, opts)
end

function MockEnv.setLocalPlayer(player)
	MockEnv.get().services.Players.LocalPlayer = player
end

function MockEnv.flushDefer()
	MockEnv.get().flushDeferred()
end

function MockEnv.advanceClock(dt)
	local S = MockEnv.get()
	S.virtualClock += math.max(0, dt or 0)
	-- Fire due delays
	local stillPending = {}
	local due = {}
	for i = 1, #S.scheduledDelays do
		local d = S.scheduledDelays[i]
		if not d.cancelled then
			if d.wakeAt <= S.virtualClock then
				table.insert(due, d)
			else
				table.insert(stillPending, d)
			end
		end
	end
	S.scheduledDelays = stillPending
	for i = 1, #due do
		due[i].fn(table.unpack(due[i].args))
	end
	S.flushDeferred()
end

function MockEnv.stepHeartbeat(dt)
	dt = dt or (1 / 60)
	local S = MockEnv.get()
	MockEnv.advanceClock(dt)
	S.services.RunService.Heartbeat:Fire(dt)
	S.flushDeferred()
end

function MockEnv.stepPreRender(dt)
	dt = dt or (1 / 60)
	local S = MockEnv.get()
	MockEnv.advanceClock(dt)
	local rs = S.services.RunService
	rs.PreRender:Fire(dt)
	rs.RenderStepped:Fire(dt)
	local sorted = {}
	for _, b in pairs(S.renderStepBindings) do
		table.insert(sorted, b)
	end
	table.sort(sorted, function(a, b) return a.prio < b.prio end)
	for i = 1, #sorted do
		sorted[i].fn(dt)
	end
	S.flushDeferred()
end

function MockEnv.stepTime(dt, fireSignals)
	dt = dt or 0.05
	local S = MockEnv.get()
	MockEnv.advanceClock(dt)

	-- Resume due spawned coroutines once per step (zero infinite loop hang!)
	local curCos = S.scheduledCoroutines
	S.scheduledCoroutines = {}
	for i = 1, #curCos do
		local entry = curCos[i]
		if not entry.cancelled then
			if entry.wakeAt <= S.virtualClock then
				local ok, res = coroutine.resume(entry.co)
				if not ok then
					table.insert(S.spawnErrors, { err = tostring(res), tb = debug.traceback(entry.co) })
				elseif coroutine.status(entry.co) == "suspended" then
					entry.wakeAt = S.virtualClock + math.max(0.001, tonumber(res) or 0.016)
					table.insert(S.scheduledCoroutines, entry)
				end
			else
				table.insert(S.scheduledCoroutines, entry)
			end
		end
	end

	if fireSignals ~= false then
		local rs = S.services.RunService
		rs.PreRender:Fire(dt)
		rs.RenderStepped:Fire(dt)
		local sorted = {}
		for _, b in pairs(S.renderStepBindings) do table.insert(sorted, b) end
		table.sort(sorted, function(a, b) return a.prio < b.prio end)
		for i = 1, #sorted do sorted[i].fn(dt) end
		rs.PreSimulation:Fire(dt)
		rs.Stepped:Fire(S.virtualClock, dt)
		rs.Heartbeat:Fire(dt)
		rs.PostSimulation:Fire(dt)
	end
	S.flushDeferred()
end

-- Gather enabled InputContexts sorted by descending Priority
local function getSortedEnabledInputContexts(S)
	local lp = S.services.Players.LocalPlayer
	local pGui = lp and lp:FindFirstChild("PlayerGui")
	if not pGui then return {} end
	local ctxs = {}
	local desc = pGui:GetDescendants()
	for i = 1, #desc do
		local d = desc[i]
		if rawget(d, "ClassName") == "InputContext" and d.Enabled == true then
			table.insert(ctxs, d)
		end
	end
	table.sort(ctxs, function(a, b)
		return (a.Priority or 1000) > (b.Priority or 1000)
	end)
	return ctxs
end

-- Dispatches BOTH MouseButton1Click/Activated AND any matching enabled InputContext->InputAction->InputBinding(UIButton)
-- so dual-fire regressions are caught LIVE!
function MockEnv.clickButton(btn)
	local S = MockEnv.get()
	if not btn then return end
	if btn.MouseButton1Click then
		btn.MouseButton1Click:Fire()
	end
	if btn.Activated then
		btn.Activated:Fire()
	end
	local ctxs = getSortedEnabledInputContexts(S)
	for i = 1, #ctxs do
		local ctx = ctxs[i]
		local consumed = false
		local ch = ctx:GetChildren()
		for j = 1, #ch do
			local act = ch[j]
			if rawget(act, "ClassName") == "InputAction" and act.Enabled ~= false then
				local binds = act:GetChildren()
				for k = 1, #binds do
					local b = binds[k]
					if rawget(b, "ClassName") == "InputBinding" and b.UIButton == btn then
						act.Pressed:Fire()
						act.Released:Fire()
						consumed = true
					end
				end
			end
		end
		if consumed and ctx.Sink == true then
			break
		end
	end
	S.flushDeferred()
end

function MockEnv.pressKey(keyCode, gameProcessedOverride)
	local S = MockEnv.get()
	S.keyDownMap[keyCode] = true

	-- Dispatch to InputContexts first (highest priority first, respecting Sink)
	local ctxs = getSortedEnabledInputContexts(S)
	local sunkByContext = false
	for i = 1, #ctxs do
		local ctx = ctxs[i]
		local matchedInCtx = false
		local ch = ctx:GetChildren()
		for j = 1, #ch do
			local act = ch[j]
			if rawget(act, "ClassName") == "InputAction" and act.Enabled ~= false then
				local binds = act:GetChildren()
				for k = 1, #binds do
					local b = binds[k]
					if rawget(b, "ClassName") == "InputBinding" and b.KeyCode == keyCode then
						act.Pressed:Fire()
						matchedInCtx = true
					end
				end
			end
		end
		if ctx.Sink == true and (matchedInCtx or (ctx.Priority or 0) >= 2500) then
			sunkByContext = true
			break
		end
	end

	local inputObj = {
		KeyCode = keyCode,
		UserInputType = DT.Enum.UserInputType.Keyboard,
		UserInputState = DT.Enum.UserInputState.Begin,
		Position = DT.Vector3.zero,
		Delta = DT.Vector3.zero,
	}
	local gp = if gameProcessedOverride ~= nil then gameProcessedOverride else sunkByContext
	S.services.UserInputService.InputBegan:Fire(inputObj, gp)
	S.flushDeferred()
end

function MockEnv.releaseKey(keyCode, gameProcessedOverride)
	local S = MockEnv.get()
	S.keyDownMap[keyCode] = false
	local ctxs = getSortedEnabledInputContexts(S)
	for i = 1, #ctxs do
		local ctx = ctxs[i]
		local ch = ctx:GetChildren()
		for j = 1, #ch do
			local act = ch[j]
			if rawget(act, "ClassName") == "InputAction" and act.Enabled ~= false then
				local binds = act:GetChildren()
				for k = 1, #binds do
					local b = binds[k]
					if rawget(b, "ClassName") == "InputBinding" and b.KeyCode == keyCode then
						act.Released:Fire()
					end
				end
			end
		end
	end
	local inputObj = {
		KeyCode = keyCode,
		UserInputType = DT.Enum.UserInputType.Keyboard,
		UserInputState = DT.Enum.UserInputState.End,
		Position = DT.Vector3.zero,
		Delta = DT.Vector3.zero,
	}
	S.services.UserInputService.InputEnded:Fire(inputObj, gameProcessedOverride == true)
	S.flushDeferred()
end

function MockEnv.rectsOverlap(a, b, tol)
	tol = tol or 0.5
	local ox = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
	local oy = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
	if ox > tol and oy > tol then
		return true, ox * oy
	end
	return false, 0
end

function MockEnv.getGuiRect(obj)
	local p = obj.AbsolutePosition
	local s = obj.AbsoluteSize
	return { x = p.X, y = p.Y, w = s.X, h = s.Y }
end

function MockEnv.scanTreeViolations(root)
	local res = {
		glowingText = {},
		implicitTextStroke = {},
		nonBorderStroke = {},
		pbrRgbOver217 = {},
		neonRgbOver217 = {},
		uiRgbOver217 = {},
	}
	local limit = 217 / 255 + 1e-3

	local function checkNode(node)
		local cls = rawget(node, "ClassName")
		if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
			if (node.TextStrokeTransparency or 1) < 1 - 1e-4 then
				table.insert(res.glowingText, {
					path = node:GetFullName(),
					value = node.TextStrokeTransparency,
					text = tostring(node.Text or ""),
				})
			end
			if rawget(node, "_explicitTextStrokeSet") ~= true then
				table.insert(res.implicitTextStroke, {
					path = node:GetFullName(),
					text = tostring(node.Text or ""),
				})
			end
			local tc = node.TextColor3
			if tc and math.max(tc.R, tc.G, tc.B) > limit then
				table.insert(res.uiRgbOver217, {
					path = node:GetFullName(),
					prop = "TextColor3",
					maxRgb = math.floor(math.max(tc.R, tc.G, tc.B) * 255 + 0.5),
				})
			end
		end
		if classIsA(cls, "GuiObject") then
			if (node.BackgroundTransparency or 0) < 1 - 1e-4 and rawget(node, "_bgColorExplicit") then
				local bc = node.BackgroundColor3
				if bc and math.max(bc.R, bc.G, bc.B) > limit then
					table.insert(res.uiRgbOver217, {
						path = node:GetFullName(),
						prop = "BackgroundColor3",
						maxRgb = math.floor(math.max(bc.R, bc.G, bc.B) * 255 + 0.5),
					})
				end
			end
		end
		if cls == "UIStroke" then
			if node.ApplyStrokeMode ~= DT.Enum.ApplyStrokeMode.Border then
				table.insert(res.nonBorderStroke, {
					path = node:GetFullName(),
					mode = tostring(node.ApplyStrokeMode),
				})
			end
			local sc = node.Color
			if sc and math.max(sc.R, sc.G, sc.B) > limit then
				table.insert(res.uiRgbOver217, {
					path = node:GetFullName(),
					prop = "UIStroke.Color",
					maxRgb = math.floor(math.max(sc.R, sc.G, sc.B) * 255 + 0.5),
				})
			end
		end
		if classIsA(cls, "BasePart") then
			local col = node.Color
			if col and math.max(col.R, col.G, col.B) > limit then
				local entry = {
					path = node:GetFullName(),
					material = tostring(node.Material),
					maxRgb = math.floor(math.max(col.R, col.G, col.B) * 255 + 0.5),
				}
				if node.Material == DT.Enum.Material.Neon then
					table.insert(res.neonRgbOver217, entry)
				else
					table.insert(res.pbrRgbOver217, entry)
				end
			end
		end
		local ch = rawget(node, "_children")
		if ch then
			for i = 1, #ch do
				checkNode(ch[i])
			end
		end
	end

	if root then
		checkNode(root)
	end
	return res
end

function MockEnv.getRemoteLogs(nameFilter, dirFilter)
	local S = MockEnv.get()
	local out = {}
	for i = 1, #S.remoteLog do
		local r = S.remoteLog[i]
		if (not nameFilter or r.name == nameFilter) and (not dirFilter or r.dir == dirFilter) then
			table.insert(out, r)
		end
	end
	return out
end

function MockEnv.clearRemoteLogs()
	table.clear(MockEnv.get().remoteLog)
end

return MockEnv
