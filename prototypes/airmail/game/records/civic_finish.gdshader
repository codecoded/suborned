shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D finishes : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap, repeat_disable;
uniform sampler2D streets : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 pos;
varying vec3 facing;
void vertex() {
    pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    facing=MODEL_NORMAL_MATRIX*NORMAL;
}
float joint(float x) {
    float width=clamp(fwidth(x),.002,.35);
    float edge=.5-abs(fract(x)-.5);
    return (1.0-smoothstep(.002,.002+width,edge))*(1.0-smoothstep(.13,.35,width));
}
uniform bool interior_open=false;
uniform vec3 room_aim=vec3(0.);
void fragment() {
    if(interior_open && pos.y>.75){
        vec3 toward=room_aim-CAMERA_POSITION_WORLD;
        float reach=max(.01,length(toward));
        vec3 ray=toward/reach;
        vec3 relative=pos-CAMERA_POSITION_WORLD;
        float depth=dot(relative,ray);
        if(depth>0. && depth<reach+1.8 && length(relative-depth*ray)<2.5+.17*depth){discard;}
    }
    int kind=clamp(int(UV2.x*16.0),0,15);
    vec3 n=normalize(facing);
    vec2 wall=abs(n.z)>abs(n.x)?pos.xy:vec2(pos.z,pos.y);
    vec2 plane=abs(n.y)>.68?pos.xz:wall;
    bool mapped=(kind==8 || kind==9 || kind==10);
    vec2 uv=mapped?UV:plane*.47;
    vec2 base=vec2(float(kind%4),float(kind/4))*.25;
    vec2 sample_uv=base+.001+fract(uv)*.248;
    vec2 dx=dFdx(uv)*.248,dy=dFdy(uv)*.248;
    vec3 tint=COLOR.rgb;
    if(OUTPUT_IS_SRGB){tint=pow(max(tint,vec3(0.)),vec3(1./2.2));}
    vec3 albedo=textureGrad(finishes,sample_uv,dx,dy).rgb*tint;
    vec3 surface=textureGrad(relief,sample_uv,dx,dy).rgb;
    float rough=surface.b;
    float metal=.03;
    if(kind==0){
        vec2 coursing=vec2(plane.x/1.24,plane.y/.64);
        coursing.x+=mod(floor(coursing.y),2.)*.5;
        albedo*=.92-max(joint(coursing.x),joint(coursing.y))*.115;
    }
    if(kind==2 || kind==3){metal=kind==2?.64:.76;}
    if(kind==1 || kind==6 || kind==11){metal=.18;}
    if(kind==7 || kind==3 || kind==15){
        vec3 eye=normalize(pos-CAMERA_POSITION_WORLD);
        vec3 r=reflect(eye,n);
        vec2 envuv=vec2(atan(r.z,r.x)/TAU+.5,acos(clamp(r.y,-1.,1.))/PI);
        vec3 reflection=textureLod(streets,envuv,kind==7?1.9:1.2).rgb;
        float rim=pow(1.-abs(dot(-eye,n)),2.);
        if(kind==7){
            albedo=mix(albedo*.54,reflection*vec3(.79,.89,.90),.32+rim*.24);
            albedo*=.84+.16*smoothstep(.08,.5,fract(pos.y/3.15));
            metal=.36;
        }else{
            albedo=mix(albedo,reflection,kind==15?.42:.34);
            if(kind==15){metal=.38;}
        }
    }
    if(kind==13){albedo=mix(albedo,max(albedo,vec3(.064,.103,.039)),.69);}
    if(kind==12){EMISSION=albedo*.46;}
    ALBEDO=albedo;
    ROUGHNESS=rough;
    METALLIC=metal;
    NORMAL_MAP=vec3(surface.rg,1.);
    NORMAL_MAP_DEPTH=(kind==0 || kind==14)?.26:.085;
}
