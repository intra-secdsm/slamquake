class_name Entrance
extends Node
## Ring entrances before the bell: each side in turn appears on the stage to their theme
## with pyro and their name on the titantron, walks down the ramp and the aisle, and
## rolls into the ring (a tag partner climbs up to wait on the apron). Any button skips.

signal finished

const WALK := 2.3
# Beats per minute of the entrance tracks in tools/synth_music.py.
const BPM := {
	"theme_thunder": 132, "theme_zip": 148, "theme_bruno": 84, "theme_quetzal": 150,
	"theme_silas": 112, "theme_kai": 165, "theme_overclock": 132, "theme_nova": 140,
	"theme_anthem": 128, "theme_groove": 95, "theme_grunge": 108, "theme_roxy": 156,
	"theme_midnight": 78,
	"theme_vesper": 72, "theme_foundry": 116, "theme_frost": 138,
}

var match_node: Match
var _skipped := false
var _age := 0.0
var _pyro: Pyro
var _light: SpotLight3D
var _centre: Node3D        # keeps the hard cam framing the ring, not just one wrestler


func run() -> void:
	var m := match_node
	var sides: Array = []
	for team in [1, 0]:
		var members := m.wrestlers.filter(func(w: Wrestler) -> bool: return w.team == team)
		sides.append(members)
	# Hold the defending side for the second introduction, regardless of player slot.
	if _champions(sides[0]) != "" and _champions(sides[1]) == "":
		sides.reverse()
	for w in m.wrestlers:
		w._enter(Wrestler.State.ENTRANCE)
		w.global_position = Vector3(0, -20, -20)         # backstage until it's their turn
	m.hud.show_bars(false)
	m.referee.wrestlers = []
	m.referee.global_position = Vector3(2.3, Ring.canvas_height(), -2.3)
	m.referee.rotation.y = PI * 0.75
	_centre = Node3D.new()
	add_child(_centre)
	_centre.position = Vector3(0, Ring.canvas_height(), 0.5)
	for members in sides:
		if _skipped:
			break
		await _side(members)
	_place_everyone()
	m.hud.show_bars(true)
	m.hud.hide_name_card(true)
	_clear_stage()
	m.camera.targets.assign(m.wrestlers)
	m.camera.follow(null)
	m.referee.wrestlers = m.wrestlers
	set_process(false)    # after the bell the first button belongs to the wrestler
	finished.emit()


func _process(delta: float) -> void:
	if get_tree().paused:
		return      # pausable anyway; pause menu input must not age or skip the walk
	_age += delta
	# ignore the first moment so the button that started the match doesn't also skip this
	if not _skipped and _age > 0.6 and _any_button():
		_skipped = true
		InputRouter.swallow_held()      # the button that skipped this is not a move at the bell
		AudioDirector.play_music("", 0.4)


func _any_button() -> bool:
	for slot in InputRouter.SLOTS:
		if InputRouter.any_pressed(slot):
			return true
	return false


# A singles champion and a random partner are not the tag champions.
func _champions(members: Array) -> String:
	var kind := 2 if members.size() == 2 else 1
	for w: Wrestler in members:
		var id: String = Roster.get_entry(_roster_index(w))["id"]
		if GameState.belts.get(id, 0) != kind:
			return ""
	return "TAG TEAM CHAMPIONS" if kind == 2 else "WORLD HEAVYWEIGHT CHAMPION"


func _clear_stage() -> void:
	if is_instance_valid(_pyro):
		_pyro.queue_free()
		_pyro = null
	if _light:
		_light.queue_free()
		_light = null


