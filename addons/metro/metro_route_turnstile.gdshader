shader_type canvas_item;
render_mode unshaded;
uniform bool enabled=false;
uniform float hinge=39.;
uniform float chrome=50.;
uniform vec4 angles=vec4(0.);
uniform vec4 tops=vec4(0.);
uniform vec4 ends=vec4(0.);
uniform vec4 shown=vec4(0.);
uniform vec4 base:source_color=vec4(.063,.169,.220,1.);
void fragment(){
	vec2 dims=1./TEXTURE_PIXEL_SIZE;
	vec2 p=UV*dims;
	if(!enabled||p.y>=dims.y-chrome){
		COLOR=texture(TEXTURE,UV);
	}else{
		float d=max(dims.x,dims.y)*1.65;
		vec4 found=base;
		for(int i=3;i>=0;i--){
			if(shown[i]<.5)continue;
			float a=radians(angles[i]);
			float s=sin(a);
			float den=cos(a)+(p.x-dims.x*.5)*s/d;
			if(den<.001)continue;
			float u=(p.x-hinge)/den;
			float depth=1.-u*s/d;
			if(depth<.02)continue;
			float center=(tops[i]+ends[i])*.5;
			vec2 src=vec2(u+hinge,(p.y-center)*depth+center);
			if(src.x>=0.&&src.x<dims.x&&src.y>=tops[i]&&src.y<ends[i]) {
				found=texture(TEXTURE,src/dims);
			}
		}
		COLOR=found;
	}
}
