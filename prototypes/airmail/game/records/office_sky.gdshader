shader_type sky;
uniform sampler2D daylight : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D harbour : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D reflections : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 sunward = vec3(.73,.67,-.15);

void sky() {
    float y = EYEDIR.y;
    vec3 horizon = vec3(.81,.85,.89);
    vec3 air = mix(horizon,vec3(.285,.555,.89),smoothstep(-.05,.51,y));
    vec3 cloud = texture(daylight,SKY_COORDS).rgb;
    cloud = cloud / (vec3(.65)+cloud);
    air = mix(air,cloud,.25*smoothstep(.004,.26,y));
    float towards_sun = max(dot(normalize(sunward),EYEDIR),0.);
    air += vec3(.24,.14,.045)*pow(towards_sun,8.);
    float azimuth = atan(EYEDIR.z,EYEDIR.x)/TAU*2.5+.5;
    float u = mix(fract(azimuth),1.-fract(azimuth),mod(floor(azimuth),2.));
    float level = clamp((y+.028)/.24,0.,1.);
    vec4 town = texture(harbour,vec2(u,1.-level));
    float band = smoothstep(-.036,-.026,y)*(1.-smoothstep(.211,.225,y));
    air = mix(air,mix(town.rgb,horizon,.30),town.a*band);
    if (AT_CUBEMAP_PASS) {
        air = mix(air,texture(reflections,SKY_COORDS).rgb,.24*(1.-smoothstep(-.2,.28,y)));
    }
    COLOR = air;
}
