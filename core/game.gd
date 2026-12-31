## 游戏主控：回合制、楼层、经济、敌人 AI。纯逻辑（RefCounted）。
## 视图层（scenes/main.tscn）只调用本类，不包含规则。
class_name GameController
extends RefCounted

const MAX_FLOOR := 3
const VIEW_RADIUS := 6
const DIRS := {
	"up": Vector2i(0, -1), "down": Vector2i(0, 1),
	"left": Vector2i(-1, 0), "right": Vector2i(1, 0),
}

var seed_val: int
var floor_index: int          # 0-based
var floors: Array = []        # 每层 DungeonGen.generate() 的结果
var player: Dictionary
var enemies: Array = []       # 当前层的敌人
var coins: Dictionary = {}    # pos -> 金额
var potions: Dictionary = {}  # pos -> 回复量
var rng: RandomNumberGenerator
var msgs: Array = []
var game_over := false
var victory := false

const DungeonGen = preload("res://core/dungeon.gd")
const FogOfWar = preload("res://core/fog_of_war.gd")
const Entities = preload("res://core/entities.gd")
const Combat = preload("res://core/combat.gd")

func _init(new_seed: int = 1) -> void:
	seed_val = new_seed
	player = Entities.make_player()
	rng = RandomNumberGenerator.new()
	rng.seed = hash("%d|turns" % seed_val)
	_enter_floor(0)

func _enter_floor(idx: int) -> void:
	floor_index = idx
	var data: Dictionary = DungeonGen.generate(seed_val, idx + 1, MAX_FLOOR)
	while floors.size() <= idx:
		floors.append(null)
	floors[idx] = data
	player["pos"] = data["spawn"]
	enemies.clear()
	coins.clear()
	potions.clear()
	_spawn_floor_content(data)

func _spawn_floor_content(data: Dictionary) -> void:
	var grid: Array = data["grid"]
	var spawn: Vector2i = data["spawn"]
	var free_tiles: Array = []
	for y in DungeonGen.H:
		for x in DungeonGen.W:
			var p := Vector2i(x, y)
			if DungeonGen.is_walkable(grid, p) and p.distance_squared_to(spawn) >= 25:
				free_tiles.append(p)
	_shuffle(free_tiles)
	var ni := 0
	# 敌人：每层 4~6 个，三种混合
	var count := rng.randi_range(4, 6)
	var kinds := ["chaser", "wanderer", "guard"]
	for i in count:
		if ni >= free_tiles.size():
			break
		var kind: String = kinds[rng.randi() % kinds.size()]
		enemies.append(Entities.make_enemy(kind, free_tiles[ni], floor_index + 1))
		ni += 1
	# 金币堆
	for i in rng.randi_range(4, 8):
		if ni >= free_tiles.size():
			break
		coins[free_tiles[ni]] = rng.randi_range(2, 9)
		ni += 1
	# 治疗药水
	for i in rng.randi_range(1, 2):
		if ni >= free_tiles.size():
			break
		potions[free_tiles[ni]] = 6
		ni += 1

func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t

func grid() -> Array:
	return floors[floor_index]["grid"]

func floor_num() -> int:
	return floor_index + 1

func log_msg(m: String) -> void:
	msgs.append(m)
	if msgs.size() > 40:
		msgs.pop_front()

## 玩家一个完整回合：移动/攻击/拾取，然后敌人行动
func advance(dir_name: String) -> void:
	if game_over or victory:
		return
	if not DIRS.has(dir_name):
		return
	var d: Vector2i = DIRS[dir_name]
	var target: Vector2i = player["pos"] + d
	var grid := grid()
	# 撞敌人 = 攻击
	var ei := _enemy_at(target)
	if ei >= 0:
		_player_attack(ei)
	else:
		if DungeonGen.is_walkable(grid, target):
			player["pos"] = target
			_pickup()
		else:
			log_msg("前方是墙壁。")
	_enemy_turns()

func _enemy_at(p: Vector2i) -> int:
	for i in enemies.size():
		if enemies[i]["pos"] == p:
			return i
	return -1

