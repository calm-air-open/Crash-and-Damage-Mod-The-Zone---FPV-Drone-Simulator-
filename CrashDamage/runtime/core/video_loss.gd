extends CanvasLayer
# A self-contained video-loss effect; no sound or game shader/material mutation.
const OSD = preload("video_loss_osd.gd")
const SKIP_GUARD := 0.5
var axis_reader: Callable
var active := false
var age := 0.0
var axes: Dictionary = {}
var panel: ColorRect
var heading: Control
var skip_ready := false
var noise_material: ShaderMaterial
var paused := false

func _ready() -> void:
	layer = 120
	panel = ColorRect.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform sampler2D grain_texture : filter_nearest, repeat_enable;
uniform vec2 grain_offset = vec2(0.0);
uniform float recorded_visibility = 1.0;
void fragment() {
 // Texture grain avoids sin/hash precision loss in the live game's renderer.
 float grain = texture(grain_texture, UV * vec2(2.5,1.5) + grain_offset).r;
 float scan = step(0.5,fract(UV.y * 360.0)) * 0.035;
 float v = 0.12 + grain * 0.45 + scan;
 COLOR = vec4(vec3(v),recorded_visibility);
}"""
	noise_material = ShaderMaterial.new()
	noise_material.shader = shader
	var noise := Image.create(256,256,false,Image.FORMAT_L8)
	var random := RandomNumberGenerator.new()
	random.seed = 862026
	var bytes := PackedByteArray()
	bytes.resize(256*256)
	for i in range(bytes.size()):bytes[i] = random.randi_range(0,255)
	noise = Image.create_from_data(256,256,false,Image.FORMAT_L8,bytes)
	noise_material.set_shader_parameter("grain_texture",ImageTexture.create_from_image(noise))
	panel.material = noise_material
	add_child(panel)
	heading = OSD.new()
	heading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(heading)
	hide_result()

func read_axes() -> Dictionary:
	if axis_reader.is_valid():return axis_reader.call()
	var values := {}
	for device in Input.get_connected_joypads():
		for axis in [2,3]:
			values["%d:%d" % [device,axis]] = Input.get_joy_axis(device,axis)
	return values

func show_loss(message: String) -> void:
	age = 0
	skip_ready = false
	axes = read_axes()
	active = true
	heading.text = message
	panel.visible = not paused

static func should_finish(seconds: float, initial: Dictionary, current: Dictionary) -> bool:
	if seconds < SKIP_GUARD:return false
	for axis in initial:
		if not (str(axis).ends_with(":2") or str(axis).ends_with(":3")):continue
		if current.has(axis) and absf(float(current[axis])-float(initial[axis])) > .18:return true
	return false

func advance(dt: float, current: Dictionary) -> bool:
	if not active:return false
	age += dt
	# Take the baseline AFTER the protected interval: dive/release movement
	# during that half-second is discarded, not queued as a skip.
	if age < SKIP_GUARD:
		axes = current.duplicate()
		return false
	if not skip_ready:
		axes = current.duplicate()
		skip_ready = true
		return false
	# A disconnected/re-enumerated controller must establish a new baseline,
	# rather than waiting forever for an axis belonging to a vanished device.
	for axis in axes.keys():
		if not current.has(axis):axes.erase(axis)
	for axis in current:
		if not axes.has(axis):axes[axis] = current[axis]
	return should_finish(age,axes,current)

func tick(dt: float) -> bool:
	if active:
		var frame := int(age*32.0) % 256
		noise_material.set_shader_parameter("grain_offset",Vector2((frame*73)%256,(frame*151)%256)/256.0)
	return advance(dt,read_axes())

func set_paused(value: bool) -> void:
	paused = value
	panel.visible = active and not paused

func hide_result() -> void:
	active = false
	if panel != null:panel.hide()

# Export-only instances use the same texture, scanlines and camera glyphs,
# posed by recorded time instead of reading live controller input.
func render_recorded_loss(show_static: bool, seconds: float, picture_size: Vector2, caption: String = "CONNECTION LOST") -> void:
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.size = picture_size
	heading.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	heading.size = picture_size
	active = show_static
	panel.show()
	noise_material.set_shader_parameter("recorded_visibility",1.0 if show_static else 0.0)
	heading.modulate = Color(1,1,1,1.0 if show_static else 0.0)
	if caption not in ["CONNECTION LOST","TARGET HIT","TARGET MISSED"]:caption = "CONNECTION LOST"
	if heading.text != caption:heading.text = caption
	if show_static:
		var frame := int(fposmod(maxf(seconds,0.0)*32.0,256.0))
		noise_material.set_shader_parameter("grain_offset",Vector2((frame*73)%256,(frame*151)%256)/256.0)
