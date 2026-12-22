shader_type spatial;
// What the ring, the arenas and the props are made of: steel, paint, vinyl, cloth, concrete, wood...
// The meshes (blender/wrestle_gen/solids.py) carry texture coordinates in metres, so one tiling picture
// of each material fits everything. Surfaces (surfaces.gd) sets the uniforms.
//   COLOR: r = how open the place is, g = 1 on rounded edges, b = a shade of its own for each piece

uniform vec3 albedo : source_color = vec3(0.5);
uniform float roughness = 0.5;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform vec3 emission : source_color = vec3(0.0);
uniform float glow = 0.0;
uniform float uneven = 0.0;         // how much the glow differs from piece to piece, and across each

uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 repeats = vec2(0.0);   // repeats of the detail per metre; 0 = none
uniform float relief = 1.0;         // how strongly its bumps show
uniform float tone = 0.0;           // how far it lightens and darkens the colour
uniform float polish = 0.0;         // how far smudges and scratches change the roughness
uniform float variety = 0.0;        // how much one piece differs from the next
uniform float sheen = 0.0;          // light caught by fibres at a glancing angle
uniform float wear = 0.0;           // paint lost along edges
uniform vec3 bare : source_color = vec3(0.55, 0.56, 0.58);

uniform bool printed = false;       // UV2 is a place on this picture, which replaces the colour
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float lit = 0.0;            // how brightly the picture shines by itself

// Cloth with a lamp at its foot for every whole step of UV2.x: one colour left of the ring, one right.
uniform float uplight = 0.0;
uniform vec3 uplight_left : source_color = vec3(1.0);
uniform vec3 uplight_right : source_color = vec3(1.0);

varying float across;

void vertex() {
	across = (MODEL_MATRIX * vec4(VERTEX, 1.0)).x;
}

void fragment() {
	vec3 colour = albedo;
	vec3 shine = emission * glow;
	if (printed) {
		vec3 print = texture(picture, UV2).rgb;
		colour *= print;
		shine += print * lit;
	}
	colour *= 1.0 + variety * (COLOR.b - 0.5);
	float rough = roughness;
	float metal = metallic;
	if (repeats.x > 0.0) {
		vec4 d = texture(detail, UV * repeats);
		float smudge = texture(detail, UV * repeats * 0.23 + 0.31).a;
		shine *= mix(1.0, (0.12 + 1.5 * COLOR.b * COLOR.b) * (0.25 + 1.5 * d.b), uneven);
		colour *= 1.0 + tone * (d.b - 0.5) + 0.5 * tone * (smudge - 0.5);
		rough += polish * (smudge - 0.5) + 0.5 * polish * (0.5 - d.b);
		vec2 n = (d.rg * 2.0 - 1.0) * relief;
		NORMAL = normalize(NORMAL + TANGENT * n.x + BINORMAL * n.y);
		if (wear > 0.0) {
			float lost = smoothstep(0.42, 0.58, COLOR.g * 0.55 + (smudge - 0.5) * 0.9 + (d.b - 0.5) * 0.5) * wear;
			colour = mix(colour, bare * (0.8 + 0.4 * d.b), lost);
			metal = mix(metal, 1.0, lost);
			rough = mix(rough, 0.36, lost);
		}
	}
	colour += colour * sheen * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = colour * mix(1.0, COLOR.r, 0.6);
	AO = COLOR.r;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = specular;
	if (uplight > 0.0) {
		float up = 1.0 - UV2.y;
		float reach = (fract(UV2.x) - 0.5) / (0.16 + 0.42 * up);
		float pool = exp(-reach * reach) * exp(-up * 2.1) * smoothstep(-0.02, 0.05, up);
		shine += (colour + 0.012) * mix(uplight_left, uplight_right, step(0.0, across)) * pool * COLOR.r * uplight;
	}
	EMISSION = shine;
}
