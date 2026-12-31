## 纯逻辑：雾视野（半径 + 墙体遮挡，Bresenham 视线）。
class_name FogOfWar
extends RefCounted

const DungeonGen = preload("res://core/dungeon.gd")

static func compute_visible(grid: Array, origin: Vector2i, radius: int) -> Dictionary:
	var visible := {}
	visible[origin] = true
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius + radius:
				continue
			var target := origin + Vector2i(dx, dy)
			if not _in_bounds(grid, target):
				continue
			if _has_line_of_sight(grid, origin, target):
				visible[target] = true
	return visible

static func _in_bounds(grid: Array, p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.y < grid.size() and p.x < grid[0].size()

## Bresenham 视线：中间不能隔着墙（终点可以是墙本身——看到墙的正面）
static func _has_line_of_sight(grid: Array, from: Vector2i, to: Vector2i) -> bool:
	var x := from.x
	var y := from.y
	var dx: int = absi(to.x - x)
	var dy: int = absi(to.y - y)
	var sx: int = 1 if to.x > x else -1
	var sy: int = 1 if to.y > y else -1
	var err: int = dx - dy
	while true:
		if x == to.x and y == to.y:
			return true
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy
		if x == to.x and y == to.y:
			return true
		# 中间格是墙则被遮挡
		if _in_bounds(grid, Vector2i(x, y)) and grid[y][x] == DungeonGen.TILE_WALL:
			return false
	return true
