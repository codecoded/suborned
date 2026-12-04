#include "res://records/gallery_contact.gdshaderinc"
// Local UVs below -8 identify stock developed around a pier or a skywalk brace.
// Untagged geometry in these opaque sector draws keeps its architectural finish.
uniform sampler2D fitting_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pier_tooling : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pier_surroundings : filter_linear_mipmap, repeat_enable;

vec3 harbour_panorama(vec3 ray, float lod) {
    vec2 uv=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-.9999,.9999))/PI);
    vec3 code=textureLod(pier_surroundings,uv,lod).rgb;
    return 4.*code*code;
}

void infrastructure_surface(vec3 point, vec3 n, vec3 eye, vec3 pigment, int kind,
        float openness, vec2 surface_uv, out vec3 dye, out vec3 normal,
        out float rough, out float metal, out vec3 reflected) {
    if (surface_uv.y > -8. || surface_uv.y < -9. || kind < 3 || kind > 5) {
        clad_surface(point,n,eye,pigment,kind,openness,surface_uv,dye,normal,rough,metal,reflected);
        bool gilt=kind==5 && surface_uv.y < -49.99;
        if((kind==4 && surface_uv.y < -33.99) || gilt) {
            // Satin metal carries a broad image of the actual Harbour around the turn.
            float metres_per_pixel=max(length(dFdx(point)),length(dFdy(point)));
            float near_weight=1.-smoothstep(.018,.05,metres_per_pixel);
            if(near_weight>0.) {
                vec3 ray=reflect(-eye,normal);
                vec3 light=harbour_panorama(ray,mix(2.6,4.6,rough));
                float grazing=1.-clamp(dot(eye,normal),0.,1.);
                vec3 tint=gilt ? vec3(1.,.80,.56) : vec3(.95,.97,1.);
                vec3 satin=light*tint*(.30+.21*grazing)*mix(.57,1.,openness);
                reflected=mix(reflected,satin,.73*near_weight);
            }
        }
        float shade=gallery_joint(point,n);
        dye*=1.-shade;
        reflected*=1.-shade*.80;
        if (kind==1 && surface_uv.y< -10.24 && surface_uv.y> -10.62) {
            float pocket=clamp(surface_uv.x,0.,1.);
            // The cut surround picks up the local gravel, road or limestone tone at its outer edge.
            if (surface_uv.y< -10.35) {
                vec3 edging=surface_uv.y> -10.45 ? vec3(.72,.67,.61) :
                    surface_uv.y> -10.55 ? vec3(.48,.53,.56) : vec3(.82,.84,.85);
                dye*=edging;
            }
            dye*=1.-.36*pocket;
            reflected*=1.-.48*pocket;
            rough=mix(rough,.68,pocket*.56);
        }
        return;
    }
    vec2 uv=vec2(surface_uv.x,-8.-surface_uv.y);
    vec2 dx=dFdx(uv), dy=dFdy(uv);
    vec2 texels=vec2(1024.,512.);
    float footprint=max(length(dx*texels),length(dy*texels));
    // A subpixel collar takes the mean of its own alloy before mips can bleed across a gutter.
    bool stone=kind==3;
    bool brace=kind==4;
    vec3 mean_colour=harbour_pigment(stone ? vec3(.146,.214,.356) :
        brace ? vec3(.47,.49,.49) : vec3(.64,.49,.30));
    float mean_rough=stone ? .28 : .34;
    float detail=1.-smoothstep(5.,17.,footprint);
    dye=mean_colour;
    normal=n;
    rough=mean_rough;
    if (detail>0.) {
        float lod_guard=min(1.,5./max(footprint,.001));
        vec3 stock=textureGrad(fitting_albedo,uv,dx*lod_guard,dy*lod_guard).rgb;
        vec3 tooling=textureGrad(pier_tooling,uv,dx*lod_guard,dy*lod_guard).rgb;
        dye=mix(dye,stock,detail);
        rough=mix(rough,tooling.b,detail);
        vec3 tx=cross(dFdy(point),n), ty=cross(n,dFdx(point));
        vec3 along=tx*dx.x+ty*dy.x, down=tx*dx.y+ty*dy.y;
        // Independent axes preserve the proportions on the long atlas cuts and the rotated hatch.
        along*=inversesqrt(max(dot(along,along),1.e-14));
        down*=inversesqrt(max(dot(down,down),1.e-14));
        normal=normalize(n+(along*(tooling.r*2.-1.)+down*(tooling.g*2.-1.))*detail*(stone?.26:.53));
    }
    metal=stone ? .035 : brace ? .70 : .77;
    vec3 ray=reflect(-eye,normal);
    float grazing=1.-clamp(dot(eye,normal),0.,1.);
    vec3 incident=mix(harbour_reflected_light(ray),harbour_panorama(ray,stone ? 3.5 : 2.6),.67);
    vec3 tint=stone ? vec3(.92,.95,1.) : brace ? vec3(.88,.95,1.) : vec3(1.,.79,.50);
    float spec=stone ? .024+.17*grazing*grazing : .26+.22*grazing*grazing;
    reflected=incident*tint*spec*mix(.56,1.,openness);
    dye*=mix(.84,1.,openness);
}
