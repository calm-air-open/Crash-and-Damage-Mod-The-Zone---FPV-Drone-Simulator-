extends VBoxContainer
var controller: Node
var choice: HSlider
var detail: Label
var problem: Label
var guidance: CheckButton
var stick: CheckButton
func _ready() -> void:
	add_theme_constant_override("separation",12)
	var title := Label.new();title.text = "Crash & Damage";title.add_theme_font_size_override("font_size",26);add_child(title)
	var description := Label.new();description.text = "Crash sensitivity";add_child(description)
	choice = HSlider.new();choice.min_value = 0;choice.max_value = 100;choice.step = 1;choice.value = controller.pending_sensitivity;choice.custom_minimum_size = Vector2(300,36);choice.tooltip_text = "Left: no added damage. Right: failure on any detected impact after takeoff.";add_child(choice)
	var ends := HBoxContainer.new();var off := Label.new();off.text = "Off";off.size_flags_horizontal = Control.SIZE_EXPAND_FILL;ends.add_child(off);var any_hit := Label.new();any_hit.text = "Any impact";ends.add_child(any_hit);add_child(ends)
	detail = Label.new();detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART;add_child(detail)
	guidance = CheckButton.new();guidance.text = "Show reset guidance" if controller.native_reset_only() else "Show reset button";guidance.button_pressed = controller.show_help;add_child(guidance)
	stick = CheckButton.new();stick.text = "Stick movement resets drone";stick.button_pressed = controller.stick_recovery;stick.disabled = controller.native_reset_only();stick.tooltip_text = "Uses the selected controller's calibrated controls after a half-second guard.";add_child(stick)
	var hint := Label.new();hint.text = "Saved automatically. Sensitivity changes apply on the next drone reset.\n\nDamage persists until reset. Crash prop sound cuts immediately. R, your normal reset control, or the reset button starts a fresh drone. Escape opens the pause menu.\n\nGame-tuned damage; no individual component simulation.";
	if controller.native_reset_only():hint.text = "Saved automatically. Sensitivity changes apply on the next drone reset.\n\nCrash prop sound cuts immediately. Escape opens the pause menu. Game-tuned damage; no individual component simulation."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART;hint.custom_minimum_size.x = 300;add_child(hint)
	if controller.native_reset_only():
		var compatibility := Label.new();compatibility.text = "Prop/battery compatibility: resume flight, then use the game's R or controller reset. Custom reset buttons and stick continuation are disabled so their reset observers see the normal action. Their repair/refill preferences are unchanged.";compatibility.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART;add_child(compatibility)
	var defaults := Button.new();defaults.text = "Restore defaults";defaults.pressed.connect(func():choice.set_value_no_signal(50);guidance.set_pressed_no_signal(true);stick.set_pressed_no_signal(false);save());add_child(defaults)
	problem = Label.new();problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART;add_child(problem)
	choice.value_changed.connect(func(_value):save())
	guidance.toggled.connect(func(_value):save());stick.toggled.connect(func(_value):save())
	refresh()
func refresh() -> void:
	detail.text = "%d · %s" % [int(controller.pending_sensitivity),controller.sensitivity_label(controller.pending_sensitivity)]
	if not is_equal_approx(controller.sensitivity,controller.pending_sensitivity):detail.text += "
Pending next reset (current: %d)" % int(controller.sensitivity)
func save() -> void:
	problem.text = controller.save_preferences(choice.value,guidance.button_pressed,stick.button_pressed)
	choice.set_value_no_signal(controller.pending_sensitivity);guidance.set_pressed_no_signal(controller.show_help);stick.set_pressed_no_signal(controller.stick_recovery);refresh()
