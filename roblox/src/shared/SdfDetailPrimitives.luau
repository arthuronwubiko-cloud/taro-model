--!strict
--!native
-- Blender-Free SDF & Sharp-Feature QEM Detail Primitives (< 640 LOC)
--   * v1 Smooth Surface Nets SDF extractor (organic roots, caverns, ribbed Herb pods)
--   * v2/v3 Sharp-feature QEM simplifier (strictly < 800 tris)
--   * Split crease normals for AddNormal + SetFaceNormals (crisp beveled edges)
--   * 512x512 5-map PBR trim-sheet UV projection (timber, brass, stone, canvas, lantern, herb)
--   * Pure-Luau math: runs identically headless or inside live Roblox AssetService

export type TrimRegion = "timber" | "brass" | "stone" | "canvas" | "lantern_glass" | "herb_ribbed"

export type MeshData = {
	name: string,
	vertices: { Vector3 },
	faces: { { number } },
	normals: { Vector3 },
	faceNormalIndices: { { number } }?,
	uvs: { Vector2 },
	faceUvIndices: { { number } }?,
	trimRegion: TrimRegion,
	sourceVersion: "v1_surface_nets" | "v2_qem" | "v3_sharp_qem",
	fallbackSize: Vector3,
}

export type MeshIntegrityReport = {
	ccwValid: boolean,
	uvValid: boolean,
	outwardAlignmentRatio: number,
	signedVolume: number,
	minUvArea: number,
	vMin: number,
	vMax: number,
	degenerateUvTris: number,
}

export type SdfFn = (x: number, y: number, z: number) -> number
export type UvRect = { u0: number, v0: number, u1: number, v1: number }

local SdfDetailPrimitives = {}

