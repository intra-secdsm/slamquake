extends Node
## Dev tool: stage environment situations for screenshots.
##   tools/screenshot.sh res://dev/env_shots.tscn out.png 90 --setup=chair|perch|table|outside|dive|finisher|reversal [--move=iron_drop]
##   --setup=stands [--venue=tv|gym|beach|underground|spectacular] [--roar]
##     --ring adds the ring
##   [--from=x,y,z --to=x,y,z --fov=DEGREES] places the camera in any setup, without the HUD
##   --setup=contact --contact-falls --contact=ropes|body|debris [--at=SECONDS]
##   --setup=springboard [--move=elbow|splash|crossbody]
##   --setup=cpu_springboard  a CPU walks to the ropes and catches an opponent who is getting up
##   [--venue=...] stages any setup in that arena
##   [--roster=A,B] picks the two wrestlers (Roster indices), e.g. for --setup=entrance
##   tools/screenshot.sh res://dev/env_shots.tscn out.png 900 --setup=move --move=<id> [--at=SECONDS] [--cam=side|front|match]
##     performs any moveset move, finisher or taunt (see Movesets); --at pauses that long after the
##     move starts and takes the screenshot there. tools/move_sheet.sh makes a contact sheet of these.
##   godot --path game --fixed-fps 60 -- --scene=res://dev/env_shots.tscn --screenshot=out.png --frames=900
##     --setup=exit|climb --at=SECONDS [--height=0.88]  roll out / climb, frozen at that clip time
##   [--height=H] resizes the first wrestler in any setup

class Hold:
	extends WrestlerController
	var hold_move := Vector3.ZERO
	var hold_run := false
	var press := ""

	func update(_w: Wrestler, _d: float) -> void:
		clear_one_shots()
		move = hold_move
		run_held = hold_run
		match press:
			"punch": punch = true
			"kick": kick = true
			"grapple": grapple = true
			"taunt": taunt = true
			"block": block_pressed = true
		press = ""

var m: Match
var _cam: Camera3D
var _cam_subjects: Array[Wrestler] = []
var _cam_side := 1.0


