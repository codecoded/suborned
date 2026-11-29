shader_type spatial;
render_mode diffuse_lambert;
uniform sampler2D pavers : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec2 street;
void vertex(){street=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
    vec3 stone=texture(pavers,street*.16).rgb;
    ALBEDO=mix(stone,vec3(.36,.40,.32),.52);
    ROUGHNESS=.92;
}
