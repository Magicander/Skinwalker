extends RefCounted
## Poisson disk sampling (Bridson). No two points are closer than `radius`, so plants
## look naturally spread: no rows, no clumps, no overlaps.
## The tile wraps around at its edges, so it can be repeated without visible seams.

const TRIES := 14


static func tile(size: float, radius: float, seed_value: int) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := int(ceil(size / (radius / sqrt(2.0))))
	var cell := size / float(n)
	var reach := int(ceil(radius / cell))
	var grid := PackedInt32Array()
	grid.resize(n * n)
	grid.fill(-1)
	var points := PackedVector2Array()
	var active := PackedInt32Array()
	var first := Vector2(rng.randf() * size, rng.randf() * size)
	points.append(first)
	active.append(0)
	grid[mini(int(first.y / cell), n - 1) * n + mini(int(first.x / cell), n - 1)] = 0
	var r2 := radius * radius
	var half := size * 0.5
	while not active.is_empty():
		var slot := rng.randi() % active.size()
		var origin := points[active[slot]]
		var placed := false
		for t in TRIES:
			var ang := rng.randf() * TAU
			var dist := radius * sqrt(rng.randf_range(1.0, 4.0))
			var p := Vector2(fposmod(origin.x + cos(ang) * dist, size), fposmod(origin.y + sin(ang) * dist, size))
			var gx := mini(int(p.x / cell), n - 1)
			var gy := mini(int(p.y / cell), n - 1)
			var free := true
			for oy in range(-reach, reach + 1):
				var row := posmod(gy + oy, n) * n
				for ox in range(-reach, reach + 1):
					var other := grid[row + posmod(gx + ox, n)]
					if other < 0:
						continue
					var dx := absf(points[other].x - p.x)
					var dy := absf(points[other].y - p.y)
					if dx > half:
						dx = size - dx
					if dy > half:
						dy = size - dy
					if dx * dx + dy * dy < r2:
						free = false
						break
				if not free:
					break
			if free:
				grid[gy * n + gx] = points.size()
				active.append(points.size())
				points.append(p)
				placed = true
				break
		if not placed:
			active[slot] = active[active.size() - 1]
			active.resize(active.size() - 1)
	return points
