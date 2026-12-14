extends GutTest
## Music crossfades: a superseded volume fade must never stomp the settled level of the
## selected track (issue #17). The director crossfades on two pooled players; when a
## player is reused before an earlier fade finished, the stale fade used to keep running
## and win out, leaving the selected theme at silence.

func after_all() -> void:
	# leave the shared director quiet so other tests' scenes start clean transitions
	AudioDirector.play_music("", 0.1)


func test_rapid_theme_changes_settle_on_the_selected_level() -> void:
	# the issue's repro: a 0.5s fade, then another theme 0.1s later with a 0.3s fade
	AudioDirector.play_music("theme_menu", 0.5, true, AudioDirector.MENU_DB)
	await wait_seconds(0.1)
	AudioDirector.play_music("theme_anthem", 0.3, true, AudioDirector.MENU_DB)
	await wait_seconds(1.0)   # every fade long finished
	var cur: AudioStreamPlayer = AudioDirector._music[AudioDirector._music_on]
	assert_eq(AudioDirector.music_playing(), "theme_anthem")
	assert_almost_eq(cur.volume_db, AudioDirector.MENU_DB, 0.1, "the selected theme is at its level")
	var old: AudioStreamPlayer = AudioDirector._music[1 - AudioDirector._music_on]
	assert_lte(old.volume_db, -79.0, "the previous theme is silent")


func test_alternating_rapid_selections_end_on_the_last_choice() -> void:
	var picks := ["theme_menu", "theme_anthem", "theme_menu"]
	for p in picks:
		AudioDirector.play_music(p, 0.5, true, AudioDirector.MENU_DB)
		await wait_seconds(0.1)
	await wait_seconds(1.5)
	assert_eq(AudioDirector.music_playing(), picks.back())
	var cur: AudioStreamPlayer = AudioDirector._music[AudioDirector._music_on]
	assert_almost_eq(cur.volume_db, AudioDirector.MENU_DB, 0.1, "the last choice is audible")
	assert_lte(AudioDirector._music[1 - AudioDirector._music_on].volume_db, -79.0, "nothing else is audible")


func test_same_track_volume_change_cancels_the_open_fade() -> void:
	# a slow fade-in is in flight; a faster same-track volume change must not be
	# stomped when the slower one finishes
	AudioDirector.play_music("theme_anthem", 1.0, true, AudioDirector.MENU_DB)
	await wait_seconds(0.1)
	AudioDirector.play_music("theme_anthem", 0.2, true, -3.0)
	await wait_seconds(1.2)   # the original 0.6s fade-in would still be running
	var cur: AudioStreamPlayer = AudioDirector._music[AudioDirector._music_on]
	assert_eq(AudioDirector.music_playing(), "theme_anthem")
	assert_almost_eq(cur.volume_db, -3.0, 0.1, "the newer volume wins, unopposed")


func test_silence_cancels_a_pending_fade_in() -> void:
	# the fade-in (0.8 * 0.6 = 0.48 s) outlives the silence fade-out (0.3 s)
	AudioDirector.play_music("theme_menu", 0.8, true, AudioDirector.MENU_DB)
	await wait_seconds(0.1)
	AudioDirector.play_music("", 0.3)
	await wait_seconds(1.2)
	for p in AudioDirector._music:
		assert_lte(p.volume_db, -79.0, "silence sticks even with a fade in flight")
		assert_false(p.playing, "stop decoding the silent loop")


func test_an_instant_start_cancels_a_stale_fade_out() -> void:
	# a quick switch leaves a player fading out; an instant start (fade 0, as at boot) on
	# that same player must not be pulled down by it
	AudioDirector.play_music("theme_menu", 0.5, true, AudioDirector.MENU_DB)
	await wait_seconds(0.1)
	AudioDirector.play_music("theme_anthem", 1.0, true, AudioDirector.MENU_DB)   # menu's player fades out over 1 s
	await wait_seconds(0.1)
	AudioDirector.play_music("theme_menu", 0.0, true, -6.0)   # back on the fading player, at once
	await wait_seconds(1.5)
	var cur: AudioStreamPlayer = AudioDirector._music[AudioDirector._music_on]
	assert_eq(AudioDirector.music_playing(), "theme_menu")
	assert_almost_eq(cur.volume_db, -6.0, 0.1, "the instantly started theme stays audible")
	assert_lte(AudioDirector._music[1 - AudioDirector._music_on].volume_db, -79.0, "the switched-from theme is silent")


