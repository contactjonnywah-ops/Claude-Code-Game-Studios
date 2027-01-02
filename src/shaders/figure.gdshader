shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
// A man and everything he carries. `moves` holds every position of every part: a row is a moment,
// three points are one part. Two moments of one movement are blended, and that with another movement.
#include "res://src/shaders/common.gdshaderinc"
uniform sampler2D moves : filter_nearest, repeat_disable;
uniform sampler2DArray stuff : filter_linear_mipmap, repeat_enable;
uniform vec3 now = vec3(0.);   // first row, second row, how far between
uniform vec3 was = vec3(0.);   // the movement he comes from
uniform float fresh = 1.;      // 1: only the new one
uniform vec3 robe = vec3(.36, .355, .34);
uniform vec3 pants = vec3(.24, .235, .24);
uniform vec3 trim = vec3(.15, .14, .16);
uniform vec3 hair = vec3(.17, .13, .12);
uniform vec3 scarf = vec3(.47, .45, .42);
uniform sampler2D skin_color : filter_linear_mipmap_anisotropic; // a body made with Meshy brings its own cloth
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D skin_rough : filter_linear_mipmap;
uniform bool masked = false;   // his model covers his face already
uniform float skin_light = 0.; // above 0: his dark cloth is lifted, by the shade of his robe, so that a cut can be seen coming
uniform bool loose = false;    // he falls by his own weight: his parts come from `live` instead
uniform vec4 live[288];
uniform bool broken = false;    // the movement before was cut short: he comes from the pose in `live`
uniform vec2 slope = vec2(0.); // how the ground rises to his left and ahead: his feet go with it
uniform bool lost = false;     // his hat has come off and lies at `hat`
uniform vec4 hat[3];
uniform float seed = 9.;
uniform float soak = 0.;       // blood from his own wound
uniform float gore = 0.;       // blood of others, thrown over him
uniform int grip = -1;         // the carried part his hands close round
uniform float reach = .2;      // and how far from the middle of it they may be
uniform vec2 fists = vec2(0.); // left, right: closed round something else
uniform int hidden = -1;       // a carried part that is put away
uniform ivec4 away = ivec4(-1); // and some he has not got: from the first to the second, the third and the fourth
// A blade went through him (src/fight/severed.gd): he is drawn only on one side of a plane, and what came off only on the other
uniform int limb = 0;          // 1 head, 2 left arm, 3 right arm, 4 left leg, 5 right leg, 6 everything below the belt; 0: he is whole
uniform bool keeps = true;     // this is the man; false: this is what came off
uniform vec4 cut_at = vec4(0.); // where, as the body is built, and how wide the flesh is there
uniform vec3 cut_way = vec3(0., 1., 0.); // towards what came off
uniform float ragged = 0.;     // metres: torn by powder, not cut by a blade
uniform int cut_on = 1;        // the part that the wound goes with
uniform ivec4 flown = ivec4(0); // carried parts that are not on this side, a bit for each
uniform float bare = 0.;       // 1: no straw on his head
uniform float rim = 5.;        // how strong the lamp behind him is
const vec3 J[18] = { vec3(0), vec3(0), vec3(0, .71, .02), vec3(.19, .46, 0), vec3(-.19, .46, 0), vec3(.422, .286, 0), vec3(-.422, .286, 0), vec3(.10, -.03, 0), vec3(-.10, -.03, 0), vec3(.128, -.459, .012), vec3(-.128, -.459, .012), vec3(.422, .286, 0), vec3(-.422, .286, 0), vec3(.638, .124, 0), vec3(-.638, .124, 0), vec3(.150, -.888, 0), vec3(-.150, -.888, 0), vec3(0) };
global uniform vec3 moon;
varying vec3 B;
varying flat vec4 own;  // colour of a carried thing, or part in .w
varying flat float mat;
varying float deep;
varying float its;     // how much of this point belongs to the limb that is cut; below 0: to his hat, which is neither
varying flat vec3 raw_at; // the middle of the wound as the eye sees it, and which way it looks
varying flat vec3 raw_way;

