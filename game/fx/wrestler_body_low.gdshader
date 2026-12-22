shader_type spatial;
// A wrestler's skin for Low graphics, where no light shines through the skin. It looks the same as wrestler_body.gdshader
// does there. But one shader with SSS_STRENGTH in it, whether that is switched on or not, makes the engine compile
// 20 more variants of every shader in the game.
#define NO_SCATTERING
#include "res://fx/wrestler_paint.gdshaderinc"
