shader_type canvas_item;
render_mode unshaded;
uniform float angle_degrees = 0.;
uniform float axis_inset = -25.;
uniform float camera_factor = 1.65;
void fragment() {
	vec2 dims=1./TEXTURE_PIXEL_SIZE;
	vec2 p=UV*dims;
	vec2 center=dims*.5;
	float d=max(dims.x,dims.y)*camera_factor;
	float a=radians(angle_degrees);
	float sin_a=sin(a);
	float px=p.x-center.x;
	float den=cos(a)-px*sin_a/d;
	float u=(px-axis_inset+center.x)/max(.001,den);
	float depth=1.-u*sin_a/d;
	vec2 at=vec2(u+axis_inset, (p.y-center.y)*depth+center.y)/dims;
	float inside=step(vec2(0.),at).x*step(vec2(0.),at).y*step(at,vec2(1.)).x*step(at,vec2(1.)).y;
	vec4 color=texture(TEXTURE,clamp(at,vec2(0.),vec2(1.)));
	COLOR=vec4(color.rgb,color.a*inside*step(.001,den)*step(.02,depth));
}
