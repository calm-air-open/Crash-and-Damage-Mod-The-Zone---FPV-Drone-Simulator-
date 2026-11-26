extends RefCounted
# Pause only the pilot voice. Never add/remove/move a bus or change its routing,
# gain, pitch or processing effects: foreign mods may cache bus indices.
const CUT := &"crash_damage_voice_cut"
var source: AudioStreamPlayer
var prior_paused := false
var owned := false
var restore_paused: Callable
static func is_cut(audio: AudioStreamPlayer) -> bool:
	return is_instance_valid(audio) and audio.has_meta(CUT)
static func effective_bus(audio: AudioStreamPlayer) -> StringName:return audio.bus
static func set_effective_bus(audio: AudioStreamPlayer, destination: StringName) -> void:audio.bus = destination
func attach(audio: AudioStreamPlayer) -> void:
	release();source = audio
func apply_gain(gain: float) -> void:
	if not is_instance_valid(source):return
	if gain>0.0:unmute();return
	if not owned:
		prior_paused = source.stream_paused
		owned = true
		source.set_meta(CUT,get_instance_id())
	source.stream_paused = true
func tick(_dt: float) -> void:apply_gain(0.0)
func unmute() -> void:
	if is_instance_valid(source) and owned and source.get_meta(CUT,0)==get_instance_id():
		# A native replay pause/checkbox remains authoritative when seeking out of static.
		if source.stream_paused:source.stream_paused = bool(restore_paused.call()) if restore_paused.is_valid() else prior_paused
		source.remove_meta(CUT)
	owned = false
func release() -> void:
	unmute();source = null
static func gain_at(loss: Dictionary) -> float:return 0.0 if loss.get("active",false) else 1.0
