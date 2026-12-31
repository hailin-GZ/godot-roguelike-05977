## 纯逻辑：战斗数值。确定性纯函数，无随机。
class_name Combat
extends RefCounted

## 伤害 = max(1, 攻击 - 防御)：保底 1 点
static func calc_damage(atk: int, def: int) -> int:
	return maxi(1, atk - def)

static func apply_damage(hp: int, atk: int, def: int) -> int:
	return hp - calc_damage(atk, def)

static func is_dead(hp: int) -> bool:
	return hp <= 0

## 敌人属性随楼层成长
static func enemy_stats(kind: String, floor_num: int) -> Dictionary:
	var base := {
		"chaser":   {"hp": 8,  "atk": 3, "def": 0, "gold": 6},
		"wanderer": {"hp": 5,  "atk": 2, "def": 0, "gold": 3},
		"guard":    {"hp": 10, "atk": 4, "def": 1, "gold": 9},
	}
	var s: Dictionary = base[kind].duplicate()
	s["hp"] += 2 * (floor_num - 1)
	s["atk"] += (floor_num - 1)
	s["gold"] += 2 * (floor_num - 1)
	return s

## 玩家基础属性
static func player_stats() -> Dictionary:
	return {"hp": 20, "max_hp": 20, "atk": 5, "def": 1, "gold": 0}
