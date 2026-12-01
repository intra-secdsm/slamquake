extends GutTest
## The soak runner's bookkeeping (res://dev/soak.gd), which balance tuning reads: win-loss
## records by team. The soak node is never added to the tree, so it doesn't start matches of
## its own; it is pointed at a match made here.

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
