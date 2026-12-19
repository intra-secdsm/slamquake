extends GutTest
## The soak runner's bookkeeping (res://dev/soak.gd), which balance tuning reads: win-loss
## records by team, and damage credited to the wrestler and move that dealt it. The soak
## node is never added to the tree, so it doesn't start matches of its own; it is pointed at
## a match made here.

var m: Match
var soak: Node


func _start(entrants: Array) -> void:
	GameState.rules = "normal"
	GameState.match_entrants.assign(entrants)
	m = load("res://match/match.tscn").instantiate()
	add_child_autofree(m)
	await wait_physics_frames(2)
	for w in m.wrestlers:
		w.controller = null
	soak = autofree(load("res://dev/soak.gd").new())
	soak._match = m


func _cpu(roster: int, slot: int, team: int) -> Dictionary:
	return {"roster": roster, "control": "cpu", "slot": slot, "difficulty": 0, "team": team}


func _id(w: Wrestler) -> String:
	return Roster.get_entry(int(w.get_meta("roster")))["id"]


func _tag() -> void:
	await _start([_cpu(0, 0, 0), _cpu(1, 1, 1), _cpu(2, 2, 0), _cpu(3, 3, 1)])


func test_a_win_by_a_reserve_counts_for_the_whole_team() -> void:
	await _tag()
	soak._on_match_ended(m.wrestlers[2])      # team 0's second wrestler
	for w in m.wrestlers:
		assert_eq(soak._record[_id(w)], [1, 0, 0] if w.team == 0 else [0, 1, 0], _id(w))


func test_a_win_by_the_other_reserve() -> void:
	await _tag()
	soak._on_match_ended(m.wrestlers[3])      # team 1's second wrestler
	for w in m.wrestlers:
		assert_eq(soak._record[_id(w)], [1, 0, 0] if w.team == 1 else [0, 1, 0], _id(w))


func test_a_double_count_out_is_a_draw_for_everyone() -> void:
	await _tag()
	soak._on_match_ended(null)
	assert_eq(soak._record.size(), 4)
	for w in m.wrestlers:
		assert_eq(soak._record[_id(w)], [0, 0, 1], _id(w))


func test_damage_is_credited_to_the_move_that_dealt_it() -> void:
	await _start([_cpu(0, 0, 0), _cpu(1, 1, 1)])
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	b.infinite_health = false
	soak._track_damage()
	var hp := b.health
	b.receive_strike(a, Strikes.get_move("jab"))
	var jab := hp - b.health
	hp = b.health
	b.receive_strike(a, Strikes.get_move("big_boot"))
	var boot := hp - b.health
	assert_gt(jab, 0.0)
	assert_gt(boot, jab)
	var dealt: Dictionary = soak._dealt[_id(a)]
	assert_eq(dealt.keys().size(), 2, "two moves, two totals: %s" % dealt)
	assert_almost_eq(float(dealt.get("jab", 0.0)), jab, 0.001)
	assert_almost_eq(float(dealt.get("big_boot", 0.0)), boot, 0.001)
	assert_false(soak._dealt.has(_id(b)), "nothing credited to the one taking it")


func test_damage_with_no_attacker_is_not_credited() -> void:
	await _start([_cpu(0, 0, 0), _cpu(1, 1, 1)])
	var b := m.wrestlers[1]
	b.infinite_health = false
	soak._track_damage()
	b._damage(10.0, null, "table")
	assert_true(soak._dealt.is_empty())
	b.infinite_health = true
	b.receive_strike(m.wrestlers[0], Strikes.get_move("jab"))
	assert_true(soak._dealt.is_empty(), "nor health that wasn't lost")


func test_an_android_args_file_is_read_once() -> void:
	var path := "user://test_dev_args.txt"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("--scene=res://dev/soak.tscn\n\n  --fps=30  \n")
	f.close()
	assert_eq(DevTools.take_args_file(path), PackedStringArray(["--scene=res://dev/soak.tscn", "--fps=30"]))
	assert_false(FileAccess.file_exists(path), "deleted, so the next normal launch isn't a dev run")
	assert_eq(DevTools.take_args_file(path).size(), 0)
