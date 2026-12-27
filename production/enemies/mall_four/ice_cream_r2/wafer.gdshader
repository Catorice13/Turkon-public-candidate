shader_type spatial;
uniform bool knob = false;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = knob ? 0.4 : 0.45;
	// The flared rim shades the lattice. Lift the baked flour colour, not the specular.
	EMISSION = COLOR.rgb * vec3(0.81, 0.66, 0.42) * (knob ? 0.36 : 1.0);
}
