shader_type spatial;
// Every number plate in the game: stamped letters on a white or yellow reflecting sheet, from one small sheet of letters
// (tools/modeling/plate_letters.py). The number comes from NumberPlates.pack(): with the vehicle in plate_no, or in the mesh.
// A plate wider than three heights carries one line, any other two.
instance uniform vec4 plate_no : instance_index(3) = vec4(0.0);

uniform sampler2D letters_tex : repeat_disable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float dust : hint_range(0.0, 1.0) = 0.27;

const float LONG = 65.0;      // a letter in its own millimetres: height, width, gap, gap between groups
const float WIDE = 32.0;
const float GAP = 7.5;
const float SPACE = 17.0;
const float PX = 1.1077;      // pixels of the sheet for one of them
const vec2 CELL = vec2(64.0, 96.0);
const vec2 SHEET = vec2(768.0, 288.0);

varying flat vec4 num;        // district and letters, digits, yellow, spare
varying flat float wide;      // width over height
varying vec2 at;              // from the upper left corner, in heights of the plate
varying float sheet;          // bare reflecting sheet, for light()

void vertex() {
	bool own = plate_no.x > 0.5;
	num = own ? plate_no : CUSTOM0;
	// w above 0: a bought model, whose plates lie on a picture of 2 by 8.
	wide = own && plate_no.w > 0.0 ? plate_no.w : UV2.x;
	vec2 uv = UV;
	if (own && plate_no.w > 0.0) {
		// The corners sit just inside their square, so this finds the same square for all four.
		uv = uv * vec2(2.0, 8.0);
		uv -= floor(uv);
	}
	at = uv * vec2(wide, 1.0);
}

// Distance to the edge of the stroke in letter millimetres, + inside, and how much is covered. q from the upper left corner.
vec2 letter(vec2 q, int which, float lod) {
	vec2 p = (q - vec2(WIDE, LONG) * 0.5) * PX + CELL * 0.5;
	vec2 rim = vec2(0.5 * exp2(lod));
	if (any(lessThan(p, vec2(0.0))) || any(greaterThan(p, CELL))) {
		return vec2(-6.0, 0.0);
	}
	vec2 t = textureLod(letters_tex, (vec2(float(which % 12), float(which / 12)) * CELL + clamp(p, rim, CELL - rim)) / SHEET, lod).rg;
	return vec2((t.r - 0.5) * 16.0 / PX, t.g);
}

int sign_at(int i, int code, int digits) {
	switch (i) {
		case 0: return 29;                                    // T
		case 1: return 23;                                    // N
		case 2: return (code % 100) / 10;
		case 3: return (code % 100) % 10;
		case 4: return 9 + (code / 100) % 27;
		case 5: return (code / 2700) > 0 ? 9 + code / 2700 : -1;
		case 6: return digits / 1000;
		case 7: return (digits / 100) % 10;
		case 8: return (digits / 10) % 10;
	}
	return digits % 10;
}

// Letters i0 to i1 in a row of this height, in the middle between two edges.
vec2 row(vec2 p, int i0, int i1, float high, float middle, float left, float right, float mm) {
	int code = int(num.x + 0.5);
	int digits = int(num.y + 0.5);
	float all = -GAP;
	for (int i = i0; i <= i1; i++) {
		if (sign_at(i, code, digits) >= 0) {
			all += WIDE + (i > i0 && i % 2 == 0 && i < 8 ? SPACE : GAP);
		}
	}
	float k = min(high / LONG, (right - left) / all);
	vec2 q = vec2(p.x - (left + right) * 0.5, p.y - middle) / k + vec2(all, LONG) * 0.5;
	float lod = clamp(log2(max(mm / k * PX, 1.0)), 0.0, 4.0);
	vec2 best = vec2(-6.0, 0.0);
	float x = 0.0;
	for (int i = i0; i <= i1; i++) {
		int s = sign_at(i, code, digits);
		if (s < 0) {
			continue;
		}
		if (i > i0) {
			x += WIDE + (i % 2 == 0 && i < 8 ? SPACE : GAP);
		}
		if (q.x > x - GAP * 0.5 && q.x < x + WIDE + GAP * 0.5) {
			best = letter(q - vec2(x, 0.0), s, lod);
		}
	}
	return vec2(best.x * k, best.y);     // distance in plate heights
}

