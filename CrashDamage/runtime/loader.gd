extends Node
const VERSION := "0.1.1-beta"
var controller: Node
var overlay: CanvasLayer
var previous_mouse := Input.MOUSE_MODE_VISIBLE
var previous_paused := false
var previous_tree_paused := false
var previous_process := Node.PROCESS_MODE_INHERIT
var previous_focus: Control
var open_scene: Node
var options: Control
var back_button: Button
var menu_button: Button
var last_scene: Node
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if get_tree().get_first_node_in_group("zone_collision_video_loss")!=null:
		fail("Another collision mod is already active. Remove the duplicate installation.");return
	var gs := get_node_or_null("/root/ZGamestate")
	if gs==null or get_node_or_null("/root/ZSettings")==null or not gs.has_method("set_paused") or not ResourceLoader.exists("res://ingame/osd_font.gd") or not ResourceLoader.exists("res://ingame/replay/replay_sound.gd"):
		fail("This game build does not expose the required The Zone interfaces. Crash & Damage has stayed disabled.");return
	var script = load(get_script().resource_path.get_base_dir().path_join("modules/realistic_collisions/mod.gd"))
	if script==null:fail("Crash & Damage could not load. Reinstall the complete package.");return
	controller = script.new()
	controller.settings_path = "user://mods/crash_damage/settings.cfg"
	var issue: String = controller.prepare()
	if not issue.is_empty():controller.free();controller = null;fail(issue);return
	controller.name = "CrashDamageController"
	add_child(controller)
	print("[Crash & Damage] ",VERSION," · F9 opens settings · ",ProjectSettings.globalize_path(controller.settings_path))
func fail(message: String) -> void:
	push_warning("Crash & Damage: "+message)
	call_deferred("show_error",message)
func show_error(message: String) -> void:
	var dialog := AcceptDialog.new();dialog.title = "Crash & Damage";dialog.dialog_text = message;dialog.min_size = Vector2i(320,100);add_child(dialog);dialog.popup_centered()
func _process(_dt: float) -> void:
	var scene := get_tree().current_scene
	if is_instance_valid(open_scene) and scene!=open_scene:close_options(false)
	if scene==last_scene:return
	last_scene = scene
	if not is_instance_valid(scene) or not is_instance_valid(controller):return
	if scene.scene_file_path!="res://menus/title_screen.tscn":return
	var buttons := scene.get_node_or_null("CanvasLayer/TitleHome/VBoxContainer2/ButtonContainer")
	if buttons==null:return
	menu_button = Button.new();menu_button.text = "Crash & Damage";menu_button.custom_minimum_size = Vector2(208,40);buttons.add_child(menu_button);menu_button.pressed.connect(open_options)
func open_options() -> void:
	if is_instance_valid(overlay) or not is_instance_valid(controller):return
	open_scene = get_tree().current_scene
	previous_mouse = controller.recovery_mouse if controller.owns_mouse else Input.mouse_mode;previous_focus = get_viewport().gui_get_focus_owner()
	previous_tree_paused = get_tree().paused
	var gs := get_node("/root/ZGamestate")
	previous_paused = bool(gs.get("is_paused"));gs.set_paused(true)
	if is_instance_valid(open_scene):
		previous_process = open_scene.process_mode;open_scene.process_mode = Node.PROCESS_MODE_DISABLED
		open_scene.tree_exiting.connect(scene_exiting,CONNECT_ONE_SHOT)
	get_tree().paused = true;Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	overlay = CanvasLayer.new();overlay.layer = 150;add_child(overlay)
	var shade := ColorRect.new();shade.color = Color(0,0,0,0.8);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);overlay.add_child(shade)
	var center := CenterContainer.new();center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);shade.add_child(center)
	var panel := PanelContainer.new();center.add_child(panel)
	var margin := MarginContainer.new();for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,16)
	panel.add_child(margin)
	var outer := VBoxContainer.new();outer.add_theme_constant_override("separation",12);margin.add_child(outer)
	var scroll := ScrollContainer.new();scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var size := get_viewport().get_visible_rect().size;scroll.custom_minimum_size = Vector2(minf(380,maxf(300,size.x-64)),maxf(160,minf(600,size.y-120)));outer.add_child(scroll)
	var column := VBoxContainer.new();column.size_flags_horizontal = Control.SIZE_EXPAND_FILL;scroll.add_child(column)
	options = controller.create_panel();column.add_child(options)
	var close := Button.new();close.text = "Back · F9 / Escape";close.custom_minimum_size.y = 42;outer.add_child(close);back_button = close;close.pressed.connect(close_options)
	options.choice.grab_focus()
func scene_exiting() -> void:close_options(false)
func close_options(restore: bool = true) -> void:
	if not is_instance_valid(overlay):return
	overlay.hide();overlay.queue_free();overlay = null;options = null
	get_tree().paused = previous_tree_paused
	if is_instance_valid(open_scene):
		if open_scene.tree_exiting.is_connected(scene_exiting):open_scene.tree_exiting.disconnect(scene_exiting)
		if restore and get_tree().current_scene==open_scene:
			open_scene.process_mode = previous_process
			get_node("/root/ZGamestate").set_paused(previous_paused)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if controller.recovering and controller.show_help else previous_mouse
			if is_instance_valid(previous_focus):previous_focus.grab_focus()
	open_scene = null
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F9:
			if is_instance_valid(overlay):close_options()
			else:open_options()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(overlay) and event.keycode==KEY_ESCAPE:close_options();get_viewport().set_input_as_handled()
func _unhandled_input(_event: InputEvent) -> void:
	if is_instance_valid(overlay):get_viewport().set_input_as_handled()
func _exit_tree() -> void:
	close_options()
	if is_instance_valid(controller):controller.shutdown()
