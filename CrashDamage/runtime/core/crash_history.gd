extends RefCounted
const FIELD := "zone_vision_mode"
const LOSS := "zone_collision_loss"
const STARTED := "zone_collision_started_unix"
const CAPTION := "zone_loss_caption"
const TARGET := "zone_target_position"
static func valid_caption(value) -> String:
	return value if value is String and value in ["CONNECTION LOST","TARGET HIT","TARGET MISSED"] else "CONNECTION LOST"

static func valid_target(value) -> Array:
	if not value is Array or value.size() != 3:return []
	for axis in value:
		if not (axis is float or axis is int) or not is_finite(float(axis)) or absf(float(axis)) > 1000000.0:return []
	return [float(value[0]),float(value[1]),float(value[2])]

static func valid_mode(value) -> int:
	if not (value is int or value is float):return 0
	if not is_finite(float(value)) or float(value) != floorf(float(value)):return 0
	return int(value) if int(value) >= 0 and int(value) <= 4 else 0

static func stamp(recorder: Object, mode: int, loss: bool = false, age: float = 0.0, target: Array = [], caption: String = "CONNECTION LOST") -> void:
	if not is_instance_valid(recorder) or recorder.sample_count() == 0:return
	var history: Array = recorder.get("_settings")
	if history.is_empty():return
	var serial: int = recorder.get("_serial")
	var index := serial - 1
	var oldest: int = serial - recorder.sample_count()
	while history.size() > 1 and int(history[1][0]) <= oldest:history.pop_front()
	var last: Array = history[-1]
	var settings: Dictionary = last[1]
	if not settings.has(FIELD):
		settings[FIELD] = mode if int(last[0]) == index else 0
	if not settings.has(LOSS):settings[LOSS] = false
	if not settings.has(TARGET):settings[TARGET] = valid_target(target) if int(last[0]) == index else []
	if not settings.has(CAPTION):settings[CAPTION] = "CONNECTION LOST"
	target = valid_target(target)
	caption = valid_caption(caption)
	var phase_changed := false
	var recorded := 0.0
	if loss:
		var unix: PackedFloat64Array = recorder.get("_unix")
		var head: int = recorder.get("_head")
		recorded = unix[(head-1+unix.size())%unix.size()]
		phase_changed = absf(recorded-float(settings.get(STARTED,0.0))-maxf(age,0.0)) > 0.15
	if valid_mode(settings[FIELD]) == mode and settings[LOSS] == loss and not phase_changed and valid_target(settings[TARGET]) == target and valid_caption(settings[CAPTION]) == caption:return
	var next := settings if int(last[0]) == index else settings.duplicate()
	next[FIELD] = mode
	if loss and (settings.get(LOSS,false) != true or phase_changed or valid_caption(settings[CAPTION]) != caption):next[STARTED] = recorded - maxf(age,0.0)
	next[LOSS] = loss
	next[TARGET] = target
	next[CAPTION] = caption
	if int(last[0]) != index:history.append([index,next])

static func mode_at(track: Object, time: float) -> int:
	if not is_instance_valid(track):return 0
	var settings = track.settings_at(time)
	return valid_mode(settings.get(FIELD,0)) if settings is Dictionary else 0

