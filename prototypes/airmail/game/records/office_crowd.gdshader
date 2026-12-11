shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D poses : filter_linear, repeat_disable;
uniform sampler2D wardrobe : source_color, filter_linear_mipmap, repeat_disable;
varying float v_wardrobe_set;
void vertex(){
    // The baker duplicates each clip's first pose at its end, for filtered wraparound.
    float base=round(UV2.y*64.)*73.+.5;
    float texel=1./float(textureSize(poses,0).y);
    vec2 uv=vec2(UV2.x,(base+INSTANCE_CUSTOM.r*64.)*texel);
    vec3 position=textureLod(poses,uv,0.).rgb;
    vec3 normal=textureLod(poses,uv+vec2(0.,.5),0.).rgb;
    if(INSTANCE_CUSTOM.b<.999){
        uv.y=(base+INSTANCE_CUSTOM.g*64.)*texel;
        position=mix(textureLod(poses,uv,0.).rgb,position,INSTANCE_CUSTOM.b);
        normal=mix(textureLod(poses,uv+vec2(0.,.5),0.).rgb,normal,INSTANCE_CUSTOM.b);
    }
    VERTEX=vec3(-1.05,-.04,-.95)+position*vec3(2.10,2.15,1.90);
    NORMAL=normalize(normal*2.-1.);
    v_wardrobe_set=INSTANCE_CUSTOM.a>=.95?0.:floor(INSTANCE_CUSTOM.a*16.);
}
void fragment(){
    float sets=max(1.,round(float(textureSize(wardrobe,0).y)/1024.));
    vec2 w_uv=vec2(UV.x,(UV.y+mod(v_wardrobe_set,sets))/sets);
    ALBEDO=texture(wardrobe,w_uv).rgb;
    ROUGHNESS=.76;
}
