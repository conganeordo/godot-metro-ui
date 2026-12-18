shader_type canvas_item;
render_mode unshaded;
uniform float angle_radians=0.0;
uniform float perspective=0.22;
void fragment(){
	vec2 uv=UV*2.0-1.0;
	float cc=cos(angle_radians);
	float ss=sin(angle_radians)*perspective;
	float dy=cc-uv.y*ss;
	if(abs(dy)<0.0001){COLOR.a=0.0;}
	else{
		float y=uv.y/dy;
		float x=uv.x*(1.0+y*ss);
		vec2 edge=1.0-abs(vec2(x,y));
		float soft=max(0.001,max(fwidth(x),fwidth(y)));
		COLOR.a*=smoothstep(-soft,soft,min(edge.x,edge.y));
	}
}
