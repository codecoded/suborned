shader_type spatial;
render_mode cull_back;
#include "res://roadkit/crossings/signal.gdshaderinc"
uniform sampler2D pictograms : filter_linear_mipmap, repeat_disable;
uniform sampler2D clock_map : filter_nearest, repeat_disable;
uniform sampler2D bezel : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D harbour : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 world_normal;
varying vec3 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
    int finish = int(UV2.x+.5);
    vec3 signal = signal_colour();
    vec3 paint = vec3(.036,.043,.048);
    vec3 lamp = vec3(0.);
    float rough = .31, metal = .14;
    if (finish == 0 || finish == 7) {
        vec3 r = reflect(normalize(world_pos-CAMERA_POSITION_WORLD),normalize(world_normal));
        vec2 sky_uv = vec2(atan(r.z,r.x)/TAU+.5,acos(clamp(r.y,-1.,1.))/PI);
        vec3 room = textureLod(harbour,sky_uv,finish==0 ? 3.15 : 3.5).rgb;
        vec3 base = finish==7 ? texture(bezel,UV).rgb : vec3(.78,.82,.83);
        paint = base * mix(vec3(.42,.50,.55),vec3(.68)+room*.58,.68);
        lamp = base * room * (finish==0 ? .26 : .065);
        rough = finish==0 ? .20 : .33;
        metal = finish==0 ? .78 : .55;
    } else if (finish == 12) {
        float r = length(UV);
        if (r >= 1.) discard;
        float lens = 1.-smoothstep(.47,.61,r);
        float bright = (.87+.09*max(0.,1.-r*1.89))*float(stud_lit(UV2.y));
        vec3 nickel = mix(vec3(.18,.22,.245),vec3(.53,.56,.57),smoothstep(.0,.28,r-.52));
        paint = mix(nickel,paint,lens);
        lamp = lens * signal * bright;
        rough = .34;
        metal = .48*(1.-lens);
    } else if (finish == 2 || finish == 8) {
        float v = clamp(1.-UV.y,0.,1.);
        float strength = finish==2 ? aspect.w : float(stud_lit(UV2.y));
        lamp = (signal*(.65+.28*(1.-v)) + vec3(.095)*pow(1.-v,5.))*strength;
        paint *= .72;
    } else if (finish >= 3 && finish <= 5) {
        vec2 coord = UV;
        if (finish==3) {
            float col = aspect.x==0. ? 0. : aspect.x==1. ? 2. : aspect.x==2. ? 1. : 3.;
            coord.x += col*.25;
        } else {
            if (aspect.y < 0. || (finish==4 && aspect.y<10.)) discard;
            float digit = finish==4 ? floor(aspect.y*.1) : mod(aspect.y,10.);
            float index = 4.+digit;
            coord += (vec2(mod(index,4.)-2.,floor(index*.25)-3.))*.25;
        }
        float glyph = texture(pictograms,coord).a;
        if (glyph < .29) discard;
        vec2 grid = coord*192.;
        vec2 cell_px = fwidth(grid);
        float close = 1.-smoothstep(.21,.76,max(cell_px.x,cell_px.y));
        float diode = 1.-close*.25*smoothstep(.24,.56,length(fract(grid)-.5));
        lamp = (signal*1.04+vec3(.055))*smoothstep(.24,.82,glyph)*diode;
    } else if (finish==6) {
        float rank = texture(clock_map,UV).a;
        if (rank < .007) discard;
        lamp = signal * float(rank>=1.-aspect.z)*.87;
    } else {
        vec3 r = reflect(normalize(world_pos-CAMERA_POSITION_WORLD),normalize(world_normal));
        vec2 glass_uv = vec2(atan(r.z,r.x)/TAU+.5,acos(clamp(r.y,-1.,1.))/PI);
        lamp = textureLod(harbour,glass_uv,3.8).rgb*.061;
        rough = .37;
        metal = .28;
    }
    ALBEDO = paint;
    ROUGHNESS = rough;
    METALLIC = metal;
    EMISSION = lamp;
}
