extends GutTest


func test_armor_always_buildable() -> void:
	assert_true(ModuleCatalog.is_buildable(&"armor_plate"))
	assert_true(ModuleCatalog.is_buildable(&"solar"))


func test_scatter_requires_unlock() -> void:
	# Map/key only — avoid is_buildable on locked modules that could depend on MetaProgress save state.
	assert_false(ModuleCatalog.requires_unlock(&"armor_plate"))
	assert_eq(ModuleCatalog.unlock_key_for(&"scatter_turret"), &"unlock_module_scatter")
	assert_eq(ModuleCatalog.unlock_key_for(&"nano_purifier"), &"unlock_module_nano")
	assert_eq(ModuleCatalog.unlock_key_for(&"rail_turret"), &"unlock_module_rail")
	assert_eq(ModuleCatalog.unlock_key_for(&"mega_battery"), &"unlock_module_mega_battery")
	assert_true(ModuleCatalog.requires_unlock(&"scatter_turret"))
	assert_true(ModuleCatalog.requires_unlock(&"nano_purifier"))
	assert_true(ModuleCatalog.requires_unlock(&"rail_turret"))


func test_paths_for_load_includes_armor() -> void:
	var paths: Array = ModuleCatalog.paths_for_load()
	assert_true(paths.has("res://data/modules/armor_plate.tres"))
	assert_true(paths.has("res://data/modules/core.tres"))
