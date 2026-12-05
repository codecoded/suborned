shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D paint_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tooling : filter_linear_mipmap, repeat_disable;
uniform sampler2D outlook : filter_linear_mipmap, repeat_enable;
uniform bool camera_live = true;
uniform bool lamps_on = true;
varying flat int stock;
varying flat int circuit;
void vertex() {
    stock = int(UV2.x*16.);
    circuit = int(UV2.y*16.);
}
void fragment() {
    vec3 dye=texture(paint_sheet,UV).rgb;
    vec3 finish=texture(tooling,UV).rgb;
    vec3 n=normalize(NORMAL + .32*(TANGENT*(finish.r*2.-1.)+BINORMAL*(finish.g*2.-1.)));
    NORMAL=n;
    ALBEDO=dye;
    ROUGHNESS=clamp(finish.b,.24,.87);
    METALLIC=stock==3 ? .77 : .07;
    if(stock==3 || stock==1 || stock==2) {
        vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-normalize(VIEW),n);
        vec2 st=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-1.,1.))/PI);
        vec3 sky=textureLod(outlook,st,1.3+3.*ROUGHNESS).rgb;
        sky=4.*sky*sky;
        if(OUTPUT_IS_SRGB) sky=1.055*pow(max(sky,vec3(.00001)),vec3(1./2.4))-.055;
        float grazing=pow(1.-max(0.,dot(n,normalize(VIEW))),3.);
        EMISSION=sky*mix(vec3(1.),dye,.42)*(stock==3 ? .32+.22*grazing : .018+.065*grazing);
    }
    if(circuit>0) {
        bool on=circuit==1 ? camera_live : lamps_on;
        vec3 jewel=circuit==1 ? vec3(.99,.45,.065) : vec3(.69,.90,.87);
        ALBEDO=jewel*(on ? .72 : .23);
        EMISSION=jewel*(on ? .94 : 0.);
        ROUGHNESS=.23;
    }
}
