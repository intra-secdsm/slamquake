class_name Grapples
## Paired move definitions. Animation names, timing, events and root placement come
## from the animation manifest ("<id>_a" / "<id>_d").
##   end_a / end_d: state each wrestler is left in
##   align: "defender" (default) moves the defender onto the attacker's anchor;
##          "attacker" moves the attacker so a downed defender stays where they lie
##   in_place: never slide the pair inward (so pins under the ropes still break)
##   reversal: seconds after the move starts in which the defender can reverse it (block)
##   finisher: needs a SPECIAL; cinematic camera, no momentum, harder kick-outs
##   anim: reuse another move's animations

const ALL := {
	"headbutt": {"damage": 6.0, "end_a": "idle", "end_d": "stun", "sfx": "hit_light", "reversal": 0.25},
	"body_slam": {"damage": 10.0, "end_a": "idle", "end_d": "down", "sfx": "slam", "reversal": 0.3},
	"suplex": {"damage": 14.0, "end_a": "getup", "end_d": "down", "sfx": "suplex", "reversal": 0.3},
	"ddt": {"damage": 15.0, "end_a": "getup", "end_d": "down", "sfx": "slam", "reversal": 0.3},
	"german": {"damage": 16.0, "end_a": "getup", "end_d": "down", "sfx": "suplex"},
	"back_body_drop": {"damage": 11.0, "end_a": "idle", "end_d": "down", "sfx": "slam"},
	"whip": {"damage": 0.0, "end_a": "idle", "end_d": "whipped", "reversal": 0.18},
	"apron_suplex": {"name": "Apron Suplex", "damage": 15.0, "end_a": "getup", "end_d": "down",
		"sfx": "suplex", "in_place": true},
	"apron_pull": {"name": "Apron Pull", "damage": 12.0, "end_a": "ledge", "end_d": "down",
		"sfx": "body_fall", "in_place": true},
	"rope_toss": {"damage": 12.0, "end_a": "idle", "end_d": "down", "sfx": "body_fall", "in_place": true},
	"pickup": {"damage": 0.0, "end_a": "tieup", "end_d": "held", "align": "attacker"},
	"cover": {"damage": 0.0, "end_a": "pinning", "end_d": "pinned", "align": "attacker", "in_place": true},
	"elbow_drop": {"damage": 9.0, "end_a": "idle", "end_d": "down", "align": "attacker", "sfx": "crossbody",
		"in_place": true},
	"hip_toss": {"damage": 7.0, "end_a": "idle", "end_d": "down", "sfx": "body_fall"},
	# tag team: two attackers share the suplex animation, side by side
	"double_suplex": {"anim": "suplex", "damage": 22.0, "end_a": "getup", "end_d": "down", "sfx": "suplex"},
	# moveset alternatives (see Movesets.SLOTS)
	"knee_lift": {"damage": 6.0, "end_a": "idle", "end_d": "stun", "sfx": "knee", "reversal": 0.25},
	"chop": {"damage": 6.0, "end_a": "idle", "end_d": "stun", "sfx": "chop", "reversal": 0.25},
	"arm_drag": {"damage": 8.0, "end_a": "idle", "end_d": "down", "sfx": "body_fall", "reversal": 0.3},
	"snap_suplex": {"damage": 12.0, "end_a": "getup", "end_d": "down", "sfx": "suplex", "reversal": 0.3},
	"gutwrench": {"damage": 14.0, "end_a": "getup", "end_d": "down", "sfx": "slam", "reversal": 0.3},
	"neckbreaker": {"damage": 13.0, "end_a": "getup", "end_d": "down", "sfx": "suplex", "reversal": 0.3},
	"powerslam": {"damage": 15.0, "end_a": "idle", "end_d": "down", "sfx": "slam", "reversal": 0.3},
	"piledriver": {"damage": 17.0, "end_a": "idle", "end_d": "down", "sfx": "slam", "reversal": 0.3},
	"back_suplex": {"damage": 14.0, "end_a": "getup", "end_d": "down", "sfx": "suplex"},
	"atomic_drop": {"damage": 9.0, "end_a": "idle", "end_d": "stun", "sfx": "hit_heavy"},
	"leg_drop": {"damage": 12.0, "end_a": "idle", "end_d": "down", "align": "attacker", "sfx": "crossbody",
		"in_place": true},
	"knee_drop": {"damage": 9.0, "end_a": "idle", "end_d": "down", "align": "attacker", "sfx": "knee",
		"in_place": true},
	# finishers: one per roster wrestler, any of them for a created wrestler
	"thunder_bomb": {"name": "Thunder Bomb", "damage": 32.0, "end_a": "idle", "end_d": "down", "sfx": "finisher_impact",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"volt_shock": {"name": "Volt Shock", "damage": 30.0, "end_a": "getup", "end_d": "down", "sfx": "volt_shock",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"iron_drop": {"name": "Iron Drop", "damage": 32.0, "end_a": "idle", "end_d": "down", "sfx": "iron_drop",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"quetzal_rana": {"name": "Quetzal Rana", "damage": 32.0, "end_a": "getup", "end_d": "down",
		"sfx": "quetzal_rana", "finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"checkmate": {"name": "Checkmate", "damage": 32.0, "end_a": "getup", "end_d": "down", "sfx": "checkmate",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"wipeout": {"name": "Wipeout", "damage": 31.0, "end_a": "idle", "end_d": "down", "sfx": "wipeout",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"system_crash": {"name": "System Crash", "damage": 32.0, "end_a": "idle", "end_d": "down",
		"sfx": "system_crash", "finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"supernova": {"name": "Supernova", "damage": 32.0, "end_a": "getup", "end_d": "down", "sfx": "supernova",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"riot_spiral": {"name": "Riot Spiral", "damage": 31.0, "end_a": "idle", "end_d": "down", "sfx": "riot_spiral",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"last_chime": {"name": "Last Chime", "damage": 32.0, "end_a": "getup", "end_d": "down", "sfx": "last_chime",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"clock_out": {"name": "Clock Out", "damage": 32.0, "end_a": "getup", "end_d": "down", "sfx": "clock_out",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"death_knell": {"name": "Death Knell", "damage": 32.0, "end_a": "idle", "end_d": "down", "sfx": "death_knell",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"full_bloom": {"name": "Full Bloom", "damage": 31.0, "end_a": "getup", "end_d": "down", "sfx": "full_bloom",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"overdrive": {"name": "Overdrive", "damage": 32.0, "end_a": "getup", "end_d": "down", "sfx": "overdrive",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"hammer_fall": {"name": "Hammer Fall", "damage": 31.0, "end_a": "idle", "end_d": "down", "sfx": "hammer_fall",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
	"cold_front": {"name": "Cold Front", "damage": 32.0, "end_a": "getup", "end_d": "down", "sfx": "cold_front",
		"finisher": true, "reversal": 0.2, "down_extra": 1.5},
}


static func get_move(id: String) -> Dictionary:
	var m: Dictionary = ALL[id].duplicate()
	var anims: Dictionary = WrestlerModel.manifest()["animations"]
	var base: String = m.get("anim", id)
	var a: Dictionary = anims[base + "_a"]
	var d: Dictionary = anims[base + "_d"]
	m["id"] = id
	m["anim_a"] = base + "_a"
	m["anim_a2"] = base + "_a"
	m["anim_d"] = base + "_d"
	m["length"] = float(a["length"])
	m["events"] = a["events"]
	m["root_start_d"] = d["root_start"]
	m["root_end_a"] = a["root_end"]
	m["root_end_d"] = d["root_end"]
	m.get_or_add("align", "defender")
	return m


## Root bone placement from the manifest as a transform, scaled by the model's height.
static func root_xform(info: Dictionary, model_scale: float) -> Transform3D:
	var p: Array = info["pos"]
	# height changes (leaving the ring, climbing) are absolute; distances scale with the body
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(info["yaw"]))),
		Vector3(float(p[0]) * model_scale, float(p[1]), float(p[2]) * model_scale))


static func is_identity(info: Dictionary) -> bool:
	var p: Array = info["pos"]
	return absf(float(info["yaw"])) < 0.01 and Vector3(p[0], p[1], p[2]).length() < 0.001
