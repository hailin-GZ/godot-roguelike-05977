# 雾泽地窟 · roguelike（Godot 4.3 样件）

回合制 roguelike 地牢探索游戏：程序化地牢生成（种子确定性可复算）、雾视野（半径 + 墙体遮挡）、3 种敌人 AI（追踪 / 游荡 / 守卫）、3 层楼梯推进、HP / 攻击 / 金币经济。

## 是什么

- **引擎**：Godot 4.3-stable（`4.3.stable.official.77dcf97d8`），GDScript。
- **玩法**：方向键 / WASD 移动，撞向敌人即攻击；`E` 下楼梯；`R` 重开；`Esc` 退出。踏出口（第 3 层金色门）通关；HP 归零失败。
- **架构**：核心规则全部为不依赖节点的纯 GDScript（`RefCounted`），视图层只渲染状态、转发输入——无头模式可直接对核心逻辑做单元测试。
- **确定性**：同一种子生成的地牢逐格一致（含房间、走廊、楼梯位置）；金币 / 药水 / 敌人布点、敌人游荡行为同样由种子驱动，可复算。

## 目录结构

```
project.godot          # Godot 4.3 工程
brief.md               # 15 条编号需求
core/                  # 纯逻辑（RefCounted，零节点依赖）
  dungeon.gd           #   程序化地牢生成（房间+走廊）、洪泛连通性
  fog_of_war.gd        #   雾视野（半径 + Bresenham 墙体遮挡）
  combat.gd            #   战斗数值（伤害公式、敌我属性成长）
  entities.gd          #   玩家/敌人实体、BFS 寻路 step_toward
  game.gd              #   游戏主控（回合制、拾取经济、楼层、3 种敌人 AI）
scenes/main.tscn       # 主场景（可玩入口）
scripts/main.gd        # 视图层（渲染 + 输入转发）
tests/test_core.gd     # 无头单测（174 断言）
```

## 运行方式

### 1. Godot 编辑器（可玩）

用 Godot 4.3 打开本目录的 `project.godot`，按 `F5`（运行项目）即可游玩。

### 2. 命令行运行游戏

```bash
Godot_v4.3-stable_win64_console.exe --path . 
```

### 3. 命令行无头单元测试（CI 可用）

```bash
Godot_v4.3-stable_win64_console.exe --headless --path . --script tests/test_core.gd
# 输出逐条 PASS/FAIL，尾部 TOTAL: pass=174 fail=0，退出码 0 表示全绿
```

### 4. 工程加载自检

```bash
Godot_v4.3-stable_win64_console.exe --headless --path . --quit
# 零 error 即通过
```

## 测试覆盖（tests/test_core.gd，174 断言）

- 生成确定性：30 个种子同种子两两逐格对拍；3 层各自可复现、互不相同。
- 可达性：30 个种子出生点 / 楼梯在地板上、楼梯可达、全部地板连通无孤岛。
- 战斗：伤害公式与保底、扣血、死亡判定、敌人楼层成长数值。
- 视野：半径内可见、半径外不可见、直线 / 斜向隔墙遮挡。
- 寻路：BFS 缩短距离、不可达时原地不动。
- 规则：撞墙不动、撞脸攻击、敌人反击与游戏结束、金币 / 药水拾取、楼梯下行、出口胜利、3 种敌人 AI 行为。

## 来源与授权

- **来源**：本工程全部代码为原创编写（针对《雾泽地窟 · roguelike》需求 brief 逐条实现），未使用任何第三方框架 / 插件（测试框架亦为 `--script` 自写断言，未引入 GUT 等）。
- **授权**：MIT License，可自由使用、修改与分发。
