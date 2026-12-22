shader_type spatial;
// The LED boards round the stands and on the stage: messages running past in dots of light.
// UV2: x = how many board heights along, y = 0..1 down the board. boards.png holds 64 heights of messages.

uniform sampler2D letters : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 colour_a : source_color = vec3(1.0, 0.17, 0.84);
uniform vec3 colour_b : source_color = vec3(0.0, 0.9, 1.0);
uniform float level = 1.0;
uniform float clock = 0.0;

const float LENGTH = 64.0;
const float DOTS = 32.0;        // from top to bottom

void fragment() {
	vec2 at = vec2(UV2.x + clock * 0.55, UV2.y);
	vec2 dot_at = at * DOTS;
	// from afar the dots melt together
	float far = clamp(max(fwidth(UV2.x), fwidth(UV2.y)) * DOTS * 1.6 - 0.25, 0.0, 1.0);
	vec2 cell = mix((floor(dot_at) + 0.5) / DOTS, at, far);
	vec2 step_x = dFdx(UV2) / vec2(LENGTH, 1.0);
	vec2 step_y = dFdy(UV2) / vec2(LENGTH, 1.0);
	float ink = textureGrad(letters, vec2(cell.x / LENGTH, cell.y), step_x, step_y).r;
	float dot_shape = 1.0 - smoothstep(0.30, 0.46, length(fract(dot_at) - 0.5));
	float shape = mix(dot_shape, 0.50, far);
	vec3 colour = mix(colour_a, colour_b, smoothstep(-0.35, 0.35, sin(at.x / LENGTH * TAU * 5.0)));
	vec3 field = colour.gbr * 0.02 + colour * 0.035;
	ALBEDO = vec3(0.012);
	ROUGHNESS = 0.45;
	EMISSION = (mix(field, mix(colour, vec3(1.0), 0.22) * 2.6, ink) * shape) * level;
}