func _ready() -> void:
	if DevTools.get_arg("setup") == "stands":
		var venue := DevTools.get_arg("venue", "tv")
		if not Venues.NAMES.has(venue):
			venue = "tv"
		add_child(ArenaLighting.new(venue))
		var arena := Arena.new(venue)
		add_child(arena)
		arena.heat = 0.5
		var camera := Camera3D.new()
		add_child(camera)
		camera.fov = float(DevTools.get_arg("fov", "42"))
		camera.look_at_from_position(_point("from", Vector3(4, 2.15, -0.3)), _point("to", Vector3(9, 1.9, -1.6)))
		if DevTools.has_arg("ring"):
			add_child(Ring.new())
		if DevTools.has_arg("roar"):
			arena.crowd.react(Crowd.Reaction.ROAR)
		return
	if Venues.NAMES.has(DevTools.get_arg("venue", "")):
		GameState.exhibition_venue = DevTools.get_arg("venue")
	GameState.rules = "nodq"
	Settings.entrances = DevTools.get_arg("setup", "") == "entrance"
	GameState.match_entrants = [
		{"roster": 0, "control": "cpu", "slot": 0, "difficulty": 0},
		{"roster": 2, "control": "cpu", "slot": 1, "difficulty": 0},
	]
	if DevTools.has_arg("roster"):
		# --roster=3,5 picks who is in the match (Roster indices)
		var picks := DevTools.get_arg("roster").split(",")
		for i in mini(picks.size(), 2):
			GameState.match_entrants[i]["roster"] = int(picks[i])
	if Settings.entrances:
		for e in GameState.match_entrants:
			e["difficulty"] = 2
	var tag := DevTools.get_arg("setup", "chair").begins_with("tag") or DevTools.has_arg("tag")
	if tag:
		GameState.match_entrants.append({"roster": 1, "control": "cpu", "slot": 2, "difficulty": 0})
		GameState.match_entrants.append({"roster": 0, "control": "cpu", "slot": 3, "difficulty": 0})
	m = load("res://match/match.tscn").instantiate()
	add_child(m)
	await get_tree().physics_frame
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	var ca := Hold.new()
	a.controller = ca
	b.controller = Hold.new()
	var y := Ring.canvas_height()
	var lim := float(Ring.spec()["post_half"]) - Wrestler.ROPE_MARGIN
	if DevTools.has_arg("height"):
		# --height=0.88 resizes the first wrestler (WrestlerLook.height)
		var l: WrestlerLook = a.model.look.duplicate()
		l.height = float(DevTools.get_arg("height"))
		a.model.look = l
	if DevTools.has_arg("chair_rot"):
		var r := DevTools.get_arg("chair_rot").split_floats(",")
		var t := DevTools.get_arg("chair_pos", "0,0,0").split_floats(",")
		Chair.hold_offset = Transform3D(Basis.from_euler(Vector3(deg_to_rad(r[0]), deg_to_rad(r[1]), deg_to_rad(r[2]))),
			Vector3(t[0], t[1], t[2]))
	if DevTools.has_arg("from"):
		m.hud.hide()
		_fixed_cam(_point("from", Vector3(0, 4, 9)), _point("to", Vector3(0, 2, 0)), float(DevTools.get_arg("fov", "50")))
	match DevTools.get_arg("setup", "chair"):
		"contact":
			seed(43)  # Repeat the same table break for comparisons.
			m.hud.hide()
			m.referee.hide()
			b.position = Vector3(-2, y, 1)
			a.rotation.y = -PI / 2
			var kind := DevTools.get_arg("contact", "ropes")
			if kind == "body":
				a.position = Vector3(0, y, 0)
				b.position = Vector3(0.88, y, -0.27)
				b.rotation.y = PI
				b._go_down(10.0, 0.0)
				_fixed_cam(Vector3(1.5, y + 1.8, 2.6), Vector3(0.3, y + 0.55, 0))
				a._enter(Wrestler.State.KNOCKDOWN, 0.0)
			elif kind == "debris":
				a.position = Vector3(lim, y, 0)
				_fixed_cam(Vector3(lim + 2.6, 1.8, 3.6), Vector3(lim + 1.1, 1.3, 0))
				a._try_fall_over_ropes(Vector3.RIGHT, 4.0)
			else:
				a.position = Vector3(lim - 0.12, y, 0)
				_fixed_cam(Vector3(lim - 1.25, y + 1.45, 2.6), Vector3(lim, y + 0.8, 0))
				a._enter(Wrestler.State.KNOCKDOWN, 0.0)
			if DevTools.has_arg("at"):
				await get_tree().create_timer(float(DevTools.get_arg("at"))).timeout
				get_tree().paused = true
				DevTools.capture_soon()
		"chairhold":
			var chair := m.chairs[0]
			chair.global_position = Vector3(0.6, y + 0.05, 0.8)
			a.global_position = Vector3(0, y, 0.8)
			a.rotation.y = PI / 2
			b.global_position = Vector3(-2.0, y, -1.5)
			m.camera.targets = [a]
			await get_tree().create_timer(0.4).timeout
			ca.press = "grapple"
			await get_tree().create_timer(1.0).timeout
			a.rotation.y = 0.0
		"chair":
			var chair := m.chairs[0]
			a.global_position = chair.global_position + Vector3(0.5, 0, 0)
			b.global_position = chair.global_position + Vector3(1.8, 0, -0.4)
			a.outside = true
			b.outside = true
			a.rotation.y = -PI / 2
			b.rotation.y = PI / 2
			await get_tree().create_timer(0.3).timeout
			ca.press = "grapple"
			await get_tree().create_timer(1.0).timeout
			a.rotation.y = atan2(b.global_position.x - a.global_position.x, b.global_position.z - a.global_position.z)
			ca.press = "punch"
		"perch", "dive":
			var c := Ring.corner(3)
			a.global_position = Vector3(c.x - 0.6, y, c.z + 0.6)
			a.rotation.y = atan2(1, -1)
			b.global_position = Vector3(c.x - 2.2, y, c.z + 2.0)
			b._go_down(30.0)
			await get_tree().physics_frame
			ca.press = "grapple"
			if DevTools.get_arg("setup") == "dive":
				await get_tree().create_timer(1.6).timeout
				ca.press = "kick"
		"table":
			a.global_position = Vector3(lim - 1.2, y, 0)
			b.global_position = Vector3(lim - 0.3, y, 0)
			a.rotation.y = PI / 2
			b.rotation.y = -PI / 2
			await get_tree().physics_frame
			ca.press = "grapple"
			await get_tree().create_timer(0.2).timeout
			ca.hold_move = Vector3.RIGHT
			ca.hold_run = true
		"replay":
			Settings.replays = true
			a.global_position = Vector3(-0.4, y, 0.3)
			b.global_position = Vector3(0.4, y, 0.3)
			a.rotation.y = PI / 2
			b.rotation.y = -PI / 2
			b.health = 1.0
			b.infinite_health = false
			# Charisma scales positive gains. Fill even the lowest stat for the staged shot.
			a.gain_momentum(Wrestler.MOMENTUM_MAX * 2.0)
			await get_tree().physics_frame
			ca.press = "grapple"
			await get_tree().create_timer(0.3).timeout
			ca.press = "taunt"
			await get_tree().create_timer(2.6).timeout
			ca.press = "block"
		"springboard":
			var move := DevTools.get_arg("move", "elbow")
			a.global_position = Vector3(-lim, y, 0)
			a.rotation.y = -PI / 2
			b.global_position = Vector3(0.38, y, 0)
			b.rotation.y = -PI / 2
			if move != "crossbody":
				b._go_down(5.0)
			m.hud.visible = false
			ca.hold_move = Vector3.LEFT
			ca.press = "grapple"
			for tick in 65:
				await get_tree().physics_frame
				if a.state == Wrestler.State.LEDGE:
					ca.hold_move = Vector3.RIGHT
					ca.press = "punch" if move == "elbow" else "kick"
					break
			await get_tree().physics_frame
			ca.hold_move = Vector3.ZERO
		"cpu_springboard":
			a.global_position = Vector3(-lim + 0.6, y, 0)
			b.global_position = Vector3(0.38, y, 0)
			b.rotation.y = -PI / 2
			b._go_down()
			b._down_left = 1.2
			m.hud.visible = false
			var cpu := CpuController.new(3, 5)
			cpu._ledge_side = Vector3.LEFT
			cpu._ledge_rolled = true
			a.controller = cpu
		"finisher", "reversal":
			a.global_position = Vector3(-0.4, y, 0.3)
			b.global_position = Vector3(0.4, y, 0.3)
			a.rotation.y = PI / 2
			b.rotation.y = -PI / 2
			a.finisher = DevTools.get_arg("move", "thunder_bomb")
			# Charisma scales positive gains. Fill even the lowest stat for the staged shot.
			a.gain_momentum(Wrestler.MOMENTUM_MAX * 2.0)
			await get_tree().physics_frame
			ca.press = "grapple"
			await get_tree().create_timer(0.3).timeout
			ca.press = "taunt"
			if DevTools.get_arg("setup") == "reversal":
				await get_tree().create_timer(0.08).timeout
				(b.controller as Hold).press = "block"
		"tag":
			a.global_position = Vector3(-1.0, y, -1.2)
			b.global_position = Vector3(0.4, y, -0.6)
		"tagin":
			a.global_position = a.entry_spot() + Vector3(0.2, 0, 0.5)
			a.rotation.y = PI
			b.global_position = Vector3(0.8, y, 0.6)
			a.health = 35.0
			await get_tree().create_timer(0.3).timeout
			ca.press = "grapple"
		"tagdouble":
			var a2 := m.wrestlers[2]
			a2.controller = Hold.new()
			a.global_position = Vector3(-0.6, y, -0.5)
			b.global_position = Vector3(0.2, y, -0.5)
			a.rotation.y = PI / 2
			b.rotation.y = -PI / 2
			await get_tree().physics_frame
			ca.press = "grapple"
			await get_tree().create_timer(0.2).timeout
			a2._enter(Wrestler.State.IDLE)
			a2.global_position = Vector3(-0.2, y, 0.4)
			a2.rotation.y = PI
			await get_tree().physics_frame
			(a2.controller as Hold).press = "grapple"
		"entrance":
			pass
		"move":
			await _stage_move(a, b, ca, DevTools.get_arg("move", "body_slam"))
		"exit", "climb":
			# --setup=exit|climb [--at=SECONDS] [--height=H]: roll out to the floor or climb a turnbuckle,
			# frozen --at seconds into the clip (issue #8: feet meet the floor/turnbuckle at any height)
			b.global_position = Vector3(-2.5, y, 2.0)
			m.hud.visible = false
			if DevTools.get_arg("setup") == "exit":
				# side on, from the floor, away from the table at z = 0
				a.global_position = Vector3(lim, y, -2.0)
				a.rotation.y = PI / 2
				_fixed_cam(Vector3(lim + 2.2, 0.8, 1.5), Vector3(lim + 1.25, 0.7, -2.0))
				for t in m.tables:
					t.visible = false   # keep the feet in view
				await get_tree().physics_frame
				a._start_root_anim(Wrestler.State.EXIT_RING, "exit_ring")
			else:
				var c := Ring.corner(3)
				a.global_position = Vector3(c.x - 0.6, y, c.z + 0.6)
				a.rotation.y = atan2(1, -1)
				# side on to the climb, from the floor outside the -z ropes
				var spot := Vector3(c.x - 0.45, y + 1.6, c.z + 0.45)
				_fixed_cam(spot + Vector3(-3.2, 0.0, -3.2), spot)
				await get_tree().physics_frame
				a._try_climb()
			# --at is clip time; render with Godot's --fixed-fps 60 so the clip and the game clock
			# stay in step at screenshot frame rates (else the wrestler can land before --at)
			var at := float(DevTools.get_arg("at", "0.8"))
			var clip := a.model.anim_player.current_animation
			while a.model.anim_player.current_animation == clip and a.model.anim_player.current_animation_position < at:
				await get_tree().process_frame
			get_tree().paused = true
			print("env_shots: %s at %.3f s into %s, wrestler y %.3f" % [Wrestler.State.keys()[a.state],
				a.model.anim_player.current_animation_position, a.model.anim_player.current_animation, a.global_position.y])
			DevTools.capture_soon()
		"outside":
			a.global_position = Vector3(-1.0, y, lim - 0.2)
			a.rotation.y = 0
			b.global_position = Vector3(0.5, 0.05, Ring.canvas_half() + 1.2)
			b.outside = true
			ca.hold_move = Vector3.BACK


