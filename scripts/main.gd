## 可玩入口视图层：只渲染 GameController 的状态并转发输入，不含游戏规则。
extends Node2D

const GameController = preload("res://core/game.gd")
const DungeonGen = preload("res://core/dungeon.gd")

const TILE := 24
const COLORS := {
	DungeonGen.TILE_WALL: Color(0.16, 0.18, 0.22),
	DungeonGen.TILE_FLOOR: Color(0.42, 0.40, 0.36),
	DungeonGen.TILE_STAIRS: Color(0.85, 0.85, 0.85),
	DungeonGen.TILE_EXIT: Color(1.0, 0.85, 0.3),
}
const FOG := Color(0.05, 0.06, 0.08)

var game: GameController
var hud: Label
var msg_label: Label

func _ready() -> void:
	game = GameController.new(int(Time.get_unix_time_from_system()) % 1000000)
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud = Label.new()
	hud.position = Vector2(10, DungeonGen.H * TILE + 8)
	hud.add_theme_font_size_override("font_size", 18)
	canvas.add_child(hud)
	msg_label = Label.new()
	msg_label.position = Vector2(10, DungeonGen.H * TILE + 34)
	msg_label.add_theme_font_size_override("font_size", 14)
	msg_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.7))
	canvas.add_child(msg_label)
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var dir := ""
		match event.keycode:
			KEY_UP, KEY_W: dir = "up"
			KEY_DOWN, KEY_S: dir = "down"
			KEY_LEFT, KEY_A: dir = "left"
			KEY_RIGHT, KEY_D: dir = "right"
			KEY_ENTER, KEY_KP_ENTER, KEY_E:
				if not game.game_over and not game.victory:
					game.descend()
					_refresh()
				return
			KEY_R:
				get_tree().reload_current_scene()
				return
			KEY_ESCAPE:
				get_tree().quit()
				return
		if dir != "" and not game.game_over and not game.victory:
			game.advance(dir)
			_refresh()

func _refresh() -> void:
	_update_hud()
	queue_redraw()

func _update_hud() -> void:
	var p: Dictionary = game.player
	hud.text = "第 %d/3 层   HP %d/%d   攻 %d   防 %d   金币 %d   击杀 %d%s" % [
		game.floor_num(), p["hp"], p["max_hp"], p["atk"], p["def"],
		p["gold"], p["kills"],
		"   [E] 下楼" if game.on_stairs() else "",
	]
	if game.victory:
		msg_label.text = "你逃出了雾泽地窟！按 R 重来。"
	elif game.game_over:
		msg_label.text = "你倒在了雾泽之中……按 R 重来。"
	elif game.msgs.size() > 0:
		msg_label.text = game.msgs[game.msgs.size() - 1]

func _draw() -> void:
	var grid: Array = game.grid()
	var vis: Dictionary = game.visible_tiles()
	# 地形（雾外为黑）
	for y in grid.size():
		for x in grid[y].size():
			var p := Vector2i(x, y)
			if vis.has(p):
				draw_rect(Rect2(Vector2(x, y) * TILE, Vector2(TILE, TILE)), COLORS[grid[y][x]])
				if grid[y][x] == DungeonGen.TILE_STAIRS:
					draw_rect(Rect2(Vector2(x, y) * TILE + Vector2(6, 6), Vector2(TILE - 12, TILE - 12)), Color(0.3, 0.5, 0.8))
				if grid[y][x] == DungeonGen.TILE_EXIT:
					draw_rect(Rect2(Vector2(x, y) * TILE + Vector2(6, 6), Vector2(TILE - 12, TILE - 12)), Color(0.2, 0.1, 0.0))
			else:
				draw_rect(Rect2(Vector2(x, y) * TILE, Vector2(TILE, TILE)), FOG)
	# 金币 / 药水（仅可见时）
	for c in game.coins:
		if vis.has(c):
			draw_circle(Vector2(c) * TILE + Vector2(TILE, TILE) / 2, 5, Color(1.0, 0.85, 0.1))
	for pot in game.potions:
		if vis.has(pot):
			draw_circle(Vector2(pot) * TILE + Vector2(TILE, TILE) / 2, 5, Color(0.2, 0.9, 0.4))
	# 敌人
	for e in game.enemies:
		var ep: Vector2i = e["pos"]
		if not vis.has(ep):
			continue
		var col := Color(0.9, 0.2, 0.2)  # chaser 红
		match e["kind"]:
			"wanderer": col = Color(0.95, 0.55, 0.15)  # 橙
			"guard": col = Color(0.6, 0.3, 0.85)        # 紫
		draw_rect(Rect2(Vector2(ep) * TILE + Vector2(3, 3), Vector2(TILE - 6, TILE - 6)), col)
	# 玩家
	var pp: Vector2i = game.player["pos"]
	draw_rect(Rect2(Vector2(pp) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4)), Color(0.25, 0.55, 1.0))
