shader_type canvas_item;
render_mode unshaded;
uniform sampler2D front_face : filter_linear, repeat_disable;
uniform sampler2D back_face : filter_linear, repeat_disable;
uniform vec2 canvas_dimensions=vec2(1.);
uniform vec4 card_bounds=vec4(0.,0.,1.,1.);
uniform vec2 tilt_amount=vec2(0.);
uniform float camera_distance=1000.;
uniform bool two_sided=true;
void fragment(){
	vec2 p=UV*canvas_dimensions;
	vec2 origin=card_bounds.xy+card_bounds.zw*.5;
	float sx=sin(tilt_amount.x), cx=cos(tilt_amount.x);
	float sy=sin(tilt_amount.y), cy=cos(tilt_amount.y);
	vec3 ex=vec3(cy,sx*sy,-cx*sy), ey=vec3(0.,cx,sx);
	vec3 n=cross(ex,ey);
	vec3 ray=vec3(p-origin,camera_distance);
	float den=dot(n,ray);
	float hit_t=camera_distance*n.z/(abs(den)>.0001 ? den : .0001);
	vec3 hit=vec3(0.,0.,-camera_distance)+ray*hit_t;
	vec2 local=vec2(dot(hit,ex),dot(hit,ey))/max(vec2(.01),card_bounds.zw);
	bool back=n.z<0. && two_sided;
	if (back) local.x=-local.x;
	vec2 cell_uv=clamp(local+.5,vec2(0.),vec2(1.));
	vec4 texel=back ? texture(back_face,cell_uv) : texture(front_face,cell_uv);
	float edge_mask=(1.-step(.501,abs(local.x)))*(1.-step(.501,abs(local.y)));
	COLOR=vec4(texel.rgb,texel.a*edge_mask*step(.0001,hit_t)*step(.004,abs(n.z)));
}
