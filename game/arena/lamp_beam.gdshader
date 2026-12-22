shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, ambient_light_disabled;
// The shaft of light from a lamp through the haze: a strip along the beam, turned to face the camera.
// Instances as in lamp_flare.gdshader. The strip runs from -1 to 1 across and from 0 to 1 along.

uniform float level = 1.0;
uniform float clock = 0.0;
#include "res://arena/lamp_swing.gdshaderinc"

varying flat vec3 tint;
varying float sideways;     // metres from the middle
varying float radius;
varying float along;
varying vec3 place;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 way = swung(MODEL_MATRIX, INSTANCE_CUSTOM.w, clock);
	vec3 camera = INV_VIEW_MATRIX[3].xyz;
	along = VERTEX.y;
	vec3 middle = at + way * along * INSTANCE_CUSTOM.y;
	vec3 side = cross(way, camera - middle);
	side /= max(length(side), 0.0001);
	radius = 0.10 + along * INSTANCE_CUSTOM.y * tan(radians(INSTANCE_CUSTOM.z) * 0.5);
	sideways = VERTEX.x * radius;
	place = middle + side * sideways;
	// seen from the end, a flat strip is no beam any more
	vec3 from_lamp = normalize(camera - at);
	float turned = length(cross(way, from_lamp));
	tint = COLOR.rgb * COLOR.a * smoothstep(0.06, 0.40, turned) * level;
	// nor may it veil the view of a camera that looks down past the lamp
	tint *= 1.0 - smoothstep(-1.2, 0.2, camera.y - at.y) * step(way.y, -0.5);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	float across = clamp(abs(sideways) / max(radius, 0.001), 0.0, 1.0);
	float soft = 1.0 - across * across;
	soft *= soft;
	float fade = pow(clamp(1.0 - along, 0.0, 1.0), 1.7) * smoothstep(0.0, 0.02, along);
	float thin = 0.10 / (0.10 + 0.32 * radius);
	// slow wisps of haze
	vec3 q = place * 0.9 + vec3(clock * 0.13, -clock * 0.05, clock * 0.09);
	float haze = 0.82 + 0.18 * sin(q.x * 1.7 + sin(q.y * 2.3 + q.z)) * sin(q.z * 1.9 + sin(q.x * 1.3));
	float near = smoothstep(0.4, 2.2, length(place - INV_VIEW_MATRIX[3].xyz));
	ALBEDO = tint * soft * fade * thin * haze * near * 0.55;
}
