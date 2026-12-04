shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/architectural_finish.gdshaderinc"
#include "res://records/quay_cladding.gdshaderinc"
#include "res://records/quay_fixture_print.gdshaderinc"

uniform vec2 plot_centre;
uniform bool shell=false;
uniform sampler2D storeys : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 point;
varying vec3 outward;
varying flat int stock;
varying float openness;

void vertex() {
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    outward=MODEL_NORMAL_MATRIX*NORMAL;
    int grade;float sky;
    construction_grade(COLOR.a,grade,sky);
    stock=grade;openness=sky;
}

void fragment() {
    vec3 n=normalize(outward), eye=normalize(CAMERA_POSITION_WORLD-point);
    vec3 p=point-vec3(plot_centre.x,0.,plot_centre.y);
    vec3 pigment=harbour_pigment(COLOR.rgb);
    vec3 dye, shaped, reflected;
    float rough,metal;
    float ao=mix(.54,1.,openness);
    if(shell && stock==3) {
        bool control=p.y>10., operator_board=p.z>1. && p.y<2.5, telephone=p.z<-2.30 && p.y<2.30;
        dye=control?harbour_pigment(vec3(.12,.21,.22)):harbour_pigment(vec3(.12,.22,.39));
        shaped=n; rough=.33; metal=.16; reflected=vec3(0.);
        vec4 cut=control?Q_CONTROL:(operator_board?Q_PATCHBOARD:(telephone?Q_PHONE:Q_NAME));
        place_print(UV,cut,vec3(0.,0.,1.),n,eye,openness,control || operator_board,dye,shaped,rough,metal,reflected,ao);
    } else if(shell) {
        exchange_surface(UV,p,n,eye,openness,dye,shaped,rough,metal,reflected);
        // Orbit Walk's service wall takes the actual directory and air intakes.
        // The other closed office bays keep their opaque window stock and reflections.
        if(stock==1 && n.x<.96 && !(n.z>.96 && p.y>11.30 && p.y<13.70)) {
            vec4 bay=texture(storeys,UV);
            vec3 glass=exchange_sky(reflect(-eye,n),2.)*.31+bay.rgb*.52;
            dye=mix(dye,glass,bay.a);
            rough=mix(rough,.245,bay.a); metal=mix(metal,.16,bay.a);
            shaped=normalize(mix(shaped,n,bay.a));
        }
        exchange_marks(p,n,eye,openness,dye,shaped,rough,metal,reflected,ao);
    } else if(stock>=3 && stock<=5) {
        exchange_hardware(p,n,eye,pigment,stock,UV,openness,dye,shaped,rough,metal,reflected);
        vec2 badge;
        if(stock==3 && n.x<-.96 && p.x < -2.04 && wall_mark(p.zy,vec4(-2.62,5.36,.41,6.43),badge)) {
            place_print(badge,Q_LIVERY,vec3(0.,0.,1.),n,eye,openness,false,dye,shaped,rough,metal,reflected,ao);
        }
    } else {
        clad_surface(point,n,eye,pigment,stock,openness,UV,dye,shaped,rough,metal,reflected);
        if(p.y>19.67 && p.y<20.55 && abs(p.z+.95)<2.50 && p.x>-.1 && p.x<1.54) {
            vec3 from_lamp=p-vec3(.25,20.23,-1.08);
            float pool=1./(1.+2.6*dot(from_lamp,from_lamp));
            reflected+=dye*vec3(.94,.65,.37)*pool;
            if(stock==2 && length(from_lamp)<.30) reflected+=vec3(.84,.68,.44);
        }
    }
    ALBEDO=dye; NORMAL=normalize(mat3(VIEW_MATRIX)*shaped);
    ROUGHNESS=rough; METALLIC=metal; EMISSION=reflected; AO=ao;
}
