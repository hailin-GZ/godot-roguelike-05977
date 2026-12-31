## 纯逻辑：程序化地牢生成（房间+走廊），种子确定性。
## 不依赖任何节点，可 --headless --script 直接单测。
class_name DungeonGen
extends RefCounted

const W := 40
const H := 24
const ROOM_ATTEMPTS := 14

# 图块编码
const TILE_WALL := 0
const TILE_FLOOR := 1
const TILE_STAIRS := 2   # 下行楼梯
const TILE_EXIT := 3     # 最后一层的出口（胜利）

static func make_rng(seed_val: int, floor_num: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d|%d" % [seed_val, floor_num])
	return rng

## 生成一层地牢。返回 Dictionary：
##  grid: Array[PackedInt32Array]  rooms: Array[Rect2i]
##  spawn: Vector2i  stairs: Vector2i（最后一层为 exit）
static func generate(seed_val: int, floor_num: int, max_floor: int = 3) -> Dictionary:
	var rng := make_rng(seed_val, floor_num)
	var grid: Array = []
	for y in H:
		var row := PackedInt32Array()
		row.resize(W)
		row.fill(TILE_WALL)
		grid.append(row)

	# 放置房间（带 1 格间隔防重叠）
	var rooms: Array = []
	for i in ROOM_ATTEMPTS:
		var rw := rng.randi_range(4, 8)
		var rh := rng.randi_range(3, 6)
		var rx := rng.randi_range(1, W - rw - 2)
		var ry := rng.randi_range(1, H - rh - 2)
		var rect := Rect2i(rx, ry, rw, rh)
		var ok := true
		for r in rooms:
			if rect.grow(1).intersects(r):
				ok = false
				break
		if ok:
			rooms.append(rect)
			carve_room(grid, rect)

	# 不足两个房间则强制在中心挖一个兜底（确定性）
	while rooms.size() < 2:
		var rect := Rect2i(4, 4, 8, 6)
		rooms.append(rect)
		carve_room(grid, rect)

	# 依次用 L 形走廊连接（保证全连通）
	for i in range(1, rooms.size()):
		var a := _room_center(rooms[i - 1])
		var b := _room_center(rooms[i])
		carve_corridor(grid, a, b, rng)

	# 随机额外连一条走廊，增加环路
	if rooms.size() >= 3:
		var a := _room_center(rooms[0])
		var b := _room_center(rooms[rooms.size() - 1])
		carve_corridor(grid, a, b, rng)

	var spawn := _room_center(rooms[0])
	var last_room: Rect2i = rooms[rooms.size() - 1]
	var stairs := _room_center(last_room)
	# 避免与出生点重合
	if stairs == spawn:
		stairs = Vector2i(last_room.position.x, last_room.position.y + last_room.size.y / 2)
	# 确保楼梯在地板上
	grid[stairs.y][stairs.x] = TILE_FLOOR

	if floor_num >= max_floor:
		grid[stairs.y][stairs.x] = TILE_EXIT
	else:
		grid[stairs.y][stairs.x] = TILE_STAIRS

	return {
		"grid": grid,
		"rooms": rooms,
		"spawn": spawn,
		"stairs": stairs,
	}

static func carve_room(grid: Array, rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.position.y + rect.size.y):
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			grid[y][x] = TILE_FLOOR

static func carve_corridor(grid: Array, a: Vector2i, b: Vector2i, rng: RandomNumberGenerator) -> void:
	# L 形：先横后竖或先竖后横（由 rng 决定，确定性）
	if rng.randi() % 2 == 0:
		_h_line(grid, a.x, b.x, a.y)
		_v_line(grid, a.y, b.y, b.x)
	else:
		_v_line(grid, a.y, b.y, a.x)
		_h_line(grid, a.x, b.x, b.y)

static func _h_line(grid: Array, x1: int, x2: int, y: int) -> void:
	for x in range(mini(x1, x2), maxi(x1, x2) + 1):
		if grid[y][x] == TILE_WALL:
			grid[y][x] = TILE_FLOOR

static func _v_line(grid: Array, y1: int, y2: int, x: int) -> void:
	for y in range(mini(y1, y2), maxi(y1, y2) + 1):
		if grid[y][x] == TILE_WALL:
			grid[y][x] = TILE_FLOOR

static func _room_center(rect: Rect2i) -> Vector2i:
	return rect.position + rect.size / 2

## 洪泛填充：从 start 出发可达的地板格集合（用于连通性验证）
static func flood_fill(grid: Array, start: Vector2i) -> Dictionary:
	var visited := {}
	if not is_walkable(grid, start):
		return visited
	var queue: Array = [start]
	visited[start] = true
	while queue.size() > 0:
		var p: Vector2i = queue.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = p + d
			if not visited.has(n) and is_walkable(grid, n):
				visited[n] = true
				queue.append(n)
	return visited

static func is_walkable(grid: Array, p: Vector2i) -> bool:
	if p.x < 0 or p.y < 0 or p.y >= grid.size() or p.x >= grid[0].size():
		return false
	return grid[p.y][p.x] != TILE_WALL
