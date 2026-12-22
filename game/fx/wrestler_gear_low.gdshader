shader_type spatial;
// The garments for Low graphics, where no light shines through the skin. It looks the same as wrestler_gear.gdshader
// does there. But one shader with SSS_STRENGTH in it, whether that is switched on or not, makes the engine compile
// 20 more variants of every shader in the game.
#define NO_SCATTERING
#define GEAR
#include "res://fx/wrestler_paint.gdshaderinc"
