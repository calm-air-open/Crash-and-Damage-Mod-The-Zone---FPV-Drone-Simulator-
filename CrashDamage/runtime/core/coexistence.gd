extends RefCounted
# Observe the documented loader API only; do not alter foreign nodes/settings.
static func loader(context: Node) -> Node:
	if not context.is_inside_tree():return null
	var node := context.get_node_or_null("/root/ZoneMods")
	return node if is_instance_valid(node) and node.has_method("get_mod") and node.has_method("get_mods") else null
static func native_reset_required(context: Node) -> bool:
	var core := loader(context)
	return core!=null and (is_instance_valid(core.get_mod("prop_damage")) or is_instance_valid(core.get_mod("battery_sag")))
static func editing(context: Node) -> bool:
	if not context.is_inside_tree():return false
	var focus := context.get_viewport().gui_get_focus_owner()
	return is_instance_valid(focus) and focus.is_visible_in_tree() and (focus is LineEdit or focus is TextEdit)
static func settings_hotkey() -> int:
	var cfg := ConfigFile.new()
	var path := OS.get_executable_path().get_base_dir().path_join("mod_settings/settings.cfg")
	if cfg.load(path)!=OK:return KEY_F9
	var key := OS.find_keycode_from_string(str(cfg.get_value("mod_settings","hotkey","F9")))
	return KEY_F9 if key==KEY_NONE else key
static func safe_hotkey(context: Node, requested: int) -> int:
	var core := loader(context)
	if core==null or not is_instance_valid(core.get_mod("mod_settings")):return requested
	var foreign_key := settings_hotkey()
	if requested!=foreign_key:return requested
	for candidate in [KEY_F10,KEY_F11,KEY_F12]:
		if candidate!=foreign_key:return candidate
	return KEY_F10
