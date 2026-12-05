shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/architectural_finish.gdshaderinc"
#include "res://records/wall_scuffs.gdshaderinc"

uniform sampler2D works_colour : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D works_finish : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wayboard : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 parcel; // west, north, width, depth in metres
uniform bool receiving = false;
varying vec3 point;
varying vec3 facing;
varying flat int finish;
varying float sky;

void vertex() {
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    facing=MODEL_NORMAL_MATRIX*NORMAL;
    int grade; float exposure;
    construction_grade(COLOR.a,grade,exposure);
    finish=grade; sky=exposure;
}

// Unfold all four returns in metres. Project onto the parcel perimeter so a
// ceramic course remains continuous across chamfers and shallow pilasters.
float wall_run(vec2 p) {
    vec2 centred=(p-parcel.xy)/parcel.zw*2.-1.;
    vec2 unit=centred/max(max(abs(centred.x),abs(centred.y)),.001);
    vec2 edge=(unit*.5+.5)*parcel.zw;
    if(abs(unit.x)>abs(unit.y))
        return unit.x<0. ? edge.y : 2.*parcel.w+parcel.z-edge.y;
    return unit.y>0. ? parcel.w+edge.x : 2.*(parcel.w+parcel.z)-edge.x;
}

void fragment() {
    vec3 n=normalize(facing),eye=normalize(CAMERA_POSITION_WORLD-point);
    vec3 dye,shaped,reflected;
    float rough,metal;
    // Shelter comes from this building's bake, including the faces behind the board.
    float ao=mix(.54,1.,sky);
    if (finish==3) {
        // The sector packer stores measured V as -2-v. Godot samples the print from its top edge.
        dye=texture(wayboard,vec2(UV.x,3.+UV.y)).rgb;
        shaped=n; rough=.34; metal=.06;
        reflected=harbour_reflected_light(reflect(-eye,n))*.063;
    } else {
        float head=receiving ? 2.31 : 2.79;
        bool masonry=finish==1 || finish==2 || finish==6;
        bool tiled=masonry && abs(n.y)<.40;
        if(!tiled || point.y>head-.09) {
            clad_surface(point,n,eye,harbour_pigment(COLOR.rgb),finish,sky,UV,dye,shaped,rough,metal,reflected);
        } else {
            dye=vec3(0.); shaped=n; rough=.6; metal=0.; reflected=vec3(0.);
        }
        if(tiled && point.y<head+.09) {
            // The original Tramworks wall chart covers 25.6 by 8 metres. Its
            // two drain streaks fall behind the two fitted pipes on Orbit Walk.
            vec2 metres=vec2(wall_run(point.xz)+(receiving ? 2.72 : 0.),point.y);
            vec2 local=vec2(1.-abs(mod(metres.x/25.6,2.)-1.),1.-clamp(metres.y/8.,0.,1.));
            vec2 uv=(vec2(4.5)+local*vec2(2039.,639.))/2048.;
            vec2 scale=vec2(2039./25.6,-639./8.)/2048.;
            vec2 dx=dFdx(metres)*scale, dy=dFdy(metres)*scale;
            vec3 glaze=textureGrad(works_colour,uv,dx,dy).rgb;
            vec4 coat=textureGrad(works_finish,uv,dx,dy);
            float fw=clamp(fwidth(point.y),.002,.08);
            float wall=1.-smoothstep(head-fw,head+fw,point.y);
            float lip=1.-smoothstep(.018,.028+fw,abs(point.y-head+.028));
            vec3 tan_u=normalize(vec3(n.z,0.,-n.x));
            vec3 relief=normalize(n+(tan_u*(coat.r-.5)-vec3(0.,1.,0.)*(coat.g-.5))*.72);
            dye=mix(dye,glaze*mix(.75,1.,sky),wall);
            dye*=1.-.22*lip;
            shaped=normalize(mix(shaped,relief,wall));
            rough=mix(rough,coat.b,wall);
            metal*=1.-wall;
            reflected=mix(reflected,glaze*vec3(.044,.034,.019)*sky,wall);
        }
        if(scuff_centre.w>0.) wall_contact(point,n,masonry,dye,rough);
    }
    ALBEDO=dye; ROUGHNESS=rough; METALLIC=metal; EMISSION=reflected; AO=ao;
    NORMAL=normalize(mat3(VIEW_MATRIX)*shaped);
}