func _side(members: Array) -> void:
	var m := match_node
	var lead: Wrestler = members[0]
	var entry := Roster.get_entry(_roster_index(lead))
	var names := " & ".join(members.map(func(w: Wrestler) -> String: return w.display_name.to_upper()))
	var color: Color = entry.get("color", Color("ff2bd6"))
	var pyro: String = DevTools.get_arg("pyro", entry.get("pyro", "classic"))   # dev: --pyro=style
	var title := _champions(members)
	var champion := title != ""
	var accent := EntranceCard.GOLD if champion else color
	var theme: String = entry.get("theme", "theme_thunder")
	var beat := 60.0 / float(BPM.get(theme, 120))
	# The first beat is the pose. Launch the stage effects on beat two and
	# start walking on the first beat after the last burst.
	var hold := beat * ceilf(Pyro.show_time(pyro) / beat)
	if champion:
		hold += beat
	m.arena.titantron.show_text(names, title, color, accent.lerp(Color.WHITE, 0.4), entry.get("motif", "grid"))
	AudioDirector.play_music(theme, 0.18, true, 0.0, true)
	var stage := Arena.stage_point()
	for i in members.size():
		var w: Wrestler = members[i]
		w.global_position = stage + Vector3((i - (members.size() - 1) * 0.5) * 1.2, 0, 0)
		w._face(Vector3.BACK, 0.0, true)
		w.entrance_pose(w.move_for("taunt"))
	m.camera.follow(lead, beat + hold, members[1] if members.size() > 1 else null)
	_light = SpotLight3D.new()
	add_child(_light)
	_light.look_at_from_position(stage + Vector3(-1.5, 4.3, 4.0), stage + Vector3.UP)
	_light.light_color = accent.lerp(Color.WHITE, 0.66)
	_light.spot_range = 11.0
	_light.spot_angle = 24.0
	_light.light_volumetric_fog_energy = 0.32
	_light.light_energy = 2.0
	if await _wait(beat):
		return
	var subtitle: String = entry.get("tagline", "") if members.size() == 1 else "TAG TEAM"
	if subtitle.is_empty():
		subtitle = Roster.THEME_NAMES.get(theme, "SLAMQUAKE!").to_upper()
	m.hud.name_card(names, title if champion else subtitle, color, champion)
	_pyro = Pyro.fire(self, stage + Vector3(0, 0, 1.0), color, pyro)
	_light.light_energy = 2.0 if Settings.reduce_flashes else 14.0
	_light.create_tween().tween_property(_light, "light_energy", 6.0, beat)
	m.excite(0.5, 0.8)
	if await _wait(hold):
		return
	# walk the path together, side by side
	var targets: Array[Array] = []
	for i in members.size():
		var w: Wrestler = members[i]
		var off := (i - (members.size() - 1) * 0.5) * 1.0
		var front := float(Ring.spec()["arena"]["stage_front"])
		var gap := float(Ring.spec()["barricade_half"])
		targets.append([
			Vector3(off, Arena.path_height(-front), -front + 0.2),
			Vector3(off * 0.8, 0, Arena.ramp_bottom().z),
			Vector3(off * 0.6, 0, -gap - 0.3),
			_floor_spot(w),
		])
	var leg := [0, 0]
	leg.resize(members.size())
	leg.fill(0)
	while true:
		var done := true
		for i in members.size():
			var w: Wrestler = members[i]
			if leg[i] >= targets[i].size():
				continue
			done = false
			var to: Vector3 = targets[i][leg[i]]
			# the process-frame signal below fires while paused too; only unpaused frames
			# may move the walk (issue #18)
			var frame := 0.0 if get_tree().paused else get_process_delta_time()
			if w.entrance_walk(to, WALK, frame):
				leg[i] += 1
				if i == 0 and leg[i] == 2:
					m.hud.hide_name_card()
				if i == 0 and leg[i] == 3:
					_clear_stage()
					# through the barricade: cut to the hard cam framing just this side
					m.camera.targets.assign(members + [_centre])
					m.camera.follow(null)
		if _light:
			_light.position.z = lead.global_position.z + 4.0
			_light.position.y = lead.global_position.y + 4.3
		if done:
			break
		if await _wait(0.0):
			return
	# into the ring (or onto the apron)
	for w: Wrestler in members:
		if w.legal or w.teammate == null:
			w._face(Vector3(0, 0, 1) if w.global_position.z < 0 else Vector3(0, 0, -1), 0.0, true)
			w.roll_in()
		else:
			w.climb_to_apron()
	if await _wait(1.4):
		return
	for w: Wrestler in members:
		# whoever rolled in (it ends in ENTRANCE, still ours to direct) walks to the start spot
		if w.state in [Wrestler.State.ENTRANCE, Wrestler.State.IDLE]:
			w._enter(Wrestler.State.ENTRANCE)
			while not w.entrance_walk(_start_spot(w), WALK, 0.0 if get_tree().paused else get_process_delta_time()):
				if await _wait(0.0):
					return
			w._face(Vector3(-signf(w.global_position.x), 0, 0), 0.0, true)
			w.entrance_pose("idle")
	m.camera.follow(null)
	if await _wait(0.6):
		return


## Wait (seconds; 0 = one frame). Returns true if the entrances were skipped.
## The process-frame signal fires while the match is paused too, so only unpaused
## time counts against the wait (issue #18).
func _wait(seconds: float) -> bool:
	if seconds <= 0.0:
		await get_tree().process_frame
	else:
		var t := 0.0
		while t < seconds and not _skipped:
			await get_tree().process_frame
			if not get_tree().paused:
				t += get_process_delta_time()
	return _skipped


func _floor_spot(w: Wrestler) -> Vector3:
	var ph := float(Ring.spec()["post_half"])
	if w.teammate and not w.legal:
		return Vector3(w.apron_spot.x, 0, w.apron_spot.z - w._root_dist("enter_ring"))
	var x := -1.5 if w.team == 0 else 1.5
	return Vector3(x, 0, -(ph - Wrestler.ROPE_MARGIN + w._root_dist("enter_ring")))


func _start_spot(w: Wrestler) -> Vector3:
	var spot: Vector3 = Match.START_SPOTS[w.team % 2]
	return spot + Vector3.UP * Ring.canvas_height()


func _roster_index(w: Wrestler) -> int:
	return int(w.get_meta("roster", 0))


## Skipped (or done): everyone straight to their places.
func _place_everyone() -> void:
	for w in match_node.wrestlers:
		if w.teammate and not w.legal:
			w.global_position = w.apron_spot
			w._enter(Wrestler.State.APRON)
		else:
			w.global_position = _start_spot(w)
			w.rotation.y = atan2(-w.global_position.x, -w.global_position.z)
			w._set_solid(true)
			w._enter(Wrestler.State.IDLE)
		w.outside = false
		w.forget_inputs()       # anything pressed during the entrance (to skip it, say)