vec4 cell(int part, int k, float row) { return texelFetch(moves, ivec2(part * 3 + k, int(row + .5)), 0); }
mat4 part_at(int q) {
	mat4 m = mat4(1.);
	if (loose) {
		for (int k = 0; k < 3; k++) m[k] = live[q * 3 + k];
		return m;
	}
	for (int k = 0; k < 3; k++) {
		m[k] = mix(cell(q, k, now.x), cell(q, k, now.y), now.z);
		if (fresh < 1.) m[k] = mix(broken ? live[q * 3 + k] : mix(cell(q, k, was.x), cell(q, k, was.y), was.z), m[k], fresh);
	}
	return m;
}

bool of_limb(int q) {
	if (limb == 1) return q == 2;
	if (limb == 6) return q > 2 && q < 7 || q > 10 && q < 15;
	int e = limb & 1;
	return limb < 4 ? q == 3 + e || q == 5 + e || q == 11 + e || q == 13 + e : q == 7 + e || q == 9 + e || q == 15 + e;
}

vec3 turned(vec3 v, vec3 a, float by) { return v * cos(by) + cross(a, v) * sin(by) + a * dot(a, v) * (1. - cos(by)); }

void vertex() {
	B = VERTEX;
	mat = UV.x;
	// A forearm turns a hand palm up and palm down. In a body made with Meshy the whole arm
	// takes part in that turn, COLOR.b of it, or the wrist would be wrung like a cloth. An empty hand opens.
	int hand = -1; float roll = 0.; vec3 root = vec3(0.), arm = vec3(0.);
	if (abs(mat - 50.) < .5 && COLOR.b > 0.) {
		int e = VERTEX.x > 0. ? 0 : 1; hand = 13 + e; root = J[3 + e]; arm = normalize(J[hand] - root);
		mat4 f = part_at(5 + e), h = part_at(hand); mat3 F = mat3(f[0].xyz, f[1].xyz, f[2].xyz), H = mat3(h[0].xyz, h[1].xyz, h[2].xyz);
		vec3 to = normalize(F * (arm * H)), z = F * (vec3(0., 0., 1.) * H), c = cross(to, arm); z += cross(c, z) + cross(c, cross(c, z)) / (1.001 + dot(to, arm));
		roll = atan(dot(cross(vec3(0., 0., 1.), z), arm), z.z);
		float held = fists[e];
		if (grip >= 0) {
			mat4 g = part_at(grip); vec3 d = vec3(h[0].w - g[0].w, h[1].w - g[1].w, h[2].w - g[2].w), y = normalize(vec3(g[0].y, g[1].y, g[2].y)); float up = dot(d, y);
			held = max(held, (1. - smoothstep(.06, .14, length(d - y * up))) * (1. - smoothstep(reach - .04, reach + .04, abs(up))));
		}
		VERTEX = root + turned(VERTEX + CUSTOM2.xyz * (1. - held) - root, arm, roll * COLOR.b); NORMAL = turned(NORMAL + CUSTOM3.xyz * (1. - held), arm, roll * COLOR.b);
	}
	mat4 M = mat4(vec4(0), vec4(0), vec4(0), vec4(0));
	vec4 s = CUSTOM1 / max(dot(CUSTOM1, vec4(1)), 1e-4);
	its = 0.;
	for (int i = 0; i < 4; i++) {
		if (s[i] <= 0.) continue;
		int q = int(CUSTOM0[i] * 255. + .5);
		mat4 m = part_at(q);
		if (limb > 0 && of_limb(q)) its += s[i];
		if (q < 18) for (int k = 0; k < 3; k++) m[k].w -= dot(m[k].xyz, J[q]);
		if (q == hand) for (int k = 0; k < 3; k++) { vec3 r = turned(m[k].xyz, arm, roll); m[k].w += dot(m[k].xyz - r, root); m[k].xyz = r; } // its own share is in the point already
		M += m * s[i];
	}
	// straw, edge and cord; sandals are straw too
	if (lost && int(CUSTOM0[0] * 255. + .5) == 2 && (abs(mat - 4.) < .5 || abs(mat - 11.) < .5)) { its = -1.; for (int k = 0; k < 3; k++) { M[k] = hat[k]; M[k].w -= dot(hat[k].xyz, J[2]); } }
	int own_ = int(CUSTOM0[0] * 255. + .5);
	if (limb > 0 && own_ > 17 && (flown[own_ / 32] >> (own_ % 32) & 1) > 0 || own_ == hidden || own_ >= away.x && own_ <= away.y || own_ == away.z || own_ == away.w || bare > .5 && abs(mat - 4.) < .5) M = mat4(vec4(0, 0, 0, 0), vec4(0, 0, 0, 1.), vec4(0), vec4(0));
	if (limb > 0) {
		mat4 m = part_at(cut_on); vec4 c = vec4(cut_at.xyz - J[cut_on], 1.); vec3 d = keeps ? cut_way : -cut_way;
		raw_at = (MODELVIEW_MATRIX * vec4((c * m).xyz, 1.)).xyz; raw_way = normalize((MODELVIEW_MATRIX * vec4((vec4(d, 0.) * m).xyz, 0.)).xyz);
	}
	vec4 at = vec4(VERTEX, 1.);
	VERTEX = (at * M).xyz;
	NORMAL = normalize((vec4(NORMAL, 0.) * M).xyz);
	if (!loose) { float low = 1. - smoothstep(.1, .95, VERTEX.y); VERTEX.y += dot(slope, VERTEX.xz) * low - .18 * length(slope) * (1. - low); }
	if (mat > 99.) {
		own = COLOR;
		deep = 1.;
	} else {
		own = vec4(0, 0, 0, UV.y);
		deep = COLOR.r;
		if (COLOR.g > 0.) {
			mat4 lag = part_at(17);
			VERTEX += vec3(lag[0].z, lag[1].z, lag[2].z) * COLOR.g;
		}
	}
}