func _stage_move(a: Wrestler, b: Wrestler, ca: Hold, id: String) -> void:
	var y := Ring.canvas_height()
	var slot := Movesets.slot_of(id)
	if slot != "":
		a.moves[slot] = id
	if not Movesets.is_available(id):
		push_warning("env_shots: %s has no animation in this build" % id)
	a.global_position = Vector3(-0.45, y, -0.6)
	b.global_position = Vector3(0.45, y, -0.6)
	a.rotation.y = PI / 2
	b.rotation.y = -PI / 2
	_watch([a, b], DevTools.get_arg("cam", "side"))
	if DevTools.get_arg("cam", "side") != "match":
		m.hud.visible = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	match slot:
		"kick":
			a._start_strike(id)
		"running":
			a.global_position.x = -2.4
			b.global_position.x = 0.9
			a.rotation.y = PI / 2
			ca.hold_move = Vector3.RIGHT
			ca.hold_run = true
			for i in 240:
				await get_tree().physics_frame
				if a.global_position.x > b.global_position.x - 1.7:
					break
			ca.press = "punch"
			ca.hold_run = false
			ca.hold_move = Vector3.ZERO
			await get_tree().physics_frame
		"back_grapple":
			b.rotation.y = PI / 2       # facing away
			await get_tree().physics_frame
			a._start_paired(id, b)
		"ground_punch":
			b._go_down(30.0)
			await get_tree().create_timer(0.8).timeout
			a._start_paired(id, b)
		"dive_punch", "dive_kick":
			var c := Ring.corner(3)
			a.global_position = Vector3(c.x - 0.6, y, c.z + 0.6)
			a.rotation.y = atan2(1, -1)
			b.global_position = Vector3(c.x - 2.2, y, c.z + 2.0)
			b._go_down(30.0)
			await get_tree().physics_frame
			ca.press = "grapple"
			for i in 240:
				await get_tree().physics_frame
				if a.state == Wrestler.State.PERCH and a.state_time > 0.2:
					break
			ca.press = "punch"
			for i in 30:
				await get_tree().physics_frame
				if a.state == Wrestler.State.DIVE:
					break
		"taunt":
			a._enter(Wrestler.State.TAUNT)
		_:
			# tie-up moves and finishers (anything paired)
			a._start_tieup(b)
			await get_tree().create_timer(0.35).timeout
			a._start_paired(id, b)
	if DevTools.has_arg("at"):
		await get_tree().create_timer(float(DevTools.get_arg("at"))).timeout
		get_tree().paused = true
		DevTools.capture_soon()