func _player_attack(ei: int) -> void:
	var e: Dictionary = enemies[ei]
	var dmg := Combat.calc_damage(player["atk"], e["def"])
	e["hp"] = Combat.apply_damage(e["hp"], player["atk"], e["def"])
	log_msg("你攻击了%s，造成 %d 点伤害。" % [e["kind"], dmg])
	if Combat.is_dead(e["hp"]):
		player["gold"] += e["gold"]
		player["kills"] += 1
		player["hp"] = mini(player["max_hp"], player["hp"] + 2)  # 击杀回复 2
		log_msg("%s 被击杀！+%d 金币。" % [e["kind"], e["gold"]])
		enemies.remove_at(ei)
	else:
		# 敌人反击
		var back := Combat.calc_damage(e["atk"], player["def"])
		player["hp"] = Combat.apply_damage(player["hp"], e["atk"], player["def"])
		log_msg("%s 反击，你受到 %d 点伤害。" % [e["kind"], back])
		if Combat.is_dead(player["hp"]):
			game_over = true
			log_msg("你倒在了雾泽之中……游戏结束。")

func _pickup() -> void:
	var p: Vector2i = player["pos"]
	if coins.has(p):
		player["gold"] += coins[p]
		log_msg("拾取 %d 金币。" % coins[p])
		coins.erase(p)
	if potions.has(p):
		var heal: int = potions[p]
		player["hp"] = mini(player["max_hp"], player["hp"] + heal)
		log_msg("喝了药水，回复 %d 点生命。" % heal)
		potions.erase(p)

func _enemy_turns() -> void:
	var grid := grid()
	var ppos: Vector2i = player["pos"]
	for e in enemies:
		if Combat.is_dead(player["hp"]):
			break
		var epos: Vector2i = e["pos"]
		if Entities.is_adjacent(epos, ppos):
			var back := Combat.calc_damage(e["atk"], player["def"])
			player["hp"] = Combat.apply_damage(player["hp"], e["atk"], player["def"])
			log_msg("%s 攻击了你，你受到 %d 点伤害。" % [e["kind"], back])
			if Combat.is_dead(player["hp"]):
				game_over = true
				log_msg("你倒在了雾泽之中……游戏结束。")
			continue
		match e["kind"]:
			"chaser":
				if epos.distance_squared_to(ppos) <= 64:  # 视野内追击
					e["pos"] = Entities.step_toward(grid, epos, ppos)
			"wanderer":
				var d: Vector2i = DIRS.values()[rng.randi() % 4]
				var n: Vector2i = epos + d
				if DungeonGen.is_walkable(grid, n) and _enemy_at(n) < 0 and n != ppos:
					e["pos"] = n
			"guard":
				var near_post: bool = ppos.distance_squared_to(e["post"]) <= 16
				if near_post:
					e["pos"] = Entities.step_toward(grid, epos, ppos)
				else:
					if epos != e["post"]:
						e["pos"] = Entities.step_toward(grid, epos, e["post"])

## 站在楼梯上时下楼；最后一层出口即胜利
func descend() -> void:
	var p: Vector2i = player["pos"]
	var tile: int = grid()[p.y][p.x]
	if tile == DungeonGen.TILE_STAIRS:
		log_msg("你沿石阶下行，雾气渐浓……")
		_enter_floor(floor_index + 1)
	elif tile == DungeonGen.TILE_EXIT:
		victory = true
		log_msg("你找到了出口！逃出雾泽地窟！")
	else:
		log_msg("这里没有楼梯。")

## 是否在楼梯/出口上（视图提示用）
func on_stairs() -> bool:
	var p: Vector2i = player["pos"]
	var t: int = grid()[p.y][p.x]
	return t == DungeonGen.TILE_STAIRS or t == DungeonGen.TILE_EXIT

func visible_tiles() -> Dictionary:
	return FogOfWar.compute_visible(grid(), player["pos"], VIEW_RADIUS)
