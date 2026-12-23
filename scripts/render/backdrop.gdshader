// 箱庭の後ろの景色（Backdrop、2026-12-24）。地方ごとの空の色・月と星・遠くに浮かぶ島の影・下を流れる雲。
// ドット絵に見えるよう、320×180 の点の粗さで描く。カメラを回すと、遠くの景色もゆっくり回る。
shader_type canvas_item;
render_mode unshaded;

uniform vec3 top : source_color = vec3(0.1, 0.12, 0.2);
uniform vec3 mid : source_color = vec3(0.15, 0.2, 0.3);
uniform vec3 low : source_color = vec3(0.05, 0.06, 0.1);
uniform vec3 glow : source_color = vec3(0.4, 0.5, 0.6);
uniform vec3 cloud_col : source_color = vec3(0.4, 0.5, 0.6);
uniform float glow_power = 0.4;
uniform float cloud_power = 0.5;
uniform float stars = 0.5;
uniform float moon = 0.0;
uniform float islands = 1.0;
// 島の並びの種（地方ごとに変える）
uniform float place = 0.0;
uniform float angle = 0.0;
uniform float time = 0.0;

// カメラを1回転させる間に、画面が何枚ぶん流れるか（整数なら、1回転でぴったりつながる）
const float TURN = 3.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// 横が per でくり返すノイズ
float noise(vec2 p, float per) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, per);
	float x1 = mod(i.x + 1.0, per);
	return mix(mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), u.x), mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), u.x), u.y);
}

// 遠くの浮き島：上が平らで、下がとがった影。n は画面1枚の数、row は高さの中心
float island(vec2 uv, float turn, float n, float row, float size, float seed) {
	float x = (uv.x + turn) * n;
	float id = mod(floor(x), n * TURN);
	float r = hash(vec2(id, seed));
	if (r < 0.35) {
		return 0.0;
	}
	float cx = 0.5 + (hash(vec2(id, seed + 1.0)) - 0.5) * 0.3;
	float w = size * (0.6 + 0.6 * r) * n;
	float dx = (fract(x) - cx) / w;
	if (abs(dx) > 1.0) {
		return 0.0;
	}
	float y0 = row + (hash(vec2(id, seed + 2.0)) - 0.5) * 0.16 + sin(time * 0.25 + r * 20.0) * 0.004;
	float bump = floor(hash(vec2(floor(dx * 5.0), id + seed)) * 3.0) * 0.007;
	float depth = size * 1.5 * (1.0 - pow(abs(dx), 1.3)) * (0.75 + 0.5 * hash(vec2(floor(dx * 9.0), id)));
	return step(y0 - bump, uv.y) * step(uv.y, y0 + depth);
}

void fragment() {
	vec2 px = floor(UV * vec2(320.0, 180.0));
	vec2 uv = px / vec2(320.0, 180.0);
	float turn = fract(angle / 6.2831853) * TURN;
	// 細かい市松のむらで、色の段を目立たなくする
	float dither = (mod(px.x + px.y, 2.0) - 0.5) * 0.02;
	float y = uv.y + dither;
	vec3 col = y < 0.55 ? mix(top, mid, smoothstep(0.0, 0.55, y)) : mix(mid, low, smoothstep(0.55, 1.0, y));
	// 星
	vec2 sp = vec2(mod(px.x + floor(turn * 320.0), 320.0 * TURN), px.y);
	float s = hash(sp);
	float tw = 0.6 + 0.4 * sin(time * 1.5 + s * 900.0);
	col += vec3(0.8, 0.85, 1.0) * step(0.9975, s) * stars * tw * (1.0 - smoothstep(0.35, 0.75, uv.y));
	// 月
	vec2 m = (vec2(fract((uv.x + turn) / TURN) * TURN, uv.y) - vec2(0.27, 0.27)) * vec2(16.0 / 9.0, 1.0);
	float md = length(m);
	col += glow * moon * 0.35 * smoothstep(0.34, 0.05, md + dither);
	col = mix(col, vec3(0.93, 0.92, 0.82), moon * step(md, 0.075) * 0.85);
	// 箱庭の後ろのほんのりした光（箱庭のりんかくを浮かび上がらせる）
	vec2 g = (uv - vec2(0.5, 0.56)) * vec2(1.25, 1.0);
	col = mix(col, glow, glow_power * smoothstep(0.62, 0.0, length(g) + dither));
	// 遠くの島（奥ほど空の色に近い）
	col = mix(col, mix(low, mid, 0.45), islands * island(uv, turn, 5.0, 0.42, 0.05, 3.0 + place) * 0.8);
	col = mix(col, low * 0.7, islands * island(uv, turn + 0.13, 3.0, 0.66, 0.10, 11.0 + place) * 0.85);
	// 下を流れる雲（3段の濃さ）
	if (cloud_power > 0.0) {
		float per = 6.0 * TURN;
		vec2 c = vec2((uv.x + turn) * 6.0 + time * 0.03, uv.y * 11.0);
		float n = noise(c, per) * 0.6 + noise(c * vec2(2.0, 2.0) + vec2(0.0, 7.0), per * 2.0) * 0.3 + noise(c * vec2(4.0, 4.0) + vec2(0.0, 3.0), per * 4.0) * 0.1;
		float a = smoothstep(0.62, 1.05, uv.y) * 0.75 + n * 0.62 - 0.42 + dither;
		a *= smoothstep(0.55, 0.8, uv.y);
		col = mix(col, cloud_col, floor(clamp(a, 0.0, 0.6) * 8.0) / 8.0 * cloud_power);
	}
	COLOR = vec4(col, 1.0);
}