// small drops thrown over him, big and little ones: how much of a place is covered
float flecks(vec2 p, float much) {
	float on = 0.;
	for (int o = 0; o < 2; o++) {
		vec2 i = floor(p), f = fract(p) - .5; float h = hash2(i + 3.7);
		vec2 c = (vec2(hash2(i), hash2(i + 9.1)) - .5) * .5, d = (f - c) * vec2(1.25, .75 + .3 * h); float big = .34 * h * h * step(1. - much, hash2(i + 5.3));
		on = max(on, smoothstep(big, big * .6, length(d) + (grain2(p * 5.) - .5) * .10) * step(.02, big)); p = p * 2.7 + 17.;
	}
	return on;
}

float line(float d, float k) { float f = fwidth(d) + 1e-5; return 1. - smoothstep(k, k + f * 1.4, abs(d)); }

void fragment() {
	int k = int(mat + .5);
	float flesh = -1., past = 1.;
	if (limb > 0 && k < 99) {
		past = dot(B - cut_at.xyz, cut_way); if (ragged > 0.) past += ragged * (grain2(B.xy * 31. + B.z * 27.) + .5 * grain2(B.xz * 83. + B.y * 61.) - .75);
		bool off = its > -.5 && (limb == 1 ? past > 0. || its > .6 : limb == 6 ? past > 0. && its < .5 : past > 0. && its > .5);
		if (its < -.5 ? !keeps : off == keeps) discard;
		// through the hole one looks at the inside of him: there the flesh is drawn, as flat as the blade left it
		vec3 to = normalize(VERTEX); float into = dot(to, raw_way), far = dot(raw_at, raw_way) / into;
		if (!FRONT_FACING && into < 0. && far > 0. && far < length(VERTEX) + .03) { float wide = length(to * far - raw_at) / cut_at.w; if (wide < 1.35) flesh = wide; }
	}
	vec3 n = NORMAL, c = vec3(.1);
	float rough = .92, gloss = 0., layer = 7., wide = .058, bump = 1., x = abs(B.x);
	float age = grain2(B.xy * vec2(9., 7.) + seed * 5. + B.z * 6.);
	if (k > 99) {
		c = own.rgb;
		float hi = max(c.r, max(c.g, c.b)), gray = (hi - min(c.r, min(c.g, c.b))) / max(hi, .02);
		// a blade is steel, all else is wood, cord or straw
		if (gray < .16 && hi > .42) gloss = .8;
		layer = -1.;
	} else if (k == 50) {
		c = texture(skin_color, UV2).rgb; layer = -1.;
		// nobody in this story shows a face: what the cloth leaves free of his is only darkness
		if (!masked && own.w > .5 && B.y > .60 && c.r > c.b * 1.25 + .02) c = vec3(.013);
		c = mix(vec3(dot(c, vec3(.33))), c, .9) * .74; if (skin_light > 0.) { float up = skin_light * robe.g; c *= up / (1. + up * dot(c, vec3(.33))); } rough = max(texture(skin_rough, UV2).g, .72);
		vec3 px = dFdx(VERTEX), py = dFdy(VERTEX), r1 = cross(py, n), r2 = cross(n, px); vec2 ux = dFdx(UV2), uy = dFdy(UV2);
		vec3 T = r1 * ux.x + r2 * uy.x, L = r1 * ux.y + r2 * uy.y; float most = max(dot(T, T), dot(L, L));
		vec2 r = texture(skin_normal, UV2).rg * 2. - 1.;
		if (most > 1e-20) n = normalize((T * r.x - L * r.y) / sqrt(most) + n * sqrt(max(1. - dot(r, r), .05)));
	} else if (k == 0) {
		c = robe;
		// what is woven into the cloth, by who he is; a farmer's jacket has patches
		vec2 q = vec2(x - .19, B.y - .46);
		float t = dot(q, vec2(.8, -.6)), u = -dot(q, vec2(.6, .8));
		bool arm = t > 0. && x > .2 && B.y > -.12;
		float g = arm ? u : B.x, l = arm ? t : B.y;
		int kind = int(seed + .5);
		if (kind == 1) c *= 1. - .30 * line(fract(g * 26. + B.z * 8.) - .5, .10);
		else if (kind == 2) c = mix(c, c * 1.55, .55 * line(fract(l * 19.) - .5, .08));
		else if (kind == 3) c = mix(c, c * .55, .5 * line(fract(g * 17. + B.z * 9.) - .5, .07) + .5 * line(fract(l * 17.) - .5, .07));
		else if (kind == 4) c = mix(c, c * 1.4, .6 * smoothstep(.10, .07, length(fract(vec2(g * 15. + floor(l * 15.) * .5, l * 15.)) - .5)));
		else if (kind == 9) {
			vec2 e = vec2(arm ? t - .17 : B.x + .085, arm ? u : B.y - .02);
			float d = max(abs(e.x), abs(e.y) * 1.15);
			if (d < .045) c = mix(robe, vec3(.50, .47, .42), .45) * (1. - .5 * line(d - .040, .0012) * step(.5, fract((e.x + e.y) * 70.)));
		}
		c *= .80 + .34 * age;
		if (B.z > 0. && x < .13 && B.y > .19 && x < .227 * (B.y - .20)) c = vec3(.62, .435, .34) * .8;
	} else if (k == 1) {
		c = (seed > 8.5 && B.y > -.075 && (x > .05 || B.z < 0.) ? robe : pants) * (.82 + .30 * age);
		c = mix(c, vec3(.36, .29, .21), .55 * smoothstep(.20, .0, B.y + .86) * step(B.y, -.5));
	} else if (k == 2 || k == 12) {
		c = vec3(.60, .42, .33);
		// nobody in this story shows a face: under the straw and over the cloth there is only darkness
		if (k == 12 || own.w > .5 && B.y > .56) { c = vec3(.013); layer = -1.; }
	} else if (k == 3 || k == 14) {
		float a = atan(B.x, B.z - .01);
		c = hair * (.5 + .72 * grain2(vec2(a * 46., B.y * 5.)));
		layer = -1.; gloss = .15;
	} else if (k == 4) {
		c = vec3(.70, .57, .33); layer = 11.; wide = .17; bump = 1.5;
		if (B.y > .5) {
			// straw sewn round and round, over ribs
			vec3 h = B - vec3(0., .77, .014);
			float r = length(vec2(h.x, h.z * .98 + h.y * .2)), a = atan(h.x, h.z);
			c *= .74 + .30 * step(.5, fract(r * 52. + step(.5, fract(a * 11.)) * .5));
			c *= 1. - .35 * line(fract(a * 11.) - .5, .03) * smoothstep(.02, .08, r);
			c *= (1. - .45 * line(r - .17, .0025)) * (.78 + .35 * grain2(vec2(a * 3., r * 16.)));
		}
	} else if (k == 5) {
		// strips wound round the shins and the forearms, one over the edge of the other
		vec2 q = vec2(x - .19, B.y - .46);
		float f = fract((B.y < -.38 ? B.y + (B.x - sign(B.x) * .14) * .38 + B.z * .22 : dot(q, vec2(.8, -.6)) - dot(q, vec2(.6, .8)) * .32 + B.z * .25) * 21.);
		c = vec3(.74, .69, .58) * (.72 + .33 * f) * (1. - .55 * line(f - .02, .03)) * (.82 + .25 * age); wide = .075;
	} else if (k == 6) c = trim * 1.1;
	else if (k == 7) { c = vec3(.125, .115, .13) * (.6 + .8 * step(.2, fract(B.y * 19.))); gloss = .5; layer = 10.; wide = .21; }
	else if (k == 8) c = vec3(.42, .03, .036);
	else if (k == 9) { c = vec3(.78, .62, .30); gloss = .8; layer = -1.; }
	else if (k == 10) c = scarf * (.80 + .32 * age);
	else if (k == 11) { c = vec3(.34, .27, .19); layer = -1.; }
	else { c = vec3(.17, .16, .18); gloss = .4; layer = -1.; }
	float open = k == 10 ? max(deep, .8) : deep; // the ends of the scarf hang free
	if (!FRONT_FACING && k != 10) c *= .45;
	if (k == 0 || k == 1) {
		// cloth lies in folds: pleats down the trousers, creases that pull from the shoulder and the belt
		float near = smoothstep(20., 7., -VERTEX.z);
		vec2 q = vec2(x - .19, B.y - .46);
		float t = dot(q, vec2(.8, -.6)), u = -dot(q, vec2(.6, .8)), h;
		if (k == 1) h = (seed > 8.5 ? .30 : .62) * pow(.5 + .5 * sin(atan(B.z - .01, x - .115) * 6. + B.y * 2.), 2.) * smoothstep(.05, -.18, B.y) + .35 * grain2(vec2(B.y * 7. + B.x * 6., B.z * 9. + x * 5.));
		else if (t > 0. && x > .2 && B.y > -.12) h = .75 * pow(grain2(vec2(t * 21. + u * 9., u * 13. + B.z * 17.)), 1.5);
		else h = .8 * pow(grain2(vec2(B.y * 11. + x * 17., B.x * 9. + B.z * 11. + B.y * 3.)), 1.5);
		vec3 px = dFdx(VERTEX), py = dFdy(VERTEX), r1 = cross(py, n), r2 = cross(n, px);
		float de = dot(px, r1), H = h * .053 * near;
		vec3 m = abs(de) * n - sign(de) * (dFdx(H) * r1 + dFdy(H) * r2);
		if (dot(m, m) > 1e-18) n = normalize(m);
		c *= mix(1., .62 + .55 * smoothstep(.0, .35, h), near); // it is darker where the cloth goes in
	}
	if (layer >= 0.) {
		vec3 px = dFdx(B), py = dFdy(B), a = abs(cross(px, py));
		vec2 u = (a.z >= a.x && a.z >= a.y ? B.xy : a.x > a.y ? B.zy : B.xz) / wide;
		vec4 s = texture(stuff, vec3(u, layer));
		float near = smoothstep(9., 3., -VERTEX.z);
		c *= mix(1., pow(max(s.r * 2., .02), .8) * 1.05, near);
		n = normalize(n + (vec3(s.ba * 2. - 1., 0.)) * near * .55 * bump);
	}
	c *= c;
	if (k != 7 && k != 9 && k < 99) c *= .7; // the night is damp, and damp cloth is dark
	c = stock(c);
	float red = 0., wet = .5;
	if (k < 99 && own.w < .5 && soak > .02) {
		// it soaks into the cloth from the cut and runs down in streaks
		vec3 q = B - vec3(0., .30, 0.); float down = max(0., -q.y), run = pow(grain2(vec2(B.x * 24. + B.z * 15., B.y * 1.7 + 4.)), 1.6);
		float d = length(q * vec3(1., q.y < 0. ? .75 - .40 * run : 1., .6)) + (grain2(B.xy * 11. + B.z * 8.) - .5) * .13 + (grain2(B.xy * 37. + B.z * 24.) - .5) * .05;
		float far = .03 + .25 * soak; red = smoothstep(far + .012, far - .035, d); wet = smoothstep(far, far * .35, d);
	}
	if (gore > .03) {
		float front = smoothstep(-.10, .08, B.z);
		red = max(red, flecks(B.xy * 13. + B.z * 9., gore * (.15 + .75 * front)));
	}
	if (limb > 0 && k < 99 && its > -.5 && (limb == 1 || its > .5 || limb == 6)) { // and the cloth at the edge of it is soaked
		float soaked = smoothstep(.17, .02, abs(past) + (grain2(B.xy * 19. + B.z * 15.) - .5) * .16); red = max(red, soaked); wet = max(wet, soaked);
	}
	// wet cloth is still cloth: weave and folds show through, and where most of it is it is darkest
	float weave = clamp(dot(c, STOCK) / max(dot(stock(robe * robe), STOCK), .01), .40, 1.15);
	ALBEDO = mix(c, mix(vec3(.115, .0015, .002), vec3(.040, .0004, .0007), wet) * weave, red * .95);
	NORMAL = n;
	METALLIC = gloss > .7 ? .7 : 0.;
	ROUGHNESS = mix(rough, .28, max(gloss, red * (.35 + .4 * wet)));
	if (flesh >= 0.) {
		vec2 q = (INV_VIEW_MATRIX * vec4(VERTEX, 0.)).xz; float torn = grain2(q * 60. + B.xy * 40.), edge = flesh + (torn - .5) * .16, bone = smoothstep(.23, .17, edge);
		ALBEDO = mix(mix(vec3(.17, .0022, .003), vec3(.050, .0005, .0009), smoothstep(.62, .95, edge)) * (.6 + .7 * torn), vec3(.17, .135, .10), bone * (limb == 6 ? step(.5, 1. - flesh) : 1.));
		NORMAL = normalize(raw_way + (vec3(torn, grain2(q * 47.), .5) - .5) * .35); METALLIC = 0.; ROUGHNESS = .22; c = vec3(0.);
	}
	SPECULAR = .35;
	AO = smoothstep(.0, .75, open);
	AO_LIGHT_AFFECT = .6;
	// the lamp behind the actor, on the side the moon is on
	vec3 m = (VIEW_MATRIX * vec4(moon, 0.)).xyz, lamp = normalize(vec3(.62 * clamp(m.x * 4., -1., 1.), 0., -.8) + (VIEW_MATRIX * vec4(0., .55, 0., 0.)).xyz);
	float turned = 1. - clamp(dot(n, VIEW), 0., 1.), thin = smoothstep(0., .16, 1. - turned);
	vec3 back = (c * 2.2 + .10 + gloss * .4) * smoothstep(-.05, .75, dot(n, lamp)) * thin * pow(turned, 1.7) * mix(.2, 1., deep);
	// further off a man is a shape: a thin line all round
	back += .18 * pow(turned, 2.4) * smoothstep(2.7, 8.7, -VERTEX.z) * (.55 + .45 * (INV_VIEW_MATRIX * vec4(n, 0.)).y);
	back *= 1. - .75 * red;
	EMISSION = back * rim * (k == 3 || k == 14 || k == 12 ? .12 : 1.);
	if (stark > .5) {
		ALBEDO = vec3(0.); SPECULAR = 0.; METALLIC = 0.; ROUGHNESS = 1.;
		// only the cut itself is white, a slash across him, and what runs out of it: not all that is wet, nor every speck
		vec2 w = B.xy - vec2(0., .27); float slash = abs(w.y * .80 - w.x * .60 + (grain2(B.xy * 23.) - .5) * .05), runs = smoothstep(.55, .75, grain2(vec2(B.x * 34., B.y * 1.5))) * step(w.y * .80 - w.x * .60, 0.) * smoothstep(.30, .05, -w.y);
		float cut = own.w < .5 && k < 99 ? smoothstep(.1, .5, soak) * red * max(smoothstep(.040, .028, slash), runs * .9) : 0.; cut = max(smoothstep(.4, .6, cut), step(0., flesh));
		float line = pow(turned, 3.) * smoothstep(-.2, .6, dot(n, lamp)) * thin;
		EMISSION = MARK * mix(vec3(.55 * line, 0., 1.), vec3(0., 1., 0.), cut);
	}
}
