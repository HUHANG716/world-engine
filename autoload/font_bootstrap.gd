extends Node
## Ensures CJK-capable system font is applied to the whole tree.


func _enter_tree() -> void:
	var theme := Theme.new()
	var existing := ThemeDB.get_project_theme()
	if existing:
		theme = existing.duplicate()
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray([
		"PingFang SC",
		"Hiragino Sans GB",
		"Heiti SC",
		"STHeiti",
		"Songti SC",
		"Arial Unicode MS",
		"Apple Color Emoji",
	])
	sys.allow_system_fallback = true
	theme.default_font = sys
	if theme.default_font_size <= 0:
		theme.default_font_size = 15
	# Apply to root so every Control (including runtime-created) inherits CJK
	call_deferred("_apply", theme)


func _apply(theme: Theme) -> void:
	var root := get_tree().root if get_tree() else null
	if root:
		root.theme = theme
