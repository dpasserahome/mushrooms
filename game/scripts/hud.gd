extends CanvasLayer
## Small overlay in the lower-left corner with three toggle buttons:
## - show or hide the textures on the cell walls
## - show or hide the rendered polygon count and frames per second (FPS)
## - show or hide the camera's grid position (X, Y)

signal wall_textures_toggled(shown: bool)

const MARGIN := 12
const FONT_SIZE := 12

var _wall_button: Button
var _stats_button: Button
var _position_button: Button
var _readout_row: HBoxContainer
var _stats_panel: PanelContainer
var _stats_label: Label
var _position_panel: PanelContainer
var _position_label: Label
var _grid_position := Vector2i.ZERO
var _icon_off: ImageTexture
var _icon_on: ImageTexture


func _ready() -> void:
	_icon_off = _make_dot_icon(false)
	_icon_on = _make_dot_icon(true)
	_build_ui()
	set_grid_position(_grid_position)
	set_wall_textures_visible(GameSettings.WALL_TEXTURES_DEFAULT)
	set_stats_visible(GameSettings.SHOW_STATS_DEFAULT)
	set_grid_position_visible(GameSettings.SHOW_GRID_POSITION_DEFAULT)


func _process(_delta: float) -> void:
	if not _stats_panel.visible:
		return
	var fps := int(round(Engine.get_frames_per_second()))
	var fps_text := str(fps) if fps > 0 else "--"
	var polygons := get_rendered_polygons()
	_stats_label.text = "FPS: %s   Polygons: %s" % [fps_text, _format_number(polygons)]


## Returns how many 3D polygons (triangles) were drawn in the latest frame
## (camera view plus any shadow passes).
func get_rendered_polygons() -> int:
	var vp := get_viewport()
	return (
		vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		+ vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	)


func set_wall_textures_visible(shown: bool) -> void:
	_wall_button.set_pressed_no_signal(shown)
	_wall_button.icon = _icon_on if shown else _icon_off
	wall_textures_toggled.emit(shown)


func set_stats_visible(shown: bool) -> void:
	_stats_button.set_pressed_no_signal(shown)
	_stats_button.icon = _icon_on if shown else _icon_off
	_stats_panel.visible = shown
	_update_readout_row_visibility()


func set_grid_position(cell: Vector2i) -> void:
	_grid_position = cell
	if _position_label != null:
		_position_label.text = "Grid (X,Y): %d, %d" % [_grid_position.x, _grid_position.y]


func set_grid_position_visible(shown: bool) -> void:
	_position_button.set_pressed_no_signal(shown)
	_position_button.icon = _icon_on if shown else _icon_off
	_position_panel.visible = shown
	_update_readout_row_visibility()


func _build_ui() -> void:
	var box := VBoxContainer.new()
	box.name = "BottomLeftControls"
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = MARGIN
	box.offset_bottom = -MARGIN
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	add_child(box)

	_readout_row = HBoxContainer.new()
	_readout_row.name = "ReadoutRow"
	_readout_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_readout_row.add_theme_constant_override("separation", 6)
	box.add_child(_readout_row)

	var stats_parts := _make_readout_panel("StatsPanel", "StatsLabel")
	_stats_panel = stats_parts[0]
	_stats_label = stats_parts[1]
	_readout_row.add_child(_stats_panel)

	var position_parts := _make_readout_panel("GridPositionPanel", "GridPositionLabel")
	_position_panel = position_parts[0]
	_position_label = position_parts[1]
	_readout_row.add_child(_position_panel)

	var row := HBoxContainer.new()
	row.name = "ToggleRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)

	_wall_button = _make_toggle_button("Wall texture")
	_wall_button.name = "WallTextureToggle"
	_wall_button.toggled.connect(_on_wall_toggled)
	row.add_child(_wall_button)

	_stats_button = _make_toggle_button("FPS / Polygons")
	_stats_button.name = "StatsToggle"
	_stats_button.toggled.connect(_on_stats_toggled)
	row.add_child(_stats_button)

	_position_button = _make_toggle_button("Grid position")
	_position_button.name = "GridPositionToggle"
	_position_button.toggled.connect(_on_position_toggled)
	row.add_child(_position_button)


