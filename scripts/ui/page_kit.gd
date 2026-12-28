extends Control
## What the full pages of the game (country page, endings) are written with: fonts, colours, labels, round buttons, shades.
const BODY := preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-Bold.otf")
const TEXT := preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-SemiBold.otf")
const SERIF := preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const BLACK := preload("res://assets/font/noto_serif_kr/NotoSerifKR-Black.otf")
const GOLD := Color("#d8b978")
const PALE := Color("#ffe3a3")
const IVORY := Color("#fff6df")
const MUTED := Color("#a8b8b9")
const FACES := "res://assets/ui/worldmap/confirmed623/rev625/"
const CREST := "res://assets/ui/worldmap/crafted/crest_%s.png"


func text(parent: Node, words: String, at: Vector2, dims: Vector2, font_size: int, color := IVORY, font: Font = BODY, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = words
	label.position = at
	label.size = dims
	label.horizontal_alignment = align
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8))
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func box(fill: Color, line: Color, radius: int, width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = line
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.corner_detail = 16
	return style


func button(parent: Node, at: Vector2, dims: Vector2, press: Callable, normal: StyleBox, hover: StyleBox, pressed: StyleBox = null) -> Button:
	var made := Button.new()
	made.position = at
	made.size = dims
	made.focus_mode = FOCUS_NONE
	made.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	made.add_theme_stylebox_override("normal", normal)
	made.add_theme_stylebox_override("hover", hover)
	made.add_theme_stylebox_override("pressed", pressed if pressed != null else hover)
	made.add_theme_stylebox_override("hover_pressed", pressed if pressed != null else hover)
	made.pressed.connect(press)
	parent.add_child(made)
	return made


func picture(parent: Node, texture: Texture2D, at: Vector2, dims: Vector2) -> TextureRect:
	var made := TextureRect.new()
	made.texture = texture
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.position = at
	made.size = dims
	made.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(made)
	return made


static func comma(value: int) -> String:
	var digits := str(value)
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0: out += ","
		out += digits[i]
	return out


func shade(parent: Node, at: Vector2, dims: Vector2, from: Vector2, to: Vector2, stops: Array, colours: Array) -> void:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array(stops)
	ramp.colors = PackedColorArray(colours)
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill_from = from
	texture.fill_to = to
	var made := picture(parent, texture, at, dims)
	made.stretch_mode = TextureRect.STRETCH_SCALE

