class_name Hex
extends RefCounted
## Axial hex-coordinate helpers (pointy-top hexes).

const SIZE := 40.0
const DIRS := [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]


static func to_pixel(h: Vector2i) -> Vector2:
	var x := SIZE * sqrt(3.0) * (h.x + h.y / 2.0)
	var y := SIZE * 1.5 * h.y
	return Vector2(x, y)


static func from_pixel(p: Vector2) -> Vector2i:
	var q := (sqrt(3.0) / 3.0 * p.x - 1.0 / 3.0 * p.y) / SIZE
	var r := (2.0 / 3.0 * p.y) / SIZE
	return axial_round(Vector2(q, r))


static func axial_round(f: Vector2) -> Vector2i:
	var x := f.x
	var z := f.y
	var y := -x - z
	var rx := roundf(x)
	var ry := roundf(y)
	var rz := roundf(z)
	var dx := absf(rx - x)
	var dy := absf(ry - y)
	var dz := absf(rz - z)
	if dx > dy and dx > dz:
		rx = -ry - rz
	elif dy > dz:
		ry = -rx - rz
	else:
		rz = -rx - ry
	return Vector2i(int(rx), int(rz))


static func neighbors(h: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in DIRS:
		out.append(h + d)
	return out


static func distance(a: Vector2i, b: Vector2i) -> int:
	return (absi(a.x - b.x) + absi(a.x + a.y - b.x - b.y) + absi(a.y - b.y)) / 2


static func in_range(center: Vector2i, radius: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dq in range(-radius, radius + 1):
		for dr in range(maxi(-radius, -dq - radius), mini(radius, -dq + radius) + 1):
			out.append(center + Vector2i(dq, dr))
	return out


static func corners(center: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var angle := deg_to_rad(60.0 * i - 30.0)
		pts.append(center + Vector2(cos(angle), sin(angle)) * (SIZE - 0.5))
	return pts


## Exact (unshrunk) corner k of a hex, shared with the neighbouring hexes. Corner k = angle 60k - 30 degrees.
static func corner_exact(center: Vector2, k: int) -> Vector2:
	var angle := deg_to_rad(60.0 * k - 30.0)
	return center + Vector2(cos(angle), sin(angle)) * SIZE


## Neighbour direction index (into DIRS) of the edge between corners k and k+1.
static func dir_of_edge(k: int) -> int:
	return (6 - k) % 6
