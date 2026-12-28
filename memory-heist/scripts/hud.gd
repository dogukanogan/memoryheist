extends CanvasLayer
## Heads-up display and full-screen panels, built in code.

const INFO := {
	"bfs": {"name": "BFS", "shape": "RING", "tip": "Spreads evenly in every direction. Use it when the shade is close but you don't know where.", "color": Color(0.30, 0.52, 1.0)},
	"ucs": {"name": "UCS", "shape": "DRY RING", "tip": "Spreads along cheap ground first and leaves mud and water for last.", "color": Color(0.20, 1.0, 0.58)},
	"greedy": {"name": "Greedy", "shape": "BEAM", "tip": "Heads straight for your mark. Cheap, but one bad corner throws it off.", "color": Color(1.0, 0.42, 0.14)},
	"astar": {"name": "A*", "shape": "WIDE BEAM", "tip": "Heads for your mark and covers the good alternatives on the way.", "color": Color(0.16, 0.86, 1.0)},
	"dfs": {"name": "DFS", "shape": "SNAKE", "tip": "Commits to one corridor and follows it as far as it can. A gamble.", "color": Color(0.72, 0.30, 1.0)},
}
const ORDER := ["bfs", "ucs", "greedy", "astar", "dfs"]
const INK := Color(0.92, 0.96, 1.0)
const SOFT := Color(0.62, 0.71, 0.80)

var root: Control
var play_layer: Control
var _cards := {}
var _tip: Label
var _energy: ProgressBar
var _energy_fill: StyleBoxFlat
var _objective: Label
var _round: Label
var _toast: Label
var _toast_time := 0.0
var _guide: Label
var _side: RichTextLabel
var _cross: Control
var _cross_color := Color.WHITE
var _panel: Control
var _panel_kicker: Label
var _panel_title: Label
var _panel_body: Label
var _panel_action: Label
var _vignette: ColorRect
var _caption: Label
var _curtain: ColorRect
var _bold: SystemFont
var _regular: SystemFont


func _ready() -> void:
	_bold = _font(700)
	_regular = _font(500)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := ShaderMaterial.new()
	shade.shader = Shader.new()
	shade.shader.code = """shader_type canvas_item;
uniform vec4 tint = vec4(0.0, 0.0, 0.0, 0.55);
void fragment() { float d = length((UV - 0.5) * vec2(1.15, 1.0)); COLOR = vec4(tint.rgb, tint.a * smoothstep(0.34, 0.80, d)); }"""
	_vignette.material = shade
	root.add_child(_vignette)
	play_layer = Control.new()
	play_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	play_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(play_layer)
	_build_play()
	_curtain = ColorRect.new()
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.color = Color(0, 0, 0, 0)
	root.add_child(_curtain)
	_build_panel()
	_caption = _label(root, 34, INK, true)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_caption.offset_bottom = -64
	_caption.add_theme_constant_override("outline_size", 10)
	_caption.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.08, 0.75))


func _font(weight: int) -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Avenir Next", "Bahnschrift", "Segoe UI", "Helvetica Neue", "sans-serif"])
	font.font_weight = weight
	return font


