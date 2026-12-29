shader_type canvas_item;
render_mode unshaded;
uniform float tone;
uniform float hue_shift;
uniform float flash_amount;
varying vec4 draw_mod;
vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0/3.0, 2.0/3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z+(q.w-q.y)/(6.0*d+e)),d/(q.x+e),q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx+vec3(1.0,2.0/3.0,1.0/3.0))*6.0-3.0);
	return c.z*mix(vec3(1.0),clamp(p-1.0,vec3(0.0),vec3(1.0)),c.y);
}
void vertex(){ draw_mod=COLOR; }
void fragment(){
	vec4 px=texture(TEXTURE, UV);
	if (textureSize(TEXTURE,0).x == 1024) {
		vec3 detail=texture(TEXTURE,UV,-0.55).rgb;
		float y=dot(detail,vec3(0.2126,0.7152,0.0722));
		float lift=0.17*smoothstep(0.055,0.38,y)*(1.0-smoothstep(0.46,0.96,y));
		px.rgb=min(detail+lift,vec3(1.0));
	}
	vec3 rgb=px.rgb*draw_mod.rgb;
	rgb=tone>=0.0?mix(rgb,vec3(1.0),tone):rgb*(1.0+tone);
	if(abs(hue_shift)>0.000001){
		vec3 hsv=rgb2hsv(rgb); hsv.x=fract(hsv.x+hue_shift); rgb=hsv2rgb(hsv);
	}
	rgb=mix(rgb,vec3(1.0),clamp(flash_amount*0.85,0.0,1.0));
	COLOR=vec4(rgb,px.a*draw_mod.a);
}
