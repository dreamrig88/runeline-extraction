class_name TitlePosterChrome
extends Control
## Title and film share an aperture. Do not zoom/crop the lettering on narrow windows.

const POSTER := preload("res://assets/art/tide_cover.png")
const TALL := preload("res://assets/art/tide_tall.png")
const DAY := preload("res://assets/art/tide_home.png")
const FLOW := preload("res://assets/textures/snow_flow_tile.png")
const LIGHT := preload("res://assets/shaders/tide_light.gdshader")
const GATE := Vector2(1600, 900)
const INK := Color("060b15")
const PAPER := Color("eff2f6")

var _image := TextureRect.new()
var _prompt := Label.new()
var _bottom := 0.0
var _light := ShaderMaterial.new()

static func vertical(vp: Vector2) -> bool:
	return vp.x < vp.y * 0.80

static func aperture(vp: Vector2, day := false) -> Rect2:
	var area := GATE * (vp.x / GATE.x)
	if vertical(vp):
		area = Vector2(vp.x, vp.x * 2.0)
		if day:
			var deck := vp.x / 720.0
			return Rect2(Vector2(0, roundf((vp.y - area.y) * 0.5 + 232.0 * deck)),
					(Vector2(1058.8, 595.6) * deck).round())
	return Rect2(((vp - area) * 0.5).round(), area.round())

static func glaze(plate: TextureRect, day: bool) -> ShaderMaterial:
	var light := ShaderMaterial.new()
	light.shader = LIGHT
	light.set_shader_parameter(&"current", FLOW)
	light.set_shader_parameter(&"daylight", day)
	plate.material = light
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.texture = DAY if day else POSTER
	return light

func _ready() -> void:
	name = "TitlePosterChrome"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var matte := ColorRect.new()
	matte.color = INK
	matte.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(matte)
	matte.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_image)
	_light = glaze(_image, false)
	add_child(_prompt)
	_prompt.mouse_filter = MOUSE_FILTER_IGNORE
	_prompt.text = "轻触进入" if OS.has_feature("mobile") else "点击进入"
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var face := FontVariation.new()
	face.base_font = ThemeFactory.TYPEFACE
	face.spacing_glyph = 6
	_prompt.add_theme_font_override("font", face)
	_prompt.add_theme_color_override("font_color", Color("f7ead3"))
	_prompt.add_theme_color_override("font_shadow_color", Color("01071c"))
	_prompt.add_theme_constant_override("shadow_outline_size", 4)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var box := aperture(size)
	_image.texture = TALL if vertical(size) else POSTER
	_image.size = box.size
	_image.position = box.position
	var center := box.position + box.size * Vector2(0.20125, 0.751)
	if vertical(size):
		center = box.position + box.size * Vector2(0.5, 0.841)
	center.y = minf(center.y, size.y - _bottom - 50.0)
	_prompt.add_theme_font_size_override("font_size", clampi(roundi(size.x / 73.0), 17, 27))
	_prompt.position = (center - Vector2(152, 24)).round()
	_prompt.size = Vector2(300, 48)

func set_state(t: float, progress: float, still := false) -> void:
	_image.show()
	_prompt.show()
	var on := 1.0 - smoothstep(0.0, 0.10, progress)
	_light.set_shader_parameter(&"phase", t)
	_light.set_shader_parameter(&"strength", 0.0 if still else on * smoothstep(0.0, 0.6, t))
	_light.set_shader_parameter(&"glance", get_local_mouse_position() / size.max(Vector2.ONE) - Vector2.ONE * 0.5)
	_prompt.modulate.a = on * (1.0 if still else 0.84 + 0.16 * cos(t * 2.4))

func set_insets(insets: Dictionary) -> void:
	_bottom = float(insets.get("bottom", 0))
	_layout()


func film_matte(t: float) -> void:
	_image.hide()
	_prompt.hide()
	modulate.a = 1.0 - smoothstep(1.21, 1.57, t)
