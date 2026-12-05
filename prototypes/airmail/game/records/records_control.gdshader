shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D paint_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tooling : filter_linear_mipmap, repeat_disable;
uniform sampler2D outlook : filter_linear_mipmap, repeat_enable;
uniform float door_angle = 0.;
uniform vec3 switches = vec3(0.,1.,0.);
uniform vec3 receipt = vec3(0.);
uniform bool patrol_order = false;
uniform bool camera_live = true;
uniform bool lamps_on = true;
varying flat int stock;
varying flat int circuit;
void vertex() {
    stock = int(UV2.x*16.);
    circuit = int(UV2.y*16.);
    if (circuit==3) {
        vec3 hinge=vec3(-.592,0.,.337);
        float c=cos(door_angle), s=sin(door_angle);
        mat2 swing=mat2(vec2(c,-s),vec2(s,c));
        VERTEX.xz=hinge.xz+swing*(VERTEX.xz-hinge.xz);
        NORMAL.xz=swing*NORMAL.xz;
        TANGENT.xz=swing*TANGENT.xz;
        BINORMAL.xz=swing*BINORMAL.xz;
    } else if (circuit==11 || circuit==13) {
        float a=(circuit==11 ? switches.x : switches.z)*1.04-.35;
        mat2 dial=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
        vec2 pivot=vec2(.045,circuit==11 ? 1.108 : .624);
        VERTEX.xy=pivot+dial*(VERTEX.xy-pivot);
        NORMAL.xy=dial*NORMAL.xy;
        TANGENT.xy=dial*TANGENT.xy;
        BINORMAL.xy=dial*BINORMAL.xy;
    } else if (circuit==12) {
        float a=(switches.y-.5)*.89;
        mat2 rocker=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
        vec2 pivot=vec2(.864,.237);
        VERTEX.yz=pivot+rocker*(VERTEX.yz-pivot);
        NORMAL.yz=rocker*NORMAL.yz;
        TANGENT.yz=rocker*TANGENT.yz;
        BINORMAL.yz=rocker*BINORMAL.yz;
    }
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
    if (circuit==1 || circuit==2) {
        bool on=circuit==1 ? camera_live : lamps_on;
        vec3 jewel=circuit==1 ? vec3(.99,.45,.065) : vec3(.69,.90,.87);
        float blink=circuit==1 ? receipt.x : receipt.y;
        ALBEDO=jewel*(on ? .72 : .23);
        EMISSION=jewel*((on ? .82 : 0.)+blink*.82);
        ROUGHNESS=.23;
    }
    if (circuit>=4 && circuit<=9) {
        int row=(circuit-4)/2;
        bool live=row==0 ? camera_live : (row==1 ? lamps_on : patrol_order);
        bool state_lamp=(circuit%2)==1;
        vec3 glass=state_lamp ? vec3(.20,.90,.49) : vec3(1.,.49,.10);
        float power=state_lamp ? (live ? .89 : .03) : .10+receipt[row]*1.6;
        ALBEDO=glass*(.22+.51*min(1.,power));
        EMISSION=glass*power;
        ROUGHNESS=.19;
    }
    if (circuit==10 && stock==8) {
        ALBEDO=vec3(.80,.33,.055);
        EMISSION=vec3(1.,.42,.075)*(.53+.28*max(receipt.x,max(receipt.y,receipt.z)));
        ROUGHNESS=.20;
    }
}
