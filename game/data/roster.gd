class_name Roster
## The fourteen built-in wrestlers, then hidden wrestlers unlocked in career mode (Unlocks),
## then any created wrestlers (CawStore). All characters are original.
##   id: stable key (saves, career)   moves: Movesets slot -> move id   stats: see Stats
##   theme: music track   pyro: entrance pyrotechnics style   motif: titantron graphic
##   style: how the CPU fights them (CpuController.STYLES)

## "champion" is earned in career mode (Unlocks "pyro_champion")
const PYRO_STYLES := ["classic", "fireworks", "flames", "sparks", "none", "champion"]
const MOTIFS := ["grid", "storm", "bolts", "steel", "feathers", "checker", "waves", "circuit", "stars",
	"hurricane", "midnight", "cathedral", "marigold", "speedway", "magma", "prism"]
## Every theme a created wrestler can walk out to. Keep earlier selection indices stable.
const THEMES := ["theme_thunder", "theme_zip", "theme_bruno", "theme_quetzal", "theme_silas", "theme_kai",
	"theme_overclock", "theme_nova", "theme_anthem", "theme_groove", "theme_grunge",
	"theme_roxy", "theme_midnight", "theme_vesper", "theme_foundry", "theme_frost"]
const THEME_NAMES := {"theme_thunder": "Southside Storm", "theme_zip": "High Voltage", "theme_bruno": "Iron Wall",
	"theme_quetzal": "Alas de Neón", "theme_silas": "Opening Gambit", "theme_kai": "Breakwater",
	"theme_overclock": "Overclocked", "theme_nova": "Supernova", "theme_anthem": "Main Event Anthem",
	"theme_groove": "Ringside Groove", "theme_grunge": "Flannel Fury",
	"theme_roxy": "Hurricane Warning", "theme_midnight": "The Last Hour",
	"theme_vesper": "Beneath the Belfry", "theme_foundry": "Pour the Steel", "theme_frost": "Black Ice"}

static var _builtin: Array[Dictionary] = []
static var _hidden: Array[Dictionary] = []


## Built-in wrestlers, unlocked hidden ones, then created ones.
static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = builtin().duplicate()
	for e in hidden():
		if Unlocks.has(e["id"]):
			out.append(e)
	out.append_array(CawStore.entries())
	return out


## Pyro styles a created wrestler can pick (the champion's pyro has to be earned).
static func pyro_styles() -> Array:
	return PYRO_STYLES.filter(func(p: String) -> bool: return p != "champion" or Unlocks.has("pyro_champion"))


## The hidden wrestlers, locked or not (each one's id is its Unlocks id).
static func hidden() -> Array[Dictionary]:
	if _hidden.is_empty():
		_hidden = [
			{"id": "roxy_ravage", "style": "brawler", "name": "Roxy Ravage", "look": _roxy(), "theme": "theme_roxy",
				"color": Color("ff9ec8"), "tagline": "THE HEAVY METAL HURRICANE", "pyro": "flames", "motif": "hurricane",
				"stats": {"power": 4, "speed": 3, "toughness": 3, "charisma": 2},
				"moves": {"kick": "big_boot", "running": "clothesline", "tieup_punch": "headbutt",
					"tieup_punch_dir": "neckbreaker", "tieup_kick": "suplex", "tieup_kick_dir": "piledriver",
					"back_grapple": "german", "ground_punch": "elbow_drop", "dive_punch": "dive_elbow",
					"dive_kick": "dive_splash", "taunt": "taunt_roar", "finisher": "riot_spiral"}},
			{"id": "mister_midnight", "style": "technician", "name": "Mister Midnight", "look": _midnight(),
				"theme": "theme_midnight", "color": Color("6a5cff"), "tagline": "THE LAST THING YOU SEE", "pyro": "none",
				"motif": "midnight", "stats": {"power": 4, "speed": 2, "toughness": 4, "charisma": 2},
				"moves": {"kick": "superkick", "running": "shoulder_tackle", "tieup_punch": "chop",
					"tieup_punch_dir": "body_slam", "tieup_kick": "gutwrench", "tieup_kick_dir": "powerslam",
					"back_grapple": "back_suplex", "ground_punch": "knee_drop", "dive_punch": "dive_headbutt",
					"dive_kick": "dive_elbow", "taunt": "taunt_think", "finisher": "last_chime"}},
		]
	return _hidden


