extends Node
const VIDEO_LOSS = preload("../../core/video_loss.gd")
const COEX = preload("../../core/coexistence.gd")
const RESPONSE = preload("../../core/impact_response.gd")
var impact = RESPONSE.new()
const AUDIO = preload("../../core/crash_audio.gd")
var crash_audio = AUDIO.new()
var sensitivity := 50.0
var pending_sensitivity := 50.0
var show_help := true
var stick_recovery := false
var native_input = preload("res://gdutil/z_input.gd").new()
var replay_bridge: Node
var response_mode := "durability"
var settings_path := ""
var teleport_body: RigidBody3D
var collision_claimed: Callable
var player: RigidBody3D
var scene: Node
var screen: CanvasLayer
var running := true
var recovering := false
var resetting := false
var prior_freeze := false
var settling := 1.0
var flight_time := 0.0
var collision_armed := false
var previous_position := Vector3.ZERO
var previous_speed := 0.0
var have_position := false
var recovery_body: RigidBody3D
var recovery_serial := 0
var last_recovery_tick := 0
var freeze_applied := false
var frozen_transform := Transform3D.IDENTITY
var reset_ui: CanvasLayer
var recovery_mouse := Input.MOUSE_MODE_VISIBLE
var owns_mouse := false
var reset_button: Button

func prepare() -> String:
	if settings_path.is_empty():settings_path = get_script().resource_path.get_base_dir().get_base_dir().get_base_dir().path_join("settings/collisions.cfg")
	var cfg := ConfigFile.new();var error := cfg.load(settings_path)
	if error not in [OK,ERR_FILE_NOT_FOUND]:return "Could not read crash settings"
	var old_mode := str(cfg.get_value("collisions","response","durability"))
	var value = cfg.get_value("collisions","sensitivity",100.0 if old_mode=="instant" else 50.0)
	if not (value is float or value is int) or not is_finite(float(value)) or float(value)<0 or float(value)>100:return "Crash sensitivity must be between 0 and 100"
	sensitivity = float(value);pending_sensitivity = sensitivity
	show_help = bool(cfg.get_value("collisions","show_help",true))
	stick_recovery = bool(cfg.get_value("collisions","stick_recovery",false))
	apply_pending()
	return ""
func save_preferences(value: float, help: bool, stick: bool) -> String:
	if not is_finite(value) or value<0 or value>100:return "Crash sensitivity must be between 0 and 100"
	if settings_path.is_empty():
		var problem := prepare()
		if not problem.is_empty():return problem
	var cfg := ConfigFile.new()
	var error := cfg.load(settings_path)
	if error not in [OK,ERR_FILE_NOT_FOUND]:return "Could not read crash settings"
	cfg.set_value("collisions","sensitivity",value)
	cfg.set_value("collisions","show_help",help)
	cfg.set_value("collisions","stick_recovery",stick)
	# Keep the legacy API/setting useful for existing local integrations.
	cfg.set_value("collisions","response","instant" if value>=100 else "durability")
	if DirAccess.make_dir_recursive_absolute(settings_path.get_base_dir())!=OK:return "Could not create crash settings folder"
	if cfg.save(settings_path+".new")!=OK:return "Could not save crash settings"
	if DirAccess.rename_absolute(settings_path+".new",settings_path)!=OK:return "Could not save crash settings"
	pending_sensitivity = value;show_help = help;stick_recovery = stick
	if not is_instance_valid(player) and not recovering:apply_pending()
	return ""
func set_sensitivity(value: float) -> String:return save_preferences(value,show_help,stick_recovery)
func set_response_mode(value: String) -> String:
	if value not in RESPONSE.MODES:return "Unknown collision response"
	return set_sensitivity(100.0 if value=="instant" else 50.0)
func apply_pending() -> void:
	sensitivity = pending_sensitivity
	response_mode = "instant" if sensitivity>=100 else "durability"
	impact.sensitivity = sensitivity
static func sensitivity_label(value: float) -> String:
	if value<=0:return "Off — no added damage or crash static"
	if value>=100:return "Any impact — after takeoff"
	if value<35:return "Forgiving — withstand stronger impacts"
	if value<65:return "Balanced — soft landings and light brushes survive"
	return "Sensitive — smaller impacts cause damage"
func property(object: Object, key: String, fallback = null):
	if not is_instance_valid(object):return fallback
	for item in object.get_property_list():
		if item.name==key:return object.get(key)
	return fallback
