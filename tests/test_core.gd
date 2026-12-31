## 无头单测：--headless --script tests/test_core.gd
## 覆盖：生成确定性（30 seed 逐格对拍）、连通可达性、战斗数值、视野遮挡、
##       寻路、墙阻挡、拾取经济、楼梯/胜利、三种敌人 AI。
extends SceneTree

const DungeonGen = preload("res://core/dungeon.gd")
const FogOfWar = preload("res://core/fog_of_war.gd")
const Combat = preload("res://core/combat.gd")
const Entities = preload("res://core/entities.gd")
const GameController = preload("res://core/game.gd")

var _pass := 0
var _fail := 0

func check(cond: bool, name: String) -> void:
	if cond:
		_pass += 1
		print("PASS  ", name)
	else:
		_fail += 1
		print("FAIL  ", name)

func _grids_equal(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for y in a.size():
		if a[y] != b[y]:
			return false
	return true

func _mkgrid(rows: Array) -> Array:
	var g: Array = []
	for line in rows:
		var row := PackedInt32Array()
		for ch in String(line):
			row.append(0 if ch == "#" else 1)
		g.append(row)
	return g

func _initialize() -> void:
	_test_determinism_and_reachability()
	_test_combat()
	_test_fov()
	_test_pathfinding()
	_test_game_rules()
	print("----")
	print("TOTAL: pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)

# ---------- 1. 生成确定性 + 连通性：30 个 seed ----------
func _test_determinism_and_reachability() -> void:
	for i in 30:
		var s := 1000 + i * 7
		var g1: Dictionary = DungeonGen.generate(s, 1, 3)
		var g2: Dictionary = DungeonGen.generate(s, 1, 3)
		check(_grids_equal(g1["grid"], g2["grid"]),
			"seed=%d 同种子两层逐格一致" % s)

		var grid: Array = g1["grid"]
		var spawn: Vector2i = g1["spawn"]
		var stairs: Vector2i = g1["stairs"]
		check(DungeonGen.is_walkable(grid, spawn) and DungeonGen.is_walkable(grid, stairs),
			"seed=%d 出生点/楼梯均在地板上" % s)
		var reach: Dictionary = DungeonGen.flood_fill(grid, spawn)
		check(reach.has(stairs),
			"seed=%d 楼梯从出生点可达" % s)
		# 所有地板格都连通（无孤岛）
		var all_ok := true
		for y in DungeonGen.H:
			for x in DungeonGen.W:
				if grid[y][x] != DungeonGen.TILE_WALL and not reach.has(Vector2i(x, y)):
					all_ok = false
		check(all_ok, "seed=%d 全部地板连通无孤岛" % s)

	# 3 层各自确定性：同 seed 第 1/2/3 层互不相同但各自可复现
	var f1: Dictionary = DungeonGen.generate(42, 1, 3)
	var f3: Dictionary = DungeonGen.generate(42, 3, 3)
	var f3b: Dictionary = DungeonGen.generate(42, 3, 3)
	check(_grids_equal(f3["grid"], f3b["grid"]), "第 3 层同 seed 可复现")
	check(not _grids_equal(f1["grid"], f3["grid"]), "第 1 层与第 3 层不同")
	check(f3["grid"][f3["stairs"].y][f3["stairs"].x] == DungeonGen.TILE_EXIT,
		"最后一层楼梯格为出口(胜利)")
	check(f1["grid"][f1["stairs"].y][f1["stairs"].x] == DungeonGen.TILE_STAIRS,
		"第 1 层楼梯格为下行楼梯")

# ---------- 2. 战斗数值 ----------
func _test_combat() -> void:
	check(Combat.calc_damage(5, 0) == 5, "calc_damage(5,0)=5")
	check(Combat.calc_damage(2, 5) == 1, "calc_damage 保底 1 点")
	check(Combat.calc_damage(3, 1) == 2, "calc_damage(3,1)=2")
	check(Combat.apply_damage(10, 3, 1) == 8, "apply_damage 扣血正确")
	check(Combat.is_dead(0) and Combat.is_dead(-3), "is_dead(0/-3)=true")
	check(not Combat.is_dead(1), "is_dead(1)=false")
	var e1: Dictionary = Combat.enemy_stats("chaser", 1)
	var e3: Dictionary = Combat.enemy_stats("chaser", 3)
	check(e1["hp"] == 8 and e1["atk"] == 3, "chaser 第 1 层基础数值")
	check(e3["hp"] == 12 and e3["atk"] == 5 and e3["gold"] == 10, "chaser 第 3 层成长数值")
	var p: Dictionary = Combat.player_stats()
	check(p["hp"] == 20 and p["atk"] == 5 and p["def"] == 1, "玩家基础属性")

# ---------- 3. 视野（半径 + 遮挡）----------
func _test_fov() -> void:
	var open := _mkgrid([
		"#######",
		"#.....#",
		"#.....#",
		"#.....#",
		"#.....#",
		"#######",
	])
	var vis := FogOfWar.compute_visible(open, Vector2i(3, 3), 2)
	check(vis.has(Vector2i(3, 3)), "视野包含自身")
	check(vis.has(Vector2i(3, 5)), "半径内直线可见")
	check(vis.has(Vector2i(2, 2)), "半径内斜向可见")
	check(not vis.has(Vector2i(1, 1)), "半径外不可见")

	# 墙体遮挡：中间隔墙(仅一个小门)挡住下/斜向视线
	var blocked := _mkgrid([
		"#####",
		"#...#",
		"##.##",
		"#...#",
		"#####",
	])
	var vis2 := FogOfWar.compute_visible(blocked, Vector2i(1, 1), 4)
	check(vis2.has(Vector2i(1, 1)), "自身可见")
	check(vis2.has(Vector2i(4, 1)), "同排直线可见")
	check(not vis2.has(Vector2i(1, 3)), "正下方隔墙不可见")
	check(not vis2.has(Vector2i(2, 3)), "斜后隔墙不可见")
	check(not vis2.has(Vector2i(4, 3)), "远端隔墙不可见")

	# 直线穿墙被挡（隔间）
	var corridor := _mkgrid([
		"#####",
		"#.#.#",
		"#.#.#",
		"#...#",
		"#####",
	])
	var vis3 := FogOfWar.compute_visible(corridor, Vector2i(3, 3), 4)
	check(not vis3.has(Vector2i(1, 1)), "隔墙斜后不可见")
	check(vis3.has(Vector2i(3, 2)), "同室一格可见")
	check(vis3.has(Vector2i(1, 3)), "同排直线可见")

# ---------- 4. 寻路 ----------
func _test_pathfinding() -> void:
	var open := _mkgrid([
		"#####",
		"#...#",
		"#...#",
		"#...#",
		"#####",
	])
	var step: Vector2i = Entities.step_toward(open, Vector2i(1, 1), Vector2i(3, 3))
	check(step != Vector2i(1, 1), "寻路有下一步")
	check(Entities.is_adjacent(step, Vector2i(1, 1)), "下一步与当前位置相邻")
	var d0: int = absi(3 - step.x) + absi(3 - step.y)
	check(d0 < absi(3 - 1) + absi(3 - 1), "BFS 下一步缩短了曼哈顿距离")

	# 目标被墙围死 → 原地不动
	var sealed := _mkgrid([
		"#####",
		"#.#.#",
		"#####",
		"#...#",
		"#####",
	])
	var stuck: Vector2i = Entities.step_toward(sealed, Vector2i(1, 3), Vector2i(1, 1))
	check(stuck == Vector2i(1, 3), "目标不可达时原地不动")

# ---------- 5. 游戏规则（回合/经济/楼梯/AI）----------
func _test_game_rules() -> void:
	var g: GameController = GameController.new(777)

	check(g.floor_num() == 1, "初始在第 1 层")
	check(g.player["hp"] == 20 and g.player["gold"] == 0, "玩家初始 HP/金币")
	check(g.visible_tiles().has(g.player["pos"]), "玩家自身可见(雾视野)")

	# 墙阻挡：找一个贴墙的地板格
	var grid: Array = g.grid()
	var wall_spot := Vector2i(-1, -1)
	var wall_dir := Vector2i.ZERO
	for y in DungeonGen.H:
		for x in DungeonGen.W:
			var p := Vector2i(x, y)
			if grid[y][x] == DungeonGen.TILE_FLOOR:
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if not DungeonGen.is_walkable(grid, p + d):
						wall_spot = p
						wall_dir = d
		if wall_spot.x >= 0:
			break
	g.player["pos"] = wall_spot
	var before: Vector2i = g.player["pos"]
	g.advance(_dir_name(wall_dir))
	check(g.player["pos"] == before, "撞墙位置不变")

	# 拾取金币
	check(g.coins.size() >= 4, "第 1 层散落金币 >= 4 堆")
	var coin_pos: Vector2i = g.coins.keys()[0]
	var coin_val: int = g.coins[coin_pos]
	var gold0: int = g.player["gold"]
	g.player["pos"] = coin_pos
	g._pickup()
	check(g.player["gold"] == gold0 + coin_val, "拾取金币金额正确")
	check(not g.coins.has(coin_pos), "拾取后金币从场景移除")

	# 拾取药水回血
	check(g.potions.size() >= 1, "第 1 层有药水")
	if g.potions.size() >= 1:
		var pot_pos: Vector2i = g.potions.keys()[0]
		g.player["hp"] = 5
		g.player["pos"] = pot_pos
		g._pickup()
		check(g.player["hp"] == 5 + 6, "药水回复 6 点 HP")

	# 攻击敌人（撞脸攻击）
	check(g.enemies.size() >= 4, "第 1 层有敌人")
	var e: Dictionary = g.enemies[0]
	var ehp0: int = e["hp"]
	g.player["pos"] = e["pos"] + Vector2i(1, 0)
	# 确保该格是地板
	if DungeonGen.is_walkable(g.grid(), g.player["pos"]):
		var epos: Vector2i = e["pos"]
		g.advance("left")  # 撞向敌人 → 攻击
		check(e["hp"] < ehp0 or not g.enemies.has(e), "撞脸攻击造成伤害或击杀")
		check(g.player["pos"] == epos + Vector2i(1, 0), "攻击回合玩家不移动")

	# 敌人相邻攻击 + 游戏结束
	g.enemies.clear()
	g.enemies.append(Entities.make_enemy("chaser", g.player["pos"] + Vector2i(0, 1), 1))
	g.player["hp"] = 1
	g._enemy_turns()
	check(g.game_over, "HP=1 被相邻敌人攻击后游戏结束")

	# Chaser 追击 AI
	g = GameController.new(888)
	g.enemies.clear()
	var room0: Rect2i = g.floors[0]["rooms"][0]
	var c := DungeonGen._room_center(room0)
	var player_p := c + Vector2i(-2, 0)
	if DungeonGen.is_walkable(g.grid(), player_p):
		g.player["pos"] = player_p
		var chaser := Entities.make_enemy("chaser", c + Vector2i(2, 0), 1)
		if DungeonGen.is_walkable(g.grid(), chaser["pos"]):
			g.enemies.append(chaser)
			var d_before: int = chaser["pos"].distance_squared_to(g.player["pos"])
			g._enemy_turns()
			var d_after: int = g.enemies[0]["pos"].distance_squared_to(g.player["pos"])
			check(d_after < d_before, "chaser 在视野内朝玩家追击(距离缩短)")

	# Wanderer 游荡 AI：走到的格子合法且相邻
	g.enemies.clear()
	var w := Entities.make_enemy("wanderer", c, 1)
	var w0: Vector2i = w["pos"]
	g.enemies.append(w)
	g._enemy_turns()
	var w1: Vector2i = g.enemies[0]["pos"]
	check(DungeonGen.is_walkable(g.grid(), w1), "wanderer 走到合法格子")
	check(Entities.is_adjacent(w0, w1) or w0 == w1, "wanderer 每回合至多移动一格")

	# Guard 守卫 AI：远离时守在驻点附近
	g.enemies.clear()
	var guard := Entities.make_enemy("guard", c, 1)
	g.enemies.append(guard)
	var room1: Rect2i = g.floors[0]["rooms"][1]
	g.player["pos"] = DungeonGen._room_center(room1)
	g._enemy_turns()
	check(g.enemies[0]["pos"].distance_squared_to(guard["post"]) == 0, "玩家远离时 guard 回驻点驻守")

	# 楼梯下行 + 胜利
	g = GameController.new(999)
	g.player["pos"] = g.floors[0]["stairs"]
	g.descend()
	check(g.floor_num() == 2, "下楼后进入第 2 层")
	check(g.floors.size() == 2, "已生成第 2 层数据")
	check(g.player["pos"] == g.floors[1]["spawn"], "新层出生在出生点")
	check(not g.floors[1]["grid"][g.player["pos"].y][g.player["pos"].x] == DungeonGen.TILE_WALL, "新层出生点合法")

	g.player["pos"] = g.floors[1]["stairs"]
	g.descend()
	check(g.floor_num() == 3, "再次下楼进入第 3 层")
	g.player["pos"] = g.floors[2]["stairs"]  # 第 3 层该格为出口
	check(g.grid()[g.player["pos"].y][g.player["pos"].x] == DungeonGen.TILE_EXIT, "第 3 层楼梯格是出口")
	g.descend()
	check(g.victory, "踏上出口即胜利")

	# 平地不可下行（无楼梯格不动）
	g.descend()
	check(g.floor_num() == 3, "出口已触发，状态稳定")

func _dir_name(d: Vector2i) -> String:
	if d == Vector2i(0, -1):
		return "up"
	if d == Vector2i(0, 1):
		return "down"
	if d == Vector2i(-1, 0):
		return "left"
	return "right"