static func builtin() -> Array[Dictionary]:
	if _builtin.is_empty():
		_builtin = [
			{"id": "thunder_mack", "style": "brawler", "name": "Thunder Mack", "look": _thunder_mack(), "theme": "theme_thunder",
				"color": Color("ff2bd6"), "tagline": "THE STORM FROM SOUTH STREET", "pyro": "classic", "motif": "storm",
				"stats": {"power": 4, "speed": 2, "toughness": 3, "charisma": 3},
				"moves": {"kick": "big_boot", "running": "clothesline", "tieup_punch": "headbutt",
					"tieup_punch_dir": "body_slam", "tieup_kick": "suplex", "tieup_kick_dir": "piledriver",
					"back_grapple": "german", "ground_punch": "elbow_drop", "dive_punch": "dive_elbow",
					"dive_kick": "dive_splash", "taunt": "taunt", "finisher": "thunder_bomb"}},
			{"id": "zip_volta", "style": "highflyer", "name": "Zip Volta", "look": _zip_volta(), "theme": "theme_zip",
				"color": Color("00e5ff"), "tagline": "100,000 VOLTS OF HIGH-FLYING", "pyro": "sparks", "motif": "bolts",
				"stats": {"power": 2, "speed": 5, "toughness": 2, "charisma": 3},
				"moves": {"kick": "dropkick", "running": "running_knee", "tieup_punch": "knee_lift",
					"tieup_punch_dir": "arm_drag", "tieup_kick": "snap_suplex", "tieup_kick_dir": "ddt",
					"back_grapple": "back_suplex", "ground_punch": "leg_drop", "dive_punch": "dive_moonsault",
					"dive_kick": "dive_splash", "taunt": "taunt_zap", "finisher": "volt_shock"}},
			{"id": "bruno_kessler", "style": "powerhouse", "name": "Bruno Kessler", "look": _bruno(), "theme": "theme_bruno",
				"color": Color("ffd400"), "tagline": "THE IRON WALL", "pyro": "flames", "motif": "steel",
				"stats": {"power": 5, "speed": 1, "toughness": 4, "charisma": 2},
				"moves": {"kick": "big_boot", "running": "shoulder_tackle", "tieup_punch": "headbutt",
					"tieup_punch_dir": "body_slam", "tieup_kick": "gutwrench", "tieup_kick_dir": "powerslam",
					"back_grapple": "atomic_drop", "ground_punch": "elbow_drop", "dive_punch": "dive_headbutt",
					"dive_kick": "dive_splash", "taunt": "taunt_roar", "finisher": "iron_drop"}},
			{"id": "quetzal_neon", "style": "highflyer", "name": "Quetzal Neón", "look": _quetzal(), "theme": "theme_quetzal",
				"color": Color("3dff6e"), "tagline": "THE EMERALD WINGS OF LUCHA", "pyro": "fireworks", "motif": "feathers",
				"stats": {"power": 2, "speed": 4, "toughness": 3, "charisma": 3},
				"moves": {"kick": "dropkick", "running": "crossbody", "tieup_punch": "chop",
					"tieup_punch_dir": "arm_drag", "tieup_kick": "snap_suplex", "tieup_kick_dir": "ddt",
					"back_grapple": "back_suplex", "ground_punch": "leg_drop", "dive_punch": "dive_moonsault",
					"dive_kick": "dive_splash", "taunt": "taunt_wings", "finisher": "quetzal_rana"}},
			{"id": "silas_wren", "style": "technician", "name": "Silas Wren", "look": _silas(), "theme": "theme_silas",
				"color": Color("4d7cff"), "tagline": "THE GRANDMASTER OF THE MAT", "pyro": "none", "motif": "checker",
				"stats": {"power": 3, "speed": 3, "toughness": 4, "charisma": 2},
				"moves": {"kick": "superkick", "running": "running_knee", "tieup_punch": "knee_lift",
					"tieup_punch_dir": "hip_toss", "tieup_kick": "snap_suplex", "tieup_kick_dir": "neckbreaker",
					"back_grapple": "german", "ground_punch": "knee_drop", "dive_punch": "dive_elbow",
					"dive_kick": "dive_elbow", "taunt": "taunt_think", "finisher": "checkmate"}},
			{"id": "kai_breakwater", "style": "showman", "name": "Kai Breakwater", "look": _kai(), "theme": "theme_kai",
				"color": Color("ff8a1f"), "tagline": "HANG TEN. HIT HARD.", "pyro": "fireworks", "motif": "waves",
				"stats": {"power": 3, "speed": 4, "toughness": 2, "charisma": 3},
				"moves": {"kick": "superkick", "running": "clothesline", "tieup_punch": "chop",
					"tieup_punch_dir": "body_slam", "tieup_kick": "suplex", "tieup_kick_dir": "neckbreaker",
					"back_grapple": "back_suplex", "ground_punch": "leg_drop", "dive_punch": "dive_splash",
					"dive_kick": "dive_moonsault", "taunt": "taunt_shaka", "finisher": "wipeout"}},
			{"id": "overclock", "style": "powerhouse", "name": "Overclock", "look": _overclock(), "theme": "theme_overclock",
				"color": Color("b44dff"), "tagline": "THE CYBERNETIC SUPERSTAR", "pyro": "sparks", "motif": "circuit",
				"stats": {"power": 4, "speed": 2, "toughness": 4, "charisma": 2},
				"moves": {"kick": "big_boot", "running": "shoulder_tackle", "tieup_punch": "headbutt",
					"tieup_punch_dir": "body_slam", "tieup_kick": "gutwrench", "tieup_kick_dir": "powerslam",
					"back_grapple": "atomic_drop", "ground_punch": "elbow_drop", "dive_punch": "dive_headbutt",
					"dive_kick": "dive_splash", "taunt": "taunt_robot", "finisher": "system_crash"}},
			{"id": "nova_reyes", "style": "highflyer", "name": "Nova Reyes", "look": _nova(), "theme": "theme_nova",
				"color": Color("ff3b4e"), "tagline": "BRIGHTER THAN A THOUSAND SUNS", "pyro": "fireworks", "motif": "stars",
				"stats": {"power": 3, "speed": 3, "toughness": 2, "charisma": 4},
				"moves": {"kick": "dropkick", "running": "crossbody", "tieup_punch": "knee_lift",
					"tieup_punch_dir": "arm_drag", "tieup_kick": "snap_suplex", "tieup_kick_dir": "ddt",
					"back_grapple": "german", "ground_punch": "knee_drop", "dive_punch": "dive_moonsault",
					"dive_kick": "dive_splash", "taunt": "taunt_star", "finisher": "supernova"}},
			{"id": "otis_graves", "style": "brawler", "name": "Otis Graves", "look": _otis(), "theme": "theme_grunge",
				"color": Color("df563b"), "tagline": "THE NIGHT PORTER", "pyro": "none", "motif": "grid",
				"stats": {"power": 3, "speed": 1, "toughness": 5, "charisma": 3},
				"moves": {"kick": "big_boot", "running": "clothesline", "tieup_punch": "headbutt",
					"tieup_punch_dir": "body_slam", "tieup_kick": "gutwrench", "tieup_kick_dir": "piledriver",
					"back_grapple": "back_suplex", "ground_punch": "elbow_drop", "dive_punch": "dive_elbow",
					"dive_kick": "dive_headbutt", "taunt": "taunt_roar", "finisher": "clock_out"}},
			{"id": "vesper_crow", "style": "powerhouse", "name": "Vesper Crow", "look": _vesper_crow(),
				"theme": "theme_vesper", "color": Color("57e7ce"), "tagline": "THE BELL KEEPER", "pyro": "none",
				"motif": "cathedral", "stats": {"power": 4, "speed": 1, "toughness": 4, "charisma": 3},
				"moves": {"kick": "big_boot", "running": "shoulder_tackle", "tieup_punch": "headbutt",
					"tieup_punch_dir": "body_slam", "tieup_kick": "suplex", "tieup_kick_dir": "piledriver",
					"back_grapple": "atomic_drop", "ground_punch": "knee_drop", "dive_punch": "dive_headbutt",
					"dive_kick": "dive_elbow", "taunt": "taunt_think", "finisher": "death_knell"}},
			{"id": "marisol_vega", "style": "highflyer", "name": "Marisol Vega", "look": _marisol_vega(),
				"theme": "theme_groove", "color": Color("ffb42e"), "tagline": "THE GOLDEN HOUR", "pyro": "fireworks",
				"motif": "marigold", "stats": {"power": 2, "speed": 5, "toughness": 2, "charisma": 3},
				"moves": {"kick": "dropkick", "running": "crossbody", "tieup_punch": "chop",
					"tieup_punch_dir": "arm_drag", "tieup_kick": "snap_suplex", "tieup_kick_dir": "neckbreaker",
					"back_grapple": "back_suplex", "ground_punch": "leg_drop", "dive_punch": "dive_moonsault",
					"dive_kick": "dive_splash", "taunt": "taunt_wings", "finisher": "full_bloom"}},
			{"id": "rex_redline", "style": "showman", "name": "Rex Redline", "look": _rex_redline(),
				"theme": "theme_anthem", "color": Color("ff4935"), "tagline": "THE HUMAN HOT ROD", "pyro": "sparks",
				"motif": "speedway", "stats": {"power": 3, "speed": 4, "toughness": 2, "charisma": 3},
				"moves": {"kick": "superkick", "running": "running_knee", "tieup_punch": "knee_lift",
					"tieup_punch_dir": "hip_toss", "tieup_kick": "snap_suplex", "tieup_kick_dir": "powerslam",
					"back_grapple": "german", "ground_punch": "elbow_drop", "dive_punch": "dive_elbow",
					"dive_kick": "dive_splash", "taunt": "taunt_zap", "finisher": "overdrive"}},
			{"id": "amara_flint", "style": "powerhouse", "name": "Amara Flint", "look": _amara_flint(),
				"theme": "theme_foundry", "color": Color("ff642a"), "tagline": "THE LIVING FOUNDRY", "pyro": "flames",
				"motif": "magma", "stats": {"power": 5, "speed": 2, "toughness": 3, "charisma": 2},
				"moves": {"kick": "big_boot", "running": "clothesline", "tieup_punch": "chop",
					"tieup_punch_dir": "body_slam", "tieup_kick": "gutwrench", "tieup_kick_dir": "powerslam",
					"back_grapple": "atomic_drop", "ground_punch": "elbow_drop", "dive_punch": "dive_splash",
					"dive_kick": "dive_elbow", "taunt": "taunt_roar", "finisher": "hammer_fall"}},
			{"id": "lucien_frost", "style": "technician", "name": "Lucien Frost", "look": _lucien_frost(),
				"theme": "theme_frost", "color": Color("90bfff"), "tagline": "THE PERFECT FRACTURE", "pyro": "classic",
				"motif": "prism", "stats": {"power": 3, "speed": 3, "toughness": 3, "charisma": 3},
				"moves": {"kick": "superkick", "running": "running_knee", "tieup_punch": "chop",
					"tieup_punch_dir": "hip_toss", "tieup_kick": "gutwrench", "tieup_kick_dir": "neckbreaker",
					"back_grapple": "german", "ground_punch": "knee_drop", "dive_punch": "dive_headbutt",
					"dive_kick": "dive_moonsault", "taunt": "taunt_think", "finisher": "cold_front"}},
		]
	return _builtin


