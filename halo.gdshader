shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
uniform vec3 tint : source_color = vec3(1.0);
void vertex(){
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
 float r=length((UV-0.5)*2.0);
 ALBEDO=tint;
 ALPHA=0.52*exp(-4.5*r)*(1.0-smoothstep(0.70,1.0,r));
}
