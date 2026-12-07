shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D paving : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float travel;
uniform vec3 left_boot;
uniform vec3 right_boot;
varying vec2 ground;
varying float height;
varying vec3 face;
void vertex(){
    vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    ground=world.xz;
    height=world.y;
    face=MODEL_NORMAL_MATRIX*NORMAL;
}
float contact(vec3 foot){
    float lift=clamp(foot.y-.09,0.,.55);
    vec2 q=(ground-foot.xz-vec2(.015,.036))/vec2(.069+lift*.25,.145+lift*.18);
    return exp(-dot(q,q))*(.67-lift*.85);
}
void fragment(){
    vec2 floor_at=ground+vec2(0.,travel);
    float light_pool=1.-smoothstep(.8,8.,length(ground*vec2(.83,.72)));
    vec2 grain=floor_at;
    if(abs(face.y)<.5)grain=vec2(abs(face.z)>.5?ground.x:floor_at.y,height);
    vec3 stone=texture(paving,grain/2.4).rgb;
    stone=mix(vec3(.36,.33,.275),stone,.15+.85*light_pool);
    vec3 tint=mix(vec3(.115,.175,.20),vec3(.56,.66,.72),light_pool);
    // Side marks give the moving belt a metre reference at profile and squad angles.
    float edge=abs(abs(ground.x)-1.20);
    float rail=1.-smoothstep(.005,.018+fwidth(ground.x),edge);
    float spacing=abs(fract(floor_at.y)-.5);
    float marks=(1.-smoothstep(.006,.015+fwidth(floor_at.y),spacing))*
        (1.-smoothstep(.05,.09,abs(abs(ground.x)-1.27)));
    vec3 base=mix(stone*tint,vec3(.31,.27,.19),.62*max(rail,marks)*light_pool);
    vec2 centre=(ground-vec2(.035,-.025))/vec2(.29,.46);
    float soft=exp(-dot(centre,centre))*.20;
    ALBEDO=base*(1.-soft)*(1.-max(contact(left_boot),contact(right_boot)));
    ROUGHNESS=.81;
    SPECULAR=.22;
}
