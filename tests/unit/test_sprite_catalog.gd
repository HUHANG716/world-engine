extends GutTest

const SpriteCatalog = preload("res://scripts/util/sprite_catalog.gd")


func test_module_textures_exist_for_all_defs() -> void:
	var ids: Array[StringName] = [
		&"core", &"leg", &"solar", &"generator", &"battery",
		&"gun_turret", &"purifier", &"scrap_arm",
	]
	for id in ids:
		var tex := SpriteCatalog.module_texture(id)
		assert_not_null(tex, "missing module sprite for %s" % String(id))
		assert_true(tex.get_width() > 0)


func test_enemy_and_bullet_textures_exist() -> void:
	assert_not_null(SpriteCatalog.enemy_texture(&"cutter"))
	assert_not_null(SpriteCatalog.enemy_texture(&"sweeper"))
	assert_not_null(SpriteCatalog.bullet_texture())


func test_module_view_uses_sprite_when_available() -> void:
	var view: ModuleView = preload("res://scenes/run/module_view.tscn").instantiate()
	add_child_autofree(view)
	var def: ModuleDef = load("res://data/modules/solar.tres")
	view.setup(Vector2i(0, 0), def)
	await get_tree().process_frame
	var sprite: Sprite2D = view.get_node("Sprite")
	assert_true(sprite.visible)
	assert_not_null(sprite.texture)
	assert_false(view.get_node("Label").visible)
