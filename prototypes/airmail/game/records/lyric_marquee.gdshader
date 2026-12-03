shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/luminaire.gdshaderinc"
#include "res://records/lyric_wall_light.gdshaderinc"
uniform sampler2D print_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D finish_sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D neighbourhood : filter_linear_mipmap, repeat_enable;
varying flat int finish;
varying flat int circuit;
varying vec3 local_point;

void vertex() {
    finish = int(UV2.x * 16.0);
    circuit = int(UV2.y * 16.0);
    local_point = VERTEX;
    wall_light_uv=CUSTOM0.xy;
}

void fragment() {
    if (circuit == 14) {
        fit_luminaire(UV,normalize(mat3(INV_VIEW_MATRIX)*NORMAL),normalize(mat3(INV_VIEW_MATRIX)*VIEW),
                neighbourhood,OUTPUT_IS_SRGB,ALBEDO,EMISSION,ROUGHNESS,METALLIC);
    } else {
    vec2 uv = UV;
    vec2 dx = dFdx(UV), dy = dFdy(UV);
    if (finish <= 8) {
        vec2 tile = vec2(float(finish % 4), float(finish / 4)) * 256.0;
        vec2 span = finish == 8 ? vec2(245.,101.) : vec2(245.);
        vec2 inside = fract(UV);
        if (finish==7) {
            vec3 n=abs(mat3(INV_VIEW_MATRIX)*NORMAL);
            float across=n.x>n.z ? local_point.z : local_point.x;
            vec2 cut=n.y>.73 ? local_point.xz : vec2(local_point.y,across);
            // Long grain follows the board with an actual 6:1 cut. Rebook the leaf across adjacent stiles.
            cut/=vec2(2.28,.38);
            dx=dFdx(cut); dy=dFdy(cut);
            cut.x+=.22*floor(cut.y);
            inside=fract(cut);
        }
        if (finish == 8) inside.y = clamp(UV.y, 0., 1.);
        uv = (tile + vec2(5.5) + inside * span) / 1024.;
        dx *= span/1024.; dy *= span/1024.;
    }
    vec3 dye = textureGrad(print_sheet, uv, dx, dy).rgb;
    vec3 surface = textureGrad(finish_sheet, uv, dx, dy).rgb;
    ALBEDO = dye;
    NORMAL_MAP = vec3(surface.rg,1.);
    NORMAL_MAP_DEPTH = .48;
    ROUGHNESS = surface.b;
    bool alloy = finish == 2 || finish == 3;
    METALLIC = alloy ? .67 : .04;
    if (alloy || finish <= 1 || finish == 6) {
        vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
        vec3 eye = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
        if (finish==0 && abs(n.y)<.75) {
            // Roll the sheet into a shallow crown so the reflected sky travels across its height.
            n = normalize(n + vec3(0.,.39*(UV.y-.40),0.));
        }
        vec3 ray=reflect(-eye,n);
        vec2 env=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-.999,.999))/PI);
        vec3 encoded=textureLod(neighbourhood,env,alloy ? 2.0 : 1.5).rgb;
        vec3 light=4.*encoded*encoded;
        if (OUTPUT_IS_SRGB) light=1.055*pow(max(light,vec3(.00001)),vec3(1./2.4))-.055;
        float horizon=ray.y+.065*ray.x-.025*ray.z;
        float sky_line=exp(-abs(horizon-.09)*13.);
        float grazing=pow(1.-clamp(dot(eye,n),0.,1.),3.);
        if (alloy) {
            vec3 tint=finish==2 ? vec3(.99,.89,.73) : vec3(.91,.96,1.);
            ALBEDO=dye*.64;
            METALLIC=.24;
            EMISSION=(light*(.19+.33*grazing)+vec3(.22)*sky_line)*tint;
        } else {
            EMISSION=light*(.047+.105*grazing)+vec3(.96,.83,.68)*sky_line*(finish==0?.16:.075);
        }
        if (finish==0) {
            float edge=min(fract(UV.x),1.-fract(UV.x));
            float seam=1.-smoothstep(.002,.006+fwidth(UV.x),edge);
            ALBEDO*=1.-.30*seam;
            ROUGHNESS=mix(.18,.36,seam);
            METALLIC=.14;
            NORMAL=normalize(mat3(VIEW_MATRIX)*n);
        }
    } else if (finish == 8) {
        float lens = smoothstep(.42,.70,dye.g);
        EMISSION = dye * lens * vec3(.95,.74,.48);
    } else if (finish == 9 || finish == 10 || finish == 11 || finish == 14) {
        EMISSION = dye * vec3(.43,.34,.21) * smoothstep(.15,.80,dye.g);
    } else if (finish == 12 || finish == 13) {
        EMISSION = dye * .12;
    }
    if (circuit == 2) {
        // Diffuse amber from the foyer ceiling and the backlit counter. The real room still takes shadows.
        float wall_light=.62+.43*exp(-.22*abs(local_point.z));
        EMISSION+=dye*(alloy ? vec3(.16,.14,.10) : vec3(.41,.30,.20))*wall_light;
    } else if (circuit==3) {
        float centre=smoothstep(.04,.92,abs(dot(normalize(VIEW),normalize(NORMAL))));
        ALBEDO=vec3(.99,.92,.79);
        EMISSION=mix(vec3(.62,.45,.28),vec3(1.24,1.18,1.04),centre);
    } else if (circuit==4) {
        float pool=.5+.5*cos(UV.x*TAU*1.55/.82);
        EMISSION+=vec3(.30,.075,.020)*(.36+.64*pool);
    } else if (circuit==5) {
        float wall_pool=exp(-.15*length(local_point.xz-vec2(-5.4,-.2)));
        vec2 metres=local_point.xz;
        vec2 cell=metres/vec2(.81,.88);
        vec2 seam=abs(fract(cell+.5)-.5)/max(fwidth(cell),vec2(.001));
        float grout=1.-smoothstep(.22,1.05,min(seam.x,seam.y));
        float toe=smoothstep(.0,.80,abs(local_point.x+5.33)-.83);
        ALBEDO*=vec3(.84,.77,.72)*mix(.72,1.,toe)*(1.-.22*grout);
        ROUGHNESS=.32+.05*grout;
        EMISSION+=vec3(.12,.086,.055)*wall_pool*toe;
    } else if (circuit==6) {
        float groove=.5+.5*cos(local_point.z*81.);
        groove=mix(groove,.5,smoothstep(.16,.55,fwidth(local_point.z*12.89)));
        ALBEDO=vec3(.80,.62,.39)*(.92+.08*groove);
        EMISSION=vec3(.72,.51,.28)*(.72+.28*groove);
    } else if (circuit==8) {
        vec3 face=abs(mat3(INV_VIEW_MATRIX)*NORMAL);
        float across=face.x>face.z ? local_point.z : local_point.x;
        float rolled=.5+.5*cos(across*104.);
        rolled=mix(rolled,.5,smoothstep(.12,.55,fwidth(across*16.55)));
        float glow=smoothstep(1.20,2.50,local_point.y);
        ALBEDO=mix(vec3(.18,.145,.10),vec3(.55,.39,.20),glow)*(.83+.17*rolled);
        ROUGHNESS=.27;
        EMISSION+=vec3(.16,.10,.045)*glow;
    } else if (circuit==7) {
        float uplight=exp(-abs(local_point.y-4.88)*1.12);
        float sconce=.45+.55*pow(.5+.5*cos(local_point.z*1.39),2.);
        ALBEDO=dye*vec3(.79,.66,.51);
        EMISSION=vec3(.46,.32,.15)*(.39+uplight*(.85+.50*sconce));
    } else if (circuit==10) {
        // The socket centres and this wash share the same cumulative metre coordinate on every curve.
        float along=(UV.x*1.55-.38)/.82;
        float side=abs(fract(along+.5)-.5)*.82;
        float height=clamp(UV.y,0.,1.)*1.05;
        float glow=exp(-5.3*length(vec2(side*.80,height+.04)));
        EMISSION+=vec3(.89,.27,.037)*glow+vec3(.18,.034,.009)*exp(-height*4.);
    } else if (circuit==11) {
        float sheet=UV.x/1.24;
        float dist=abs(fract(sheet+.5)-.5);
        float fw=max(fwidth(sheet),.001);
        float seam=1.-smoothstep(.007,.012+fw,dist);
        float fold=1.-smoothstep(.004,.011+fw,abs(fract(sheet+.483)-.5));
        float panel=.5+.5*cos(floor(sheet+.5)*2.40);
        ALBEDO*=vec3(.87,.63,.68)*(.84+.13*panel)*(1.-.47*seam);
        ROUGHNESS=.24+seam*.15;
        EMISSION+=vec3(.16,.095,.052)*fold;
    }
    if(wall_light_uv.x>0.) theatre_irradiance(ALBEDO,EMISSION,AO);
    }
}