func native_reset_only() -> bool:return COEX.native_reset_required(self)
func read_recovery_axes() -> Dictionary:
	if native_reset_only():return {}
	if not stick_recovery or not is_instance_valid(player):return {}
	var adapter: Object = property(player,"_input")
	var settings := get_node_or_null("/root/ZSettings")
	if adapter==null or settings==null or not adapter.has_method("get_inputs_mapped_v2"):return {}
	var values: Dictionary = adapter.get_inputs_mapped_v2(settings.get("INPUTS_V2"))
	# Read calibrated logical controls from the selected native input, not all pads.
	var device: int = native_input.get_device_id()
	if adapter.has_method("get_device_id"):device = adapter.get_device_id()
	return {str(device)+":2":float(values.get("throttle",-1.0)),str(device)+":3":float(values.get("yaw",0.0))}
func create_panel() -> Control:
	var panel := preload("panel.gd").new();panel.controller = self;return panel
func watch_player(body: RigidBody3D) -> void:
	if is_instance_valid(teleport_body) and teleport_body.has_signal("teleported") and teleport_body.is_connected("teleported",on_native_reset):teleport_body.disconnect("teleported",on_native_reset)
	teleport_body = body;impact.reset();apply_pending()
	if is_instance_valid(body) and body.has_signal("teleported"):body.connect("teleported",on_native_reset)
func on_native_reset() -> void:
	cancel_recovery();impact.reset();apply_pending()
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("zone_collision_video_loss")
	screen = VIDEO_LOSS.new()
	add_child(screen)
	screen.axis_reader = read_recovery_axes
	reset_ui = CanvasLayer.new()
	reset_ui.layer = 121
	add_child(reset_ui)
	reset_button = Button.new()
	reset_button.text = "Reset drone · R"
	reset_button.position = Vector2(24,156)
	reset_button.custom_minimum_size = Vector2(240,42)
	reset_button.pressed.connect(request_reset)
	reset_ui.add_child(reset_button)
	reset_ui.hide()
	replay_bridge = preload("replay.gd").new()
	replay_bridge.controller = self
	add_child(replay_bridge)

# Public recording interface. Consumers never access this module's UI/body state.
func recording_video_loss() -> Dictionary:
	return {"active":running and recovering,"age":screen.age if is_instance_valid(screen) else 0.0}

func blocked() -> bool:
	return collision_claimed.is_valid() and bool(collision_claimed.call())

func clear_flight() -> void:
	settling = 1.0
	flight_time = 0.0
	collision_armed = false
	have_position = false
	impact.clear_motion()

func cancel_recovery() -> void:
	crash_audio.release()
	var gs := get_node_or_null("/root/ZGamestate") if is_inside_tree() else null
	if owns_mouse and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and (gs==null or not bool(gs.get("is_paused"))):Input.mouse_mode = recovery_mouse
	owns_mouse = false
	var was_recovering := recovering
	recovery_serial += 1
	if recovering and is_instance_valid(recovery_body):recovery_body.freeze = prior_freeze
	recovery_body = null
	freeze_applied = false
	recovering = false
	resetting = false
	if is_instance_valid(screen):screen.hide_result()
	if is_instance_valid(reset_ui):reset_ui.hide()
	clear_flight()
	if was_recovering:impact.reset()

func begin_recovery() -> void:
	if not running or recovering or blocked() or not is_instance_valid(player) or player.freeze:return
	recovering = true
	prior_freeze = player.freeze
	recovery_body = player
	recovery_serial += 1
	last_recovery_tick = Time.get_ticks_msec()
	freeze_applied = false
	if show_help:
		recovery_mouse = Input.mouse_mode;owns_mouse = true;Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		reset_button.grab_focus()
	screen.show_loss("CONNECTION LOST")
	crash_audio.attach(player.get_node_or_null("QuadAudio") as AudioStreamPlayer)
	crash_audio.tick(0.0)
	call_deferred("freeze_after_collision",recovery_serial)

func freeze_after_collision(serial: int = -1) -> void:
	if serial != -1 and serial != recovery_serial:return
	if running and recovering and not blocked() and is_instance_valid(recovery_body):
		recovery_body.freeze = true
		freeze_applied = true
		frozen_transform = recovery_body.global_transform

func reviewing_replay() -> bool:
	return is_instance_valid(scene) and scene.has_method("open_replay") and is_instance_valid(scene.get("_replay"))

func request_reset() -> void:
	if native_reset_only():return
	if not running or not recovering or resetting:return
	resetting = true
	call_deferred("reset_after_loss",recovery_serial)

