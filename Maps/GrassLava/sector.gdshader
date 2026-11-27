shader_type spatial;
render_mode cull_disabled;
uniform float warning = 0.0;
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
 float shade = sin(world_pos.x * 2.0) * sin(world_pos.z * 2.0) * 0.045;
 vec3 grass = vec3(0.24,0.53,0.16) + shade;
 float stripes = step(0.5,fract((world_pos.x + world_pos.z) * 0.35 - TIME));
 vec3 danger = mix(vec3(0.9,0.035,0.02),vec3(1.0,0.55,0.07),stripes * 0.7);
 ALBEDO = mix(grass,danger,warning);
 EMISSION = danger * warning * (0.15 + 0.2 * sin(TIME * 8.0));
 ROUGHNESS = 1.0;
}
