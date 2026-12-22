// How the crowd moves. A person has no skeleton: `motion` holds the bones of every frame of every
// movement (blender/wrestle_gen/fans_motion.py), and each fan picks from them by a seed. A sign starts at
// the same seat as its holder with the same seed, so both do the same. Seeds >= 1 hold a sign.
uniform float excitement : hint_range(0.0, 1.0) = 0.3;
// Gasp, near fall, title celebration, seconds since the cue.
uniform vec4 reaction = vec4(0.0);
uniform sampler2D motion : filter_linear, repeat_disable;
uniform vec4 clips[24];     // first row, frames, seconds
uniform ivec2 groups[6];    // first clip and how many: calm, lively, gasp, roar, title, sign

const int CALM = 0, LIVELY = 1, GASP = 2, ROAR = 3, TITLE = 4, SIGN = 5;
const int BONES = 26, BOARD = 25;

// Keep seeds constant within each triangle. Interpolation noise changes the hash.
varying flat vec4 custom;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

struct Pose {
	vec4 x, y, z;
};

// The rows of `motion` that a fan shows, and how much of each. Returns how far the fan is shouting.
float choose(float seed, float height, out float rows[4], out float parts[4]) {
	float r = fract(seed);
	float keen = hash(r * 91.7);
	bool holds = seed >= 1.0;
	float now = TIME * (0.85 + 0.3 * keen) + r * 20.0;
	float start = hash(r * 53.7) * 0.72;
	float live = smoothstep(start, start + 0.12, excitement);
	float react = clamp(max(reaction.x, max(reaction.y, reaction.z)), 0.0, 1.0);
	int which[4];
	which[0] = holds ? groups[SIGN].x : groups[CALM].x + int(hash(r * 17.3) * float(groups[CALM].y));
	which[1] = holds ? groups[SIGN].x + 1 : groups[LIVELY].x + int(hash(r * 29.9) * float(groups[LIVELY].y));
	which[2] = holds ? groups[SIGN].x + 2 : groups[GASP].x + int(hash(r * 7.7) * float(groups[GASP].y));
	bool cheers = reaction.z > reaction.y;
	which[3] = holds ? groups[SIGN].x + 1 : (cheers ? groups[TITLE].x + int(hash(r * 5.1) * float(groups[TITLE].y))
			: groups[ROAR].x + int(hash(r * 5.1) * float(groups[ROAR].y)));
	parts[0] = (1.0 - react) * (1.0 - live);
	parts[1] = (1.0 - react) * live;
	parts[2] = reaction.x;
	parts[3] = max(reaction.y, reaction.z);
	float total = parts[0] + parts[1] + parts[2] + parts[3];
	for (int i = 0; i < 4; i++) {
		vec4 clip = clips[which[i]];
		float at = now / clip.z;
		if (i == 3 && reaction.w > 0.0) {
			// everyone jumps at the cue; the title celebration rolls up the stands
			at = (reaction.w + keen * 0.22 - (cheers ? height * 0.16 : 0.0)) / clip.z;
		}
		rows[i] = clip.x + fract(at) * clip.y + 0.5;
		parts[i] /= total;
	}
	return clamp(live * smoothstep(0.35, 0.6, hash(r * 61.4) * 0.6 + excitement * 0.7) + reaction.x + reaction.y + reaction.z, 0.0, 1.0);
}

void add_bone(inout Pose pose, int bone, float row, float part, vec2 texel) {
	float x = float(bone * 3) + 0.5;
	float y = row * texel.y;
	pose.x += part * textureLod(motion, vec2(x * texel.x, y), 0.0);
	pose.y += part * textureLod(motion, vec2((x + 1.0) * texel.x, y), 0.0);
	pose.z += part * textureLod(motion, vec2((x + 2.0) * texel.x, y), 0.0);
}

// Move a point with a bone and, for `share` of the way, with a second one.
void bend(inout vec3 at, inout vec3 normal, int bone, int other, float share, float rows[4], float parts[4]) {
	Pose pose = Pose(vec4(0.0), vec4(0.0), vec4(0.0));
	vec2 texel = 1.0 / vec2(textureSize(motion, 0));
	for (int i = 0; i < 4; i++) {
		if (parts[i] > 0.002) {
			add_bone(pose, bone, rows[i], parts[i] * (1.0 - share), texel);
			if (share > 0.0) {
				add_bone(pose, other, rows[i], parts[i] * share, texel);
			}
		}
	}
	vec4 p = vec4(at, 1.0);
	at = vec3(dot(pose.x, p), dot(pose.y, p), dot(pose.z, p));
	normal = normalize(vec3(dot(pose.x.xyz, normal), dot(pose.y.xyz, normal), dot(pose.z.xyz, normal)));
}
