## 纯逻辑实体：玩家与敌人（RefCounted，不依赖节点）。
class_name Entities
extends RefCounted

const DungeonGen = preload("res://core/dungeon.gd")
const Combat = preload("res://core/combat.gd")

static func make_player() -> Dictionary:
	var s := Combat.player_stats()
	return {
		"pos": Vector2i.ZERO,
		"hp": s["hp"], "max_hp": s["max_hp"],
		"atk": s["atk"], "def": s["def"], "gold": s["gold"],
		"kills": 0,
	}

static func make_enemy(kind: String, pos: Vector2i, floor_num: int) -> Dictionary:
	var s := Combat.enemy_stats(kind, floor_num)
	return {
		"kind": kind,
		"pos": pos,
		"hp": s["hp"], "atk": s["atk"], "def": s["def"], "gold": s["gold"],
		"post": pos,  # 守卫的驻点
	}

## 敌人是否与玩家相邻（4 向）
static func is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1

## BFS 寻路：返回从 from 朝 to 的下一步（无可行步则原地不动）
static func step_toward(grid: Array, from: Vector2i, to: Vector2i) -> Vector2i:
	if from == to:
		return from
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	# BFS 反向：从 to 出发标记到各格的步数
	var dist := {to: 0}
	var queue: Array = [to]
	while queue.size() > 0:
		var p: Vector2i = queue.pop_front()
		for d in dirs:
			var n: Vector2i = p + d
			if not dist.has(n) and DungeonGen.is_walkable(grid, n):
				dist[n] = dist[p] + 1
				queue.append(n)
	if not dist.has(from):
		return from
	var best := from
	var best_d: int = dist[from]
	for d in dirs:
		var n: Vector2i = from + d
		if dist.has(n) and dist[n] < best_d:
			best_d = dist[n]
			best = n
	return best
