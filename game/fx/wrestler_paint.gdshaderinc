// Everything on a wrestler's skin and clothes. wrestler_body.gdshader draws the body with it: skin,
// tights, trunks and tops. wrestler_gear.gdshader defines GEAR and draws the garments that have a
// mesh of their own (blender/wrestle_gen/gear.py): boots, pads, wristbands and shirts.
//
// Attire regions are defined in rest-pose body space (exported by blender/wrestle_gen/body.py), so
// they stay put while animating and can be changed live (create-a-wrestler) without new geometry.
// Edges are anti-aliased over the rest-space size of a pixel, so paint stays crisp up close and
// doesn't shimmer far away. The textures are made by blender/wrestle_gen/textures.py.

uniform vec3 skin_color : source_color = vec3(0.80, 0.56, 0.42);
uniform vec3 trunks_color : source_color = vec3(0.85, 0.05, 0.35);
uniform vec3 trim_color : source_color = vec3(1.0, 0.85, 0.1);
uniform vec3 boots_color : source_color = vec3(0.08, 0.08, 0.1);
uniform vec3 pads_color : source_color = vec3(0.85, 0.05, 0.35);
uniform vec3 tights_color : source_color = vec3(0.1, 0.1, 0.12);
uniform vec3 brow_color : source_color = vec3(0.12, 0.08, 0.05);
uniform vec3 shirt_color : source_color = vec3(0.95);
uniform vec3 stripe_color : source_color = vec3(0.05);
uniform vec3 top_color : source_color = vec3(0.85, 0.05, 0.35);
uniform vec3 pattern_color : source_color = vec3(1.0, 0.85, 0.1);
uniform vec3 paint_color : source_color = vec3(0.95);
uniform vec3 paint_color2 : source_color = vec3(0.05);
uniform vec3 mask_color : source_color = vec3(0.1, 0.75, 0.35);
uniform vec3 mask_trim : source_color = vec3(1.0, 0.85, 0.1);
uniform vec3 tattoo_color : source_color = vec3(0.08, 0.1, 0.2);

uniform float feminine = 0.0;  // 0..1: finer brows, lip colour, lash lines
uniform float waist = 1.06;
uniform float trunks_bottom = 0.86;
uniform float boot_top = 0.40;
uniform float boots = 1.0;     // 0 = barefoot
uniform float tights = 0.0;
uniform float singlet = 0.0;   // one-piece: trunks colour up over the chest with shoulder straps
uniform float top = 0.0;       // sports top over the chest
uniform float kneepads = 1.0;
uniform float wristbands = 1.0;
uniform float elbowpads = 0.0;
uniform bool button_up = false;
uniform float shirt = 0.0;
uniform float stripes = 0.0;   // vertical stripes around the shirt (0 = plain)
// on trunks, tights and singlet: 0 none, 1 stripe, 2 flames, 3 stars, 4 bolt, 5 split, 6 plumage, 7 circuit, 8 storm, 9 voltage, 10 supernova,
// 11 iron, 12 checkmate, 13 surf, 14 havoc, 15 lunar, 16 cathedral, 17 marigold, 18 speedway, 19 magma, 20 prism
uniform int pattern_style : hint_range(0, 20) = 0;
// face paint: 0 none, 1 warrior, 2 skull, 3 half, 4 stripes, 5 star, 6 cyber, 7 optic, 8 visor, 9 stardust, 10 punk
uniform int paint_style : hint_range(0, 10) = 0;
// luchador mask: 0 none, 1 classic, 2 wings, 3 half (hero mask), 4 quetzal, 5 eclipse, 6 patchwork
uniform int mask_style : hint_range(0, 6) = 0;
// tattoo (left side): 0 none, 1 armband, 2 sleeve, 3 chest
uniform int tattoo_style : hint_range(0, 3) = 0;
uniform vec3 expression; // lid closure, brow tension, jaw
uniform vec3 effort; // inhale, sweat, fatigue
uniform float skin_roughness = 0.54;
uniform float rim_strength = 0.35;
uniform vec3 aura_color : source_color = vec3(1.0, 0.78, 0.15);
uniform float aura = 0.0;      // SPECIAL banked: glowing edges
uniform float muscle = 0.3;    // how far veins and fine definition stand out
uniform float gut = 0.0;       // a belly hides the muscles under it
uniform float stubble = 0.25;  // beard shadow
uniform vec3 stubble_color : source_color = vec3(0.08, 0.06, 0.05);
uniform float scalp = 0.0;     // cropped hair on the scalp: under a hairstyle, or all there is of it
uniform vec3 scalp_color : source_color = vec3(0.08, 0.06, 0.05);

uniform sampler2D body_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D body_definition : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D body_mask : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D body_mask2 : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cloth_folds : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D skin_detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloth_detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leather_detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

// CUSTOM0 = (u, v, part, finish). On the body (part 0) uv is the skin atlas; on a garment it is metres
// across and along the material. Parts and finishes are those of body.py and gear.py.
const float BOOTS = 1.0;
const float KNEEPADS = 2.0;
const float ELBOWPADS = 3.0;
const float WRISTBANDS = 4.0;
const float SHIRT = 5.0;
const float LEATHER = 0.0;
const float CLOTH = 1.0;
const float RUBBER = 2.0;
const float CORD = 3.0;
const float METAL = 4.0;
const float LINING = 5.0;
const float COLLAR = 6.0;
const float BUTTON = 7.0;
// The shirt's cut and its buttons, as in blender/wrestle_gen/shirt.py.
const float SHIRT_HEM = 1.050;
const float SLEEVE = 0.226;
const float VEE = 1.452;
const float BUTTON_GAP = 0.070;

varying vec2 skin_uv;
varying flat vec2 piece;       // part, finish
varying vec3 rest;       // rest position: x = own left, y = back, z = up (metres)
varying float limb_t;    // 0..1 along arm or leg chain
varying vec4 region;     // arm, leg, head+neck, torso

float band(float x, float lo, float hi, float w) {
	return smoothstep(lo - w, lo + w, x) * (1.0 - smoothstep(hi - w, hi + w, x));
}

// Coverage of the inside (d < 0) of a distance field in metres, anti-aliased over px metres.
float fill(float d, float px) {
	return clamp(0.5 - d / px, 0.0, 1.0);
}

// A stroke of half-width hw along a distance field's zero line; it fades out instead of
// shimmering once it gets thinner than a pixel.
float stroke(float d, float hw, float px) {
	return fill(abs(d) - max(hw, 0.5 * px), px) * min(1.0, 2.0 * hw / px);
}

