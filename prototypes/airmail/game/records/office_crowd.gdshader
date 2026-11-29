shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D poses : filter_nearest, repeat_disable;
uniform sampler2D wardrobe : source_color, filter_linear_mipmap, repeat_disable;
void vertex(){
    float row = round(UV2.y*64.0)*47.0+.5+floor(INSTANCE_CUSTOM.r*64.0);
    vec2 coord = vec2(UV2.x,row/float(textureSize(poses,0).y));
    VERTEX = vec3(-1.05,-.04,-.95)+textureLod(poses,coord,0.).rgb*vec3(2.10,2.15,1.90);
    NORMAL = normalize(textureLod(poses,coord+vec2(0.,.5),0.).rgb*2.-1.);
}
void fragment(){
    ALBEDO = texture(wardrobe,UV).rgb;
    ROUGHNESS = .76;
}
