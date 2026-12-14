shader_type sky;
float hash(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise2(vec2 p){
 vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
void sky(){
 vec3 d=EYEDIR; float y=max(d.y,0.0);
 vec3 base=mix(vec3(0.30,0.28,0.39),vec3(0.025,0.055,0.13),smoothstep(0.0,0.65,y));
 vec2 p=d.xz/max(y+0.12,0.1)*vec2(2.1,4.0);
 float haze=noise2(p)*0.55+noise2(p*2.03)*0.3+noise2(p*4.15)*0.15;
 base=mix(base,vec3(0.28,0.28,0.37),smoothstep(0.46,0.78,haze)*0.50);
 vec2 stars=SKY_COORDS*vec2(720,360);
 float speck=step(0.988,hash(floor(stars)))*(1.0-smoothstep(0.0,0.23,length(fract(stars)-0.5)));
 COLOR=base+vec3(speck*0.45*smoothstep(0.06,0.45,y));
}