func test_a_jingle_that_has_run_out_can_be_played_again() -> void:
	AudioDirector.play_music("", 0.0)
	AudioDirector.play_music("victory", 0.0, false)
	await wait_process_frames(2)
	assert_true(AudioDirector._music[AudioDirector._music_on].playing)
	AudioDirector._music[AudioDirector._music_on].stop()      # the 4 s jingle reaching its end
	AudioDirector.play_music("victory", 0.0, false, AudioDirector.MENU_DB)
	await wait_process_frames(2)
	var player: AudioStreamPlayer = AudioDirector._music[AudioDirector._music_on]
	assert_true(player.playing, "asked for again (the career results page): it plays again")
	assert_eq(player.volume_db, AudioDirector.MENU_DB)
	# while it is still playing, asking again does not restart it
	player.seek(1.0)
	AudioDirector.play_music("victory", 0.0, false, AudioDirector.MENU_DB)
	await wait_process_frames(1)
	assert_eq(AudioDirector._music[AudioDirector._music_on], player, "same player, not a restart")
	AudioDirector.play_music("", 0.0)


func test_strikes_have_distinct_imported_contacts() -> void:
	var seen := {}
	for id in Strikes.ALL:
		var sound: String = Strikes.get_move(id).sfx
		assert_true(AudioDirector.has_sfx(sound), id)
		assert_false(seen.has(sound), id + " has its own contact")
		seen[sound] = true
	for id in Grapples.ALL:
		var move: Dictionary = Grapples.ALL[id]
		if move.has("sfx"):
			assert_true(AudioDirector.has_sfx(move.sfx), id)
	assert_ne(Grapples.ALL.suplex.sfx, Grapples.ALL.body_slam.sfx)


func test_every_walkout_has_stereo_music_and_a_matching_victory_cue() -> void:
	for theme in Roster.THEMES:
		for name in [theme, theme.replace("theme_", "victory_")]:
			var path := "res://assets/audio/music/%s.wav" % name
			assert_true(ResourceLoader.exists(path), name)
			if ResourceLoader.exists(path):
				var stream: AudioStreamWAV = load(path)
				assert_true(stream.stereo, name)
				assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_DISABLED)
	assert_true(ResourceLoader.exists("res://assets/audio/music/victory_title.wav"))


func test_all_ten_wrestlers_have_a_signature_theme_and_victory() -> void:
	var heard := {}
	for entry in Roster.builtin() + Roster.hidden():
		var theme: String = entry.theme
		assert_false(heard.has(theme), entry.name)
		heard[theme] = true
		assert_true(Roster.THEME_NAMES.has(theme))
		assert_eq(AudioDirector.victory_track(theme, false), theme.replace("theme_", "victory_"))
		assert_eq(AudioDirector.victory_track(theme, true), "victory_title")
	assert_eq(AudioDirector.victory_track("unavailable", false), "victory")


func test_reactions_respect_the_crowd_bus_and_stop_with_the_match() -> void:
	var voice := AudioDirector._next
	AudioDirector.crowd_ambience(true)
	for cue in ["crowd_nearfall", "crowd_chant", "crowd_gasp", "crowd_boo", "crowd_pop", "crowd_ooh"]:
		var player := AudioDirector._reactions[AudioDirector._next_reaction]
		AudioDirector.play_crowd(cue, -6.0)
		assert_eq(player.bus, &"Crowd")
		assert_eq(player.stream, AudioDirector._streams[cue])
		assert_true(player.playing)
	assert_eq(AudioDirector._next, voice, "no positional impact voices were taken")
	AudioDirector.crowd_ambience(false)
	for player in AudioDirector._reactions:
		assert_false(player.playing)


func test_heavy_hit_dips_the_bed_then_restores_it_without_touching_the_slider() -> void:
	var index := AudioServer.get_bus_index("Crowd")
	var before := AudioServer.get_bus_volume_db(index)
	AudioDirector.set_crowd(1.0)
	AudioDirector._process(4.0)
	var level := AudioDirector._cheer.volume_db
	AudioDirector.duck_crowd()
	AudioDirector._process(0.04)
	assert_lt(AudioDirector._cheer.volume_db, level - 2.0)
	AudioDirector._process(0.5)
	assert_almost_eq(AudioDirector._cheer.volume_db, level, 0.1)
	assert_eq(AudioServer.get_bus_volume_db(index), before)
	AudioDirector.crowd_ambience(false)


func test_finisher_cues_are_unique_and_available() -> void:
	var cues := {}
	for id in Movesets.slot("finisher").options:
		var cue: String = Grapples.ALL[id].sfx
		assert_true(AudioDirector.has_sfx(cue), id)
		assert_false(cues.has(cue), id)
		cues[cue] = true