float strip() {
	return wide > 3.0 ? 0.31 : 0.19;
}

vec2 number(vec2 p, float mm) {
	if (num.x < 0.5) {
		return vec2(-1.0, 0.0);
	}
	float l = strip() + 0.055;
	float r = wide - (wide > 3.0 ? 0.13 : 0.085);
	if (wide > 3.0) {
		return row(p, 0, 9, 0.555, 0.525, l, r, mm);
	}
	return p.y < 0.5 ? row(p, 0, 5, 0.385, 0.285, l, r, mm) : row(p, 6, 9, 0.385, 0.735, l, r, mm);
}

vec2 bolts(vec2 p) {                       // distance to the nearer bolt, and which
	vec2 a = wide > 3.0 ? vec2(wide * 0.30, 0.135) : vec2(strip() + 0.13, 0.735);
	vec2 b = wide > 3.0 ? vec2(wide * 0.76, 0.135) : vec2(wide - 0.13, 0.735);
	return vec2(min(distance(p, a), distance(p, b)), distance(p, a) < distance(p, b) ? 0.0 : 1.0);
}

float frame(vec2 p) {                      // the raised line round the plate, + inside it
	vec2 e = abs(p - vec2(wide, 1.0) * 0.5) - vec2(wide, 1.0) * 0.5 + 0.10;
	float d = length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - 0.10;
	return 0.0085 - abs(d + 0.030);
}

float up(vec2 p, float mm) {
	float d = max(number(p, mm).x, frame(p));
	float h = smoothstep(-0.013, 0.006, d);
	float b = bolts(p).x;
	return h + 1.5 * sqrt(clamp(1.0 - b * b / 0.0016, 0.0, 1.0));
}

