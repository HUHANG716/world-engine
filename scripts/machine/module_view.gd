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
	# Soft tint pad under emoji
	_body.color = Color(_base_color.r, _base_color.g, _base_color.b, 0.35)
	_label.text = p_def.emoji if p_def.emoji != "" else "📦"
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func refresh_damage_visual() -> void:
	if def == null:
		return
	if def.max_hp <= 0.0:
		return
	var t := clampf(hp / def.max_hp, 0.0, 1.0)
	if _body:
		_body.color = Color(_base_color.r, _base_color.g, _base_color.b, 0.2 + 0.35 * t)
	if _label:
		_label.modulate = Color(1, t, t, 0.55 + 0.45 * t)
