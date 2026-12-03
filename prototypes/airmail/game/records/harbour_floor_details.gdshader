shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D turf : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D turf_finish : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D chips : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mineral : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://records/linoleum.gdshaderinc"
varying vec3 position_world;
varying vec3 normal_world;

void vertex() {
    position_world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
    normal_world = MODEL_NORMAL_MATRIX * NORMAL;
}

// Pixel-integrated joints tend to their area average at planning zoom.
float joint(float cycles, float width) {
    float footprint = max(fwidth(cycles), .0001);
    float edge = .5-abs(fract(cycles)-.5);
    float line = 1.-smoothstep(width*.5-footprint*.5,width*.5+footprint*.5,edge);
    return mix(line,width,smoothstep(.28,1.,footprint));
}

void fragment() {
    vec3 n = normalize(normal_world);
    bool horizontal = abs(n.y)>.60;
    vec2 p = horizontal ? position_world.xz :
        vec2(abs(n.x)>abs(n.z) ? position_world.z : position_world.x,position_world.y);
    int kind = int(UV.x+.5);
    vec3 colour = COLOR.rgb;
    vec2 slope = vec2(0.);
    float rough = .58;
    float metal = 0.;
    if (kind==0) {
        // Compacted gravel between city blocks, with aggregate at two physical scales.
        vec3 coarse = texture(gravel,p/12.).rgb;
        vec3 fine = texture(gravel,mat2(vec2(.8,.6),vec2(-.6,.8))*p/1.7).rgb;
        colour = mix(coarse,fine,.39)*vec3(1.08,.97,.81);
        rough = .89;
    } else if (kind==1) {
        vec4 finish = texture(turf_finish,p/2.);
        colour = texture(turf,p/2.).rgb*(.90+.18*texture(turf,p/11.).g)*vec3(.94,1.08,.89);
        slope = (finish.rg-.5)*.43;
        rough = clamp(finish.b,.68,.96);
    } else if (kind==7) {
        // The saloon uses a continuous roll with a 4 mm welded joint at each sheet edge.
        float roll = floor(p.x/1.83);
        vec4 sheet = linoleum_at(p, false, vec2(0.,fract(roll*.731)));
        float weld = joint(p.x/1.83,.004/1.83);
        colour *= (.52+.98*sheet.a)*(1.-.23*weld);
        rough = sheet.b;
        slope = (sheet.rg-.5)*.38;
    } else {
        vec4 grain = texture(mineral,p/.87);
        vec3 stone = texture(chips,p/.73).rgb;
        slope = (grain.rg-.5)*.24;
        if (kind==2) {
            float seam = joint(UV.y,.018);
            float cut = fract(floor(UV.y)*.61803);
            colour *= (.69+.29*stone+.17*grain.b)*(.94+.08*cut)*(1.-.30*seam);
            // Two replacement pieces are bounded by the original radial saw cuts at the Lido exit.
            float slab=floor(UV.y);
            if (p.x>26. && p.x<42. && p.y>132. && p.y<137. && slab>=7. && slab<9.)
                colour*=vec3(.97,.78,.73);
            rough = .42+.10*grain.a+.17*seam;
        } else if (kind==3) {
            vec2 tiles = p/.054;
            float grout = max(joint(tiles.x,.065),joint(tiles.y,.065));
            float batch = fract(dot(floor(tiles),vec2(.38197,.71828)))-.5;
            batch *= 1.-smoothstep(.25,.95,max(fwidth(tiles.x),fwidth(tiles.y)));
            colour = mix(colour*(.83+.21*grain.b+.17*batch),vec3(.58,.58,.48),grout);
            rough = mix(.32,.73,grout);
        } else if (kind==4) {
            colour *= .86+.20*grain.b;
            rough = .33+.10*grain.a;
            metal = .70;
            slope *= .24;
        } else if (kind==5) {
            colour *= .58+.86*stone;
            rough = .38+.12*grain.a;
        } else if (kind==6) {
            float rib = joint(UV.y/.049,.23)*(1.-smoothstep(.061,.075,abs(UV.y)));
            vec3 terrazzo = vec3(.13,.15,.14)*(.30+1.10*stone) + .05*colour;
            colour = mix(terrazzo,vec3(.83,.63,.33),rib);
            rough = mix(.52,.36,rib);
            metal = .34*rib;
            // Sky bounce on the upward-facing grip survives the deep canopy shade.
            EMISSION = vec3(.13,.096,.047)*rib*max(n.y,0.);
        } else if (kind==8) {
            // Coordinates follow the actual curved band. Resolving the saw joints to
            // their pixel coverage avoids a sparkling line of white grout in planning view.
            vec2 tiles=vec2(UV.y/.076,(UV.x-8.)*32.);
            vec2 id=floor(tiles);
            float visible=1.-smoothstep(.32,1.25,max(fwidth(tiles.x),fwidth(tiles.y)));
            float hue=fract(dot(id,vec2(.382,.618))+fract(id.x*.141)*.67);
            vec3 glaze=mix(vec3(.135,.24,.40),vec3(.34,.51,.65),mix(.43,hue,visible));
            float u=mix(UV.y,(id.x+.5)*.076,visible);
            float v=mix((UV.x-8.)*4.,(id.y+.5)/8.,visible);
            float tail=smoothstep(-1.72,-1.18,u)*(1.-smoothstep(1.0,1.48,u));
            float curve=.48+.20*sin(u*3.4);
            float wave=tail*(1.-smoothstep(.055,.14,abs(v-curve)));
            float fork=smoothstep(-1.35,-.91,u)*(1.-smoothstep(-.05,.36,u));
            wave=max(wave,fork*(1.-smoothstep(.045,.115,abs(v-(curve-.19)))));
            float border=1.-smoothstep(.042,.10,min(v,1.-v));
            glaze=mix(glaze,vec3(.84,.76,.59),max(wave,border*.88));
            float grout=max(joint(tiles.x,.09),joint(tiles.y,.09));
            colour=mix(glaze*(.90+.20*grain.b),vec3(.33,.36,.36),grout*.72);
            rough=mix(.35+.05*grain.a,.63,grout);
            slope*=.48;
        }
    }
    if (horizontal) NORMAL = normalize(mat3(VIEW_MATRIX)*normalize(n+vec3(slope.x,0.,slope.y)));
    ALBEDO = colour;
    METALLIC = metal;
    ROUGHNESS = rough;
}
