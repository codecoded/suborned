shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/architectural_finish.gdshaderinc"
uniform sampler2D tooling : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D coachwork : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D material_sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D railway_sky : filter_linear_mipmap, repeat_enable;
uniform sampler2D cabin_stock : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool baked_cabin=false;
uniform bool gangway=false;
uniform vec4 coupler_positions;
uniform vec4 coupler_axes=vec4(1.,0.,1.,0.);
uniform int service_index=0;
varying flat int finish;
varying vec3 world_point;
varying vec3 facing;
varying vec3 coach_point;

void vertex(){
    coach_point=VERTEX;
    finish=railway_finish_id(COLOR.a);
    if(gangway) {
        float t=clamp(VERTEX.z/.91+.5,0.,1.);
        vec2 axis=normalize(mix(coupler_axes.xy,coupler_axes.zw,t));
        VERTEX.xz=mix(coupler_positions.xy,coupler_positions.zw,t)+VERTEX.x*mix(coupler_axes.xy,coupler_axes.zw,t);
        NORMAL.xz=mat2(axis,vec2(-axis.y,axis.x))*NORMAL.xz;
    }
    world_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    facing=MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment(){
    bool metal=finish==2;
    bool optic=finish==4;
    bool glass=finish==6;
    bool cap=finish==8;
    int coupon=metal?0:optic?2:finish==3?3:1;
    // The four dies have three guard texels on each edge for minification.
    vec2 coord=optic?clamp(UV,vec2(.002),vec2(.998)):fract(UV);
    vec2 scale=vec2(249./1024.,249./256.);
    vec4 die=textureGrad(tooling,vec2((float(coupon)*256.+3.5)/1024.,3.5/256.)+coord*scale,dFdx(UV)*scale,dFdy(UV)*scale);
    bool inlaid=finish==5;
    vec4 print_ink=vec4(0.);
    if(inlaid) {
        vec2 address=UV;
        if(address.y>=.75) address.y=.75+(float(service_index)+(address.y-.75)*4.)/12.;
        print_ink=texture(coachwork,address);
    }
    float gold=print_ink.a;
    int stock=cap?3:metal?(COLOR.r>COLOR.b*1.30?2:0):1;
    vec2 mat_uv=cap?clamp(UV,vec2(.002),vec2(.998)):UV*vec2(1.15,.88);
    vec3 substance=textureGrad(material_sheet,vec2(float(stock)*.25+1./1024.,1./256.)+
        fract(mat_uv)*vec2(254./1024.,254./256.),dFdx(mat_uv)*vec2(.248,.992),dFdy(mat_uv)*vec2(.248,.992)).rgb;
    vec3 n=normalize(facing), eye=normalize(CAMERA_POSITION_WORLD-world_point);
    vec3 du=cross(dFdy(world_point),n), dv=cross(n,dFdx(world_point));
    vec2 dx=dFdx(UV), dy=dFdy(UV);
    vec3 tx=du*dx.x+dv*dy.x, ty=du*dx.y+dv*dy.y;
    float inv=inversesqrt(max(max(dot(tx,tx),dot(ty,ty)),1.e-12));
    vec2 slope=(die.rg*2.-1.)*vec2(1.,-1.);
    vec3 perturbed=normalize(n+(tx*slope.x+ty*slope.y)*inv*(optic?.90:metal?.17:cap?.23:.20));
    NORMAL=normalize(mat3(VIEW_MATRIX)*perturbed);
    vec3 ray=reflect(-eye,perturbed);
    float fres=pow(1.-clamp(dot(eye,perturbed),0.,1.),2.);
    vec2 sky_uv=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-1.,1.))/PI);
    vec3 sky_code=textureLod(railway_sky,sky_uv,metal?1.1:glass?.8:2.9).rgb;
    vec3 light=mix(harbour_reflected_light(ray),4.*sky_code*sky_code,.80);
    vec3 pigment=harbour_pigment(COLOR.rgb);
    if(inlaid) pigment=print_ink.rgb;
    if(cap) pigment=harbour_pigment(substance);
    float rough=(glass?.16:cap?.43:mix(die.a,.21,gold))+(substance.b-.5)*.24;
    ROUGHNESS=clamp(rough,.12,.84);
    METALLIC=metal?.86:cap?.60:inlaid?mix(.09,.72,gold):glass?.24:optic?.10:finish==3?.015:.10;
    ALBEDO=pigment*mix(.76,1.,die.b)*(1.+(substance.r-.5)*(cap?0.:metal?.28:.13));
    if(optic) {
        float flute=clamp(.58+dot(slope,vec2(.52,.36)),.19,1.12);
        EMISSION=pigment*flute*(.64+.32*fres)+light*.065;
    } else {
        float strength=metal?.52+.35*fres:inlaid?mix(.075+.17*fres,.43,gold):glass?.24+.40*fres:cap?.19:finish==3?.012:.068+.20*fres;
        EMISSION=light*strength*(metal?mix(vec3(1.),pigment,.38):vec3(1.));
    }
    if(baked_cabin && glass && (abs(coach_point.x)>1.1 || coach_point.z>3.48)){
        // The three charts look through the near coach. Windows stay opaque
        // at these ranges, with the seats behind the skin and the sky moving on it.
        vec3 local_eye=transpose(mat3(MODEL_MATRIX))*eye;
        bool cab=coach_point.z>3.48;
        float side=sign(coach_point.x);
        float along=cab ? coach_point.x : -side*coach_point.z;
        float depth=cab ? local_eye.z : side*local_eye.x;
        vec2 shift=vec2(cab ? local_eye.x : -side*local_eye.z,local_eye.y)*(.26/max(.42,depth));
        vec2 size=cab ? vec2(144.,96.) : vec2(320.,96.);
        vec2 start=cab ? vec2(336.,4.) : vec2(4.,side>0. ? 4. : 108.);
        vec2 st=vec2(.5+(along-shift.x)/(cab ? 3.24 : 7.2),(2.68-coach_point.y+shift.y)/2.16);
        vec4 stock=texture(cabin_stock,(start+.5+clamp(st,0.,1.)*(size-1.))/vec2(512.,256.));
        vec3 room=mix(mix(vec3(.12,.095,.077),vec3(.36,.44,.53),smoothstep(-.18,.13,-eye.y)),stock.rgb,stock.a);
        float glaze=.45+.4*fres;
        ALBEDO=vec3(.066,.057,.049)*glaze;
        ROUGHNESS=.17;
        METALLIC=.18;
        EMISSION=mix(room,light*(.76+.55*fres),glaze);
    }
}