float hash2(vec2 p) {
	vec3 p3 = fract(p.xyx * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Short hairs lying side by side: p runs across them and along them, in metres. 0..1, 0.5 on average.
float cropped(vec2 p, float px) {
	float v = 0.0;
	float weight = 0.0;
	float size = 0.0012;
	for (int i = 0; i < 3; i++) {
		vec2 c = p / vec2(size, size * 7.0) + float(i) * 17.0;
		c.y += 5.0 * hash2(vec2(floor(c.x), 3.0));
		vec2 f = smoothstep(0.0, 1.0, fract(c));
		vec2 at = floor(c);
		float here = mix(hash2(at), hash2(at + vec2(0.0, 1.0)), f.y);
		float next = mix(hash2(at + vec2(1.0, 0.0)), hash2(at + vec2(1.0, 1.0)), f.y);
		float seen = 1.0 - smoothstep(0.35 * size, 1.1 * size, px);
		v += (mix(here, next, f.x) - 0.5) * seen;
		size *= 0.55;
	}
	return clamp(0.5 + v * 0.75, 0.0, 1.0);
}

vec2 rot(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// Approximate distance to an ellipse with radii r (< 0 inside).
float ellipse(vec2 p, vec2 r) {
	float k0 = length(p / r);
	return k0 * (k0 - 1.0) / max(length(p / (r * r)), 1e-6);
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

// How far a point lies below the edge of a shirt's open neck.
float neckline(vec3 p) {
	float vee = VEE + 1.68 * abs(p.x) + 3.0 * max(p.y + 0.045, 0.0);
	float round_ = 1.570 + 0.5 * length(vec2(p.x, 0.04));
	float h = clamp(0.5 + 0.5 * (round_ - vee) / 0.07, 0.0, 1.0);
	return mix(round_, vee, h) - 0.07 * h * (1.0 - h) - p.z;
}

// Distance down the arm from the shoulder joint, and round it from the front.
vec2 along_arm(vec3 p) {
	vec3 q = vec3(abs(p.x), p.yz) - vec3(0.21, 0.03, 1.52);
	return vec2(dot(q, vec3(0.7648, -0.0476, -0.6424)), 0.062 * atan(dot(q, vec3(0.6424, 0.0, 0.7648)), -q.y));
}

// Distance to a five-point star pointing up: outer radius r, inner radius r * rf.
float star5(vec2 p, float r, float rf) {
	vec2 k1 = vec2(0.809017, -0.587785);
	vec2 k2 = vec2(-0.809017, -0.587785);
	vec2 q = vec2(abs(p.x), p.y);
	q -= 2.0 * max(dot(k1, q), 0.0) * k1;
	q -= 2.0 * max(dot(k2, q), 0.0) * k2;
	q.x = abs(q.x);
	q.y -= r;
	vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(q, ba) / dot(ba, ba), 0.0, r);
	return length(q - ba * h) * sign(q.y * ba.x - q.x * ba.y);
}

// Flame licks / tribal thorns rising from a solid base below v = 0. u counts licks along the
// base (the pattern repeats every n), cw is one lick's width and v the height above the base,
// both in metres. Licks are up to h tall, taper to sharp tips and curl sideways by curl widths.
float licks(float u, float v, float cw, float h, float curl, float n) {
	float k = clamp(v / h, 0.0, 1.0);
	float x = u - curl * k * k;
	float lh = h * (0.62 + 0.38 * hash2(vec2(mod(floor(x), n), n)));
	float hw = 0.5 * pow(1.0 - clamp(v / lh, 0.0, 1.0), 1.3);
	float lick = max((abs(fract(x) - 0.5) - hw) * cw, v - lh);
	return min(lick, v - 0.06 * h);
}

// Upper edge of a tank-style garment on the torso (singlet, top): a neckline scooped down to
// neck_z between two shoulder straps, and armholes dropping to arm_z at the sides.
// Distance in metres, < 0 below the edge.
float tank(vec3 p, float neck_z, float arm_z) {
	vec2 q = vec2(abs(p.x), p.z);
	float scoop = ellipse(q - vec2(0.0, 1.66), vec2(0.082, 1.66 - neck_z));
	float armhole = ellipse(q - vec2(0.31, 1.66), vec2(0.18, 1.66 - arm_z));
	return max(-scoop, -armhole);
}

// One wing feather fanning back from o at angle a: a blade len long and wid at its widest,
// curving up towards its tip.
float feather(vec2 p, vec2 o, float a, float len, float wid) {
	vec2 q = rot(p - o, -a);
	float s = clamp(q.x / len, 0.0, 1.0);
	float hw = wid * smoothstep(0.0, 0.1, s) * pow(1.0 - s, 0.7);
	return max(abs(q.y - 0.18 * len * s * s) - hw, max(-q.x, q.x - len));
}

// Alternating diagonal threads. Fade out before a repeat gets smaller than two pixels.
float weave(vec2 uv, float px) {
	float visibility = 1.0 - smoothstep(0.0004, 0.0015, px);
	return 1.0 + 0.12 * visibility * sin(uv.x * 2050.0) * sin(uv.y * 2050.0);
}

// Cross-lacing through pairs of eyelets, with a recessed tongue and bound edges.
vec3 laces(vec2 q, float px, vec3 base, inout float foil) {
	float edge = q.x - 0.018;
	float row = abs(mod(q.y, 0.019) - 0.0095);
	float hole = length(vec2(edge, row));
	float cord = stroke(row - q.x * 0.53, 0.0016, px) * fill(edge, px);
	base = mix(base, vec3(0.002, 0.006, 0.017), fill(edge, px));
	base = mix(base, vec3(0.86), cord);
	foil = mix(foil, max(stroke(edge - 0.007, 0.0015, px), stroke(hole - 0.003, 0.001, px)),
		fill(edge - 0.01, px));
	return base;
}

// A row of stitches along a line: d metres across it, s metres along it.
float stitches(float d, float s, float px) {
	float dash = abs(fract(s / 0.0046) - 0.5) * 0.0046 - 0.0015;
	return fill(max(abs(d) - 0.0007, dash), px) * (1.0 - smoothstep(0.0009, 0.0024, px));
}

// Tights run on under the trunks and down into the boots. Where two garments only meet, skin shows along the line.
float tights_end() {
	return boot_top - 0.05 * boots;
}

float tights_on(float z, float w) {
	return tights * band(z, tights_end(), trunks_bottom + 0.02, w);
}

// How far p is above the lower edge of the trunks or singlet, in metres. The legs join at 0.856 m, which is as low as short
// trunks reach. On bare legs their edge runs down to 0.815 m on a slant, so that the cloth closes between them.
float above_hem(vec3 p) {
	float level = p.z - trunks_bottom;
	if (tights > 0.5) {
		return level;
	}
	float slant = (p.z - 0.815 - max(abs(p.x) - 0.02, 0.0)) * 0.71;
	float k = clamp(0.5 + (level - slant) / 0.024, 0.0, 1.0);
	return mix(slant, level, k) + 0.012 * k * (1.0 - k);      // the two edges meet in a curve
}

// What trunks and tights cover below the waist.
float legwear(vec3 p, float w) {
	float up = tights > 0.5 ? p.z - tights_end() : above_hem(p);
	return smoothstep(-w, w, up) * (1.0 - smoothstep(waist - w, waist + w, p.z));
}

#include "res://fx/quetzal.gdshaderinc"
#include "res://fx/overclock.gdshaderinc"
#include "res://fx/headliner_gear.gdshaderinc"
#include "res://fx/night_porter.gdshaderinc"

// The slopes stored in a normal map (compression leaves out its third number). They are drawn with the
// picture's up as +y, and the game's texture coordinates run down.
vec2 slopes(vec4 texel) {
	return (texel.xy * 2.0 - 1.0) * vec2(1.0, -1.0);
}

#ifdef GEAR
// A laced leather boot: facings either side of the tongue, a toe cap, a heel counter and a piped collar.
vec3 laced_boot(vec3 p, vec2 m, float px, inout float height) {
	float arc = abs(m.x);
	float cuff = boot_top - p.z;
	float along = p.z > 0.12 ? p.z : p.y * -1.0;
	vec3 base = boots_color;
	float tongue = max(arc - 0.0135, -0.122 - p.y);
	base = mix(base, boots_color * 0.62, fill(tongue, px));
	height -= 0.0016 * smoothstep(0.0012, -0.0012, tongue);
	float seams = stitches(tongue - 0.0165, along, px);
	float cap = max(p.y + 0.134 - 7.0 * m.x * m.x, p.z - 0.09);
	seams = max(seams, max(stitches(cap - 0.002, m.x, px), stitches(cap - 0.0055, m.x, px)));
	height += 0.0009 * smoothstep(0.0009, -0.0009, cap);
	float counter = max(p.z - 0.088 - 0.35 * max(0.0, 0.02 - p.y), 0.012 - p.y);
	seams = max(seams, max(stitches(counter + 0.003, m.x, px), stitches(counter + 0.0065, m.x, px)));
	height += 0.0009 * smoothstep(0.0009, -0.0009, counter);
	float collar = cuff - 0.030;
	seams = max(seams, stitches(collar - 0.004, m.x, px));
	height += 0.0008 * smoothstep(0.0009, -0.0009, collar);
	base = mix(base, trim_color, stroke(collar, 0.0021, px));
	return mix(base, mix(boots_color, vec3(0.5), 0.45), seams * 0.8);
}

// A pull-on pad: bound edges and a quilted cushion.
vec3 plain_pad(vec3 p, vec2 m, float px, inout float height) {
	vec3 base = pads_color;
	if (piece.x == KNEEPADS) {
		vec2 q = vec2(m.x, p.z - 0.541);
		float edge = pow(pow(abs(q.x) / 0.066, 4.0) + pow(abs(q.y) / 0.060, 4.0), 0.25);
		float seam = (edge - 1.0) * 0.06;
		height -= 0.0010 * (1.0 - smoothstep(0.0, 0.0022, abs(seam)));
		base = mix(base, mix(pads_color, vec3(0.8), 0.35), 0.8 * stitches(seam + 0.004, m.x + p.z, px));
		base *= 1.0 - 0.3 * stroke(seam, 0.0008, px);
	}
	return base;
}
#endif

// Gradients of a texture's coordinates over the surface, from how they run across the screen: the
// frame its normal map is written in.
mat3 gradients(vec3 n, vec3 v, vec2 uv) {
	vec3 px_ = dFdx(v);
	vec3 py_ = dFdy(v);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 a = cross(py_, n);
	vec3 b = cross(n, px_);
	vec3 t = a * ux.x + b * uy.x;
	vec3 s = a * ux.y + b * uy.y;
	float size = inversesqrt(max(max(dot(t, t), dot(s, s)), 1e-30)) * sign(dot(px_, a));
	return mat3(t * size, s * size, n);
}

// The surface tilted by the slope of a height in metres.
vec3 emboss(vec3 n, vec3 v, float height, float px) {
	vec3 px_ = dFdx(v);
	vec3 py_ = dFdy(v);
	vec3 a = cross(py_, n);
	vec3 b = cross(n, px_);
	float det = dot(px_, a);
	vec3 slope = (dFdx(height) * a + dFdy(height) * b) * sign(det) / max(abs(det), 1e-12);
	return normalize(n - slope * (1.0 - smoothstep(0.0025, 0.008, px)));
}

void vertex() {
	rest = vec3((UV.x - 0.5) * 4.0, ((1.0 - UV2.y) - 0.5) * 4.0, (1.0 - UV.y) * 4.0);
	limb_t = UV2.x;
	region = COLOR;
	skin_uv = CUSTOM0.xy;
	piece = vec2(CUSTOM0.z, 1.0 - CUSTOM0.w);
	float lungs = smoothstep(1.16, 1.34, rest.z) * (1.0 - smoothstep(1.46, 1.55, rest.z));
	VERTEX += NORMAL * region.a * lungs * effort.x * 0.012;
#ifdef GEAR
	if (piece.x == BOOTS) {
		if (piece.y == CORD || piece.y == METAL) {
			// Laces are cut to the height of the boot. Some designs close with straps instead.
			bool straps = pattern_style == 7 || pattern_style == VOLTAGE || pattern_style == IRON || pattern_style == HAVOC;
			if (straps || 1.0 - CUSTOM0.y > boot_top - 0.024) {
				VERTEX = vec3(0.0);
			}
		} else if (rest.z > 0.134) {
			// the shaft is modelled 0.40 m tall and stretched to the look's height by blend shapes
			rest.z = 0.134 + (rest.z - 0.134) * (boot_top - 0.134) / 0.266;
		}
	}
	if (piece.y == BUTTON && !button_up && rest.z < VEE - 1.6 * BUTTON_GAP) {
		VERTEX = vec3(0.0);      // a referee's shirt only has two
	}
	if (pattern_style == 7 && rest.x < 0.0 && (piece.x == ELBOWPADS || piece.x == WRISTBANDS)) {
		VERTEX = vec3(0.0);      // the circuit sleeve covers this arm
	}
#else
	// Skin that a garment covers draws in, so that it can't come through.
	float leg_v = smoothstep(0.4, 0.6, region.g);
	float arm_v = smoothstep(0.4, 0.6, region.r);
	bool guards = pattern_style >= 6;
	float s_arm = dot(vec3(abs(rest.x), rest.yz) - vec3(0.21, 0.03, 1.52), vec3(0.7648, -0.0476, -0.6424));
	float sleeve = pattern_style == 7 ? step(0.0, rest.x) : 1.0;
	float under = boots * leg_v * (1.0 - smoothstep(boot_top - 0.030, boot_top - 0.012, rest.z));
	under = max(under, kneepads * leg_v * band(rest.z, 0.478, 0.604, 0.008));
	under = max(under, elbowpads * sleeve * arm_v * band(s_arm, 0.262, 0.368, 0.007));
	under = max(under, wristbands * sleeve * arm_v * band(s_arm, guards ? (pattern_style == 6 ? 0.430 : 0.466) : 0.520, 0.566, 0.006));
	// Deep in a boot there is room for more, which keeps the heel off the sole when the ankle bends. Toes are too thin.
	float deep = boots * leg_v * smoothstep(0.03, 0.09, boot_top - rest.z) * smoothstep(-0.10, -0.03, rest.y);
	VERTEX -= NORMAL * under * (0.008 + 0.014 * deep);
	// A shirt hangs loose, so the skin beneath can draw in further away from its edges.
	float hidden = min(neckline(rest), rest.z - SHIRT_HEM);
	hidden = min(hidden, mix(1.0, SLEEVE - s_arm, arm_v)) * max(shirt, button_up ? 1.0 : 0.0);
	VERTEX -= NORMAL * (0.007 * smoothstep(0.004, 0.016, hidden) + 0.017 * smoothstep(0.02, 0.07, hidden)) * (1.0 - under);
	under = max(under, smoothstep(0.0, 0.01, hidden));
	// Stretch fabric is a thin layer over the skin.
	float cloth_v = (1.0 - arm_v) * (1.0 - smoothstep(0.4, 0.6, region.b));
	float up = tights > 0.5 ? rest.z - boot_top : above_hem(rest);
	float high = singlet > 0.5 ? 1.52 : waist;
	cloth_v *= smoothstep(-0.004, 0.006, up) * (1.0 - smoothstep(high - 0.006, high + 0.004, rest.z));
	VERTEX += NORMAL * cloth_v * 0.0016 * (1.0 - under);
	if (pattern_style == 7 && rest.x < 0.0 && shirt < 0.5 && !button_up) {
		// Lift the deltoid shell clear of the biceps and give the forearm
		// panels thickness. Fade out at the joints so the rig can still bend.
		float s = dot(rest - vec3(-0.21, 0.03, 1.52), vec3(-0.765, -0.048, -0.642));
		float cap = 0.018 * (1.0 - smoothstep(0.08, 0.13, s));
		float cuff = 0.007 * band(s, 0.37, 0.565, 0.025);
		VERTEX += NORMAL * region.r * (cap + cuff);
	}
#endif
}

void fragment() {
	vec3 p = rest;
	float z = p.z;
	float ax = abs(p.x);
	// rest-space metres per pixel, for anti-aliasing
	float px = max(length(dFdx(p)), length(dFdy(p))) + 1e-5;
	float w = max(0.003, 0.5 * px);
	float arm = smoothstep(0.4, 0.6, region.r);
	float leg = smoothstep(0.4, 0.6, region.g);
	float head = smoothstep(0.4, 0.6, region.b);
	float lower = (1.0 - arm) * (1.0 - head);
	// head surface coordinates: arc length round the head from the face's centre line
	// (+ = own left), and its mirror image for symmetric designs
	float hu = 0.1 * atan(p.x, -p.y);
	vec2 hp = vec2(abs(hu), z);

	float sss = 0.2;
	float paint = 0.0;   // matte face paint coverage
	float plate = 0.0;   // metal face plate coverage
	vec3 glow = vec3(0.0);
	float mz = 1.7289 - 0.0024 * (ax / 0.0325) * (ax / 0.0325);    // where the lips meet
	float close = 1.0 - smoothstep(0.0009, 0.0035, px);
	float fine = 1.0 - smoothstep(0.0005, 0.0022, px);
	float height = 0.0;  // what is sewn on or pressed in, in metres
#ifdef GEAR
	vec3 col = pads_color;
	float rough = 0.6;
	float spec = 0.4;
	float finish = piece.y;
	vec2 m = vec2(skin_uv.x, 1.0 - skin_uv.y);      // metres round and along the garment
#else
	vec4 skin_map = texture(body_mask, skin_uv);       // open, blood, lips, brows
	vec4 skin_map2 = texture(body_mask2, skin_uv);     // muscle relief, scalp, beard, grease
	vec4 pores = texture(skin_detail, skin_uv * 14.0);
	vec4 patches = texture(skin_detail, skin_uv * 3.1);
	float mouth = head * step(p.y, -0.07) * (1.0 - smoothstep(0.030, 0.034, ax));

	// Skin: redder where blood shows through, sallower where it doesn't, never quite even.
	float blood = skin_map.g * 2.0 - 1.0 + (patches.a - 0.5) * 0.35;
	vec3 col = skin_color * mix(vec3(1.0), vec3(1.10, 0.72, 0.66), clamp(blood * 1.35, 0.0, 1.0));
	col *= mix(vec3(1.0), vec3(0.95, 1.02, 0.93), clamp(-blood * 1.2, 0.0, 1.0));
	col *= 0.965 + 0.07 * patches.a;
	// The hollows between muscles are darker and redder, their crests catch the light.
	float cut = mix(0.30, 1.0, muscle) * (1.0 - 0.45 * feminine);
	cut *= 1.0 - min(1.0, 1.6 * gut) * lower * (1.0 - smoothstep(1.30, 1.36, z));
	float relief = (skin_map2.r * 2.0 - 1.0) * cut;
	col *= mix(vec3(1.0), vec3(0.58, 0.40, 0.34), 0.62 * clamp(relief, 0.0, 1.0));
	col *= 1.0 + 0.13 * clamp(-relief, 0.0, 1.0);
	col *= 1.0 - 0.10 * pores.b * close;
	float rough = skin_roughness + (patches.a - 0.5) * 0.16 - 0.13 * skin_map2.a + 0.05 * pores.b * close;
	float spec = 0.42 + 0.10 * skin_map2.a;
	if (feminine < 0.5) {
		float spot = length(vec2(ax - 0.112, (z - 1.374) * 1.15));
		col *= mix(vec3(1.0), vec3(0.74, 0.55, 0.52), 0.8 * (1.0 - smoothstep(0.009, 0.015, spot)) * step(p.y, -0.05) * lower);
	}
	// a mole here and there
	vec2 grid = skin_uv * 23.0;
	vec2 cell_ = floor(grid);
	float chance = hash2(cell_ + 3.0);
	vec2 at = fract(grid) - 0.25 - 0.5 * vec2(hash2(cell_ + 11.0), hash2(cell_ + 23.0));
	col *= mix(vec3(1.0), vec3(0.50, 0.36, 0.30), step(chance, 0.13) * (1.0 - smoothstep(0.012, 0.022 + 0.05 * chance, length(at))) * 0.75);

	// cropped hair and beard shadow: a tint broken up by the hairs themselves
	float crop = head > 0.0 ? cropped(vec2(hu, z), px) : 0.5;
	float shadow_m = head * skin_map2.b * stubble * (1.0 - feminine);
	col = mix(col, stubble_color * 0.8 + col * 0.12, shadow_m * (0.42 + 0.9 * crop));
	// the hairline is ragged: every hair starts somewhere else. A woman's sideburn is a wisp beside the ear.
	float wisp = mix(0.110, 0.152, smoothstep(1.815, 1.782, z));
	float grows = skin_map2.g * (1.0 - feminine * smoothstep(wisp + 0.003, wisp - 0.004, hp.x));
	float scalp_m = head * clamp((grows * 1.5 - 0.45 + 0.7 * (crop - 0.5)) * 1.4, 0.0, 1.0) * step(0.02, grows) * scalp;
	col = mix(col, scalp_color * (0.30 + 0.9 * crop), scalp_m * 0.96);
	height += 0.00022 * crop * scalp_m;
	rough = mix(rough, 0.66, max(scalp_m, 0.5 * shadow_m));
	sss *= 1.0 - max(scalp_m, 0.7 * shadow_m);

	// lips
	vec3 lip_tint = mix(vec3(0.80, 0.52, 0.50), vec3(0.76, 0.33, 0.35), feminine);
	col = mix(col, skin_color * lip_tint, skin_map.b * mix(0.75, 0.9, feminine));
	rough = mix(rough, 0.38, skin_map.b * 0.7);

	// eyebrows
	float brow = skin_map.a * step(p.y, -0.05);
	brow = mix(brow, brow * brow, feminine);
	col = mix(col, brow_color * 0.7, brow * 0.96);
	rough = mix(rough, 0.6, brow);
	if (feminine > 0.0) {
		// a dark line along the upper lid
		float le = (ax - 0.0345) / 0.0150;
		float lash = stroke(z - 1.7890 - 0.0062 * (1.0 - le * le), 0.0009 + 0.0006 * smoothstep(0.0, 1.0, le), px);
		col = mix(col, brow_color * 0.4, head * step(p.y, -0.07) * lash * step(abs(le), 1.1) * feminine);
	}
#endif

	// face paint (head only; a mask goes over it)
#ifndef GEAR
	if (paint_style > 0) {
		// the face: jaw line to hairline, forward of the ears
		float jaw = 1.664 + 2.6 * hp.x * hp.x;
		float face = head * fill(max(max(jaw - z, z - 1.872), hp.x - 0.118), px);
		if (paint_style == 1) {
			// warrior: a bold stripe under each eye sweeping back across the cheek to a point,
			// with a thinner accent stripe below it
			float s1z = 1.7695 - 0.16 * (hp.x - 0.02);
			float s1 = max(abs(z - s1z) - 0.0068 * (1.0 - smoothstep(0.05, 0.125, hp.x)), 0.013 - hp.x);
			float s2 = max(abs(z - s1z + 0.0175) - 0.004 * (1.0 - smoothstep(0.045, 0.112, hp.x)), 0.022 - hp.x);
			float a1 = head * fill(s1, px);
			float a2 = head * fill(s2, px);
			col = mix(col, paint_color, a1);
			col = mix(col, paint_color2, a2);
			paint = max(a1, a2);
		} else if (paint_style == 2) {
			// skull: pale face, dark eye sockets and nose, stitched teeth and hollow cheeks
			col = mix(col, paint_color, face);
			float sockets = ellipse(rot(hp - vec2(0.034, 1.7935), -0.18), vec2(0.0235, 0.0195));
			float nose = max(dot(vec2(ax, z - 1.777), vec2(0.894, 0.447)), 1.745 - z);
			float tz = z - mz;
			float teeth = max(stroke(tz, 0.0011, px), stroke((fract(p.x / 0.0085 + 0.5) - 0.5) * 0.0085, 0.0008, px)
				* step(abs(tz), 0.011)) * fill(ax - 0.034, px);
			float cheeks = fill(ellipse(hp - vec2(0.06, 1.727), vec2(0.016, 0.024)), px + 0.012);
			col = mix(col, paint_color2, face * cheeks * 0.4);
			col = mix(col, paint_color2, face * max(max(fill(sockets, px), fill(nose, px)), teeth));
			paint = face;
		} else if (paint_style == 3) {
			// half: the left half of the face, with an accent line down the middle and round the eye
			float half_face = face * fill(-p.x, px);
			col = mix(col, paint_color, half_face);
			float ring = stroke(ellipse(vec2(hu, z) - vec2(0.033, 1.7925), vec2(0.022, 0.018)), 0.0018, px);
			col = mix(col, paint_color2, face * max(stroke(p.x, 0.0018, px), ring));
			paint = half_face;
		} else if (paint_style == 4) {
			// stripes from forehead to chin: one through each eye, a thinner one on each cheek
			float taper = smoothstep(jaw, jaw + 0.05, z);
			float a1 = face * fill(abs(hp.x - 0.033) - 0.0062 * taper, px);
			float a2 = face * fill(abs(hp.x - 0.071) - 0.0042 * taper, px);
			col = mix(col, paint_color, a1);
			col = mix(col, paint_color2, a2);
			paint = max(a1, a2);
		} else if (paint_style == 5) {
			// star over the left eye, outlined
			float sd = star5(vec2(hu, z) - vec2(0.033, 1.797), 0.037, 0.45);
			col = mix(col, paint_color2, head * fill(sd - 0.0028, px));
			col = mix(col, paint_color, head * fill(sd, px));
			paint = head * fill(sd - 0.0028, px);
		} else if (paint_style >= 7) {
			// The visor (8) is a separate mesh attached to the head.
			if ((paint_style == 9 || paint_style == 10) && head > 0.5 && mask_style == 0) {
				float lip = ellipse(vec2(p.x, z - mz + 0.001), vec2(0.022, 0.007));
				if (paint_style == 9) {
					stardust(vec2(hu, z), px, mouth * fill(lip, px), col, paint);
				} else {
					punk_paint(vec2(hu, z), px, mouth * fill(lip, px), col, paint);
				}
			} else if (paint_style == 7 && head > 0.5 && mask_style == 0) {
				optic_paint(vec2(-hu, z), px, col, plate, glow);
			}
		} else {
			// cyber: metal plates over the right eye, temple and cheekbone, with glowing circuit
			// traces running off them and a glowing ring round the eye
			vec2 c = vec2(-hu, z);
			float outline = max(max(0.012 - c.x, c.x - 0.128), max(1.748 - z, z - 1.876));
			outline = max(outline, dot(c - vec2(0.012, 1.795), vec2(-0.8, -0.6)));
			plate = head * fill(outline, px);
			float seams = max(stroke(z - 1.836, 0.0007, px), stroke(c.x - 0.079, 0.0007, px) * step(1.836, z));
			seams = max(seams, stroke(c.x - 0.104, 0.0007, px) * step(z, 1.836));
			float rivets = fill(min(min(length(c - vec2(0.02, 1.866)), length(c - vec2(0.118, 1.866))),
				min(length(c - vec2(0.118, 1.758)), length(c - vec2(0.068, 1.758)))) - 0.0022, px);
			col = mix(col, paint_color, plate);
			col = mix(col, paint_color * 0.3, plate * max(seams, rivets * 0.6));
			float tr = min(min(segment(c, vec2(0.05, 1.75), vec2(0.05, 1.73)), segment(c, vec2(0.05, 1.73), vec2(0.066, 1.714))),
				min(segment(c, vec2(0.092, 1.75), vec2(0.092, 1.738)), segment(c, vec2(0.092, 1.738), vec2(0.106, 1.724))));
			tr = min(tr, min(segment(c, vec2(0.014, 1.856), vec2(-0.014, 1.856)), segment(c, vec2(0.126, 1.80), vec2(0.152, 1.80))));
			tr = min(tr, segment(c, vec2(0.152, 1.80), vec2(0.16, 1.784)));
			float pads = min(min(length(c - vec2(0.066, 1.714)), length(c - vec2(0.106, 1.724))),
				min(length(c - vec2(-0.014, 1.856)), length(c - vec2(0.16, 1.784))));
			float circuit = head * max(stroke(tr, 0.001, px), fill(pads - 0.0032, px));
			float ring = head * stroke(ellipse(c - vec2(0.033, 1.7925), vec2(0.0185, 0.0152)), 0.0016, px);
			col = mix(col, paint_color2, max(circuit, ring));
			glow += paint_color2 * (circuit * 1.2 + ring * 2.5);
			paint = max(circuit, ring);
		}
	}

	// tattoo (left arm or pec), slightly faded like ink under the skin
	if (tattoo_style > 0) {
		float ink;
		if (tattoo_style == 3) {
			// chest: a tribal sun over the left pec
			vec2 c = vec2(p.x, z) - vec2(0.088, 1.425);
			float rho = length(c);
			float rays = licks(atan(c.y, c.x) / TAU * 9.0, rho - 0.017, TAU * rho / 9.0, 0.033, 0.4, 9.0);
			ink = fill(min(rho - 0.0115, max(rays, 0.017 - rho)), px + 0.001) * smoothstep(-0.05, -0.08, p.y) * (1.0 - arm);
		} else {
			// left arm frame: s along the arm from the shoulder joint, u round it from the top
			vec3 axis = vec3(0.7648, -0.0476, -0.6424);
			vec3 q = p - vec3(0.21, 0.03, 1.52);
			float s = dot(q, axis);
			vec3 rv = q - s * axis;
			float ar = length(rv);
			float u = atan(dot(rv, vec3(-0.036, -0.998, 0.031)), dot(rv, vec3(0.6424, 0.0, 0.7648))) / TAU;
			float d;
			if (tattoo_style == 1) {
				// armband: a band round the upper arm with thorns curling off both edges
				float v = abs(s - 0.17) - 0.008;
				d = licks(u * 6.0 + step(0.17, s) * 0.5, v, TAU * ar / 6.0, 0.032, 0.35, 6.0);
			} else {
				// sleeve: a shoulder cap with spikes up over the shoulder, long licks down to the
				// elbow and licks rising from a band above the wrist, interlocking with them
				float cw = TAU * ar / 5.0;
				float down = max(licks(u * 5.0, s - 0.06, cw, 0.22, 0.6, 5.0), -s);
				float spikes = max(licks(u * 5.0 + 0.5, -s, cw, 0.045, 0.3, 5.0), s - 0.01);
				float up = max(licks(u * 5.0 + 0.5, 0.49 - s, cw, 0.2, -0.6, 5.0), s - 0.515);
				d = min(min(down, spikes), up);
			}
			ink = fill(d, px + 0.001) * step(0.0, p.x) * fill(ar - 0.1, px);
		}
		col = mix(col, mix(tattoo_color, col, 0.22), ink * 0.88);
	}

#endif

	// pattern on the trunks/singlet (upper) and tights
	float rise = above_hem(p);
	float upper = step(0.0, rise);
	float pat = 0.0;
	if (pattern_style == 1 || pattern_style == 4) {
		// stripe / lightning bolt down the outside of each hip and leg
		float yy = p.y - 0.012;
		float d;
		if (pattern_style == 1) {
			d = abs(yy) - 0.022;
		} else {
			// zig-zag of long diagonals and short steep returns
			float per = 0.11;
			float k = fract(z / per);
			float long_leg = step(k, 0.68);
			float yc = long_leg > 0.5 ? mix(-0.02, 0.02, k / 0.68) : mix(0.02, -0.02, (k - 0.68) / 0.32);
			float slope = 0.04 / (per * mix(0.32, 0.68, long_leg));
			d = abs(yy - yc) / sqrt(1.0 + slope * slope) - 0.012;
		}
		pat = fill(d, px) * fill(0.1 - ax, px);
	} else if (pattern_style == 2) {
		// flames licking up from the bottom edge of the trunks/singlet and of the tights,
		// counted round each leg (mirrored left/right)
		vec2 c = vec2(ax - mix(0.135, 0.118, smoothstep(0.3, 0.8, z)), p.y - 0.005);
		float u = atan(c.y, c.x) / TAU * 10.0;
		float cw = TAU * length(c) / 10.0;
		float v = mix(z - boot_top, rise, upper);
		float h = mix(0.14, 0.1, upper);
		float f = min(licks(u, v, cw, h, 0.45, 10.0), licks(u + 0.5, v, cw, 0.55 * h, 0.45, 10.0));
		pat = fill(f, px);
	} else if (pattern_style == 3) {
		// scattered stars: cells counted round the body (trunks/singlet) or round each leg (tights)
		vec2 c = upper > 0.5 ? vec2(p.x, p.y - 0.01) : vec2(ax - mix(0.135, 0.118, smoothstep(0.3, 0.8, z)), p.y - 0.005);
		float n = upper > 0.5 ? 16.0 : 7.0;
		float ch = 0.065;
		vec2 g = vec2((upper > 0.5 ? atan(c.x, -c.y) : atan(c.y, c.x)) / TAU * n, z / ch);
		vec2 id = vec2(mod(floor(g.x), n), floor(g.y));
		float cw = TAU * length(c) / n;
		vec2 jit = (vec2(hash2(id), hash2(id + 17.0)) - 0.5) * 0.3;
		float r = min(0.021, 0.3 * min(cw, ch)) * (0.75 + 0.35 * hash2(id + 5.0));
		vec2 q = rot((fract(g) - 0.5 - jit) * vec2(cw, ch), hash2(id + 9.0) * 1.2566);
		pat = fill(star5(q, r, 0.45), px) * step(0.22, hash2(id + 31.0));
	} else if (pattern_style == 5) {
		// split down the middle: left half in the pattern colour
		pat = fill(-p.x, px);
	}

#ifdef GEAR
	float tight_m = 0.0;
	float upper_m = 0.0;
	float singlet_m = 0.0;
	float top_m = 0.0;
	float tank_d = tank(p, 1.395, 1.33);
	float hem_d = 1.0;
	float boot_m = piece.x == BOOTS ? 1.0 : 0.0;
	float knee_m = piece.x == KNEEPADS ? 1.0 : 0.0;
	float elbow_m = piece.x == ELBOWPADS ? 1.0 : 0.0;
	float wrist_m = piece.x == WRISTBANDS ? 1.0 : 0.0;
	float shirt_m = piece.x == SHIRT ? 1.0 : 0.0;
	float wear = 0.0;        // how deep in a fold the cloth lies
	if (boot_m > 0.0) {
		col = pattern_style < 6 ? laced_boot(p, m, px, height) : boots_color;
	} else if (shirt_m == 0.0 && pattern_style < 6) {
		col = plain_pad(p, m, px, height);
	}
#else
	float tight_m = lower * tights_on(z, w);
	float hem_d = 1.0;       // distance in from the nearest edge of the garment
	float edge_d = 1.0;      // and from bare skin to it
	hem_d = mix(hem_d, z - boot_top, step(0.5, tight_m) * (1.0 - boots));
	col = mix(col, mix(tights_color, pattern_color, pat), tight_m);

	// trunks, or a singlet: trunks colour up over the chest with straps, trimmed at the edges
	float trunks_m = lower * smoothstep(-w, w, rise) * (1.0 - smoothstep(waist - w, waist + w, z));
	float tank_d = tank(p, 1.395, 1.33);
	float singlet_m = singlet * lower * fill(-rise, px) * fill(tank_d, px);
	float upper_m = max(trunks_m, singlet_m);
	if (lower > 0.5) {
		edge_d = singlet > 0.5 ? max(-rise, tank_d) : max(-rise, z - waist);
	}
	if (upper_m > 0.0) {
		hem_d = singlet > 0.5 ? min(rise, -tank_d) : min(rise, waist - z);
	}
	col = mix(col, mix(trunks_color, pattern_color, pat), upper_m);
	float trim_m = lower * band(z, waist - 0.028, waist, w) * (1.0 - singlet);
	trim_m = max(trim_m, singlet_m * max(stroke(tank_d + 0.0045, 0.0045, px), band(rise, 0.0, 0.009, w)));
	col = mix(col, trim_color, trim_m);

	// sports top: a chest band with straps and a trim-coloured elastic hem, cut generously
	// below the chest so it also covers a bust
	float top_m = 0.0;
	if (top > 0.0) {
		float hem = mix(1.285, 1.25, feminine);
		float top_d = max(tank(p, 1.45, 1.345), hem - z);
		top_m = top * lower * fill(top_d, px);
		edge_d = lower > 0.5 ? min(edge_d, top_d) : edge_d;
		hem_d = mix(hem_d, -top_d, step(0.5, top_m));
		col = mix(col, top_color, top_m);
		col = mix(col, trim_color, top_m * band(z, hem, hem + 0.018, w));
	}

	float boot_m = 0.0;
	float knee_m = 0.0;
	float wrist_m = 0.0;
	float elbow_m = 0.0;
	const float shirt_m = 0.0;
#endif

#ifdef GEAR
	if (shirt_m > 0.0) {
		lower = 1.0;
		col = button_up ? porter_shirt(p, m, px, arm, finish, height) : striped_shirt(p, m, px, arm, finish, height);
		wear = region.g;
	}
#endif

	// Plumage replaces only the garments actually worn.
	float foil = 0.0;
	float gear = 0.0;
	if (pattern_style == 6) {
		float gold;
		vec3 fabric;
		if (z <= waist + w && lower > 0.0) {
			gear = lower * legwear(p, w);
			fabric = plumage_tights(p, px, gold);
			col = mix(col, fabric, gear);
			foil = gold * gear;
		}
		if (boot_m > 0.0) {
			fabric = plumage_boot(p, px, gold);
			col = mix(col, fabric, boot_m);
			foil = mix(foil, gold, boot_m);
			gear = max(gear, boot_m);
		}
		if (knee_m > 0.0) {
			fabric = plumage_pad(p, px, gold);
			col = mix(col, fabric, knee_m);
			foil = mix(foil, gold, knee_m);
			gear = max(gear, knee_m);
		}
		if (arm > 0.0 && wristbands > 0.0 && shirt_m + elbow_m == 0.0) {
			// The thumb has its own skin weights. Project along the arm instead of
			// letting the limb coordinate wrap the cuff back over the thumb.
			vec3 from_wrist = vec3(ax, p.y, z) - vec3(0.66, 0.002, 1.142);
			float t = 0.775 + dot(from_wrist, vec3(0.76, -0.1, -0.64)) / 0.78;
#ifdef GEAR
			float cuff = arm;
#else
			float cuff = arm * band(t, 0.19, 0.27, px);
#endif
			fabric = plumage_cuff(p, t, px, gold);
			col = mix(col, fabric, cuff);
			foil = mix(foil, gold, cuff);
			gear = max(gear, cuff);
		}
		col = mix(col, trim_color, foil);
	}

	// Circuit gear. Keep every garment independently switchable in the editor.
	vec3 diodes = vec3(0.0);
	if (pattern_style == 7) {
		gear = apply_circuit(p, px, arm, lower, shirt_m, boot_m, knee_m, col, foil, diodes);
	}

	if (pattern_style >= STORM) {
		gear = apply_headliner_gear(p, px, arm, lower, shirt_m, upper_m, singlet_m, tank_d,
			top_m, boot_m, knee_m, col, foil);
	}

	// luchador mask over the head (and the neck down to the collar), outlined in the trim colour
	float mask_m = 0.0;
	if (mask_style == 6) {
		if (head > 0.5) {
			mask_m = patchwork_mask(vec2(hu, z), px, col, foil);
		}
	} else if (mask_style >= 4) {
		if (z >= 1.39 - px) {
			if (mask_style == 4) {
				mask_m = apply_quetzal_mask(hp, ax, arm, px, col, foil);
			} else {
				mask_m = eclipse_mask(hp, ax, arm, px, col, foil);
			}
		}
	} else if (mask_style > 0) {
		float eye = ellipse(rot(hp - vec2(0.033, 1.7925), -0.17), vec2(0.0195, 0.0128));
		float mouth_hole = ellipse(vec2(hu, z - 1.7245), vec2(0.024, 0.0135));
		float cover;
		float bottom;   // distance to the mask's lower edge (< 0 = covered)
		float trim;
		if (mask_style == 3) {
			// half: upper face and scalp, edged across the nose and under the eyes, then sweeping
			// down past the ears to the nape
			bottom = 1.765 + 0.1 * min(hp.x, 0.07) - 0.45 * clamp(hp.x - 0.08, 0.0, 0.18) - z;
			cover = head * fill(max(bottom, -eye), px);
			trim = max(stroke(bottom + 0.0035, 0.0035, px), fill(eye - 0.0045, px));
		} else {
			float hang = atan(ax, -p.y);
			bottom = 1.572 + 0.03 * sin(hang) * sin(hang) - z;
			float hole = min(eye, mouth_hole);
			cover = (1.0 - arm) * smoothstep(0.25, 0.45, region.b) * fill(max(bottom, -hole), px);
			trim = max(fill(hole - 0.0045, px), stroke(bottom + 0.003, 0.003, px));
			if (mask_style == 1) {
				// classic: a centre stripe from a point on the forehead over the scalp to the nape
				float tip = p.y < 0.0 ? (1.83 + 2.4 * ax - z) * 0.385 : -1.0;
				trim = max(trim, fill(max(ax - 0.011, tip), px));
			} else {
				// wings: swept-back feathers from the outer corner of each eye over the temples,
				// longest along the top edge
				vec2 o = vec2(0.046, 1.801);
				float f = min(min(feather(hp, o, 0.62, 0.15, 0.012), feather(hp, o, 0.42, 0.135, 0.011)),
					min(feather(hp, o, 0.22, 0.115, 0.01), feather(hp, o, 0.03, 0.09, 0.009)));
				trim = max(trim, fill(f, px));
			}
		}
		mask_m = cover;
		col = mix(col, mix(mask_color, mask_trim, trim), mask_m);
	}

	float cloth = clamp(gear + tight_m + upper_m + top_m + boot_m + knee_m + wrist_m + elbow_m + shirt_m + mask_m, 0.0, 1.0);
	float open_ = 1.0;     // how much of the sky the surface sees
	vec2 tilt = vec2(0.0);
	mat3 frame = gradients(NORMAL, VERTEX, skin_uv);
#ifdef GEAR
	if (finish == RUBBER) {
		// a dark sole with a pale line where it meets the leather, and a tread underneath
		float under = step(1.0, m.y);
		vec2 tread = abs(fract(vec2(m.x + abs(fract(m.y * 24.0) - 0.5) * 0.012, m.y) * vec2(60.0, 90.0)) - 0.5);
		col = vec3(0.022, 0.021, 0.023);
		height -= under * 0.0012 * smoothstep(0.30, 0.42, max(tread.x, tread.y));
		height += (1.0 - under) * 0.0005 * smoothstep(-0.3, 0.3, sin(m.x * 1500.0)) * fine * step(0.006, p.z) * step(p.z, 0.016);
		rough = 0.72;
		spec = 0.35;
		gear = 0.0;
		foil = 0.0;
	} else if (finish == CORD) {
		float light = dot(boots_color, vec3(0.3, 0.6, 0.1));
		col = mix(vec3(0.70, 0.69, 0.66), boots_color * 0.25, smoothstep(0.30, 0.45, light));
		float ply = sin((m.x + p.x * 0.7) * 2600.0);
		col *= 0.82 + 0.18 * ply * fine;
		rough = 0.8;
		spec = 0.3;
		gear = 0.0;
		foil = 0.0;
	} else if (finish == METAL) {
		col = vec3(0.62, 0.60, 0.57);
		foil = 1.0;
		rough = 0.32;
		gear = 0.0;
	} else if (finish == LINING) {
		col = boots_color * 0.45 + 0.01;
		rough = 0.9;
		spec = 0.2;
		foil = 0.0;
		open_ = 0.55;
	} else if (finish == LEATHER) {
		vec4 hide = texture(leather_detail, m / 0.10);
		vec4 worn = texture(leather_detail, m / 0.43 + 0.3);
		tilt = slopes(hide) * 0.75;
		col *= 0.80 + 0.26 * hide.b;
		col = mix(col, col * 1.25 + 0.012, smoothstep(0.55, 0.85, worn.a) * 0.6);
		rough = mix(0.30, 0.50, smoothstep(0.25, 0.8, worn.a)) + 0.10 * (1.0 - hide.b);
		spec = 0.5;
		// it darkens where it runs into the sole and between the laces
		open_ = 1.0 - 0.55 * exp(-max(p.z - 0.0255, 0.0) / 0.0045);
		open_ *= 1.0 - 0.35 * fill(abs(m.x) - 0.014, 0.004 + px) * step(-0.12, p.y);
	} else if (finish == BUTTON) {
		rough = 0.28;
		spec = 0.5;
	} else {
		vec4 knit = texture(cloth_detail, m / (shirt_m > 0.0 ? 0.034 : 0.05));
		tilt = slopes(knit) * fine * (1.0 - 0.45 * shirt_m);
		col *= mix(1.0, 0.72 + 0.42 * knit.b, fine * (1.0 - 0.4 * shirt_m));
		rough = mix(0.72, 0.84, shirt_m);
		spec = mix(0.32, 0.22, shirt_m);
		open_ = 1.0 - 0.55 * smoothstep(0.25, 1.0, wear);
	}
#else
	vec2 form = slopes(texture(body_normal, skin_uv));
	form /= sqrt(max(1.0 - dot(form, form), 0.05));        // this map holds whole normals
	vec4 knit = texture(cloth_detail, skin_uv * 32.0);
	float fabric = max(cloth, max(plate, 0.0));
	float hug = max(max(tight_m, upper_m), max(top_m, gear)) * (1.0 - mask_m);
	float woven = tights * max(tight_m, upper_m) * max(shirt, button_up ? 1.0 : 0.0);     // under a shirt they are trousers, not spandex
	tilt = form * mix(mix(0.8, 1.1, muscle), 0.55, fabric);
	tilt += slopes(texture(body_definition, skin_uv)) * cut * (1.0 - 0.5 * fabric);
	tilt += slopes(pores) * close * 0.9 * (1.0 - fabric) * (1.0 - 0.6 * scalp_m);
	tilt += slopes(knit) * fine * 0.8 * fabric * (1.0 - plate);
	tilt += slopes(texture(cloth_folds, skin_uv)) * hug * (1.0 + 0.9 * woven);
	open_ = skin_map.r;
	open_ *= 1.0 - 0.42 * clamp(relief, 0.0, 1.0) * (1.0 - 0.6 * fabric);
	col *= mix(1.0, 0.80 + 0.30 * knit.b, fine * fabric);
	rough = mix(rough, 0.55, paint);                       // matte greasepaint
	rough = mix(rough, 0.30, plate);
	rough = mix(rough, mix(0.47, 0.86, woven), hug);       // spandex
	rough = mix(rough, 0.42, mask_m);                      // satin
	spec = mix(spec, mix(0.45, 0.16, woven), cloth);
	// Every edge is turned over and stitched, and shades the skin next to it.
	float hem = hug * (1.0 - smoothstep(0.009, 0.0105, hem_d)) * smoothstep(0.0, 0.0012, hem_d);
	height += 0.0010 * hem;
	col *= 1.0 - 0.22 * hug * stitches(hem_d - 0.0062, skin_uv.x * 1.6 + skin_uv.y * 0.9, px);
	open_ *= 1.0 - 0.42 * hug * exp(-abs(hem_d - 0.0115) / 0.0011) * fine;
	open_ *= 1.0 - 0.50 * (1.0 - cloth) * exp(-max(edge_d, 0.0) / 0.0045);
	open_ *= 1.0 - 0.45 * boots * leg * (1.0 - boot_m) * exp(-abs(z - boot_top) / 0.010);
	open_ *= 1.0 - 0.45 * kneepads * leg * exp(-min(abs(z - 0.622), abs(z - 0.460)) / 0.009);
#endif
	sss = mix(sss, 0.0, max(cloth, max(paint * 0.6, plate)));
	rough = mix(rough, 0.30, foil);
	height += 0.00055 * foil;
	NORMAL = normalize(frame * vec3(tilt, 1.0));
	NORMAL = emboss(NORMAL, VERTEX, height, px);
#ifdef GEAR
	float exposed = 0.0;
	float wet = 0.0;
#else
	// Sweat stays on exposed skin. Fade the beads below pixel size while
	// retaining the broad wet highlights at broadcast distance.
	float exposed = 1.0 - max(0.6 * skin_map.b, max(cloth, max(plate, paint)));
	float wet = effort.y * exposed;
	if (wet > 0.0) {
		vec2 uv = vec2(mix(p.x, hu, head), z) * vec2(48.0, 36.0);
		vec2 cell = floor(uv);
		float seed = fract(sin(dot(cell, vec2(27.17, 81.53))) * 43758.54);
		vec2 bead = fract(uv) - (0.2 + 0.6 * fract(vec2(17.0, 31.0) * seed));
		float drop = (1.0 - smoothstep(0.018, 0.089, length(bead * vec2(1.13, 0.94))))
			* smoothstep(seed, seed + 0.15, wet) * (1.0 - smoothstep(0.001, 0.005, px));
		col *= vec3(1.0, 1.0-0.12*effort.z, 1.0-0.09*effort.z);
		col += vec3(0.22, 0.25, 0.28) * drop;
		rough = mix(rough, 0.26 + 0.10 * patches.a, wet * 0.85);
		spec += wet * 0.15;
	}
#endif

	ALBEDO = col * mix(1.0, open_, 0.25);
	AO = open_;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
#ifdef GEAR
	METALLIC = (finish == METAL ? 0.9 : 0.55) * foil;
#else
	METALLIC = 0.55 * foil + 0.85 * plate * (1.0 - mask_m);
#endif
	SPECULAR = spec;
#ifndef NO_SCATTERING
	SSS_STRENGTH = sss;
#endif
	RIM = rim_strength * (1.0 - 0.55 * exposed) * (1.0 - 0.65 * foil) * open_;
	RIM_TINT = 0.6;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION = aura_color * aura * (edge * 6.0 + 0.15) + glow * (1.0 - mask_m);
	// Keep the embroidery legible on the dark entrance ramp.
	float neon = max(gear, mask_style >= 4 ? mask_m : 0.0);
	EMISSION += diodes * gear * (1.0 - mask_m) * 1.45;
	EMISSION += col * (0.12 * foil + neon * (0.03 + 0.14 * edge));
}