void fragment() {
	vec2 ax = dFdx(at);
	vec2 ay = dFdy(at);
	float px = max(sqrt(length(ax) * length(ay)), 0.00001);     // plate heights in one pixel
	vec2 ink = number(at, px);
	// Near, the edge comes out of the distance and stays sharp; far away the covered share keeps it calm.
	float near = 1.0 - smoothstep(0.006, 0.014, px);
	float black = mix(ink.y, clamp(ink.x / px + 0.5, 0.0, 1.0), near);
	black = max(black, clamp(frame(at) / px + 0.5, 0.0, 1.0) * min(1.0, 0.017 / px));

	vec4 soft = texture(noise_tex, at * 0.23 + fract(num.yx * vec2(0.137, 0.0171)));
	vec4 fine = texture(noise_tex, at * 1.9 + fract(num.xy * 0.0313));
	bool yellow = num.z > 0.5;
	vec3 paper = yellow ? vec3(0.70, 0.36, 0.003) : vec3(0.73, 0.74, 0.73);
	float blue = clamp((strip() - at.x) / px + 0.5, 0.0, 1.0);
	float k = (strip() - 0.085) / 88.0;                     // I is narrow, so IND stands closer
	vec2 q = (at - vec2(0.062, wide > 3.0 ? 0.70 : 0.80)) / k;
	float word = 0.0;
	if (q.x > 0.0 && q.x < 88.0 && q.y > 0.0 && q.y < LONG) {
		int i = q.x < 13.0 ? 0 : (q.x < 52.5 ? 1 : 2);
		word = letter(q - vec2(i == 0 ? -11.0 : (i == 1 ? 17.0 : 56.0), 0.0), i == 0 ? 18 : (i == 1 ? 23 : 13), clamp(log2(max(px / k * PX, 1.0)), 0.0, 4.0)).y;
	}
	vec3 base = mix(paper, mix(vec3(0.008, 0.035, 0.17), vec3(0.75), word), blue);
	// Black rubbed off the high parts, mostly along their edges.
	float own = fract(num.y * 0.61803 + num.x * 0.3819);          // some are washed and new, some never
	float rub = smoothstep(0.72, 0.90, fine.r * 0.6 + soft.g * 0.4 + 0.12 * fract(own * 5.7) - 0.06 + 0.15 * (1.0 - smoothstep(0.0, 0.012, abs(ink.x)))) * near;
	vec3 c = mix(base, mix(vec3(0.005), paper * 0.55, rub * 0.6), black);

	c *= 1.0 - 0.28 * smoothstep(-0.022, -0.002, max(ink.x, frame(at))) * (1.0 - black) * near;      // shade in the bend beside them

	float b = bolts(at).x;
	float head = clamp((0.039 - b) / px + 0.5, 0.0, 1.0);
	float ring = (1.0 - smoothstep(0.039, 0.058, b)) * (1.0 - head);
	c = mix(c * (1.0 - 0.55 * ring), vec3(0.34, 0.33, 0.32), head);

	// Road dust: more at the lower edge and beside what stands up.
	float low = smoothstep(0.35, 1.0, at.y + (soft.r - 0.5) * 0.7);
	float beside = smoothstep(-0.030, -0.004, ink.x) * (1.0 - black) * near;
	float dirt = clamp(dust * (0.45 + 1.4 * own * own) * (0.30 + low + 0.5 * beside) * (0.55 + 0.9 * fine.g), 0.0, 0.8);
	ALBEDO = mix(c, vec3(0.27, 0.205, 0.14), dirt * (1.0 - 0.85 * black));
	ROUGHNESS = mix(mix(0.36, 0.44, black), 0.9, dirt);
	METALLIC = head * 0.7 * (1.0 - dirt);
	SPECULAR = mix(0.4, 0.14, black);
	sheet = (1.0 - black) * (1.0 - head) * (1.0 - blue * 0.7) * (1.0 - dirt);

	// Pressed tin is never quite flat, each plate in its own way.
	vec2 slope = vec2(sin(at.x * 2.3 + own * 40.0), cos(at.y * 3.1 + own * 23.0)) * (0.015 + 0.05 * fract(own * 7.3));
	if (near > 0.0) {
		float e = max(0.004, px * 0.7);
		float h = up(at, px);
		slope += vec2(up(at + vec2(e, 0.0), px) - h, up(at + vec2(0.0, e), px) - h) / e * 0.017 * near;
		vec3 vx = dFdx(VERTEX);
		vec3 vy = dFdy(VERTEX);
		float turn = sign(ax.x * ay.y - ax.y * ay.x);
		vec3 right = normalize((vx * ay.y - vy * ax.y) * turn);
		vec3 down = normalize((vy * ax.x - vx * ay.x) * turn);
		NORMAL = normalize(NORMAL - right * slope.x - down * slope.y);
	}
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 lit = ATTENUATION * LIGHT_COLOR / PI;
	// Reflecting sheet looks darker than paint by day. Without this a yellow plate turns to cream in the evening sun.
	DIFFUSE_LIGHT += nl * lit * (LIGHT_IS_DIRECTIONAL ? mix(1.0, num.z > 0.5 ? 0.38 : 0.8, sheet) : 1.0);
	vec3 half_way = normalize(LIGHT + VIEW);
	float a = ROUGHNESS * ROUGHNESS;
	float nh = clamp(dot(NORMAL, half_way), 0.0, 1.0);
	float g = a / (nh * nh * (a * a - 1.0) + 1.0);
	SPECULAR_LIGHT += min(g * g, 40.0) * 0.0018 * nl * lit * SPECULAR_AMOUNT;
	if (!LIGHT_IS_DIRECTIONAL) {               // the sheet sends a lamp's light back to where it came from
		DIFFUSE_LIGHT += pow(clamp(dot(VIEW, LIGHT), 0.0, 1.0), 40.0) * smoothstep(0.0, 0.35, nl) * sheet * 1.8 * lit;
	}
}
