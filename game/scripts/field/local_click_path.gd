extends RefCounted

const GRID_STEP := 32.0
const MAX_EXPANSIONS := 2400
const NEIGHBORS := [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]


static func find_route(start: Vector2, goal: Vector2, view_diagonal: float, standable: Callable, segment_clear: Callable) -> PackedVector2Array:
	return find_route_to_any(start, PackedVector2Array([goal]), view_diagonal, standable, segment_clear)


static func find_route_to_any(start: Vector2, targets: PackedVector2Array, view_diagonal: float, standable: Callable, segment_clear: Callable) -> PackedVector2Array:
	var goals := PackedVector2Array()
	for target in targets:
		if target.is_finite() and start.distance_to(target) <= view_diagonal * 1.1 and standable.call(target):
			if segment_clear.call(start, target):
				return PackedVector2Array([target])
			goals.append(target)
	if goals.is_empty():
		return PackedVector2Array()
	var route_limit := view_diagonal * 1.85
	# Build only the cells the current request touches, using the field's live
	# collision queries instead of an independent navigation map.
	var open: Array[Vector2i] = [Vector2i.ZERO]
	var visited := {}
	var walkable := {}
	var previous := {}
	var distances := {Vector2i.ZERO: 0.0}
	var scores := {Vector2i.ZERO: _distance_to_goals(start, goals)}
	for _iteration in MAX_EXPANSIONS:
		if open.is_empty():
			break
		var best := 0
		for other in range(1, open.size()):
			if scores[open[other]] < scores[open[best]]:
				best = other
		var cell: Vector2i = open.pop_at(best)
		visited[cell] = true
		var point := start + Vector2(cell) * GRID_STEP
		var cost: float = distances[cell]
		for goal in goals:
			if point.distance_to(goal) <= GRID_STEP * 1.65 and segment_clear.call(point, goal):
				return _shorten(start, goal, cell, previous, segment_clear)
		for direction: Vector2i in NEIGHBORS:
			var next := cell + direction
			if visited.has(next):
				continue
			var candidate := start + Vector2(next) * GRID_STEP
			var next_cost := cost + point.distance_to(candidate)
			var remaining := _distance_to_goals(candidate, goals)
			if next_cost + remaining > route_limit or next_cost >= distances.get(next, INF):
				continue
			if not walkable.has(next):
				walkable[next] = standable.call(candidate)
			if not walkable[next] or not segment_clear.call(point, candidate):
				continue
			distances[next] = next_cost
			scores[next] = next_cost + remaining
			previous[next] = cell
			if not open.has(next):
				open.append(next)
	return PackedVector2Array()


static func _distance_to_goals(point: Vector2, goals: PackedVector2Array) -> float:
	var nearest := INF
	for goal in goals:
		nearest = minf(nearest, point.distance_to(goal))
	return nearest


static func _shorten(start: Vector2, goal: Vector2, cell: Vector2i, previous: Dictionary, segment_clear: Callable) -> PackedVector2Array:
	var points := PackedVector2Array([goal])
	while cell != Vector2i.ZERO:
		points.append(start + Vector2(cell) * GRID_STEP)
		cell = previous[cell]
	points.reverse()
	var path := PackedVector2Array()
	var anchor := start
	var index := 0
	while index < points.size():
		var next := points.size() - 1
		while next > index and not segment_clear.call(anchor, points[next]):
			next -= 1
		anchor = points[next]
		path.append(anchor)
		index = next + 1
	return path

