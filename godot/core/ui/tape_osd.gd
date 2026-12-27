class_name TapeOsd
extends Control
## An old video recorder's writing over a replay: "<< REWIND" with a torn, noisy picture while the action runs
## backwards, then "> REPLAY" with a counter. A game adds one to its HUD and says each frame what the tape does:
##   tape.roll(TapeOsd.REWIND, seconds)   tape.roll(TapeOsd.REPLAY, seconds)   tape.roll(TapeOsd.OFF)

enum { OFF, REWIND, REPLAY }

## The recorder's own letters, 5 dots by 7.
const DOTS := {
	"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"], "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
	"E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"], "I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
	"L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"], "N": ["10001", "11001", "10101", "10101", "10011", "10001", "10001"],
	"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"], "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
	"W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"], "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
	"0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"], "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
	"2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"], "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
	"4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"], "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
	"6": ["01110", "10000", "10000", "11110", "10001", "10001", "01110"], "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
	"8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"], "9": ["01110", "10001", "10001", "01111", "00001", "00001", "01110"],
	":": ["00000", "00100", "00100", "00000", "00100", "00100", "00000"],
}

const TORN := """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float worn = 0.0;
uniform float clock = 0.0;
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	float line = floor(uv.y * 360.0);
	float tick = floor(clock * 30.0);
	// two bands of torn lines roll up the picture; between them it only trembles
	float a = fract(uv.y + clock * 0.9);
	float b = fract(uv.y * 1.0 + clock * 1.7 + 0.45);
	float band = smoothstep(0.0, 0.03, a) * smoothstep(0.15, 0.08, a) + 0.7 * smoothstep(0.0, 0.02, b) * smoothstep(0.08, 0.04, b);
	float foot = smoothstep(0.955, 1.0, uv.y);  // the heads' switching point, at the bottom
	float push = (rnd(vec2(line, tick)) - 0.5) * (0.0025 + band * 0.045 + foot * 0.08) + band * 0.018;
	uv.x += push * worn;
	float split = 0.0022 * worn;  // colour never sits quite on the picture
	vec3 c = vec3(texture(screen, uv + vec2(split, 0.0)).r, texture(screen, uv).g, texture(screen, uv - vec2(split, 0.0)).b);
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(grey) * vec3(0.96, 1.0, 1.06), 0.45 * worn);
	float speck = step(0.93 - 0.2 * foot, rnd(vec2(floor(uv.x * 160.0 + rnd(vec2(line, tick)) * 90.0), line + tick)));
	c += speck * (band + foot) * 0.55 * worn;
	c *= 1.0 - 0.14 * worn * step(0.5, fract(FRAGCOORD.y / 4.0));
	COLOR = vec4(c, 1.0);
}"""

var _mode := OFF
var _seconds := 0.0
var _since := 0.0   # in this mode
var _worn := 0.0
var _clock := 0.0
var _picture: ColorRect
var _mat: ShaderMaterial
var _writing: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture = ColorRect.new()
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = TORN
	_picture.material = _mat
	_picture.visible = false
	add_child(_picture)
	_writing = Control.new()
	_writing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_writing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_writing.draw.connect(_write)
	add_child(_writing)


func roll(mode: int, seconds := 0.0) -> void:
	if mode != _mode:
		_mode = mode
		_since = 0.0
	_seconds = seconds


func _process(delta: float) -> void:
	delta /= maxf(Engine.time_scale, 0.05)  # the recorder keeps its own time through a slow motion
	_since += delta
	_clock += delta
	# torn while it winds, then the picture settles
	_worn = move_toward(_worn, 1.0 if _mode == REWIND else 0.0, delta * (6.0 if _mode == REWIND else 2.2))
	_picture.visible = _worn > 0.0
	_mat.set_shader_parameter("worn", _worn)
	_mat.set_shader_parameter("clock", _clock)
	_writing.visible = _mode != OFF
	_writing.queue_redraw()


## Large and centred low in the picture while the tape winds and as the replay starts; then small in the corner, out of
## the way of what is shown.
func _write() -> void:
	var small := maxf(2.0, roundf(size.y / 270.0))
	var big := _mode == REWIND or _since < 1.8
	var dot := maxf(4.0, roundf(size.y / 98.0)) if big else small
	var h := dot * 7.0
	var word := "REWIND" if _mode == REWIND else "REPLAY"
	var lead := h * (2.3 if _mode == REWIND else 1.4)
	var at := Vector2(size.x * 0.055, size.y * 0.075)
	if big:
		at = Vector2((size.x - lead - (word.length() * 6 - 1) * dot) * 0.5, size.y * 0.78).round()
	if _mode == REWIND or not big or fmod(_since, 0.6) < 0.42:   # REPLAY blinks, then goes to its corner
		for i in 2 if _mode == REWIND else 1:
			var x := at.x + i * h * 0.95
			var tri := PackedVector2Array([Vector2(x + h * 0.9, at.y), Vector2(x + h * 0.9, at.y + h), Vector2(x, at.y + h * 0.5)]) if _mode == REWIND \
				else PackedVector2Array([Vector2(x, at.y), Vector2(x + h * 0.9, at.y + h * 0.5), Vector2(x, at.y + h)])
			var under := PackedVector2Array()
			for p in tri:
				under.append(p + Vector2(dot, dot) * 0.7)
			_writing.draw_colored_polygon(under, Color(0, 0, 0, 0.7))
			_writing.draw_colored_polygon(tri, Color(0.96, 0.97, 1.0))
		_text(word, at + Vector2(lead, 0), dot)
	var s := maxf(0.0, _seconds)
	var count := "0:%02d:%02d:%02d" % [int(s / 60.0), int(s) % 60, int(fmod(s, 1.0) * 30.0)]
	_text(count, Vector2(size.x * 0.945 - count.length() * small * 6.0, size.y * 0.075), small)


func _text(s: String, at: Vector2, dot: float) -> void:
	for pass_i in 2:
		var off := Vector2(dot, dot) * 0.7 if pass_i == 0 else Vector2.ZERO
		var col := Color(0, 0, 0, 0.7) if pass_i == 0 else Color(0.96, 0.97, 1.0)
		for i in s.length():
			var rows: Array = DOTS.get(s[i], [])
			for y in rows.size():
				for x in 5:
					if rows[y][x] == "1":
						_writing.draw_rect(Rect2(at + off + Vector2(i * 6 + x, y) * dot, Vector2(dot, dot)), col)
