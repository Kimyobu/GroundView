shader_type spatial;
varying vec3 world_pos;
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 p=world_pos.xz/vec2(0.9,0.48);
 p.x+=mod(floor(p.y),2.0)*0.5;
 vec2 id=floor(p), edge=min(fract(p),1.0-fract(p));
 float grain=fract(sin(dot(id,vec2(13.71,41.15)))*4375.7);
 vec2 aa=max(fwidth(p),vec2(0.004));
 vec2 seam=smoothstep(vec2(0.003),aa+vec2(0.016),edge);
 ALBEDO=vec3(0.28,0.29,0.32)*(0.9+0.14*grain)*mix(0.58,1.0,seam.x*seam.y);
 ROUGHNESS=0.84;
}
