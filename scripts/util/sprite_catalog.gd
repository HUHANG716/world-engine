extends Object
## Resolves game sprite paths by module id / entity role.
## Preload as: const SpriteCatalog = preload("res://scripts/util/sprite_catalog.gd")


static func module_texture(id: StringName) -> Texture2D:
	if id == &"":
		return null
	var path := "res://assets/sprites/modules/%s.png" % String(id)
	return _load_texture(path)


static func enemy_texture(kind: StringName) -> Texture2D:
	var path := "res://assets/sprites/enemies/%s.png" % String(kind)
	return _load_texture(path)


static func bullet_texture() -> Texture2D:
	return _load_texture("res://assets/sprites/fx/bullet.png")


static func fit_sprite_to_cell(sprite: Sprite2D, cell_size: float = Balance.CELL_SIZE) -> void:
	if sprite == null or sprite.texture == null:
		return
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tw := float(sprite.texture.get_width())
	var th := float(sprite.texture.get_height())
	if tw <= 0.0 or th <= 0.0:
		return
	var s := cell_size / maxf(tw, th)
	sprite.scale = Vector2(s, s)


static func _load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	# Prefer imported resource when available
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	# Fallback: raw PNG (works even before .import sidecars exist)
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)