## A still camera at `from` looking at `to`.
func _fixed_cam(from: Vector3, to: Vector3, fov := 50.0) -> void:
	var cam := Camera3D.new()   # not _cam, which _process keeps steering
	cam.fov = fov
	add_child(cam)
	cam.global_position = from
	cam.look_at(to)
	cam.current = true


## A fixed-height dev camera inside the ropes that keeps these wrestlers in view
## ("side": profile view, "front": from behind the defender, "match": the broadcast camera).
func _watch(subjects: Array[Wrestler], mode: String) -> void:
	if mode == "match" or DevTools.has_arg("from"):
		return
	_cam_subjects = subjects
	_cam_side = 1.0 if mode == "side" else -1.0
	_cam = Camera3D.new()
	_cam.fov = 62
	add_child(_cam)
	_cam.process_mode = Node.PROCESS_MODE_ALWAYS
	_update_cam(1.0)


func _process(delta: float) -> void:
	if _cam:
		_update_cam(minf(1.0, delta * 4.0))


func _update_cam(weight: float) -> void:
	var mid := Vector3.ZERO
	for w in _cam_subjects:
		mid += w.global_position
	mid /= maxf(1.0, _cam_subjects.size())
	var y := Ring.canvas_height()
	var target := Vector3(mid.x, y + 0.85, mid.z)
	var eye := target + (Vector3(0, 0.4, 3.0) if _cam_side > 0.0 else Vector3(3.0, 0.4, 0.0))
	# stay inside the ropes so they never block the view
	var lim := float(Ring.spec()["post_half"]) - 0.25
	eye.x = clampf(eye.x, -lim, lim)
	eye.z = clampf(eye.z, -lim, lim)
	var want := Transform3D(Basis.IDENTITY, eye).looking_at(target)
	_cam.global_transform = _cam.global_transform.interpolate_with(want, weight) if weight < 1.0 else want
	_cam.current = true


## A place given as --name=x,y,z.
func _point(arg: String, fallback: Vector3) -> Vector3:
	var parts := DevTools.get_arg(arg, "").split_floats(",")
	return Vector3(parts[0], parts[1], parts[2]) if parts.size() == 3 else fallback
