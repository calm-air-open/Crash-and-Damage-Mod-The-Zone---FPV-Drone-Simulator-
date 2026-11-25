extends RefCounted
const HISTORY = preload("crash_history.gd")
const AUDIO = preload("crash_audio.gd")
var native_thread: Thread
var cancelled: Array
var path := ""
var track: Object
var from := 0.0
func run() -> Error:
	var error: Error = native_thread.wait_to_finish()
	if error!=OK or cancelled[0]:return ERR_SKIP if cancelled[0] else error
	return apply_wav(path,track,from,cancelled)
# Process only the native pilot PCM, before spatial propagation or NPC mixing.
# Bounded blocks keep multi-minute exports from allocating the full audio file.
static func apply_wav(file_path: String, recording: Object, start: float, cancel: Array) -> Error:
	if cancel[0]:return ERR_SKIP
	if not is_instance_valid(recording):return ERR_INVALID_DATA
	# Keep recordings without crash-audio events on the original export path.
	var has_failure := false
	for snapshot in recording.get("settings"):
		if snapshot[1].get("zone_crash_audio_loss",false)==true:has_failure = true;break
	if not has_failure:return OK
	var file := FileAccess.open(file_path,FileAccess.READ_WRITE)
	if file==null:return ERR_CANT_OPEN
	var header := file.get_buffer(44)
	if header.size()!=44 or header.slice(0,4).get_string_from_ascii()!="RIFF" or header.slice(8,16).get_string_from_ascii()!="WAVEfmt " or header.decode_u32(16)!=16 or header.decode_u16(20)!=1 or header.decode_u16(22)!=2 or header.decode_u32(24)!=48000 or header.decode_u16(34)!=16 or header.slice(36,40).get_string_from_ascii()!="data" or file.get_length()!=44+header.decode_u32(40):return ERR_INVALID_DATA
	var frames := int(header.decode_u32(40))/4
	for first in range(0,frames,1024):
		if cancel[0]:return ERR_SKIP
		var count := mini(1024,frames-first);var position := 44+first*4
		file.seek(position);var data := file.get_buffer(count*4)
		if data.size()!=count*4:return ERR_FILE_CORRUPT
		for i in count:
			var gain := AUDIO.gain_at(HISTORY.audio_loss_at(recording,start+float(first+i)/48000.0))
			if gain>=1.0:continue
			data.encode_s16(i*4,roundi(float(data.decode_s16(i*4))*gain));data.encode_s16(i*4+2,roundi(float(data.decode_s16(i*4+2))*gain))
		file.seek(position);file.store_buffer(data)
	var error := file.get_error();file.close();return error
