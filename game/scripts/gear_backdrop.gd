extends RefCounted

## Full only. A single sheet behind the outfit. Screen coordinates keep the
## red disc aligned with the left column even on an ultrawide screen.
const BACK := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;
uniform float aspect = 1.78;
void vertex() {
	// Compatibility uses OpenGL clip space. Leave the depth buffer to the rig.
	POSITION = vec4(VERTEX.xy, -0.999999, 1.0);
}
void fragment() {
	vec2 uv = vec2(UV.x,1.0-UV.y);
	vec2 p = (uv - vec2(0.19,0.395)) * vec2(aspect,1.0);
	vec2 px = floor(FRAGCOORD.xy);
	float grain = fract(52.982 * fract(dot(px, vec2(0.06711056,0.00583715))));
	float r = length(p);
	float line = max(fwidth(r),0.0001);
	float disc = 1.0 - smoothstep(0.245-line,0.245+line,r);
	float rim = 1.0 - smoothstep(0.0006,0.0006+line,abs(r-0.256));
	float cuts = step(0.987,fract(39.0*p.y - 9.0*p.x));
	vec3 paper = mix(vec3(0.105,0.075,0.088),vec3(0.30,0.22,0.22),clamp(1.0-r*2.4,0.0,1.0));
	vec3 sun = mix(vec3(0.52,0.052,0.068),vec3(0.96,0.37,0.16),smoothstep(-0.23,0.21,p.y));
	vec3 ink = mix(paper,sun,disc*(1.0-cuts*0.16));
	ink += vec3(0.53,0.29,0.13)*rim;
	ink *= 1.0-0.71*smoothstep(0.54,0.735,uv.y);
	ink *= 1.0-0.73*smoothstep(0.31,0.44,UV.x);
	ALBEDO = ink + vec3((grain-0.5)*0.037);
}
"""


static func make() -> MeshInstance3D:
	var plate := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	plate.mesh = mesh
	plate.position.z = -5.0
	plate.extra_cull_margin = 10.0
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = BACK
	plate.material_override = mat
	return plate