func _make_readout_panel(panel_name: String, label_name: String) -> Array:
	var panel := PanelContainer.new()
	panel.name = panel_name
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(
		"panel",
		_make_box_style(Color(0.05, 0.05, 0.07, 0.55), Color(1.0, 1.0, 1.0, 0.14), 8, 4)
	)

	var label := Label.new()
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", Color(0.88, 0.88, 0.90, 0.9))
	panel.add_child(label)
	return [panel, label]


func _make_toggle_button(label: String) -> Button:
	var button := Button.new()
	button.text = label
	button.toggle_mode = true
	# Never take keyboard focus, so arrow keys keep moving the player after clicking a toggle.
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	button.add_theme_constant_override("h_separation", 6)

	button.add_theme_color_override("font_color", Color(0.74, 0.74, 0.78, 0.75))
	button.add_theme_color_override("font_hover_color", Color(0.92, 0.92, 0.95, 0.95))
	button.add_theme_color_override("font_pressed_color", Color(0.93, 0.96, 0.92, 0.95))
	button.add_theme_color_override("font_hover_pressed_color", Color(0.98, 1.0, 0.98, 1.0))

	var normal := _make_box_style(Color(0.06, 0.06, 0.08, 0.58), Color(1.0, 1.0, 1.0, 0.16), 8, 4)
	var hover := _make_box_style(Color(0.12, 0.12, 0.16, 0.72), Color(1.0, 1.0, 1.0, 0.30), 8, 4)
	var pressed := _make_box_style(Color(0.14, 0.18, 0.15, 0.74), Color(0.75, 0.88, 0.75, 0.45), 8, 4)
	var hover_pressed := _make_box_style(Color(0.18, 0.24, 0.19, 0.82), Color(0.82, 0.94, 0.82, 0.58), 8, 4)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", hover_pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button


func _make_box_style(bg: Color, border: Color, pad_x: float, pad_y: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style


## Draws a small circle icon: a dim outline when off, a filled dot when on.
func _make_dot_icon(filled: bool) -> ImageTexture:
	const SIZE := 10
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var centre := (SIZE - 1) / 2.0
	var radius := 3.4
	var color := Color(0.82, 0.95, 0.80, 0.95) if filled else Color(0.72, 0.72, 0.76, 0.55)
	for y in SIZE:
		for x in SIZE:
			var dist := Vector2(x - centre, y - centre).length()
			var alpha := 0.0
			if filled:
				alpha = clampf(radius + 0.5 - dist, 0.0, 1.0)
			else:
				var ring := absf(dist - (radius - 0.6))
				alpha = clampf(1.05 - ring, 0.0, 1.0)
			image.set_pixel(x, y, Color(color.r, color.g, color.b, color.a * alpha))
	return ImageTexture.create_from_image(image)


func _on_wall_toggled(shown: bool) -> void:
	_wall_button.icon = _icon_on if shown else _icon_off
	wall_textures_toggled.emit(shown)


func _on_stats_toggled(shown: bool) -> void:
	_stats_button.icon = _icon_on if shown else _icon_off
	_stats_panel.visible = shown
	_update_readout_row_visibility()


func _on_position_toggled(shown: bool) -> void:
	_position_button.icon = _icon_on if shown else _icon_off
	_position_panel.visible = shown
	_update_readout_row_visibility()


func _update_readout_row_visibility() -> void:
	_readout_row.visible = _stats_panel.visible or _position_panel.visible


func _format_number(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	var length := digits.length()
	for i in length:
		if i > 0 and (length - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-" + out) if value < 0 else out
