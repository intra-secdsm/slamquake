class_name Signs
extends RefCounted
## The arrows and stars in the menus are not in the game's font. The engine then asks the computer for a font that
## has them, and asks again for every line that it lays out: 1.6 ms a line, 60 ms for one step in the match setup.
## So ask once, before the first menu is built, and keep the answer. The signs look the same: it is the same font.

const USED := "◀▶★←→↑↓⇄✔✘⚠■□▮▯"
const LIKE_THE_LETTERS := ["antialiasing", "generate_mipmaps", "disable_embedded_bitmaps", "force_autohinter", "hinting",
	"subpixel_positioning", "keep_rounding_remainders", "oversampling"]


static func learn() -> void:
	var font := ThemeDB.fallback_font
	if not font.fallbacks.is_empty():
		return
	var found: Array[Font] = []
	for sign in USED:
		if (found + [font]).any(func(f: Font) -> bool: return f.has_char(sign.unicode_at(0))):
			continue
		for path in OS.get_system_font_path_for_text(font.get_font_name(), sign, "", "", font.get_font_weight(), font.get_font_stretch()):
			var other := FontFile.new()
			if other.load_dynamic_font(path) == OK and other.has_char(sign.unicode_at(0)):
				for setting: String in LIKE_THE_LETTERS:
					other.set(setting, font.get(setting))
				found.append(other)
				break
	font.fallbacks = found


## Signs that lean and swell like the letters of a heading, as the engine draws them when it looks for them itself.
static func lean(font: FontVariation) -> void:
	var leaning: Array[Font] = []
	for signs in font.base_font.fallbacks:
		var other := FontVariation.new()
		other.base_font = signs
		other.variation_embolden = font.variation_embolden
		other.variation_transform = font.variation_transform
		leaning.append(other)
	font.fallbacks = leaning
