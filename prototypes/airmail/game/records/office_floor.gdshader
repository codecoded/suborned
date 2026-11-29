shader_type spatial;
render_mode diffuse_burley;
varying vec2 metres;
void vertex(){metres=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
float hash21(vec2 p){
    vec3 q=fract(vec3(p.xyx)*.1031);
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
void fragment(){
    vec2 p=metres*1.39;
    vec2 tile=floor(p);
    float alt=mod(tile.x+tile.y,2.);
    vec2 e=abs(fract(p)-.5);
    float joint=smoothstep(.489-fwidth(p).x*.3,.50,max(e.x,e.y));
    float grain=hash21(floor(metres*72.))*(1.-smoothstep(.004,.04,fwidth(metres).x));
    ALBEDO=mix(vec3(.21,.33,.28),vec3(.40,.42,.33),alt)*(.88+.10*hash21(tile)+grain*.13)*(1.-.25*joint);
    ROUGHNESS=.54+.16*grain;
    METALLIC=.045;
}