func _label(parent: Node, size: int, color := INK, bold := false) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", _bold if bold else _regular)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _style(color: Color, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(5)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _build_play() -> void:
	var top := VBoxContainer.new()
	top.position = Vector2(36, 28)
	top.add_theme_constant_override("separation", 0)
	play_layer.add_child(top)
	_round = _label(top, 17, SOFT)
	_objective = _label(top, 28, INK, true)

	_toast = _label(play_layer, 30, INK, true)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 156
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_guide = _label(play_layer, 22, INK, true)
	_guide.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_guide.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_guide.offset_top = 96
	_guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_guide.add_theme_stylebox_override("normal", _style(Color(0.045, 0.025, 0.085, 0.90), INFO.astar.color, 2))
	_guide.hide()

	_side = RichTextLabel.new()
	_side.bbcode_enabled = true
	_side.fit_content = true
	_side.scroll_active = false
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_theme_font_override("normal_font", _regular)
	_side.add_theme_font_override("bold_font", _bold)
	_side.add_theme_font_size_override("normal_font_size", 18)
	_side.add_theme_font_size_override("bold_font_size", 20)
	_side.add_theme_stylebox_override("normal", _style(Color(0.045, 0.025, 0.085, 0.78)))
	_side.custom_minimum_size.x = 250
	_side.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_side.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_side.offset_right = -30
	_side.offset_top = 28
	_side.hide()
	play_layer.add_child(_side)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_bottom = -24
	bottom.add_theme_constant_override("separation", 8)
	play_layer.add_child(bottom)
	_tip = _label(bottom, 17, SOFT)
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tip.add_theme_stylebox_override("normal", _style(Color(0.045, 0.025, 0.085, 0.72)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	bottom.add_child(row)
	for i in ORDER.size():
		var id: String = ORDER[i]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(132, 0)
		row.add_child(card)
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", -3)
		card.add_child(lines)
		var title := _label(lines, 21, INK, true)
		title.text = "%d  %s" % [i + 1, INFO[id].name]
		var shape := _label(lines, 13, INFO[id].color, true)
		shape.text = INFO[id].shape
		_cards[id] = card
	_energy = ProgressBar.new()
	_energy.show_percentage = false
	_energy.custom_minimum_size = Vector2(692, 9)
	_energy.add_theme_stylebox_override("background", _bar_style(Color(0.04, 0.07, 0.11, 0.85)))
	_energy_fill = _bar_style(Color(0.35, 0.92, 1.0))
	_energy.add_theme_stylebox_override("fill", _energy_fill)
	bottom.add_child(_energy)

	_cross = Control.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(func():
		_cross.draw_arc(Vector2.ZERO, 11, 0, TAU, 32, _cross_color, 2.0, true)
		_cross.draw_circle(Vector2.ZERO, 2.0, Color.WHITE))
	play_layer.add_child(_cross)


func _bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(4)
	return style


func _build_panel() -> void:
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_panel)
	var scrim := TextureRect.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.035, 0.015, 0.07, 0.90))
	gradient.set_color(1, Color(0.035, 0.015, 0.07, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	scrim.texture = texture
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.anchor_right = 0.72
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(scrim)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.offset_left = 84
	column.add_theme_constant_override("separation", 12)
	_panel.add_child(column)
	_panel_kicker = _label(column, 20, INFO.astar.color, true)
	_panel_title = _label(column, 76, INK, true)
	_panel_title.add_theme_constant_override("line_spacing", -22)
	_panel_body = _label(column, 21, Color(0.80, 0.87, 0.93))
	_panel_body.custom_minimum_size.x = 540
	_panel_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_action = _label(column, 23, Color(1.0, 0.76, 0.32), true)
	_panel.hide()


func panel(kicker: String, title: String, body: String, action: String, color: Color) -> void:
	_panel_kicker.text = kicker
	_panel_kicker.add_theme_color_override("font_color", color)
	_panel_title.text = title
	_panel_body.text = body
	_panel_action.text = action
	_panel.show()
	play_layer.hide()


## A line of the story at the bottom of the screen.
func caption(text: String) -> void:
	_caption.text = text
	_caption.modulate.a = 0.0
	if text:
		create_tween().tween_property(_caption, "modulate:a", 1.0, 0.5)


func fade(color: Color, amount: float) -> void:
	_curtain.color = Color(color, amount)


## Clears the screen for a film scene.
func cinema() -> void:
	_panel.hide()
	play_layer.hide()


func hide_panel() -> void:
	_panel.hide()
	play_layer.show()


## A lasting instruction at the top of the screen. Empty text hides it.
func guide(text: String) -> void:
	_guide.text = text
	_guide.visible = text != ""


func side(text: String) -> void:
	_side.text = text
	_side.visible = text != ""


func toast(text: String, color := INK) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	_toast_time = 2.4


func select(id: String, tip := "") -> void:
	for key in _cards:
		var on: bool = key == id
		_cards[key].add_theme_stylebox_override("panel", _style(
			Color(0.09, 0.06, 0.16, 0.94) if on else Color(0.05, 0.035, 0.09, 0.80),
			INFO[key].color if on else Color(1, 1, 1, 0.07), 2 if on else 1))
		_cards[key].modulate.a = 1.0 if on else 0.85
	_tip.text = tip if tip else INFO[id].tip
	_cross_color = INFO[id].color
	_cross.queue_redraw()


func refresh(delta: float, energy: float, cost: float, round_text: String, objective: String, aim: Vector2, danger: float) -> void:
	_energy.value = energy
	_energy_fill.bg_color = Color(0.35, 0.92, 1.0) if energy >= cost else Color(1.0, 0.36, 0.28)
	_round.text = round_text
	_objective.text = objective
	_cross.position = aim
	_cross.visible = aim.x > 0.0
	_toast_time -= delta
	_toast.modulate.a = clampf(_toast_time * 2.0, 0.0, 1.0)
	_vignette.material.set_shader_parameter("tint", Color(0.0, 0.0, 0.0, 0.55).lerp(Color(0.20, 0.02, 0.34, 0.72), danger))
