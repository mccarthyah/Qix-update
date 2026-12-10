shader_type sky;
// A twilight vault above the loom. No cubemap or texture download.
void sky(){
	vec3 d=EYEDIR;
	float h=max(0.,d.y);
	float angle=atan(d.z,d.x);
	float glow=pow(max(0.,dot(normalize(vec3(-.6,.12,-.8)),d)),8.);
	vec3 horizon=mix(vec3(.28,.34,.42),vec3(.60,.32,.45),glow);
	vec3 c=mix(horizon,vec3(.039,.046,.102),1.-exp(-h*4.5));
	float wave=.22+.12*sin(angle*3.+.7)+.05*cos(angle*7.);
	float curtain=exp(-13.*abs(h-wave))*(.5+.5*sin(angle*11.+h*5.));
	c+=vec3(.039,.066,.12)*curtain;
	vec2 s=d.xz/(h+.28)*180.;
	float star=step(.985,fract(sin(dot(floor(s),vec2(127.1,311.7)))*4375.54))*(1.-smoothstep(.02,.23,length(fract(s)-.5)));
	c+=vec3(.53,.59,.68)*star*smoothstep(.06,.35,h);
	// Low layered ridges hold the horizon beneath the distant gantries.
	float ridge=.036+.024*sin(angle*9.)+.009*cos(angle*23.);
	c=mix(vec3(.19,.23,.30),c,smoothstep(ridge-.002,ridge+.002,d.y));
	COLOR=c;
}
