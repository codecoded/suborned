#include "res://interiors/interior_atlas.gdshaderinc"
uniform vec4 stain : source_color = vec4(1.);
uniform float metal : hint_range(0.,1.) = 0.;
uniform vec2 joint_metres = vec2(0.);
uniform bool stagger = false;
varying vec3 local_pos;
varying vec3 local_n;
varying vec3 world_pos;

void vertex(){
    local_pos = VERTEX;
    local_n = NORMAL;
    world_pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
    vec3 n = normalize(local_n);
    bool horizontal = abs(n.y)>.68;
    vec3 u = horizontal || abs(n.z)>=abs(n.x) ? vec3(1.,0.,0.) : vec3(0.,0.,1.);
    vec3 v = horizontal ? vec3(0.,0.,1.) : vec3(0.,-1.,0.);
    vec2 metres = vec2(dot(u,local_pos),dot(v,local_pos));
    vec2 mapping = metres;
    // The joiner supplies board cuts in metres, with the long axis in UV.x.
    // The walnut scan has upright grain; put it along both long drawer faces and stiles.
    if(stock_index==4 && UV.y<=-2.) mapping=vec2(-2.-UV.y,abs(UV.x));
    vec3 body;
    vec3 finish;
    vec2 cut=vec2(0.);
    float seam=0.;
    if(joint_metres.x>0.){
        vec2 cell=metres/joint_metres;
        vec2 width=max(fwidth(cell),vec2(.00001));
        if(stagger)cell.x+=.5*mod(floor(cell.y),2.);
        cut=fract(floor(cell)*mat2(vec2(.351,.743),vec2(.712,.283)));
        vec2 dist=.5-abs(fract(cell)-.5);
        vec2 joint=1.-smoothstep(vec2(.002)/joint_metres-width*.5,vec2(.002)/joint_metres+width*.5,dist);
        joint=mix(joint,vec2(.004)/joint_metres,smoothstep(vec2(.12),vec2(.55),width));
        seam=max(joint.x,joint.y);
    }
    interior_sample(mapping,cut,body,finish);
    vec3 base=body*stain.rgb*(1.-seam*.27);
    vec2 slope=(2.*finish.rg-1.);
    // Reconstruct the actual mapped tangent along cut boards and curved trims.
    vec3 tangent=cross(dFdy(local_pos),n)*dFdx(mapping).x+cross(n,dFdx(local_pos))*dFdy(mapping).x;
    vec3 bitangent=cross(dFdy(local_pos),n)*dFdx(mapping).y+cross(n,dFdx(local_pos))*dFdy(mapping).y;
    float det=dot(cross(dFdx(local_pos),dFdy(local_pos)),n);
    float inv=sign(det)*inversesqrt(max(max(dot(tangent,tangent),dot(bitangent,bitangent)),1.e-16));
    vec3 shaded=normalize(n+(tangent*slope.x-bitangent*slope.y)*inv);
    vec3 world_n=normalize(MODEL_NORMAL_MATRIX*shaded);
    NORMAL=normalize(mat3(VIEW_MATRIX)*world_n);
    ALBEDO=base;
    ROUGHNESS=clamp(finish.b+seam*.09,.13,.94);
    METALLIC=metal;
#ifdef RECORDS_ROOM_LIGHT
    vec3 eye=normalize(CAMERA_POSITION_WORLD-world_pos);
    vec3 pigment=archive_to_linear(base);
    if(stock_index==1){
        // The archive was poured with a grey quartz matrix. The coloured chips
        // remain in the stock scan while this cooler ground takes the opal spill.
        float value=dot(pigment,vec3(.2126,.7152,.0722));
        pigment=mix(pigment,value*vec3(.77,.79,.94),.89);
        base=archive_to_output(pigment);
    }
    vec3 indirect=archive_room_linear(world_pos,world_n,eye,pigment,ROUGHNESS,metal);
    EMISSION=archive_to_output(indirect);
    ALBEDO=base*archive_sun(world_pos)*(1.-metal*.91);
    METALLIC=0.;
#endif
}
