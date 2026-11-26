extends Node
const HISTORY = preload("../../core/crash_history.gd")
const LOSS = preload("../../core/video_loss.gd")
const AUDIO = preload("../../core/crash_audio.gd")
const EXPORT_AUDIO = preload("../../core/crash_export_audio.gd")
const READY = preload("../../core/crash_export_ready.gd")
var controller: Node
var replay: CanvasLayer
var preview: CanvasLayer
var preview_audio = AUDIO.new()
var include_static := true
var toggle: CheckBox
var error_label: Label
var frame: SubViewport
var export_loss: CanvasLayer
var readiness: Node
var exporter: Object
var sound_exporter: Object
var audio_job: RefCounted
var restored_track_id := 0
var last_serial := -1
var last_recorder_id := 0
var running := true
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 20000
	process_physics_priority = 110
	var cfg := ConfigFile.new();cfg.load(controller.settings_path)
	include_static = bool(cfg.get_value("export","collision_static",true))
	get_tree().node_added.connect(node_added)
	RenderingServer.frame_pre_draw.connect(before_draw)
func has_vision() -> bool:
	return get_tree().get_first_node_in_group("fpv_camera_filters")!=null
func has_acoustics() -> bool:
	# The shared service applies failure before propagation/mixing.
	for child in get_tree().get_nodes_in_group("crash_damage_acoustics"):return true
	return false
func main_scene() -> Node:
	var scene := get_tree().current_scene
	return scene if is_instance_valid(scene) and scene.has_method("open_replay") else null
func current_replay() -> CanvasLayer:
	var scene := main_scene()
	var found: CanvasLayer = controller.property(scene,"_replay") as CanvasLayer
	return found if is_instance_valid(found) and found.is_inside_tree() and not found.is_queued_for_deletion() and found.is_processing() else null
func _physics_process(_dt: float) -> void:
	var scene := main_scene()
	if scene==null or is_instance_valid(current_replay()):return
	var recorder: Object = controller.property(scene,"replay_recorder")
	if not is_instance_valid(recorder):return
	var serial: int = recorder.get("_serial")
	if recorder.get_instance_id()==last_recorder_id and serial==last_serial:return
	last_recorder_id = recorder.get_instance_id();last_serial = serial
	var loss: Dictionary = controller.recording_video_loss()
	if not has_vision():HISTORY.stamp(recorder,0,loss.active,loss.age)
	HISTORY.stamp_audio(recorder,loss.active,loss.age)
func _process(_dt: float) -> void:
	if not running:return
	var found := current_replay()
	if found!=replay:
		detach_replay();replay = found
		if is_instance_valid(replay):attach_controls()
	if not is_instance_valid(replay):return
	var track: Object = replay.get("_track")
	if not is_instance_valid(track):return
	if track.get_instance_id()!=restored_track_id:
		var path: String = replay.get("_shown_file")
		if not path.is_empty():HISTORY.restore_file_metadata(path,track.get("settings"))
		restored_track_id = track.get_instance_id()
	var current: Object = replay.get("_exporter")
	if current!=sound_exporter:
		sound_exporter = current
		if is_instance_valid(current) and not has_acoustics():intercept_audio(current,track)
	if is_instance_valid(toggle):toggle.disabled = replay.is_exporting()
	var sound: AudioStreamPlayer = replay.get("_sound") as AudioStreamPlayer
	if preview_audio.source!=sound:preview_audio.attach(sound)
	preview_audio.restore_paused = replay_sound_paused
	preview_audio.apply_gain(AUDIO.gain_at(HISTORY.audio_loss_at(track,replay.replay_time())))
func replay_sound_paused() -> bool:
	if not is_instance_valid(replay):return preview_audio.prior_paused
	var playing = controller.property(replay,"_playing")
	if playing is bool:
		var checkbox := replay.get_node_or_null("%SoundCheckbox") as BaseButton
		return not playing or (checkbox!=null and not checkbox.button_pressed)
	return preview_audio.prior_paused
func intercept_audio(current: Object, track: Object) -> void:
	var native: Thread = current.get("_sound_thread")
	if native==null:return
	audio_job = EXPORT_AUDIO.new();audio_job.native_thread = native;audio_job.track = track
	audio_job.cancelled = current.get("_sound_cancelled");audio_job.path = current.get("_sound_path");audio_job.from = float(current.get("_start"))
	var worker := Thread.new()
	var error := worker.start(audio_job.run)
	if error!=OK:current.call("_fail","Could not start crash audio processing: "+error_string(error));return
	current.set("_sound_thread",worker)
