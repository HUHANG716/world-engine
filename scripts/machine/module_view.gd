class_name ModuleView
extends Node2D

var cell: Vector2i
var def: ModuleDef
var hp: float
var _base_color: Color = Color.WHITE

@onready var _body: Polygon2D = $Body
@onready var _label: Label = $Label


func setup(p_cell: Vector2i, p_def: ModuleDef) -> void:
	cell = p_cell
	def = p_def
	hp = p_def.max_hp
	_base_color = p_def.color
	position = Vector2(cell) * Balance.CELL_SIZE
	if _body == null:
		_body = $Body
	if _label == null:
		_label = $Label
	_body.color = _base_color
	_label.text = p_def.emoji if p_def.emoji != "" else "📦"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func refresh_damage_visual() -> void:
	if def == null or _body == null:
		return
	if def.max_hp <= 0.0:
		return
	var t := clampf(hp / def.max_hp, 0.0, 1.0)
	_body.color = _base_color.darkened(1.0 - t)
