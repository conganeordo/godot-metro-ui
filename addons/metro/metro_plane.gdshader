shader_type canvas_item;
render_mode unshaded;
uniform sampler2D bitmap : filter_linear, repeat_disable;
uniform vec2 plane_size=vec2(1.);
uniform vec4 rect_xywh=vec4(0.,0.,1.,1.);
uniform float angle_degrees=0.;
uniform float axis=0.;
uniform bool around_x=false;
uniform bool full_camera=true;
uniform bool show_plane=true;
uniform float focal_length=0.;
uniform bool soft_edges=false;
uniform bool exact_projection=false;
void fragment() {
	vec2 p=UV*plane_size;
	vec2 center=full_camera ? plane_size*.5 : rect_xywh.xy+rect_xywh.zw*.5;
	float d=focal_length>0. ? focal_length : max(plane_size.x,plane_size.y)*(full_camera ? 1.65 : 1.15);
	vec2 q=p-center;
	float a=radians(angle_degrees);
	float s=sin(a);
	float pc=around_x ? q.y : q.x;
	float center_axis=around_x ? center.y : center.x;
	float den=cos(a)+(exact_projection ? 1. : -1.)*pc*s/d;
	float u=(pc-axis+center_axis)/max(.00001,den);
	float depth=1.-u*s/d;
	vec2 input_px=around_x ? vec2(q.x*depth+center.x,u+axis) : vec2(u+axis,q.y*depth+center.y);
	vec2 uv=(input_px-rect_xywh.xy)/rect_xywh.zw;
	vec2 tex=clamp(uv,vec2(0.),vec2(1.));
	float clip=step(0.,uv.x)*step(0.,uv.y)*step(uv.x,1.)*step(uv.y,1.);
	if (soft_edges) {
		vec2 aa=clamp(fwidth(uv)*.58,vec2(.00001),vec2(.014));
		vec2 edge=smoothstep(-aa,aa,min(uv,vec2(1.)-uv));
		clip=edge.x*edge.y;
	}
	vec4 c=texture(bitmap,tex);
	COLOR=vec4(c.rgb,c.a*clip*step(.00001,den)*step(.02,depth)*(show_plane ? 1. : 0.));
}