static func restore_file_metadata(path: String, settings: Array) -> void:
	# Native replay validation intentionally drops unknown fields. Read our optional
	# field from the bounded JSON header, then merge only into validated snapshots.
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() < 17:return
	if file.get_8() != 1:return
	var start := file.get_32()
	var end := file.get_32()
	if start < 17 or end < start or end > file.get_length() or end-start > 4*1024*1024:return
	file.seek(start)
	var header = JSON.parse_string(file.get_buffer(end-start).get_string_from_utf8())
	if not header is Dictionary or not header.get("vehicles") is Array:return
	var samples = header.get("samples",0)
	if not (samples is float or samples is int) or not is_finite(float(samples)) or float(samples)<1 or float(samples)>50000000:return
	var by_index := {}
	for entry in header.vehicles:
		if entry is Array and entry.size() == 2 and (entry[0] is int or entry[0] is float) and entry[1] is Dictionary:
			if not is_finite(float(entry[0])) or float(entry[0])!=floorf(float(entry[0])) or int(entry[0])<0 or int(entry[0])>=int(samples):continue
			var meta := {}
			if entry[1].get("zone_crash_audio_loss") is bool:meta["zone_crash_audio_loss"] = entry[1]["zone_crash_audio_loss"]
			var audio_started = entry[1].get("zone_crash_audio_started")
			if (audio_started is float or audio_started is int) and is_finite(float(audio_started)) and float(audio_started)>=0:meta["zone_crash_audio_started"] = float(audio_started)
			if entry[1].has(TARGET):meta[TARGET] = valid_target(entry[1][TARGET])
			if entry[1].has(CAPTION):meta[CAPTION] = valid_caption(entry[1][CAPTION])
			if entry[1].has(FIELD):meta[FIELD] = valid_mode(entry[1][FIELD])
			if entry[1].get(LOSS) is bool:meta[LOSS] = entry[1][LOSS]
			var started = entry[1].get(STARTED)
			if (started is float or started is int) and is_finite(float(started)) and float(started) >= 0 and float(started) <= 1000000000000.0:meta[STARTED] = float(started)
			by_index[int(entry[0])] = meta
	# Native validation can discard snapshots whose native fields are identical.
	# Recreate only metadata boundaries, based on already validated native settings.
	if settings.is_empty():return
	var indices := by_index.keys();indices.sort()
	for index in indices:
		var meta: Dictionary = by_index[index]
		if meta.is_empty():continue
		var base: Dictionary = settings[0][1]
		var existing := -1
		for i in settings.size():
			if int(settings[i][0])<=int(index):base = settings[i][1]
			if int(settings[i][0])==int(index):existing = i;break
		if existing>=0:settings[existing][1].merge(meta,true)
		else:
			var restored := base.duplicate();restored.merge(meta,true);settings.append([int(index),restored])
			settings.sort_custom(func(a,b):return int(a[0])<int(b[0]))

static func loss_at(track: Object, time: float) -> Dictionary:
	var off := {"active":false,"age":0.0,"caption":"CONNECTION LOST"}
	if not is_instance_valid(track):return off
	var settings = track.settings_at(time)
	if not settings is Dictionary or settings.get(LOSS) != true:return off
	var unix: PackedFloat64Array = track.get("unix")
	var times: PackedFloat64Array = track.get("times")
	var index: int = track.index_at(time)
	if index < 0 or index >= unix.size() or index >= times.size():return off
	var started = settings.get(STARTED)
	if not (started is float or started is int) or not is_finite(float(started)):return off
	return {"active":true,"age":maxf(0.0,unix[index]+time-times[index]-float(started)),"caption":valid_caption(settings.get(CAPTION))}

static func target_at(track: Object, time: float) -> Array:
	if not is_instance_valid(track):return []
	var settings = track.settings_at(time)
	return valid_target(settings.get(TARGET)) if settings is Dictionary else []

# Audio failure is distinct from optional visual static / Hunt result captions.
static func stamp_audio(recorder: Object, active: bool, age: float) -> void:
	if not is_instance_valid(recorder) or recorder.sample_count()==0:return
	var history: Array = recorder.get("_settings")
	if history.is_empty():return
	var index: int = recorder.get("_serial")-1
	var last: Array = history[-1]
	var settings: Dictionary = last[1]
	var unix: PackedFloat64Array = recorder.get("_unix")
	var head: int = recorder.get("_head")
	var start: float = unix[(head-1+unix.size())%unix.size()]-maxf(age,0.0)
	if settings.get("zone_crash_audio_loss",false)==active and (not active or absf(start-float(settings.get("zone_crash_audio_started",0.0)))<0.15):return
	var next := settings if int(last[0])==index else settings.duplicate()
	next["zone_crash_audio_loss"] = active
	if active:next["zone_crash_audio_started"] = start
	if int(last[0])!=index:history.append([index,next])
static func audio_loss_at(track: Object, time: float) -> Dictionary:
	var off := {"active":false,"age":0.0}
	if not is_instance_valid(track):return off
	var settings = track.settings_at(time)
	if not settings is Dictionary or not settings.get("zone_crash_audio_loss",false):return off
	var unix: PackedFloat64Array = track.get("unix")
	var times: PackedFloat64Array = track.get("times")
	var i: int = track.index_at(time)
	var start = settings.get("zone_crash_audio_started")
	if i<0 or i>=unix.size() or i>=times.size() or not (start is float or start is int) or not is_finite(float(start)):return off
	return {"active":true,"age":maxf(0.0,unix[i]+time-times[i]-float(start))}
