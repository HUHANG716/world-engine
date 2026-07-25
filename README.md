# World Engine（垂直切片）

Godot 4 俯视角 Roguelike 原型：驾驶模块化机械，采集、建造、修复，并抵御一波清除协议。

## 环境

- Godot 4.3+（已在 4.7 测试）

## 运行

1. 用 Godot 打开本目录  
2. 按 F5 运行主场景 `scenes/main.tscn`

## 操作

| 按键 | 作用 |
|------|------|
| WASD | 移动 |
| Shift | 冲刺（耗电） |
| B | 建造模式（暂停） |
| 左键 | 放置模块 |
| 右键 | 拆除模块 |
| Esc | 关闭建造 |

## 目标

采集 🔩 金属 → 建造 ⚡ 能源 / 🌿 净化器 / 🔫 炮塔 → 在 🌱 绿色信标修复到 100% → 扛过 ⚔️ 清除波次。

## 测试

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```