static func get_entry(i: int) -> Dictionary:
	var r := all()
	return r[clampi(i, 0, r.size() - 1)]


## Index of the wrestler with this id, or -1.
static func find(id: String) -> int:
	var r := all()
	for i in r.size():
		if r[i]["id"] == id:
			return i
	return -1


## The same wrestler in alternate gear, for when they appear twice in one match.
static func alt_look(base: WrestlerLook) -> WrestlerLook:
	var l: WrestlerLook = base.duplicate()
	for prop in ["trunks_color", "trim_color", "pads_color", "tights_color", "top_color", "mask_color", "pattern_color"]:
		var c: Color = l.get(prop)
		l.set(prop, Color.from_hsv(fposmod(c.h + 0.45, 1.0), maxf(c.s, 0.5), c.v))
	return l


static func referee_look() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, -0.3, -0.4, 0.4, -0.4, 0.5, 0.2, 0.0)
	l.mass = -0.3
	l.muscle = 0.0
	l.gut = 0.25
	l.height = 0.97
	l.skin_color = Color(0.86, 0.66, 0.52)
	l.hair_style = "flattop"
	l.hair_color = Color(0.3, 0.3, 0.3)
	l.shirt = true
	l.stripes = 18
	l.trunks_color = Color(0.06, 0.06, 0.07)
	l.trim_color = Color(0.06, 0.06, 0.07)
	l.tights = true
	l.tights_color = Color(0.06, 0.06, 0.07)
	l.boots_color = Color(0.02, 0.02, 0.02)
	l.kneepads = false
	l.wristbands = false
	l.boot_top = 0.18
	return l