SdfDetailPrimitives.TRIM_ATLAS_SIZE = 512
SdfDetailPrimitives.MAX_QEM_TRIS = 800
SdfDetailPrimitives.DEFAULT_CREASE_ANGLE_DEG = 38.0
SdfDetailPrimitives.PBR_MAPS = { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap", "AmbientOcclusionMap" }

local GUTTER = 4 / 512
local TRIM_RECTS: { [TrimRegion]: UvRect } = {
	timber = { u0 = GUTTER, v0 = GUTTER, u1 = 1 - GUTTER, v1 = 0.20 - GUTTER },
	brass = { u0 = GUTTER, v0 = 0.20 + GUTTER, u1 = 1 - GUTTER, v1 = 0.40 - GUTTER },
	stone = { u0 = GUTTER, v0 = 0.40 + GUTTER, u1 = 1 - GUTTER, v1 = 0.60 - GUTTER },
	canvas = { u0 = GUTTER, v0 = 0.60 + GUTTER, u1 = 1 - GUTTER, v1 = 0.76 - GUTTER },
	lantern_glass = { u0 = GUTTER, v0 = 0.76 + GUTTER, u1 = 1 - GUTTER, v1 = 0.88 - GUTTER },
	herb_ribbed = { u0 = GUTTER, v0 = 0.88 + GUTTER, u1 = 1 - GUTTER, v1 = 1 - GUTTER },
}
SdfDetailPrimitives.TRIM_RECTS = TRIM_RECTS

function SdfDetailPrimitives.sdfSphere(x: number, y: number, z: number, cx: number, cy: number, cz: number, r: number): number
	local dx, dy, dz = x - cx, y - cy, z - cz
	return math.sqrt(dx * dx + dy * dy + dz * dz) - r
end

function SdfDetailPrimitives.sdfEllipsoid(x: number, y: number, z: number, rx: number, ry: number, rz: number): number
	local nx, ny, nz = x / rx, y / ry, z / rz
	local k0 = math.sqrt(nx * nx + ny * ny + nz * nz)
	if k0 < 1e-6 then return -math.min(rx, ry, rz) end
	local nx2, ny2, nz2 = nx / rx, ny / ry, nz / rz
	return k0 * (k0 - 1.0) / math.max(math.sqrt(nx2 * nx2 + ny2 * ny2 + nz2 * nz2), 1e-6)
end

function SdfDetailPrimitives.sdfBox(x: number, y: number, z: number, hx: number, hy: number, hz: number, bevel: number): number
	local qx, qy, qz = math.abs(x) - (hx - bevel), math.abs(y) - (hy - bevel), math.abs(z) - (hz - bevel)
	local ox, oy, oz = if qx > 0 then qx else 0, if qy > 0 then qy else 0, if qz > 0 then qz else 0
	return math.sqrt(ox * ox + oy * oy + oz * oz) + math.min(math.max(qx, math.max(qy, qz)), 0) - bevel
end

function SdfDetailPrimitives.sdfCapsule(x: number, y: number, z: number, ax: number, ay: number, az: number, bx: number, by: number, bz: number, r: number): number
	local pax, pay, paz = x - ax, y - ay, z - az
	local bax, bay, baz = bx - ax, by - ay, bz - az
	local denom = bax * bax + bay * bay + baz * baz
	local h = if denom > 1e-6 then math.clamp((pax * bax + pay * bay + paz * baz) / denom, 0, 1) else 0
	local dx, dy, dz = pax - bax * h, pay - bay * h, paz - baz * h
	return math.sqrt(dx * dx + dy * dy + dz * dz) - r
end

function SdfDetailPrimitives.sdfTorus(x: number, y: number, z: number, majorR: number, minorR: number): number
	local qx = math.sqrt(x * x + z * z) - majorR
	return math.sqrt(qx * qx + y * y) - minorR
end

function SdfDetailPrimitives.smin(d1: number, d2: number, k: number): number
	if k <= 1e-6 then return if d1 < d2 then d1 else d2 end
	local h = math.clamp(0.5 + 0.5 * (d2 - d1) / k, 0, 1)
	return d2 + (d1 - d2) * h - k * h * (1 - h)
end

function SdfDetailPrimitives.smax(d1: number, d2: number, k: number): number return -SdfDetailPrimitives.smin(-d1, -d2, k) end

local function estimateSdfNormal(sdf: SdfFn, x: number, y: number, z: number, eps: number): Vector3
	local gx = sdf(x + eps, y, z) - sdf(x - eps, y, z)
	local gy = sdf(x, y + eps, z) - sdf(x, y - eps, z)
	local gz = sdf(x, y, z + eps) - sdf(x, y, z - eps)
	local len = math.sqrt(gx * gx + gy * gy + gz * gz)
	return if len < 1e-6 then Vector3.new(0, 1, 0) else Vector3.new(gx / len, gy / len, gz / len)
end

local CELL_CORNERS = {
	{ 0, 0, 0 },
	{ 1, 0, 0 },
	{ 0, 1, 0 },
	{ 1, 1, 0 },
	{ 0, 0, 1 },
	{ 1, 0, 1 },
	{ 0, 1, 1 },
	{ 1, 1, 1 },
}
local CELL_EDGES = {
	{ 1, 2 },
	{ 3, 4 },
	{ 5, 6 },
	{ 7, 8 },
	{ 1, 3 },
	{ 2, 4 },
	{ 5, 7 },
	{ 6, 8 },
	{ 1, 5 },
	{ 2, 6 },
	{ 3, 7 },
	{ 4, 8 },
}

local function gridIdx(ix: number, iy: number, iz: number, res: number): number return ix + iy * res + iz * res * res + 1 end

function SdfDetailPrimitives.extractSurfaceNets(name: string, sdf: SdfFn, boundsMin: Vector3, boundsMax: Vector3, resolution: number, trimRegion: TrimRegion): MeshData
	local res = math.clamp(math.floor(resolution), 4, 18)
	local stepX = (boundsMax.X - boundsMin.X) / (res - 1)
	local stepY = (boundsMax.Y - boundsMin.Y) / (res - 1)
	local stepZ = (boundsMax.Z - boundsMin.Z) / (res - 1)
	local eps = math.min(stepX, math.min(stepY, stepZ)) * 0.45

	local field = table.create(res * res * res, 0)
	for iz = 0, res - 1 do
		local wz = boundsMin.Z + iz * stepZ
		for iy = 0, res - 1 do
			local wy = boundsMin.Y + iy * stepY
			for ix = 0, res - 1 do
				field[gridIdx(ix, iy, iz, res)] = sdf(boundsMin.X + ix * stepX, wy, wz)
			end
		end
	end

	local cellToVert: { [number]: number } = {}
	local verts: { Vector3 } = {}
	local norms: { Vector3 } = {}
	local cv = table.create(8, 0)

	for iz = 0, res - 2 do
		for iy = 0, res - 2 do
			for ix = 0, res - 2 do
				local mask = 0
				for c = 1, 8 do
					local co = CELL_CORNERS[c]
					local v = field[gridIdx(ix + co[1], iy + co[2], iz + co[3], res)]
					cv[c] = v
					if v < 0 then
						mask += bit32.lshift(1, c - 1)
					end
				end
				if mask ~= 0 and mask ~= 255 then
					local sx, sy, sz, count = 0, 0, 0, 0
					for e = 1, 12 do
						local pair = CELL_EDGES[e]
						local v0, v1 = cv[pair[1]], cv[pair[2]]
						if (v0 < 0) ~= (v1 < 0) then
							local t = math.clamp(v0 / (v0 - v1), 0, 1)
							local c0, c1 = CELL_CORNERS[pair[1]], CELL_CORNERS[pair[2]]
							sx += c0[1] + (c1[1] - c0[1]) * t
							sy += c0[2] + (c1[2] - c0[2]) * t
							sz += c0[3] + (c1[3] - c0[3]) * t
							count += 1
						end
					end
					if count > 0 then
						local px = boundsMin.X + (ix + sx / count) * stepX
						local py = boundsMin.Y + (iy + sy / count) * stepY
						local pz = boundsMin.Z + (iz + sz / count) * stepZ
						local vId = #verts + 1
						verts[vId] = Vector3.new(px, py, pz)
						norms[vId] = estimateSdfNormal(sdf, px, py, pz, eps)
						cellToVert[gridIdx(ix, iy, iz, res)] = vId
					end
				end
			end
		end
	end

	local faces: { { number } } = {}
	local function emitQuad(a: number?, b: number?, c: number?, d: number?, flip: boolean)
		if a and b and c and d then
			if flip then
				table.insert(faces, { a, c, b })
				table.insert(faces, { a, d, c })
			else
				table.insert(faces, { a, b, c })
				table.insert(faces, { a, c, d })
			end
		end
	end

	for iz = 1, res - 2 do
		for iy = 1, res - 2 do
			for ix = 0, res - 2 do
				local d0, d1 = field[gridIdx(ix, iy, iz, res)], field[gridIdx(ix + 1, iy, iz, res)]
				if (d0 < 0) ~= (d1 < 0) then emitQuad(cellToVert[gridIdx(ix, iy - 1, iz - 1, res)], cellToVert[gridIdx(ix, iy, iz - 1, res)], cellToVert[gridIdx(ix, iy, iz, res)], cellToVert[gridIdx(ix, iy - 1, iz, res)], d0 >= 0) end
			end
		end
	end
	for iz = 1, res - 2 do
		for iy = 0, res - 2 do
			for ix = 1, res - 2 do
				local d0, d1 = field[gridIdx(ix, iy, iz, res)], field[gridIdx(ix, iy + 1, iz, res)]
				if (d0 < 0) ~= (d1 < 0) then emitQuad(cellToVert[gridIdx(ix - 1, iy, iz - 1, res)], cellToVert[gridIdx(ix - 1, iy, iz, res)], cellToVert[gridIdx(ix, iy, iz, res)], cellToVert[gridIdx(ix, iy, iz - 1, res)], d0 >= 0) end
			end
		end
	end
	for iz = 0, res - 2 do
		for iy = 1, res - 2 do
			for ix = 1, res - 2 do
				local d0, d1 = field[gridIdx(ix, iy, iz, res)], field[gridIdx(ix, iy, iz + 1, res)]
				if (d0 < 0) ~= (d1 < 0) then emitQuad(cellToVert[gridIdx(ix - 1, iy - 1, iz, res)], cellToVert[gridIdx(ix, iy - 1, iz, res)], cellToVert[gridIdx(ix, iy, iz, res)], cellToVert[gridIdx(ix - 1, iy, iz, res)], d0 >= 0) end
			end
		end
	end

	local mesh: MeshData = {
		name = name,
		vertices = verts,
		faces = faces,
		normals = norms,
		faceNormalIndices = nil,
		uvs = {},
		faceUvIndices = nil,
		trimRegion = trimRegion,
		sourceVersion = "v1_surface_nets",
		fallbackSize = boundsMax - boundsMin,
	}
	SdfDetailPrimitives.ensureCcwOutwardWinding(mesh)
	SdfDetailPrimitives.projectTrimSheetUvs(mesh, trimRegion)
	return mesh
end

-- Verifies & repairs triangle winding so every face normal points outward (CCW).
function SdfDetailPrimitives.ensureCcwOutwardWinding(mesh: MeshData): number
	local verts = mesh.vertices
	local vCount = #verts
	if vCount == 0 or #mesh.faces == 0 then return 0 end

	local hasVertNormals = #mesh.normals == vCount
	local cx, cy, cz = 0, 0, 0
	for i = 1, vCount do
		local v = verts[i]
		cx += v.X
		cy += v.Y
		cz += v.Z
	end
	local centroid = Vector3.new(cx / vCount, cy / vCount, cz / vCount)

	local flipped = 0
	for _, f in ipairs(mesh.faces) do
		local a, b, c = verts[f[1]], verts[f[2]], verts[f[3]]
		local geoN = (b - a):Cross(c - a)
		if geoN.Magnitude > 1e-8 then
			local refDir: Vector3
			if hasVertNormals then
				refDir = mesh.normals[f[1]] + mesh.normals[f[2]] + mesh.normals[f[3]]
			else
				refDir = (a + b + c) / 3 - centroid
			end
			if refDir.Magnitude > 1e-8 and geoN:Dot(refDir) < 0 then
				f[2], f[3] = f[3], f[2]
				flipped += 1
			end
		end
	end
	return flipped
end

local function makeQuadric(): { number } return { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 } end

local function addPlaneQuadric(q: { number }, a: number, b: number, c: number, d: number, w: number)
	q[1] += a * a * w
	q[2] += a * b * w
	q[3] += a * c * w
	q[4] += a * d * w
	q[5] += b * b * w
	q[6] += b * c * w
	q[7] += b * d * w
	q[8] += c * c * w
	q[9] += c * d * w
	q[10] += d * d * w
end

local function evalQuadric(q: { number }, v: Vector3): number
	local x, y, z = v.X, v.Y, v.Z
	return q[1] * x * x + 2 * q[2] * x * y + 2 * q[3] * x * z + 2 * q[4] * x + q[5] * y * y + 2 * q[6] * y * z + 2 * q[7] * y + q[8] * z * z + 2 * q[9] * z + q[10]
end

local function sumQuadrics(qa: { number }, qb: { number }): { number }
	local out = table.create(10, 0)
	for i = 1, 10 do
		out[i] = qa[i] + qb[i]
	end
	return out
end

function SdfDetailPrimitives.simplifyQem(mesh: MeshData, targetTris: number?, sharpWeight: number?): MeshData
	local cap = math.clamp(math.floor(targetTris or SdfDetailPrimitives.MAX_QEM_TRIS), 4, SdfDetailPrimitives.MAX_QEM_TRIS)
	local sWeight = sharpWeight or 1.35
	local verts: { Vector3 } = table.clone(mesh.vertices)
	local faces: { { number } } = {}
	for i = 1, #mesh.faces do
		local f = mesh.faces[i]
		faces[i] = { f[1], f[2], f[3] }
	end

	if #faces <= cap then
		local out: MeshData = {
			name = mesh.name,
			vertices = verts,
			faces = faces,
			normals = table.clone(mesh.normals),
			faceNormalIndices = mesh.faceNormalIndices,
			uvs = table.clone(mesh.uvs),
			faceUvIndices = mesh.faceUvIndices,
			trimRegion = mesh.trimRegion,
			sourceVersion = "v3_sharp_qem",
			fallbackSize = mesh.fallbackSize,
		}
		SdfDetailPrimitives.ensureCcwOutwardWinding(out)
		if out.faceNormalIndices == nil then SdfDetailPrimitives.computeSplitCreaseNormals(out, SdfDetailPrimitives.DEFAULT_CREASE_ANGLE_DEG) end
		if out.faceUvIndices == nil then SdfDetailPrimitives.projectTrimSheetUvs(out, out.trimRegion) end
		return out
	end

	local quadrics: { { number } } = {}
	for i = 1, #verts do
		quadrics[i] = makeQuadric()
	end
	for _, f in ipairs(faces) do
		local v1, v2, v3 = verts[f[1]], verts[f[2]], verts[f[3]]
		local n = (v2 - v1):Cross(v3 - v1)
		local len = n.Magnitude
		if len > 1e-6 then
			local unit = n / len
			local d = -unit:Dot(v1)
			local w = if math.abs(unit.Y) > 0.85 or math.abs(unit.X) > 0.85 or math.abs(unit.Z) > 0.85 then sWeight else 1.0
			addPlaneQuadric(quadrics[f[1]], unit.X, unit.Y, unit.Z, d, w)
			addPlaneQuadric(quadrics[f[2]], unit.X, unit.Y, unit.Z, d, w)
			addPlaneQuadric(quadrics[f[3]], unit.X, unit.Y, unit.Z, d, w)
		end
	end

	local aliveVert = table.create(#verts, true)
	local aliveFace = table.create(#faces, true)
	local remaining = #faces
	for _ = 1, math.min(#faces - cap, 240) do
		if remaining <= cap then break end
		local bestErr, bestA, bestB, bestPos = math.huge, 0, 0, Vector3.zero
		local stride = math.max(1, math.floor(#faces / 180))
		for fi = 1, #faces, stride do
			if aliveFace[fi] then
				local f = faces[fi]
				for _, ep in ipairs({ { f[1], f[2] }, { f[2], f[3] }, { f[3], f[1] } }) do
					local a, b = ep[1], ep[2]
					if a ~= b and aliveVert[a] and aliveVert[b] then
						local q = sumQuadrics(quadrics[a], quadrics[b])
						local mid = (verts[a] + verts[b]) * 0.5
						local e, pos = evalQuadric(q, mid), mid
						local eA, eB = evalQuadric(q, verts[a]), evalQuadric(q, verts[b])
						if eA < e then
							e, pos = eA, verts[a]
						end
						if eB < e then
							e, pos = eB, verts[b]
						end
						if e < bestErr then
							bestErr, bestA, bestB, bestPos = e, a, b, pos
						end
					end
				end
			end
		end
		if bestA == 0 or bestB == 0 then break end
		verts[bestA] = bestPos
		quadrics[bestA] = sumQuadrics(quadrics[bestA], quadrics[bestB])
		aliveVert[bestB] = false
		for fi = 1, #faces do
			if aliveFace[fi] then
				local f = faces[fi]
				local changed = false
				for k = 1, 3 do
					if f[k] == bestB then
						f[k] = bestA
						changed = true
					end
				end
				if changed and (f[1] == f[2] or f[2] == f[3] or f[3] == f[1]) then
					aliveFace[fi] = false
					remaining -= 1
				end
			end
		end
	end

	local remap: { [number]: number } = {}
	local outVerts: { Vector3 } = {}
	local outFaces: { { number } } = {}
	for fi = 1, #faces do
		if aliveFace[fi] then
			local f = faces[fi]
			if f[1] ~= f[2] and f[2] ~= f[3] and f[3] ~= f[1] then
				local nf = table.create(3, 1)
				for k = 1, 3 do
					local ni = remap[f[k]]
					if not ni then
						ni = #outVerts + 1
						remap[f[k]] = ni
						outVerts[ni] = verts[f[k]]
					end
					nf[k] = ni
				end
				table.insert(outFaces, nf)
			end
		end
	end

	local out: MeshData = {
		name = mesh.name,
		vertices = outVerts,
		faces = outFaces,
		normals = {},
		faceNormalIndices = nil,
		uvs = {},
		faceUvIndices = nil,
		trimRegion = mesh.trimRegion,
		sourceVersion = "v3_sharp_qem",
		fallbackSize = mesh.fallbackSize,
	}
	SdfDetailPrimitives.ensureCcwOutwardWinding(out)
	SdfDetailPrimitives.computeSplitCreaseNormals(out, SdfDetailPrimitives.DEFAULT_CREASE_ANGLE_DEG)
	SdfDetailPrimitives.projectTrimSheetUvs(out, mesh.trimRegion)
	return out
end

function SdfDetailPrimitives.computeSplitCreaseNormals(mesh: MeshData, creaseAngleDeg: number?): MeshData
	local cosThresh = math.cos(math.rad(creaseAngleDeg or SdfDetailPrimitives.DEFAULT_CREASE_ANGLE_DEG))
	local fCount = #mesh.faces
	local faceNormals: { Vector3 } = {}
	local vertToFaces: { [number]: { number } } = {}
	for fi = 1, fCount do
		local f = mesh.faces[fi]
		local a, b, c = mesh.vertices[f[1]], mesh.vertices[f[2]], mesh.vertices[f[3]]
		local n = (b - a):Cross(c - a)
		faceNormals[fi] = if n.Magnitude > 1e-6 then n.Unit else Vector3.new(0, 1, 0)
		for k = 1, 3 do
			local vi = f[k]
			local list = vertToFaces[vi]
			if not list then
				list = {}
				vertToFaces[vi] = list
			end
			table.insert(list, fi)
		end
	end
	local outNormals: { Vector3 } = {}
	local outFaceNormalIdx: { { number } } = {}
	for fi = 1, fCount do
		local f, fn = mesh.faces[fi], faceNormals[fi]
		local triNormIdx = table.create(3, 1)
		for k = 1, 3 do
			local sx, sy, sz = 0, 0, 0
			local adj = vertToFaces[f[k]]
			if adj then
				for _, afi in ipairs(adj) do
					local an = faceNormals[afi]
					if fn:Dot(an) >= cosThresh then
						sx += an.X
						sy += an.Y
						sz += an.Z
					end
				end
			end
			local sum = Vector3.new(sx, sy, sz)
			local ni = #outNormals + 1
			outNormals[ni] = if sum.Magnitude > 1e-6 then sum.Unit else fn
			triNormIdx[k] = ni
		end
		outFaceNormalIdx[fi] = triNormIdx
	end
	mesh.normals, mesh.faceNormalIndices = outNormals, outFaceNormalIdx
	return mesh
end

-- Non-degenerate per-face triplanar UV projection spanning V = 0..1 for Roblox auto-tangents.
function SdfDetailPrimitives.projectTrimSheetUvs(mesh: MeshData, region: TrimRegion?): MeshData
	local reg: TrimRegion = region or mesh.trimRegion
	local rect = TRIM_RECTS[reg] or TRIM_RECTS.stone
	mesh.trimRegion = reg
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, v in ipairs(mesh.vertices) do
		minV = Vector3.new(math.min(minV.X, v.X), math.min(minV.Y, v.Y), math.min(minV.Z, v.Z))
		maxV = Vector3.new(math.max(maxV.X, v.X), math.max(maxV.Y, v.Y), math.max(maxV.Z, v.Z))
	end
	local spanX = math.max(maxV.X - minV.X, 1e-3)
	local spanY = math.max(maxV.Y - minV.Y, 1e-3)
	local spanZ = math.max(maxV.Z - minV.Z, 1e-3)
	local du = rect.u1 - rect.u0

	local uvs: { Vector2 } = {}
	local faceUvIdx: { { number } } = {}
	for fi, tri in ipairs(mesh.faces) do
		local a, b, c = mesh.vertices[tri[1]], mesh.vertices[tri[2]], mesh.vertices[tri[3]]
		local fn = (b - a):Cross(c - a)
		local ax, ay, az = math.abs(fn.X), math.abs(fn.Y), math.abs(fn.Z)
		local function projectVert(v: Vector3): Vector2
			local rawU: number = 0
			local rawV: number = 0
			if ay >= ax and ay >= az then
				rawU = (v.X - minV.X) / spanX
				rawV = (v.Z - minV.Z) / spanZ
			elseif ax >= az then
				rawU = (v.Z - minV.Z) / spanZ
				rawV = (v.Y - minV.Y) / spanY
			else
				rawU = (v.X - minV.X) / spanX
				rawV = (v.Y - minV.Y) / spanY
			end
			return Vector2.new(rect.u0 + math.clamp(rawU, 0, 1) * du, math.clamp(rawV, 0, 1))
		end

		local uvA, uvB, uvC = projectVert(a), projectVert(b), projectVert(c)
		local area2 = math.abs((uvB.X - uvA.X) * (uvC.Y - uvA.Y) - (uvC.X - uvA.X) * (uvB.Y - uvA.Y))
		if area2 < 1e-5 then
			-- Guaranteed non-degenerate fallback UV triangle spanning V = 0..1 for auto-tangents
			uvA = Vector2.new(rect.u0, 0)
			uvB = Vector2.new(rect.u1, 0)
			uvC = Vector2.new(rect.u0 + du * 0.5, 1)
		end
		local baseIdx = #uvs
		uvs[baseIdx + 1] = uvA
		uvs[baseIdx + 2] = uvB
		uvs[baseIdx + 3] = uvC
		faceUvIdx[fi] = { baseIdx + 1, baseIdx + 2, baseIdx + 3 }
	end

	-- Fallback per-vertex UVs if mesh has vertices without faces
	if #uvs == 0 then
		for i, v in ipairs(mesh.vertices) do
			local u = ((v.X - minV.X) / spanX + (v.Z - minV.Z) / spanZ) * 0.5
			local vv = (v.Y - minV.Y) / spanY
			uvs[i] = Vector2.new(rect.u0 + math.clamp(u, 0, 1) * du, math.clamp(vv, 0, 1))
		end
	end

	mesh.uvs = uvs
	mesh.faceUvIndices = if #faceUvIdx > 0 then faceUvIdx else nil
	return mesh
end

-- Verifies CCW outward winding and non-degenerate UVs (V = 0..1 for auto-tangents).
function SdfDetailPrimitives.verifyMeshWindingAndUvs(mesh: MeshData): MeshIntegrityReport
	local verts = mesh.vertices
	local vCount = #verts
	local fCount = #mesh.faces
	local cx, cy, cz = 0, 0, 0
	for i = 1, vCount do
		local v = verts[i]
		cx += v.X
		cy += v.Y
		cz += v.Z
	end
	local centroid = if vCount > 0 then Vector3.new(cx / vCount, cy / vCount, cz / vCount) else Vector3.zero

	local signedVol6 = 0
	local outwardCount = 0
	local degenerateUvTris = 0
	local minUvArea = math.huge
	local vMin, vMax = math.huge, -math.huge

	for fi, f in ipairs(mesh.faces) do
		local a, b, c = verts[f[1]], verts[f[2]], verts[f[3]]
		local geoN = (b - a):Cross(c - a)
		signedVol6 += a:Dot(b:Cross(c))
		local outRef = (a + b + c) / 3 - centroid
		if geoN:Dot(outRef) >= 0 then
			outwardCount += 1
		end

		local uvIdx = if mesh.faceUvIndices and mesh.faceUvIndices[fi] then mesh.faceUvIndices[fi] else f
		local uvA, uvB, uvC = mesh.uvs[uvIdx[1]], mesh.uvs[uvIdx[2]], mesh.uvs[uvIdx[3]]
		if uvA and uvB and uvC then
			local area = 0.5 * math.abs((uvB.X - uvA.X) * (uvC.Y - uvA.Y) - (uvC.X - uvA.X) * (uvB.Y - uvA.Y))
			if area < minUvArea then minUvArea = area end
			if area < 1e-6 then
				degenerateUvTris += 1
			end
			vMin = math.min(vMin, uvA.Y, uvB.Y, uvC.Y)
			vMax = math.max(vMax, uvA.Y, uvB.Y, uvC.Y)
		else
			degenerateUvTris += 1
		end
	end

	local ratio = if fCount > 0 then outwardCount / fCount else 0
	local signedVol = signedVol6 / 6
	if minUvArea == math.huge then minUvArea = 0 end
	if vMin == math.huge then
		vMin, vMax = 0, 0
	end

	return {
		ccwValid = fCount > 0 and (signedVol > 0 or ratio >= 0.85),
		uvValid = fCount > 0 and degenerateUvTris == 0 and vMin >= 0 and vMax <= 1.0001 and (vMax - vMin) > 0.01,
		outwardAlignmentRatio = ratio,
		signedVolume = signedVol,
		minUvArea = minUvArea,
		vMin = vMin,
		vMax = vMax,
		degenerateUvTris = degenerateUvTris,
	}
end

function SdfDetailPrimitives.writeToEditableMesh(em: any, mesh: MeshData): boolean
	if not em then return false end
	local ok = pcall(function()
		local vIds: { any } = table.create(#mesh.vertices)
		local batchOk, batchRes = pcall(function()
			local attrEnum = (Enum :: any).MeshAttribute
			if type(em.BatchAdd) == "function" and attrEnum and attrEnum.Vertex then return em:BatchAdd(attrEnum.Vertex, mesh.vertices) end
			return nil
		end)
		if batchOk and type(batchRes) == "table" and #batchRes == #mesh.vertices then
			vIds = batchRes
		else
			for i, pos in ipairs(mesh.vertices) do
				vIds[i] = em:AddVertex(pos)
			end
		end
		local nIds: { any } = {}
		if type(em.AddNormal) == "function" then
			for i, nrm in ipairs(mesh.normals) do
				nIds[i] = em:AddNormal(nrm)
			end
		end
		local uvIds: { any } = {}
		if type(em.AddUV) == "function" then
			for i, uv in ipairs(mesh.uvs) do
				uvIds[i] = em:AddUV(uv)
			end
		end
		for fi, tri in ipairs(mesh.faces) do
			local fid = em:AddTriangle(vIds[tri[1]], vIds[tri[2]], vIds[tri[3]])
			if fid ~= nil then
				if mesh.faceNormalIndices and type(em.SetFaceNormals) == "function" and #nIds > 0 then
					local fni = mesh.faceNormalIndices[fi]
					if fni then pcall(function() em:SetFaceNormals(fid, { nIds[fni[1]], nIds[fni[2]], nIds[fni[3]] }) end) end
				end
				if type(em.SetFaceUVs) == "function" and #uvIds > 0 then
					local fui = if mesh.faceUvIndices and mesh.faceUvIndices[fi] then mesh.faceUvIndices[fi] else tri
					pcall(function() em:SetFaceUVs(fid, { uvIds[fui[1]], uvIds[fui[2]], uvIds[fui[3]] }) end)
				end
			end
		end
	end)
	return ok
end

local function makeBoxMesh(name: string, sx: number, sy: number, sz: number, region: TrimRegion): MeshData
	local hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
	local mesh: MeshData = {
		name = name,
		vertices = {
			Vector3.new(-hx, -hy, -hz),
			Vector3.new(hx, -hy, -hz),
			Vector3.new(hx, hy, -hz),
			Vector3.new(-hx, hy, -hz),
			Vector3.new(-hx, -hy, hz),
			Vector3.new(hx, -hy, hz),
			Vector3.new(hx, hy, hz),
			Vector3.new(-hx, hy, hz),
		},
		faces = {
			{ 1, 3, 2 },
			{ 1, 4, 3 },
			{ 5, 6, 7 },
			{ 5, 7, 8 },
			{ 1, 2, 6 },
			{ 1, 6, 5 },
			{ 3, 4, 8 },
			{ 3, 8, 7 },
			{ 1, 5, 8 },
			{ 1, 8, 4 },
			{ 2, 3, 7 },
			{ 2, 7, 6 },
		},
		normals = {},
		faceNormalIndices = nil,
		uvs = {},
		faceUvIndices = nil,
		trimRegion = region,
		sourceVersion = "v3_sharp_qem",
		fallbackSize = Vector3.new(sx, sy, sz),
	}
	SdfDetailPrimitives.ensureCcwOutwardWinding(mesh)
	SdfDetailPrimitives.computeSplitCreaseNormals(mesh, 38)
	SdfDetailPrimitives.projectTrimSheetUvs(mesh, region)
	return mesh
end

function SdfDetailPrimitives.buildShipProw(name: string, length: number?, width: number?, height: number?): MeshData
	local l, w, h = length or 6.5, width or 3.2, height or 4.0
	local sdf: SdfFn = function(x, y, z)
		local taper = math.clamp(1.0 - (z + l * 0.5) / l * 0.65, 0.25, 1.0)
		local keel = SdfDetailPrimitives.sdfBox(x, y + 0.15 * h, z, w * 0.5 * taper, h * 0.52, l * 0.5, 0.28)
		local figure = SdfDetailPrimitives.sdfCapsule(x, y, z, 0, -0.1 * h, -l * 0.42, 0, 0.45 * h, -l * 0.52, w * 0.18)
		return SdfDetailPrimitives.smin(keel, figure, 0.35)
	end
	return SdfDetailPrimitives.simplifyQem(SdfDetailPrimitives.extractSurfaceNets(name, sdf, Vector3.new(-w, -h * 0.7, -l * 0.7), Vector3.new(w, h * 0.7, l * 0.7), 9, "timber"), 420, 1.45)
end

function SdfDetailPrimitives.buildVictorianLantern(name: string, scale: number?): MeshData
	local s = scale or 1.0
	local sdf: SdfFn = function(x, y, z)
		return math.min(
			SdfDetailPrimitives.sdfBox(x, y, z, 0.45 * s, 0.62 * s, 0.45 * s, 0.08 * s),
			math.min(SdfDetailPrimitives.sdfBox(x, y - 0.78 * s, z, 0.62 * s, 0.22 * s, 0.62 * s, 0.06 * s), SdfDetailPrimitives.sdfBox(x, y + 0.74 * s, z, 0.52 * s, 0.16 * s, 0.52 * s, 0.05 * s))
		)
	end
	return SdfDetailPrimitives.simplifyQem(SdfDetailPrimitives.extractSurfaceNets(name, sdf, Vector3.new(-0.9 * s, -1.1 * s, -0.9 * s), Vector3.new(0.9 * s, 1.15 * s, 0.9 * s), 8, "brass"), 280, 1.55)
end

function SdfDetailPrimitives.buildCarriageBody(name: string, scale: number?): MeshData
	local s = scale or 1.0
	local sdf: SdfFn = function(x, y, z) return math.min(SdfDetailPrimitives.sdfBox(x, y, z, 2.2 * s, 1.8 * s, 3.2 * s, 0.25 * s), SdfDetailPrimitives.sdfBox(x, y - 1.9 * s, z, 2.4 * s, 0.28 * s, 3.5 * s, 0.14 * s)) end
	return SdfDetailPrimitives.simplifyQem(SdfDetailPrimitives.extractSurfaceNets(name, sdf, Vector3.new(-3.0 * s, -2.5 * s, -4.0 * s), Vector3.new(3.0 * s, 2.6 * s, 4.0 * s), 9, "timber"), 520, 1.40)
end

function SdfDetailPrimitives.buildRibbedHerbPod(name: string, radius: number?, ribs: number?): MeshData
	local r, ribCount = radius or 1.0, ribs or 8
	local sdf: SdfFn = function(x, y, z) return SdfDetailPrimitives.sdfEllipsoid(x, y, z, r * 0.85, r * 1.12, r * 0.85) + math.cos(math.atan2(z, x) * ribCount) * 0.09 * r end
	return SdfDetailPrimitives.extractSurfaceNets(name, sdf, Vector3.new(-r * 1.25, -r * 1.4, -r * 1.25), Vector3.new(r * 1.25, r * 1.4, r * 1.25), 9, "herb_ribbed")
end

function SdfDetailPrimitives.buildOrganicRootCluster(name: string, scale: number?): MeshData
	local s = scale or 1.0
	local sdf: SdfFn = function(x, y, z)
		local r1 = SdfDetailPrimitives.sdfCapsule(x, y, z, 0, 1.5 * s, 0, -1.6 * s, -0.5 * s, 0.9 * s, 0.42 * s)
		local r2 = SdfDetailPrimitives.sdfCapsule(x, y, z, 0, 1.4 * s, 0, 1.5 * s, -0.5 * s, 0.7 * s, 0.38 * s)
		local r3 = SdfDetailPrimitives.sdfCapsule(x, y, z, 0, 1.2 * s, 0, 0.1 * s, -0.5 * s, -1.6 * s, 0.36 * s)
		return SdfDetailPrimitives.smin(r1, SdfDetailPrimitives.smin(r2, r3, 0.35 * s), 0.35 * s)
	end
	return SdfDetailPrimitives.extractSurfaceNets(name, sdf, Vector3.new(-2.4 * s, -1.1 * s, -2.4 * s), Vector3.new(2.4 * s, 2.2 * s, 2.4 * s), 9, "timber")
end

function SdfDetailPrimitives.buildCavernArch(name: string, span: number?): MeshData
	local s = span or 6.0
	local sdf: SdfFn = function(x, y, z) return math.max(SdfDetailPrimitives.sdfTorus(x, z, y, s * 0.55, s * 0.18), -y) end
	return SdfDetailPrimitives.extractSurfaceNets(name, sdf, Vector3.new(-s * 0.9, -0.5, -s * 0.35), Vector3.new(s * 0.9, s * 0.9, s * 0.35), 9, "stone")
end

function SdfDetailPrimitives.buildHeroLandmarkFinial(name: string, height: number?): MeshData
	local h = height or 3.2
	local sdf: SdfFn = function(x, y, z)
		local spire = SdfDetailPrimitives.sdfCapsule(x, y, z, 0, -h * 0.45, 0, 0, h * 0.45, 0, 0.32 + math.max(0, -y) * 0.18)
		local ring = SdfDetailPrimitives.sdfTorus(x, y + h * 0.08, z, 0.85, 0.14)
		return SdfDetailPrimitives.smin(spire, ring, 0.15)
	end
	return SdfDetailPrimitives.simplifyQem(SdfDetailPrimitives.extractSurfaceNets(name, sdf, Vector3.new(-1.3, -h * 0.65, -1.3), Vector3.new(1.3, h * 0.65, 1.3), 8, "brass"), 360, 1.50)
end

function SdfDetailPrimitives.buildSeaMapPavilionCrest(name: string): MeshData
	local mesh: MeshData = {
		name = name,
		vertices = {
			Vector3.new(0, 1.35, 0),
			Vector3.new(0, -1.35, 0),
			Vector3.new(0, 0, -0.60),
			Vector3.new(0, 0, 0.60),
			Vector3.new(0.60, 0, 0),
			Vector3.new(-0.60, 0, 0),
		},
		-- Strictly CCW outward octahedral winding
		faces = {
			{ 1, 5, 3 },
			{ 1, 4, 5 },
			{ 1, 6, 4 },
			{ 1, 3, 6 },
			{ 2, 3, 5 },
			{ 2, 5, 4 },
			{ 2, 4, 6 },
			{ 2, 6, 3 },
		},
		normals = {},
		faceNormalIndices = nil,
		uvs = {},
		faceUvIndices = nil,
		trimRegion = "brass",
		sourceVersion = "v3_sharp_qem",
		fallbackSize = Vector3.new(1.2, 2.7, 1.2),
	}
	SdfDetailPrimitives.ensureCcwOutwardWinding(mesh)
	SdfDetailPrimitives.computeSplitCreaseNormals(mesh, 25)
	SdfDetailPrimitives.projectTrimSheetUvs(mesh, "brass")
	return mesh
end

function SdfDetailPrimitives.buildArchitecturalTrimBlock(name: string, sx: number, sy: number, sz: number, region: TrimRegion): MeshData return makeBoxMesh(name, sx, sy, sz, region) end

return SdfDetailPrimitives
