class_name Venues
extends RefCounted
## Session-only exhibition selection. Career routing is derived from the existing card.

const NAMES := {
	"tv": "Television Arena",
	"gym": "Local Gymnasium",
	"underground": "Underground",
	"beach": "Beachfront Stadium",
	"spectacular": "Championship Spectacular",
}

# Stage, opposite rim and ambient fill.
const COLORS := {
	"tv": [Color("ff2bd6"), Color("00e5ff"), Color("594d80")],
	"gym": [Color("ff8043"), Color("8acaff"), Color("fff2da")],
	"underground": [Color("ff4114"), Color("ffba26"), Color("8a7378")],
	"beach": [Color("ff526e"), Color("26ffdc"), Color("ffc2b4")],
	"spectacular": [Color("ffbe28"), Color("ff345d"), Color("83588f")],
}


static func for_card(week: int, card: Dictionary) -> String:
	if card.get("title", "") != "":
		return "spectacular"
	if card.get("kind") == "grudge":
		return "underground" if week % (Career.WEEKS * 2) < Career.WEEKS else "beach"
	return "gym" if week < Career.WEEKS else "tv"


static func current() -> String:
	if GameState.career and not GameState.career_card.is_empty():
		return for_card(GameState.career.week, GameState.career_card)
	return GameState.exhibition_venue