static func _thunder_mack() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.68, 0.32, 0.12, 0.42, -0.08, -0.8, 0.06)
	l.mass = 0.36
	l.muscle = 0.97
	l.hair_style = "tempest"
	l.facial_hair = "horseshoe"
	l.hair_color = Color("aa6320")
	l.brow_color = Color("562814")
	l.eye_color = Color("17638d")
	l.iris_size = 0.42
	l.trunks_color = Color("d40962")
	l.trim_color = Color("ffbb26")
	l.pattern = "storm"
	l.pattern_color = Color("fff5d8")
	l.pads_color = Color("aa094e")
	l.boots_color = Color("211331")
	l.boot_top = 0.44
	l.elbowpads = true
	l.tattoo = "armband"
	l.face_paint = "warrior"
	l.paint_color = Color("38162a")
	l.paint_color2 = l.trunks_color
	return l


static func _zip_volta() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, -0.45, -0.22, -0.28, -0.2, -0.4, 0.25, 0.1)
	l.mass = -0.6
	l.muscle = 0.62
	l.height = 0.95
	l.skin_color = Color(0.55, 0.36, 0.24)
	l.hair_style = "dynamo"
	l.hair_color = Color("00acbf")
	l.face_paint = "visor"
	l.paint_color = Color("00deff")
	l.paint_color2 = Color("dcff32")
	l.trunks_color = Color("1643ad")
	l.trim_color = Color("ceff1a")
	l.pads_color = Color("062453")
	l.singlet = true
	l.tights = true
	l.tights_color = Color("111035")
	l.pattern = "voltage"
	l.pattern_color = Color("00f4fe")
	l.boots_color = Color("1266cb")
	l.boot_top = 0.355
	return l


