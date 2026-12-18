shader_type canvas_item;
render_mode unshaded;
uniform float angle_degrees=0.0;
uniform vec4 card=vec4(26.,12.,300.,62.);
uniform float hinge=1.0;
void fragment(){
	vec2 dims=1.0/TEXTURE_PIXEL_SIZE;
	vec2 px=UV*dims;
	vec2 center=card.xy+card.zw*.5;
	vec2 q=px-center;
	float radius=max(card.z,card.w)*1.65;
	float a=radians(angle_degrees);
	float s=sin(a);
	float den=cos(a)+q.x*s/radius;
	float u=(px.x-hinge)/max(.00001,den);
	float d=1.0-u*s/radius;
	vec2 object_px=vec2(u+hinge,q.y*d+center.y);
	vec2 uv=object_px/dims;
	vec2 sd=min(object_px-card.xy,card.xy+card.zw-object_px);
	float aa=max(.2,max(fwidth(object_px.x),fwidth(object_px.y))*.49);
	float in_card=smoothstep(-aa,aa,min(sd.x,sd.y));
	vec4 rgba=texture(TEXTURE,clamp(uv,vec2(0.),vec2(1.)));
	COLOR=vec4(rgba.rgb,rgba.a*in_card*step(.00001,den)*step(.02,d));
}
