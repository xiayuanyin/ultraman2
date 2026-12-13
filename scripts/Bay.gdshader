shader_type canvas_item;

void fragment() {
	vec3 scene = texture(TEXTURE, UV).rgb;
	float light = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	float foreground = smoothstep(0.30, 0.55, UV.y);
	vec3 softer = mix(scene, vec3(light), 0.15);
	COLOR.rgb = mix(scene, mix(softer, vec3(0.56), 0.10), foreground);
}
