shader_type spatial;
render_mode blend_mix,cull_back,depth_draw_never,specular_schlick_ggx;
uniform sampler2D glass_stock : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D streets : filter_linear_mipmap,repeat_enable;
varying vec3 world;
varying vec3 outward;
varying flat int cut;
void vertex(){
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    outward=MODEL_NORMAL_MATRIX*NORMAL;
    cut=int(UV2.y*16.);
}
void fragment(){
    vec3 n=normalize(outward);
    vec3 horizontal=normalize(vec3(n.z,0.,-n.x)+vec3(.00001));
    bool rooflight=cut==5;
    vec2 m=vec2(dot(world,horizontal),rooflight?dot(world,normalize(cross(n,horizontal))):world.y);
    vec4 plate=texture(glass_stock,m*vec2(.65,.55));
    bool stage=cut==6;
    bool amber=cut==1 || cut==4 || stage;
    bool reeded=cut==1 || cut==2 || rooflight || stage;
    float reed=reeded?texture(glass_stock,m*vec2(1.85,.42)).b-.5:0.;
    n=normalize(n+horizontal*((plate.r-.5)*.043+reed*.24)+vec3(0.,(plate.g-.5)*.033,0.));
    vec3 eye=normalize(CAMERA_POSITION_WORLD-world);
    vec3 ray=reflect(-eye,n);
    vec2 pano=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-.999,.999))/PI);
    vec3 encoded=textureLod(streets,pano,amber?1.45:.85).rgb;
    vec3 environment=4.*encoded*encoded;
    if(OUTPUT_IS_SRGB) environment=1.055*pow(max(environment,vec3(.00001)),vec3(1./2.4))-.055;
    float fres=pow(1.-clamp(dot(n,eye),0.,1.),3.);
    // The lobby is optically clear face-on. The high glass has amber body colour and moulded returns.
    vec3 tint=amber?vec3(.67,.29,.10):(rooflight?vec3(.32,.53,.65):(cut==3?vec3(.47,.38,.29):vec3(.50,.55,.55)));
    ALBEDO=mix(tint,environment,.47+.26*fres)*.65;
    EMISSION=environment*(.40+.39*fres)+(amber?vec3(.115,.064,.023)*(.75+reed*.47):vec3(0.));
    if(stage) {
        // The rib bands spread the practical behind this pane horizontally and catch its light at their shoulders.
        vec2 lamp=(UV-vec2(.48,.37))*vec2(1.8,7.7);
        float light=exp(-dot(lamp,lamp));
        EMISSION+=vec3(.85,.47,.12)*light*(.32+1.26*reed);
        ALBEDO*=vec3(1.,.76,.47);
    }
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    ROUGHNESS=.14+.12*plate.a+(reeded?.045:0.);
    SPECULAR=.64;
    float body=rooflight?.49:(cut==4?.25:(amber?.40:(cut==3?.19:(reeded?.23:.115))));
    ALPHA=clamp(body+.49*fres+reed*.068,0.,.86);
}
