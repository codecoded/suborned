shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://irradiance.gdshaderinc"
#include "res://postal_finishes.gdshaderinc"
#include "res://court_floor.gdshaderinc"

uniform sampler2D base_map : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D bump : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D lamps : source_color, hint_default_black, filter_linear_mipmap_anisotropic;
uniform float metal = 0.0;
uniform float rough = 0.72;
uniform float bump_depth = 0.0;
uniform float lamp_energy = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool paving = false;
uniform sampler2D sorting_deck : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D sorting_deck_finish : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool packed_surface = false;
uniform bool rough_map = false;
uniform float paving_scale = 1.0;

void vertex() {
    surface_world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    surface_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
    // The pavement and road receive the same world-space tiling as the original slab tops.
    vec2 uv = paving ? surface_world.xz*paving_scale : UV;
    ALBEDO = texture(base_map,uv).rgb * tint.rgb;
    vec3 data = texture(surface_map,uv).rgb;
    METALLIC = metal * (packed_surface ? data.b : 1.);
    ROUGHNESS = rough * (packed_surface ? data.g : (rough_map ? data.r : 1.));
    if (paving && rough_map) {
        ROUGHNESS = max(.72,ROUGHNESS);
        SPECULAR = .23;
    }
    float contact = packed_surface ? data.r : 1.0;
    float macro_bump = 1.;
    vec3 room_light = vec3(0.);
    if (dressed && (architecture || (paving && !rough_map))) {
        vec3 tilt;
        postal_finish(surface_world,surface_normal,UV,UV2,paving,ALBEDO,ROUGHNESS,METALLIC,
            contact,tilt,macro_bump);
        NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*tilt);
        if (architecture && UV.y >= .75 && UV.x < .5) {
            vec3 eye = PROJECTION_MATRIX[3][3] > .5 ? INV_VIEW_MATRIX[2].xyz : normalize(CAMERA_POSITION_WORLD - surface_world);
            room_light = workroom(UV,eye,normalize(surface_normal),ALBEDO,ROUGHNESS,METALLIC);
            macro_bump = 0.;
        }
    }
    if (dressed && architecture && has_court && surface_normal.y > .91 && abs(surface_world.y-10.65) < .14) {
        vec2 roof_uv = (surface_world.xz-vec2(-36.,-9.)) / vec2(18.,8.);
        vec2 clearance = min(roof_uv,1.-roof_uv)*vec2(18.,8.);
        float cover = smoothstep(0.,.24,min(clearance.x,clearance.y));
        if (cover > 0.) {
            vec4 pan = texture(sorting_deck_finish,roof_uv);
            ALBEDO = mix(ALBEDO,texture(sorting_deck,roof_uv).rgb,cover);
            ROUGHNESS = mix(ROUGHNESS,pan.b,cover);
            METALLIC = mix(METALLIC,pan.a,cover);
            vec2 slope = (pan.rg-.5)*1.3;
            NORMAL = normalize(mix(NORMAL,mat3(VIEW_MATRIX)*normalize(vec3(slope.x,1.,slope.y)),cover));
            macro_bump *= 1.-cover*.88;
        }
    }
    vec3 street_light = vec3(1.,1.,0.);
    float apron = 0.;
    if (dressed && postal_walk && surface_normal.y > .88) {
        vec2 plan = pavement_uv(surface_world);
        avenue_stone(surface_world,ALBEDO,ROUGHNESS);
        street_light = pavement_lighting(surface_world);
        float shelter = (1. - street_light.r) * (1. - .64 * street_light.g);
        vec3 ambient_tint = mix(vec3(1.),vec3(.69,.77,.84),shelter);
        ALBEDO *= ambient_tint;
        apron = apron_weight(plan);
        if (apron > 0.) {
            vec3 stone = texture(paving_master, plan).rgb;
            vec4 relief = texture(paving_master_finish, plan);
            vec4 grain = texture(stone_tile, surface_world.xz / .80);
            vec2 slope = (relief.rg - .5)*1.95 + (grain.rg-.5)*.80;
            float bond = max(0.,relief.a*2.-1.);
            if (bond>.025) { paver_joints(surface_world.xz,grain.b,bond,stone,slope); }
            stone *= mix(.68,1.34,grain.b) * ambient_tint;
            ALBEDO = mix(ALBEDO,stone,apron);
            ROUGHNESS = mix(ROUGHNESS,clamp(relief.b + (grain.a-.55)*.10,.16,.91),apron);
            METALLIC = mix(METALLIC,max(0.,1.-2.*relief.a),apron);
            SPECULAR = mix(.5,.42,apron);
            vec3 dressed_normal = normalize(mat3(VIEW_MATRIX)*normalize(surface_normal+vec3(slope.x,0.,slope.y)));
            NORMAL = normalize(mix(NORMAL,dressed_normal,apron));
            macro_bump *= 1.-apron;
        }
    }
    // The exposed kerb cheek is flame-finished granite. The top of the same
    // block uses the surveyed paving above, including the joint beside each drain.
    if (dressed && postal_walk && surface_world.z>6.45 && surface_world.z<7.01 &&
            surface_world.x>=-9. && surface_world.x<=15. && surface_normal.y<=.88) {
        vec4 grain = texture(stone_tile, surface_world.xy/.80);
        vec3 face = texture(paving_master,pavement_uv(vec3(surface_world.x,0.,6.72))).rgb;
        float wet = 1.-smoothstep(.028,.12,surface_world.y);
        ALBEDO = face * mix(.74,1.28,grain.b) * (1.-.26*wet);
        ROUGHNESS = .72-.22*wet;
        METALLIC = 0.;
        macro_bump = 0.;
        NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3((grain.r-.5)*.32,(grain.g-.5)*.32,0.));
    }
    if (bump_depth>0.0) {
        NORMAL_MAP = texture(bump,uv).rgb;
        NORMAL_MAP_DEPTH = bump_depth * macro_bump;
    }
    vec4 field = local_irradiance(surface_world,surface_normal);
    AO = contact * mix(0.28,1.0,field.a) * mix(.51,1.,street_light.r);
    AO_LIGHT_AFFECT = 0.0;
    vec3 diffuse_bounce = field.rgb * vec3(1.37,1.06,.79);
    EMISSION = texture(lamps,uv).rgb * lamp_energy + ALBEDO * (1.0-METALLIC) * diffuse_bounce + room_light
        + ALBEDO * street_light.b * vec3(.27,.165,.075);
}