static func _bruno() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.9, 0.2, 0.7, 0.9, 0.68, -1.0, -0.3)
	l.mass = 0.93
	l.gut = 0.22
	l.muscle = 0.9
	l.height = 1.08
	l.skin_color = Color(0.9, 0.68, 0.55)
	l.hair_style = "headguard"
	l.hair_color = Color("422a20")
	l.facial_hair = "beard"
	l.brow_color = Color("291710")
	l.iris_size = 0.48
	l.trunks_color = Color("242231")
	l.trim_color = Color("c4ced9")
	l.pattern = "iron"
	l.pattern_color = Color("ee2a29")
	l.pads_color = Color("701321")
	l.boots_color = Color("211922")
	l.boot_top = 0.37
	l.elbowpads = true
	l.singlet = true
	l.waist = 1.15
	l.trunks_bottom = 0.81
	return l



static func _quetzal() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, -0.2, -0.3, -0.2, 0.0, -0.2, -0.6, 0.2)
	l.mass = -0.45
	l.muscle = 0.76
	l.height = 0.96
	l.skin_color = Color("ad6846")
	l.hair_style = "bald"
	l.eye_color = Color("7a3c17")
	l.mask = "quetzal"
	l.mask_color = Color("00bd80")
	l.mask_trim = Color("ffb62c")
	l.trunks_color = Color("008666")
	l.trim_color = l.mask_trim
	l.tights = true
	l.tights_color = Color("10203b")
	l.pattern = "plumage"
	l.pattern_color = l.mask_color
	l.pads_color = Color("006454")
	l.boots_color = Color("10203b")
	l.boot_top = 0.445
	return l


