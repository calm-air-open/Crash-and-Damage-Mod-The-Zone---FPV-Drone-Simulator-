extends RefCounted
# Game tuning in SI units; not measured airframe fracture limits.
const MODES := ["durability","instant"]
const INSTANT_DELTA_V := 0.025
const SEPARATE_SECONDS := 0.12
var sensitivity := 50.0
var clock := 0.0
var stress := 0.0
var disabled := false
var previous_velocity := Vector3.ZERO
var previous_angular := Vector3.ZERO
var have_motion := false
var episodes := {}
var last_event := {}
func clear_motion() -> void:
	have_motion = false;episodes.clear();last_event.clear()
func reset() -> void:
	clear_motion();clock = 0.0;stress = 0.0;disabled = false
func observe(state: PhysicsDirectBodyState3D,body: RigidBody3D,delta: float,armed: bool = true,mode: String = "durability",ignored: Object = null, ignored_bodies: Array = []) -> bool:
	var samples := []
	for i in state.get_contact_count():
		var collider: Object = state.get_contact_collider_object(i)
		if collider==ignored or collider in ignored_bodies or not collider is PhysicsBody3D:continue
		# Engine contact normals/positions are in world coordinates (verified against
		# a rotated native rigid body in the isolated contact fixture).
		var normal := state.get_contact_local_normal(i).normalized()
		var point := state.get_contact_local_position(i)
		var before := previous_velocity+previous_angular.cross(point-body.global_position-state.center_of_mass) if have_motion else body.linear_velocity
		var relative := before-state.get_contact_collider_velocity_at_position(i)
		samples.append({"id":"%d:%d:%d:%d" % [collider.get_instance_id(),roundi(normal.x*2),roundi(normal.y*2),roundi(normal.z*2)],"normal":normal,"closing":maxf(0.0,-relative.dot(normal)),"tangent":(relative-normal*relative.dot(normal)).length(),"delta_v":state.get_contact_impulse(i).length()/maxf(body.mass,0.001)})
	var result := assess(delta,body.global_basis.y.dot(Vector3.UP),body.angular_velocity.length(),samples,armed,mode)
	previous_velocity = body.linear_velocity;previous_angular = body.angular_velocity;have_motion = true
	return result
func assess(delta: float,upright: float,spin: float,samples: Array,armed: bool = true,mode: String = "durability") -> bool:
	if not is_finite(delta) or delta<0.0:return disabled
	clock += delta;last_event.clear()
	if sensitivity <= 0.0:return false
	var grouped := {}
	for sample in samples:
		var id := str(sample.id)
		if not grouped.has(id):grouped[id] = {"delta_v":0.0,"peak_delta_v":0.0,"closing":0.0,"tangent":0.0,"floor":false}
		var hit: Dictionary = grouped[id]
		hit.delta_v += maxf(0.0,float(sample.delta_v));hit.peak_delta_v = maxf(hit.peak_delta_v,float(sample.delta_v))
		hit.closing = maxf(hit.closing,float(sample.closing));hit.tangent = maxf(hit.tangent,float(sample.tangent));hit.floor = hit.floor or sample.normal.y>0.65
	for id in episodes.keys():
		if clock-float(episodes[id].last)>SEPARATE_SECONDS:episodes.erase(id)
	for id in grouped:
		var hit: Dictionary = grouped[id]
		# Scale both single-hit resistance and accumulated damage monotonically.
		# 50 preserves existing tuning; 100 selects the original impact trigger.
		var resistance := pow(2.0,(50.0-sensitivity)/25.0) if sensitivity<=50 else maxf(0.005,pow((100.0-sensitivity)/50.0,1.5))
		var safe_landing: bool = hit.floor and upright>=cos(deg_to_rad(30.0)) and spin<=3.0 and hit.closing<=1.8*resistance and hit.tangent<=3.0*resistance and hit.delta_v<=3.0*resistance
		var severity: float = maxf(hit.closing,hit.delta_v*0.65)/resistance
		var critical := 6.0 if hit.floor and upright>0.7 else 5.0
		if hit.floor and upright<0.35:critical = 2.5
		var damage := 0.0 if safe_landing or severity<=2.0 else pow((severity-2.0)/4.0,2)
		if not episodes.has(id):episodes[id] = {"last":clock,"damage":0.0}
		var episode: Dictionary = episodes[id];episode.last = clock
		if not armed:episode.damage = maxf(episode.damage,damage);continue
		if sensitivity>=100.0:
			disabled = true
		elif mode=="instant":
			if hit.peak_delta_v>INSTANT_DELTA_V:disabled = true
		else:
			# A sustained contact is one impact. Add only increased impact energy,
			# so support force/scraping cannot consume durability every physics tick.
			stress = minf(1.0,stress+maxf(0.0,damage-float(episode.damage)))
			if not safe_landing and (severity>=critical or stress>=1.0):disabled = true
		episode.damage = maxf(episode.damage,damage)
		last_event = {"safe_landing":safe_landing,"severity":severity,"stress":stress,"disabled":disabled}
	return disabled
