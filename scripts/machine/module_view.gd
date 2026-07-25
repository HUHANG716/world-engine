class_name ModuleView
extends Node2D

const SpriteCatalog = preload("res://scripts/util/sprite_catalog.gd")

var cell: Vector2i
var def: ModuleDef
var hp: float
var _base_color: Color = Color.WHITE

@onready var _body: Polygon2D = $Body
@onready var _label: Label = $Label
@onready var _sprite: Sprite2D = $Sprite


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
	if _sprite == null:
		_sprite = get_node_or_null("Sprite") as Sprite2D
	_apply_visuals()
	refresh_damage_visual()


func _apply_visuals() -> void:
	var tex := SpriteCatalog.module_texture(def.id if def else &"")
	var half := Balance.CELL_SIZE * 0.5
	if tex and _sprite:
		_sprite.texture = tex
		_sprite.position = Vector2(half, half)
		SpriteCatalog.fit_sprite_to_cell(_sprite, Balance.CELL_SIZE)
		_sprite.visible = true
		if _label:
			_label.visible = false
		if _body:
			# faint cell pad under sprite
			_body.color = Color(_base_color.r, _base_color.g, _base_color.b, 0.18)
			_body.visible = true
	else:
		if _sprite:
			_sprite.visible = false
		if _body:
			_body.visible = true
			_body.color = Color(_base_color.r, _base_color.g, _base_color.b, 0.35)
		if _label:
			_label.visible = true
			_label.text = def.emoji if def and def.emoji != "" else "📦"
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
	if _body and _body.visible:
		var a := 0.12 + 0.28 * t if (_sprite and _sprite.visible) else (0.2 + 0.35 * t)
		_body.color = Color(_base_color.r, _base_color.g, _base_color.b, a)
	if _sprite and _sprite.visible:
		_sprite.modulate = Color(1.0, 0.55 + 0.45 * t, 0.55 + 0.45 * t, 1.0)
	if _label and _label.visible:
		_label.modulate = Color(1, t, t, 0.55 + 0.45 * t)
