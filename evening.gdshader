shader_type sky;
float hash(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise2(vec2 p){
 vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
uniform float daylight = 0.0;
uniform float twilight = 0.0;
uniform float stars_amount = 0.3;
uniform float clouds = 0.1;
void sky(){
 vec3 d=EYEDIR;
 float y=max(d.y,0.0);
 vec3 horizon=mix(vec3(0.022,0.033,0.067),vec3(0.73,0.85,0.98),daylight);
 vec3 zenith=mix(vec3(0.003,0.006,0.019),vec3(0.09,0.39,0.81),daylight);
 horizon=mix(horizon,vec3(0.97,0.39,0.19),twilight*0.78);
 vec3 base=mix(horizon,zenith,smoothstep(0.0,0.68,y));
 vec2 p=d.xz/(y+0.12)*vec2(2.1,4.0);
 float haze=noise2(p)*0.55+noise2(p*2.03)*0.3+noise2(p*4.15)*0.15;
 float cover=smoothstep(0.4,0.8,haze)*clouds;
 base=mix(base,mix(vec3(0.083,0.095,0.15),vec3(0.98),daylight),cover);
 vec2 stars=SKY_COORDS*vec2(720,360);
 float seed=hash(floor(stars));
 float speck=step(1.0-stars_amount*0.048,seed)*(1.0-smoothstep(0.0,0.25,length(fract(stars)-0.5)));
 COLOR=base+vec3(speck*0.60*smoothstep(0.03,0.34,y)*(1.0-daylight)*(1.0-cover));
}
