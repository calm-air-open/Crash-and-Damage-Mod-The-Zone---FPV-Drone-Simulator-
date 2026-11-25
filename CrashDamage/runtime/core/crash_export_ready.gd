extends Node
# Preserve the native camera's metering gate, while allowing a newly-created
# CanvasItem to submit its draw commands before the first captured frame.
var camera_effect: Node
var ready_after_frame := 0
func metering_done() -> bool:
	if Engine.get_process_frames() <= ready_after_frame:return false
	return not is_instance_valid(camera_effect) or camera_effect.metering_done()

# Native exporter poses the camera before 3D visibility/culling. Pose world
# markers at that same point; frame_pre_draw is too late for 3D transforms.
var replay_source: Object
var pose_world: Callable
func show_time(time: float) -> void:
	replay_source.show_time(time)
	if pose_world.is_valid():pose_world.call(time)
func main_camera() -> Camera3D:return replay_source.main_camera()
func track() -> Object:return replay_source.track()
