shader_type spatial;
render_mode cull_disabled;
uniform sampler2D harbour : source_color, filter_linear_mipmap;
uniform sampler2D motor_stock : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool brakes = false;
uniform vec4 lacquer : source_color = vec4(0.);
varying vec3 pos;
varying vec3 world_normal;
varying vec3 body_position;
void vertex(){
    pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_normal=MODEL_NORMAL_MATRIX*NORMAL;
    body_position=VERTEX;
}
void fragment(){
    int part=int(UV.x*8.);
    int chart=int(UV.y*8.);
    vec3 paint=COLOR.rgb;
    if(OUTPUT_IS_SRGB) paint=pow(max(paint,vec3(0.)),vec3(1./2.2));
    if(lacquer.r>0. && part==5) paint=mix(paint,lacquer.rgb,.94);
    if(part==7){
        // Enamel wraps around the skirts. The bonnet, shoulders and pillars stay ivory.
        float belt=.742+.035*smoothstep(-.4,1.85,body_position.z);
        vec3 livery=dot(lacquer.rgb,vec3(1.))>.001?lacquer.rgb:vec3(.49,.10,.055);
        paint=mix(livery,paint,smoothstep(belt-.018,belt+.008,body_position.y));
    }
    float rough=part==1?.18:part==2?.28:part==5?.24:part==0?.34:.65;
    if(chart<7){
        vec2 grid=vec2(4.,2.);
        vec2 cell=vec2(float(chart%4),float(chart/4));
        vec2 st=chart==1 || chart==4 ? clamp(UV2,0.,1.):fract(UV2);
        vec2 at=(cell+(8.5+239.*st)/256.)/grid;
        vec4 finish=textureGrad(motor_stock,at,dFdx(UV2)*.9375/grid,dFdy(UV2)*.9375/grid);
        if(chart==4 || chart==6) paint=finish.rgb;
        else paint*=finish.rgb;
        rough=finish.a;
    }
    vec3 n=normalize(world_normal);
    vec3 view=normalize(CAMERA_POSITION_WORLD-pos);
    float rim=1.-clamp(dot(n,view),0.,1.);
    if(part<=2 || part==5 || part==7){
        vec3 r=reflect(-view,n);
        vec2 uv=vec2(atan(r.z,r.x)/TAU+.5,acos(clamp(r.y,-.999,.999))/PI);
        vec3 skyline=textureLod(harbour,uv,part==2?1.1:2.).rgb;
        float horizon=exp(-abs(r.y+.068*r.x-.105)*9.);
        float glaze=part==2?.36:(part==1?.16:.071);
        if(chart<7 && (part==0 || part==5 || part==7)) glaze=.13;
        EMISSION=skyline*(glaze+.20*rim*rim)+vec3(1.,.93,.81)*horizon*glaze*.65;
        if(part==2 && chart!=4) paint*=.75;
    }
    if(part==3) EMISSION=paint*(brakes?1.7:.13);
    if(part==4) EMISSION=paint*.32;
    ALBEDO=paint;
    ROUGHNESS=rough;
    METALLIC=part==2?.58:part==1?.32:part==5?.19:part==7?.12:.04;
}