func attach_controls() -> void:
	if has_vision():return
	var rows := replay.get_node_or_null("%VideoRows")
	if rows==null:return
	toggle = CheckBox.new();toggle.text = "Include crash static";toggle.button_pressed = include_static
	toggle.tooltip_text = "Recorded crash picture only. Failed motors stay silent with this unchecked."
	rows.add_child(toggle);rows.move_child(toggle,0)
	error_label = Label.new();error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART;rows.add_child(error_label)
	toggle.toggled.connect(func(value):
		var cfg := ConfigFile.new();var error := cfg.load(controller.settings_path)
		if error in [OK,ERR_FILE_NOT_FOUND]:
			cfg.set_value("export","collision_static",value);error = cfg.save(controller.settings_path+".new")
			if error==OK:error = DirAccess.rename_absolute(controller.settings_path+".new",controller.settings_path)
		if error==OK:include_static = value;error_label.text = ""
		else:toggle.set_pressed_no_signal(include_static);error_label.text = "Could not save export option"
	)
func node_added(node: Node) -> void:
	if not running or has_vision() or not node is SubViewport or node.name!="Export3D":return
	var found := current_replay()
	if not is_instance_valid(found):return
	var current: Object = found.get("_exporter")
	if not is_instance_valid(current) or current.get("_view")!=node:return
	clear_export()
	exporter = current;frame = current.get("_frame")
	if not is_instance_valid(frame):return
	export_loss = LOSS.new();add_child(export_loss);export_loss.custom_viewport = frame
	readiness = READY.new();readiness.camera_effect = current.get("_camera_effect");readiness.replay_source = current.get("_replay")
	readiness.pose_world = func(time: float):pose_export(found.get("_track"),time)
	readiness.ready_after_frame = Engine.get_process_frames()+1;add_child(readiness)
	current.set("_camera_effect",readiness);current.set("_replay",readiness)
	pose_export(found.get("_track"),float(current.get("_start")))
	node.tree_exiting.connect(clear_export,CONNECT_ONE_SHOT)
func pose_export(track: Object, time: float) -> void:
	if not is_instance_valid(export_loss) or not is_instance_valid(frame):return
	var loss := HISTORY.loss_at(track,time) if include_static else {"active":false,"age":0.0}
	export_loss.render_recorded_loss(loss.active,loss.age,Vector2(frame.size))
func before_draw() -> void:
	if not running:return
	var found := current_replay()
	if not is_instance_valid(found):clear_preview();return
	var current: Object = found.get("_exporter")
	if is_instance_valid(current) and current.is_running():clear_preview();return
	clear_export()
	var camera: Camera3D = found.main_camera()
	if not is_instance_valid(camera):return
	var view := camera.get_viewport()
	if not is_instance_valid(preview):preview = LOSS.new();add_child(preview);preview.panel.mouse_filter = Control.MOUSE_FILTER_IGNORE;preview.custom_viewport = view
	var loss := HISTORY.loss_at(found.get("_track"),found.replay_time())
	preview.render_recorded_loss(loss.active,loss.age,Vector2(view.get_visible_rect().size))
func clear_preview() -> void:
	if is_instance_valid(preview):
		preview.hide();preview.custom_viewport = get_viewport();preview.queue_free()
	preview = null
func clear_export() -> void:
	if is_instance_valid(readiness):
		if is_instance_valid(exporter):
			if exporter.get("_camera_effect")==readiness:exporter.set("_camera_effect",readiness.camera_effect)
			if exporter.get("_replay")==readiness:exporter.set("_replay",readiness.replay_source)
		readiness.queue_free()
	readiness = null;exporter = null
	if is_instance_valid(export_loss):export_loss.hide();export_loss.custom_viewport = get_viewport();export_loss.queue_free()
	export_loss = null;frame = null
func detach_replay() -> void:
	clear_preview();clear_export();preview_audio.release()
	if is_instance_valid(toggle):toggle.queue_free()
	if is_instance_valid(error_label):error_label.queue_free()
	toggle = null;error_label = null;replay = null;restored_track_id = 0;sound_exporter = null
func shutdown() -> void:
	if not running:return
	running = false;set_process(false);set_physics_process(false)
	if get_tree().node_added.is_connected(node_added):get_tree().node_added.disconnect(node_added)
	if RenderingServer.frame_pre_draw.is_connected(before_draw):RenderingServer.frame_pre_draw.disconnect(before_draw)
	var scene := main_scene()
	if scene!=null and not is_instance_valid(current_replay()):
		var recorder: Object = controller.property(scene,"replay_recorder")
		HISTORY.stamp_audio(recorder,false,0.0)
		if not has_vision():HISTORY.stamp(recorder,0)
	detach_replay()
func _exit_tree() -> void:shutdown()