static func _silas() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, -0.2, 0.6, 0.5, -0.2, -0.6, -0.83, -0.4)
	l.muscle = 0.65
	l.height = 1.0
	l.skin_color = Color(0.86, 0.64, 0.5)
	l.hair_style = "gambit"
	l.hair_color = Color("544638")
	l.facial_hair = "moustache"
	l.brow_color = Color("33251f")
	l.eye_color = Color("387398")
	l.iris_size = 0.48
	l.singlet = true
	l.trunks_color = Color("1539ae")
	l.trim_color = Color("ffce67")
	l.pattern = "checkmate"
	l.pattern_color = Color("ffffed")
	l.trunks_bottom = 0.78
	l.pads_color = Color("122055")
	l.boots_color = Color("0a1336")
	l.boot_top = 0.42
	return l


static func _kai() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.1, 0.1, -0.2, -0.5, 0.2, -0.38, 0.4)
	l.mass = -0.15
	l.muscle = 0.72
	l.skin_color = Color(0.78, 0.55, 0.38)
	l.hair_style = "breaker"
	l.hair_color = Color("e99433")
	l.brow_color = Color("8b4019")
	l.eye_color = Color("117269")
	l.iris_size = 0.45
	l.trunks_color = Color("ff6516")
	l.trim_color = Color("fff1ae")
	l.trunks_bottom = 0.71
	l.pattern = "surf"
	l.pattern_color = Color("00e2d4")
	l.boots = false
	l.kneepads = false
	l.pads_color = Color("043951")
	l.tattoo = "sleeve"
	l.tattoo_color = Color("103b44")
	return l


static func _roxy() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.15, 0.0, 0.1, 0.15, -0.25, -0.78, 0.3)
	l.feminine = 1.0
	l.mass = 0.1
	l.muscle = 0.6
	l.height = 0.98
	l.skin_color = Color(0.93, 0.78, 0.68)
	l.hair_style = "riot"
	l.hair_color = Color("ff137f")
	l.brow_color = Color("230f25")
	l.eye_color = Color("397e65")
	l.iris_size = 0.47
	l.face_paint = "punk"
	l.paint_color = Color("1b0c23")
	l.paint_color2 = Color("d60050")
	l.top = true
	l.top_color = Color("221628")
	l.trunks_color = Color("1c1125")
	l.trim_color = Color("f2e3fd")
	l.tights = true
	l.tights_color = Color("3f142f")
	l.pattern = "havoc"
	l.pattern_color = Color("ff167c")
	l.tattoo = "sleeve"
	l.tattoo_color = Color("1a1437")
	l.pads_color = Color("28142e")
	l.boots_color = Color("201825")
	l.boot_top = 0.44
	l.elbowpads = true
	return l