func _input(event: InputEvent) -> void:
	if COEX.editing(self):return
	if recovering and not reviewing_replay() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		if native_reset_only():
			var gs := get_node_or_null("/root/ZGamestate")
			# Their R observers intentionally ignore paused input. Require resume
			# first rather than repairing only our model while theirs misses reset.
			if gs!=null and bool(gs.get("is_paused")):get_viewport().set_input_as_handled()
			return
		request_reset()
		get_viewport().set_input_as_handled()

func reset_after_loss(serial: int = -1) -> void:
	if serial != -1 and serial != recovery_serial:return
	if native_reset_only():resetting = false;return
	if not running or not recovering or not resetting:return
	if reviewing_replay():
		resetting = false
		return
	if blocked() or not is_instance_valid(recovery_body):
		cancel_recovery()
		return
	var body := recovery_body
	cancel_recovery()
	impact.reset();apply_pending()
	# Use the game's current respawn point, including locations saved with S.
	if body.has_method("respawn"):body.call("respawn")

func _process(_dt: float) -> void:
	if not running or not recovering:return
	if get_tree().current_scene != scene or not is_instance_valid(recovery_body) or not recovery_body.is_inside_tree() or blocked():
		cancel_recovery()
		return
	if reviewing_replay():
		crash_audio.tick(0.0)
		screen.set_paused(true)
		reset_ui.hide()
		last_recovery_tick = Time.get_ticks_msec()
		return
	# Native reset / a replacement player must not leave an obsolete overlay behind.
	if freeze_applied and (not recovery_body.freeze or recovery_body.global_position.distance_to(frozen_transform.origin) > 0.5):
		cancel_recovery()
		return
	var now := Time.get_ticks_msec()
	var elapsed := clampf(float(now-last_recovery_tick)/1000.0,0.0,0.25)
	last_recovery_tick = now
	var gs := get_node_or_null("/root/ZGamestate")
	var paused: bool = gs == null or gs.get("is_paused") != false or reviewing_replay()
	screen.set_paused(paused)
	reset_ui.visible = paused or show_help
	reset_button.disabled = native_reset_only()
	reset_button.text = ("Resume, then reset · R / controller" if paused else "Use native reset · R / controller") if native_reset_only() else ("Reset drone · R" if paused else "Reset drone · R / native reset")
	if not is_instance_valid(crash_audio.source):crash_audio.attach(recovery_body.get_node_or_null("QuadAudio") as AudioStreamPlayer)
	crash_audio.tick(elapsed)
	var continued: bool = screen.tick(elapsed if not paused else 0.0)
	if not paused and not resetting and not native_reset_only() and stick_recovery and continued:request_reset()

func _physics_process(dt: float) -> void:
	if not running:return
	var current := get_tree().current_scene
	if current != scene:
		cancel_recovery()
		scene = current
		player = null
	if not is_instance_valid(player):
		cancel_recovery()
		player = current.find_child("Player",true,false) as RigidBody3D if current != null else null
		watch_player(player)
	if not is_instance_valid(player):return
	var gs := get_node_or_null("/root/ZGamestate")
	var paused: bool = gs == null or gs.get("is_paused") != false or reviewing_replay()
	screen.set_paused(paused)
	if blocked():
		cancel_recovery()
		return
	if paused:
		if not recovering:clear_flight()
		return
	if recovering:return
	if player.freeze:
		clear_flight()
		return
	var speed := player.linear_velocity.length()
	var position := player.global_position
	if not is_finite(speed) or not position.is_finite():
		clear_flight()
		return
	if have_position and position.distance_to(previous_position) > maxf(speed,previous_speed)*dt*2.0+0.5:
		clear_flight();impact.reset()
	previous_position = position
	previous_speed = speed
	have_position = true
	settling = maxf(0.0,settling-dt)
	if settling > 0:return
	# The shipped player already reports contacts. Reading them leaves Target Hunt's
	# own contact-reporting settings untouched when it takes ownership.
	var state := PhysicsServer3D.body_get_direct_state(player.get_rid())
	if state == null:return
	observe_contacts(dt,speed,state)

func observe_contacts(dt: float, speed: float, state: PhysicsDirectBodyState3D) -> void:
	if state.get_contact_count() == 0 and speed >= 1.0:
		flight_time += dt
		if flight_time >= 0.08:collision_armed = true
	else:flight_time = 0.0
	if sensitivity>0.0 and impact.observe(state,player,dt,collision_armed,response_mode):begin_recovery()

func shutdown() -> void:
	running = false
	if is_instance_valid(replay_bridge):replay_bridge.shutdown()
	set_physics_process(false)
	set_process(false)
	set_process_input(false)
	cancel_recovery()
	watch_player(null)

func _exit_tree() -> void:
	cancel_recovery();watch_player(null)
