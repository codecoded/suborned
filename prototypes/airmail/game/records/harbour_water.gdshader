shader_type spatial;
#include "res://records/harbour_floor_light.gdshaderinc"
uniform sampler2D lido_caustics : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool freeze_waves = false;
uniform sampler2D basin_radiance : filter_linear, repeat_disable;
uniform sampler2D fountain_mosaic : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 basin_areas[3];
uniform int basin_grid = 4;
varying vec3 position_world;
void vertex() {
    position_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

vec4 field_sample(vec2 cell, vec2 angular, vec2 size, float tile) {
    vec2 pixel = cell*tile+2.5+angular*(tile-5.);
    vec4 s = texture(basin_radiance,pixel/size);
    return vec4(4.*s.rgb*s.rgb,s.a);
}

vec4 basin_light(vec4 district, vec3 p, vec3 n, vec3 eye, float pitch) {
    float near_view = (1.-smoothstep(19.,23.,eye.y))*(1.-smoothstep(.85,.91,pitch));
    if (near_view<=0. || reflection_weight<=0.) return district;
    for (int id=0; id<3; id++) {
        vec4 a = basin_areas[id];
        if (any(lessThan(p.xz,a.xy)) || any(greaterThan(p.xz,a.zw))) continue;
        // Match the planar reference's weak ripple displacement. Sampling neighbouring
        // points in the water plane gives nearby boards and railings their own parallax.
        vec3 at = p+vec3(n.x,0.,n.z)*.65;
        vec2 angular = pack_octahedron(at-eye*vec3(1.,-1.,1.));
        float count = float(basin_grid);
        vec2 pos = clamp((at.xz-a.xy)/(a.zw-a.xy),vec2(0.),vec2(1.))*(count-1.);
        vec2 c = min(floor(pos),vec2(count-2.));
        vec2 f = pos-c;
        c.x += float(id)*count;
        vec2 size = vec2(textureSize(basin_radiance,0));
        float tile = size.y/count;
        vec4 lo = mix(field_sample(c,angular,size,tile),field_sample(c+vec2(1.,0.),angular,size,tile),f.x);
        vec4 hi = mix(field_sample(c+vec2(0.,1.),angular,size,tile),field_sample(c+vec2(1.),angular,size,tile),f.x);
        vec4 local = mix(lo,hi,f.y);
        // The rippled water keeps the broad district light between the sharper silhouettes.
        float strength = near_view*.55*reflection_weight;
        float cover = local.a*strength;
        float weight = mix(district.a,1.,cover);
        return vec4((district.rgb*district.a*(1.-cover)+local.rgb*strength)/max(weight,.001),weight);
    }
    return district;
}

void fragment() {
    vec2 p=position_world.xz;
    float seconds=freeze_waves ? 0. : TIME;
    vec2 wave=vec2(dot(p,vec2(3.4,1.14))+seconds*1.12,dot(p,vec2(-1.63,4.11))-seconds*.84);
    vec2 swell=sin(wave+vec2(.86*sin(p.y*1.9),.95*sin(p.x*1.25)));
    vec3 n=normalize(vec3(.082*swell.x+.052*swell.y,1.,.095*swell.y-.045*swell.x));
    vec3 eye=PROJECTION_MATRIX[3][3]>.5 ? INV_VIEW_MATRIX[2].xyz : normalize(CAMERA_POSITION_WORLD-position_world);
    float caustic=pow(max(0.,1.-abs(swell.x*.57+swell.y*.43)),8.);
    float detail=1.-smoothstep(.14,.75,max(fwidth(wave.x),fwidth(wave.y)));
    vec3 bed = mix(vec3(.11,.39,.39),vec3(.37,.65,.56),caustic*detail*.73);
    vec4 fountain = basin_areas[0];
    if (all(greaterThanEqual(p,fountain.xy)) && all(lessThanEqual(p,fountain.zw))) {
        vec2 pool = p - (fountain.xy+fountain.zw)*.5;
        float radius = length(pool);
        vec2 uv = .5 + (pool + swell*.018)/6.;
        vec4 mosaic = texture(fountain_mosaic,uv);
        bed = mix(vec3(.018,.20,.235),mosaic.rgb,.45);
        bed *= mix(vec3(.47,.68,.72),vec3(.85,1.03,1.04),smoothstep(.65,2.9,radius));
        // The baked distance selects the nearest impact in one lookup for all twelve jets.
        float phase = mosaic.a*51.-seconds*6.;
        float envelope = (1.-mosaic.a)*(1.-mosaic.a);
        float rings = pow(max(0.,sin(phase)),8.)*envelope;
        float contact = max(0.,radius-.546);
        float wet = 1.-smoothstep(0.,.06,contact);
        float crest = pow(max(0.,sin(contact*30.-seconds*1.8)),8.)*(1.-smoothstep(0.,.6,contact));
        bed = bed*(1.-.14*wet) + detail*(vec3(.02,.065,.06)*caustic
            + vec3(.045,.065,.06)*rings + vec3(.008,.019,.018)*crest);
    } else {
        // Lapis glazed pool bed. Filter the fine grout as its projected width falls
        // below a pixel; the moving refraction uses the existing wave field.
        vec2 grid=(p+.027*swell)*3.2;
        vec2 width=max(fwidth(grid),vec2(.001));
        vec2 gap=smoothstep(vec2(.018)-width,vec2(.018)+width,.5-abs(fract(grid)-.5));
        float tile=mix(min(gap.x,gap.y),.94,smoothstep(.18,.6,max(width.x,width.y)));
        vec4 bounds = p.y < basin_areas[2].y ? basin_areas[1] : basin_areas[2];
        float shore = smoothstep(.32,1.02,length((p-(bounds.xy+bounds.zw)*.5)*2./(bounds.zw-bounds.xy)));
        float lace = texture(lido_caustics,p/2.38 + swell*.021 + .013*vec2(sin(seconds*.36+p.y*.31),cos(seconds*.29+p.x*.28))).r;
        bed=mix(vec3(.032,.235,.43),vec3(.106,.40,.61),shore)*mix(1.09,1.,tile);
        bed+=vec3(.14,.22,.24)*lace*(.58+.42*shore);
        EMISSION=bed*vec3(.025,.055,.105);
        n.xz *= .42;
        n=normalize(n);
    }
    ALBEDO=bed;
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    ROUGHNESS=.13;
    METALLIC=0.;
    SPECULAR=.64;
    int region=floor_region(p);
    IRRADIANCE=vec4(0.);
    RADIANCE=vec4(0.);
    if(region>=0){
        IRRADIANCE=indirect_light(position_world,region);
        vec3 reflected=reflect(-eye,n);
        vec4 incident=local_radiance(position_world,reflected,.13,region);
        if (street_enabled) incident=street_radiance(incident,position_world,n,.13,.93);
        else if (PROJECTION_MATRIX[3][3]<.5) incident=basin_light(incident,position_world,n,CAMERA_POSITION_WORLD,INV_VIEW_MATRIX[2].y);
        RADIANCE=vec4(incident.rgb*1.55,incident.a);
    }
}