static func _midnight() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.4, 0.5, 0.4, 0.5, 0.1, -0.91, 0.0)
	l.mass = 0.3
	l.muscle = 0.7
	l.height = 1.05
	l.skin_color = Color(0.55, 0.38, 0.27)
	l.hair_style = "bald"
	l.eye_color = Color("c5f5ff")
	l.iris_size = 0.51
	l.mask = "eclipse"
	l.mask_color = Color("6933e0")
	l.mask_trim = Color("a2edff")
	l.singlet = true
	l.trunks_color = Color("171533")
	l.trim_color = l.mask_trim
	l.pattern = "lunar"
	l.pattern_color = Color("8640ff")
	l.tights = true
	l.tights_color = Color("0f1030")
	l.boots_color = Color("1a1434")
	l.boot_top = 0.449
	l.pads_color = Color("371781")
	return l


static func _overclock() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.85, 0.36, -0.1, 0.45, -0.45, -1.0, -0.55)
	l.mass = 0.5
	l.muscle = 1.0
	l.height = 1.04
	l.skin_color = Color("996e60")
	l.eye_color = Color("22d9ff")
	l.hair_style = "surge"
	l.hair_color = Color("deecff")
	l.brow_color = Color("231e32")
	l.face_paint = "optic"
	l.paint_color = Color("b4c6ed")
	l.paint_color2 = Color("b44dff")
	l.trunks_color = Color("281550")
	l.trim_color = l.paint_color
	l.tights = true
	l.tights_color = Color("171329")
	l.pattern = "circuit"
	l.pattern_color = l.paint_color2
	l.pads_color = Color("41366a")
	l.boots_color = Color("201c36")
	l.boot_top = 0.46
	l.elbowpads = true
	return l


static func _nova() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, -0.55, -0.45, -0.45, -0.62, 0.42, -0.65, 0.48)
	l.feminine = 1.0
	l.mass = -0.35
	l.muscle = 0.62
	l.height = 0.95
	l.skin_color = Color(0.68, 0.46, 0.32)
	l.hair_style = "flare"
	l.hair_color = Color("421327")
	l.eye_color = Color("763914")
	l.iris_size = 0.46
	l.brow_color = Color("371428")
	l.top = true
	l.top_color = Color("d30d32")
	l.trunks_color = Color("b90830")
	l.trim_color = Color("ffb339")
	l.pattern = "supernova"
	l.pattern_color = Color("ff5936")
	l.face_paint = "stardust"
	l.paint_color = l.trim_color
	l.paint_color2 = Color("861034")
	l.pads_color = Color("8c0b37")
	l.boots_color = Color("fff0ce")
	l.boot_top = 0.44
	return l


static func _otis() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.52, -0.18, 0.61, 0.74, 0.52, 0.35, -0.22)
	l.mass = 0.88
	l.gut = 0.84
	l.muscle = 0.22
	l.skin_color = Color("d39474")
	l.hair_style = "stringy"
	l.facial_hair = "beard"
	l.hair_color = Color("381f19")
	l.mask = "patchwork"
	l.mask_color = Color("80382a")
	l.mask_trim = Color("edbc75")
	l.bloodied_button_up = true
	l.shirt_color = Color("f8f5e9")
	l.tights = true
	l.kneepads = false
	l.trunks_color = Color("24232b")
	l.tights_color = l.trunks_color
	l.trim_color = Color("4c3226")
	l.boots_color = Color("170f10")
	l.pads_color = Color("342323")
	return l


static func _vesper_crow() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.68, 0.86, 0.38, 0.91, -0.64, -0.93, -0.52)
	l.mass = 0.57
	l.muscle = 0.79
	l.height = 1.12
	l.skin_color = Color("c49f93")
	l.hair_style = "raven"
	l.hair_color = Color("151220")
	l.pattern = "cathedral"
	l.pattern_color = Color("218d84")
	l.trunks_color = Color("151222")
	l.trim_color = Color("b3f9ed")
	l.boots_color = Color("090b17")
	l.pads_color = Color("1c1731")
	l.facial_hair = "goatee"
	l.singlet = true
	l.tights = true
	l.tattoo = "sleeve"
	l.face_paint = "warrior"
	l.paint_color = Color("20172c")
	l.paint_color2 = Color("234544")
	l.eye_color = Color("aeffe6")
	l.iris_size = 0.25
	l.elbowpads = true
	l.boot_top = 0.47
	return l


