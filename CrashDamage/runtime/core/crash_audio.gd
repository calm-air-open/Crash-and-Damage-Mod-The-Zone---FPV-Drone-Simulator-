extends RefCounted
# A source-only muted route cannot be undone by the native RPM/volume updater.
const ROUTE := &"crash_damage_muted_route"
var source: AudioStreamPlayer
var muted_bus: StringName = &""
static func is_cut(audio: AudioStreamPlayer) -> bool:
	if not is_instance_valid(audio) or not audio.has_meta(ROUTE):return false
	var route: Dictionary = audio.get_meta(ROUTE)
	return audio.bus==route.get("bus",&"") and AudioServer.get_bus_index(audio.bus)>=0
static func effective_bus(audio: AudioStreamPlayer) -> StringName:
	if is_cut(audio):return AudioServer.get_bus_send(AudioServer.get_bus_index(audio.bus))
	return audio.bus
static func set_effective_bus(audio: AudioStreamPlayer, destination: StringName) -> void:
	if is_cut(audio):
		# Keep the private mute after any newly appended acoustics bus.
		AudioServer.move_bus(AudioServer.get_bus_index(audio.bus),-1)
		AudioServer.set_bus_send(AudioServer.get_bus_index(audio.bus),destination)
	else:audio.bus = destination
func attach(audio: AudioStreamPlayer) -> void:
	release();source = audio
func apply_gain(gain: float) -> void:
	if not is_instance_valid(source):return
	if gain>0.0:
		unmute();return
	if muted_bus!=&"":
		# Another routing owner took over: do not restore its old destination.
		if source.bus!=muted_bus:unmute()
		else:return
	var destination := source.bus
	muted_bus = StringName("CrashDamageMute_"+str(get_instance_id()))
	AudioServer.add_bus()
	var index := AudioServer.bus_count-1
	AudioServer.set_bus_name(index,muted_bus)
	AudioServer.set_bus_send(index,destination)
	AudioServer.set_bus_mute(index,true)
	source.set_meta(ROUTE,{"bus":muted_bus})
	source.bus = muted_bus
func tick(_dt: float) -> void:apply_gain(0.0)
func unmute() -> void:
	if muted_bus==&"":return
	var index := AudioServer.get_bus_index(muted_bus)
	if is_instance_valid(source):
		if source.bus==muted_bus:
			var destination := AudioServer.get_bus_send(index) if index>=0 else &"Master"
			source.bus = destination if AudioServer.get_bus_index(destination)>=0 else &"Master"
		if source.has_meta(ROUTE) and source.get_meta(ROUTE).get("bus",&"")==muted_bus:source.remove_meta(ROUTE)
	if index>=0:AudioServer.remove_bus(index)
	muted_bus = &""
func release() -> void:
	unmute();source = null
static func gain_at(loss: Dictionary) -> float:
	return 0.0 if loss.get("active",false) else 1.0
