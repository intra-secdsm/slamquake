class_name Roster
## The eight built-in wrestlers, then hidden wrestlers unlocked in career mode (Unlocks),
## then any created wrestlers (CawStore). All characters are original.
##   id: stable key (saves, career)   moves: Movesets slot -> move id   stats: see Stats
##   theme: music track   pyro: entrance pyrotechnics style   motif: titantron graphic
##   style: how the CPU fights them (CpuController.STYLES)

## "champion" is earned in career mode (Unlocks "pyro_champion")
const PYRO_STYLES := ["classic", "fireworks", "flames", "sparks", "none", "champion"]
const MOTIFS := ["grid", "storm", "bolts", "steel", "feathers", "checker", "waves", "circuit", "stars"]
## every theme a created wrestler can walk out to (roster themes first)
const THEMES := ["theme_thunder", "theme_zip", "theme_bruno", "theme_quetzal", "theme_silas", "theme_kai",
	"theme_overclock", "theme_nova", "theme_anthem", "theme_groove", "theme_grunge"]
const THEME_NAMES := {"theme_thunder": "Southside Storm", "theme_zip": "High Voltage", "theme_bruno": "Iron Wall",
	"theme_quetzal": "Alas de Neón", "theme_silas": "Opening Gambit", "theme_kai": "Breakwater",
	"theme_overclock": "Overclocked", "theme_nova": "Supernova", "theme_anthem": "Main Event Anthem",
	"theme_groove": "Ringside Groove", "theme_grunge": "Flannel Fury"}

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
			{"id": "roxy_ravage", "style": "brawler", "name": "Roxy Ravage", "look": _roxy(), "theme": "theme_grunge",
				"color": Color("ff9ec8"), "tagline": "THE HEAVY METAL HURRICANE", "pyro": "flames", "motif": "bolts",
				"stats": {"power": 4, "speed": 3, "toughness": 3, "charisma": 2},
				"moves": {"kick": "big_boot", "running": "clothesline", "tieup_punch": "headbutt",
					"tieup_punch_dir": "neckbreaker", "tieup_kick": "suplex", "tieup_kick_dir": "piledriver",
					"back_grapple": "german", "ground_punch": "elbow_drop", "dive_punch": "dive_elbow",
					"dive_kick": "dive_splash", "taunt": "taunt_roar", "finisher": "wipeout"}},
			{"id": "mister_midnight", "style": "technician", "name": "Mister Midnight", "look": _midnight(),
				"theme": "theme_anthem", "color": Color("6a5cff"), "tagline": "THE LAST THING YOU SEE", "pyro": "none",
				"motif": "stars", "stats": {"power": 4, "speed": 2, "toughness": 4, "charisma": 2},
				"moves": {"kick": "superkick", "running": "shoulder_tackle", "tieup_punch": "chop",
					"tieup_punch_dir": "body_slam", "tieup_kick": "gutwrench", "tieup_kick_dir": "powerslam",
					"back_grapple": "back_suplex", "ground_punch": "knee_drop", "dive_punch": "dive_headbutt",
					"dive_kick": "dive_elbow", "taunt": "taunt_think", "finisher": "checkmate"}},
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
	_face(l, 0.9, 0.2, 0.7, 0.9, 0.8, -0.6, -0.3)
	l.mass = 1.0
	l.gut = 0.6
	l.muscle = 0.3
	l.height = 1.08
	l.skin_color = Color(0.9, 0.68, 0.55)
	l.hair_style = "bald"
	l.trunks_color = Color(0.1, 0.1, 0.1)
	l.trim_color = Color(0.9, 0.1, 0.1)
	l.pads_color = Color(0.1, 0.1, 0.1)
	l.elbowpads = true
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
	_face(l, -0.2, 0.6, 0.5, -0.2, -0.6, -0.3, -0.4)
	l.muscle = 0.4
	l.height = 1.0
	l.skin_color = Color(0.86, 0.64, 0.5)
	l.hair_style = "buzz"
	l.hair_color = Color(0.42, 0.38, 0.34)
	l.facial_hair = "moustache"
	l.singlet = true
	l.trunks_color = Color("2a4fd6")
	l.trim_color = Color(0.95, 0.95, 0.95)
	l.pattern = "stripe"
	l.pattern_color = Color(0.95, 0.95, 0.95)
	l.trunks_bottom = 0.8
	l.pads_color = Color(0.08, 0.08, 0.1)
	l.boots_color = Color(0.08, 0.08, 0.1)
	l.wristbands = false
	return l


static func _kai() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.1, 0.1, -0.2, -0.5, 0.2, 0.4, 0.4)
	l.mass = -0.15
	l.muscle = 0.45
	l.skin_color = Color(0.78, 0.55, 0.38)
	l.hair_style = "long"
	l.hair_color = Color(0.93, 0.8, 0.45)
	l.trunks_color = Color("ff8a1f")
	l.trim_color = Color("1fb5ff")
	l.trunks_bottom = 0.72
	l.pattern = "split"
	l.pattern_color = Color("1fb5ff")
	l.boots = false
	l.kneepads = false
	l.pads_color = Color("1fb5ff")
	l.tattoo = "armband"
	return l


static func _roxy() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.15, 0.0, 0.1, 0.15, -0.25, -0.3, 0.3)
	l.feminine = 1.0
	l.mass = 0.1
	l.muscle = 0.6
	l.height = 0.98
	l.skin_color = Color(0.93, 0.78, 0.68)
	l.hair_style = "mohawk"
	l.hair_color = Color("ff9ec8")
	l.face_paint = "warrior"
	l.paint_color = Color(0.08, 0.08, 0.1)
	l.paint_color2 = Color("ff9ec8")
	l.top = true
	l.top_color = Color(0.08, 0.08, 0.1)
	l.trunks_color = Color(0.08, 0.08, 0.1)
	l.trim_color = Color("ff9ec8")
	l.tights = true
	l.tights_color = Color(0.08, 0.08, 0.1)
	l.pattern = "flames"
	l.pattern_color = Color("ff9ec8")
	l.tattoo = "sleeve"
	l.tattoo_color = Color(0.15, 0.2, 0.35)
	l.pads_color = Color("ff9ec8")
	l.elbowpads = true
	return l


static func _midnight() -> WrestlerLook:
	var l := WrestlerLook.new()
	_face(l, 0.4, 0.5, 0.4, 0.5, 0.1, -0.1, 0.0)
	l.mass = 0.3
	l.muscle = 0.7
	l.height = 1.05
	l.skin_color = Color(0.55, 0.38, 0.27)
	l.mask = "classic"
	l.mask_color = Color(0.05, 0.05, 0.09)
	l.mask_trim = Color("6a5cff")
	l.singlet = true
	l.trunks_color = Color(0.05, 0.05, 0.09)
	l.trim_color = Color("6a5cff")
	l.pattern = "stars"
	l.pattern_color = Color("6a5cff")
	l.tights = true
	l.tights_color = Color(0.05, 0.05, 0.09)
	l.boots_color = Color(0.05, 0.05, 0.09)
	l.pads_color = Color("6a5cff")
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