static func _marisol_vega() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, -0.51, 0.16, -0.16, -0.37, 0.73, 0.55, 0.62)
	l.mass = -0.48
	l.muscle = 0.44
	l.height = 0.93
	l.skin_color = Color("b16d47")
	l.hair_style = "rosette"
	l.hair_color = Color("3d191c")
	l.pattern = "marigold"
	l.pattern_color = Color("ff7b14")
	l.trunks_color = Color("a71957")
	l.trim_color = Color("ffe27c")
	l.boots_color = Color("661137")
	l.pads_color = Color("ffe4ac")
	l.feminine = 1.0
	l.top = true
	l.top_color = Color("cd2159")
	l.trunks_bottom = 0.90
	l.face_paint = "stardust"
	l.paint_color = Color("f2ab28")
	l.paint_color2 = Color("952039")
	l.boot_top = 0.45
	return l


static func _rex_redline() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.91, 0.35, -0.34, 0.2, -0.19, -0.35, 0.18)
	l.mass = 0.08
	l.muscle = 0.82
	l.height = 1.01
	l.skin_color = Color("e9a779")
	l.hair_style = "hotrod"
	l.hair_color = Color("431a0e")
	l.pattern = "speedway"
	l.pattern_color = Color("ffa415")
	l.trunks_color = Color("c82322")
	l.trim_color = Color("fff3cb")
	l.boots_color = Color("241b28")
	l.pads_color = Color("b12017")
	l.facial_hair = "horseshoe"
	l.tights = true
	l.tights_color = Color("231b29")
	l.trunks_bottom = 0.79
	l.tattoo = "armband"
	l.boot_top = 0.34
	return l


static func _amara_flint() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.32, -0.04, 0.57, 0.28, 0.32, -0.67, 0.88)
	l.mass = 0.66
	l.muscle = 0.96
	l.height = 1.055
	l.skin_color = Color("75412f")
	l.hair_style = "crucible"
	l.hair_color = Color("321619")
	l.pattern = "magma"
	l.pattern_color = Color("f04a1d")
	l.trunks_color = Color("321926")
	l.trim_color = Color("fda840")
	l.boots_color = Color("220f1a")
	l.pads_color = Color("3f2132")
	l.feminine = 1.0
	l.singlet = true
	l.trunks_bottom = 0.74
	l.elbowpads = true
	l.tattoo = "armband"
	l.boot_top = 0.39
	return l


static func _lucien_frost() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, -0.36, 0.53, 0.28, 0.43, -0.74, -0.39, -0.36)
	l.mass = -0.17
	l.muscle = 0.62
	l.height = 1.03
	l.skin_color = Color("c58c73")
	l.hair_style = "glacier"
	l.hair_color = Color("c1dcfa")
	l.pattern = "prism"
	l.pattern_color = Color("41cfff")
	l.trunks_color = Color("331a78")
	l.trim_color = Color("eefbff")
	l.boots_color = Color("152255")
	l.pads_color = Color("442e98")
	l.tights = true
	l.tights_color = Color("17225e")
	l.eye_color = Color("609fee")
	l.face_paint = "half"
	l.paint_color = Color("291560")
	l.paint_color2 = Color("60cfff")
	l.elbowpads = true
	return l


## Gives a look its face: each value runs from -1 to +1 around the average face
## (WrestlerLook.face_*). Every wrestler gets a different one.
static func _face(l: WrestlerLook, jaw: float, chin: float, nose: float, brow: float, cheeks: float, eyes: float,
		lips: float) -> void:
	l.face_jaw = jaw
	l.face_chin = chin
	l.face_nose = nose
	l.face_brow = brow
	l.face_cheeks = cheeks
	l.face_eyes = eyes
	l.face_lips = lips
