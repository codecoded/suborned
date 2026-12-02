shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D colour_sheet : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D relief_sheet : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D streets : filter_linear_mipmap,repeat_enable;
varying flat int stock;
varying flat int light_zone;
void vertex() {
    stock=int(UV2.x*16.0); light_zone=int(UV2.y*16.0);
}
void fragment() {
    vec2 uv=UV, dx=dFdx(UV), dy=dFdy(UV);
    if(stock<8) {
        vec2 tile=vec2(float(stock%4),float(stock/4))*256.;
        uv=(tile+vec2(6.5)+fract(uv)*243.)/1024.;
        dx*=243./1024.;dy*=243./1024.;
    }
    vec3 dye=textureGrad(colour_sheet,uv,dx,dy).rgb;
    vec3 grain=textureGrad(relief_sheet,uv,dx,dy).rgb;
    ALBEDO=dye;NORMAL_MAP=vec3(grain.rg,1.);NORMAL_MAP_DEPTH=stock==8?.78:.38;
    ROUGHNESS=grain.b;
    if(stock==0 || stock==4 || stock==2) {
        vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
        vec3 eye=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
        vec3 ray=reflect(-eye,n);
        vec2 pano=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-.999,.999))/PI);
        vec3 encoded=textureLod(streets,pano,stock==2?2.15:2.9).rgb;
        vec3 reflected=4.*encoded*encoded;
        if(OUTPUT_IS_SRGB) reflected=1.055*pow(max(reflected,vec3(.00001)),vec3(1./2.4))-.055;
        float fres=pow(1.-clamp(dot(n,eye),0.,1.),3.);
        METALLIC=stock==2?.13:.44;
        EMISSION=reflected*(stock==2?vec3(.082,.046,.044):vec3(.19,.166,.123))*(.72+1.10*fres);
        if(light_zone==6) {
            ALBEDO=mix(dye,vec3(dot(dye,vec3(.30,.59,.11))),.43)*.86;
            METALLIC=.63;ROUGHNESS=.245+.09*(grain.b-.28);
            // Two broad reflection bands from the street panorama and the sunlit horizon.
            float horizon=exp(-abs(ray.y-.18)*6.);
            EMISSION=reflected*vec3(.32,.294,.258)*(.8+.46*fres)+vec3(.12,.103,.076)*horizon;
        }
    }
    if(light_zone==1) { ALBEDO*=.88;EMISSION+=vec3(.23,.137,.061)*dye; }
    if(light_zone==2 && stock==5) {
        float facing=max(dot(normalize(NORMAL),normalize(VIEW)),0.);
        ALBEDO=vec3(.98,.88,.70);
        EMISSION=mix(vec3(.48,.31,.16),vec3(1.14,.88,.58),smoothstep(.05,.97,facing));
    }
    if(light_zone==9) {
        ALBEDO*=vec3(.40,.53,.67);
        ROUGHNESS=.15;METALLIC=.28;
        EMISSION*=1.65;
    }
    if(light_zone==10) {
        // Lap joints across mineral roofing rolls. Derivative filtering keeps the seams quiet at squad zoom.
        vec2 course=vec2(UV.x/5.9+.37*mod(floor(UV.y/1.68),3.),UV.y/1.68);
        vec2 edge=abs(fract(course+.5)-.5);
        vec2 seam=1.-smoothstep(vec2(.0015),vec2(.005,.014)+fwidth(UV)/vec2(5.9,1.68),edge);
        vec3 mineral=vec3(dot(dye,vec3(.30,.59,.11)))*vec3(.91,.97,1.02);
        ALBEDO=mix(dye,mineral,.78)*(1.-.12*max(seam.x,seam.y));
        ROUGHNESS=.75;
    }
    if(light_zone==3) { EMISSION+=dye*vec3(.64,.38,.16); }
    if(light_zone==4) { EMISSION+=vec3(.14,.096,.047)*dye; }
    if(light_zone==5) {
        // Local lamp wash baked into quad coordinates. Light pools end within their mounting surround.
        float pool=exp(-1.65*UV.y-3.8*pow((UV.x-.5)/(UV.y+.39),2.));
        EMISSION+=vec3(.56,.32,.104)*pool;
    }
    if(light_zone==7) {
        float s=UV.x/1.32;
        float seam=1.-smoothstep(.003,.013+fwidth(s),abs(fract(s+.5)-.5));
        ALBEDO*=1.-.16*seam;
    }
    if(light_zone==8) {
        float u=UV.x-.5;
        float fall=exp(-1.7*UV.y-3.1*u*u/(.12+UV.y));
        ALBEDO*=vec3(.85,.72,.62);
        EMISSION=dye*vec3(.76,.46,.23)*(.22+.78*fall);
    }
}
