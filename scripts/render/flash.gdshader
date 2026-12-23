shader_type canvas_item;
// 当たった敵を本当に白く光らせる（2026-11-29、桜井さんの原則 #130・#132）。
// modulate で明るくするだけだと、赤いスライムやイノシシは赤いままで、構えの赤い点滅と見分けにくい。
// flash の分だけ白へ寄せる。足元の影（半透明）は白くしない。
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 c = COLOR;  // Godot 4 の COLOR には、もう絵の色がかかっている（もう一度かけると、当たったあとずっと暗いままになる）
	if (c.a > 0.6) {
		c.rgb = mix(c.rgb, vec3(1.0), flash);
	}
	COLOR = c;
}
