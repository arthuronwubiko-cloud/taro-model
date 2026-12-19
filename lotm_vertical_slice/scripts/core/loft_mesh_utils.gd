class_name LoftMeshUtils
extends RefCounted

## Shared procedural lofting and skeletal skin-weight packing utilities.
## Deduplicates _ring, _pack_weights, and _smoothstep across HumanoidRig and CreatureRig.

static func ring(
	center: Vector3,
	rx: float,
	rz_f: float,
	rz_b: float,
	weights: Array,
	sculpt_fn: Callable = Callable()
) -> Dictionary:
	var out := {
		"center": center,
		"rx": rx,
		"rz_f": rz_f,
		"rz_b": rz_b,
		"weights": weights
	}
	if sculpt_fn.is_valid():
		out["sculpt"] = sculpt_fn
	return out

static func pack_weights(pairs: Array) -> Dictionary:
	var sorted: Array = pairs.duplicate()
	sorted.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	var b_arr: Array = [0, 0, 0, 0]
	var w_arr: Array = [0.0, 0.0, 0.0, 0.0]
	var total: float = 0.0
	for k in range(mini(4, sorted.size())):
		var pair_arr: Array = sorted[k] as Array
		var bi: int = maxi(0, int(pair_arr[0]))
		var wi: float = maxf(0.0, float(pair_arr[1]))
		b_arr[k] = bi
		w_arr[k] = wi
		total += wi
	if total <= 0.00001:
		w_arr[0] = 1.0
	else:
		for k in range(4):
			w_arr[k] = float(w_arr[k]) / total
	return {"b": b_arr, "w": w_arr}

static func smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
