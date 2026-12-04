shader_type spatial;
#include "res://records/harbour_floor_light.gdshaderinc"
#include "res://records/gallery_contact.gdshaderinc"
#include "res://records/quarried_surfaces.gdshaderinc"

// Civic courses follow the plan in metres. Each district and the upper walkways
// share a course atlas with two registered public entrances. Finish alpha addresses sealer and brass.
uniform vec4 city_bounds;
uniform vec4 records_court;
uniform vec4 exchange_court;
uniform vec4 records_stair;
uniform vec2 fountain_centre;
uniform sampler2D courses : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D finish : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D modules : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D module_finish : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D aggregate : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D inlays : filter_linear_mipmap, repeat_disable;

varying vec3 metres;
varying vec3 normal_world;

void vertex() {
    metres = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    normal_world = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
    vec2 p = metres.xz;
    vec2 uv = (p - city_bounds.xy) / city_bounds.zw;
    vec2 repeat_uv = p / 7.2;
    // Explicit unwrapped derivatives keep atlas boundaries stable while panning.
    vec2 dx = dFdx(repeat_uv) * (488. / vec2(2048.,1024.));
    vec2 dy = dFdy(repeat_uv) * (488. / vec2(2048.,1024.));
    vec2 metres_dx=dFdx(p), metres_dy=dFdy(p);
    bool flight = UV.x >= .95;
    bool upstairs = metres.y > 3. || flight;
    vec3 stone = COLOR.rgb;
    IRRADIANCE = vec4(0.);
    RADIANCE = vec4(0.);
    vec4 surface = vec4(.5, .5, .67, 0.);
    float seal = 0.;
    float brass = 0.;
    float wet = 0.;
    float transmission = 1.;
    if (normal_world.y > .60) {
        int region = floor_region(p);
        // Ground and stair treads share these world-space charts; overhead walks keep their own stone.
        bool at_records=all(greaterThanEqual(p,records_court.xy)) && all(lessThan(p,records_court.xy+records_court.zw));
        bool at_exchange=all(greaterThanEqual(p,exchange_court.xy)) && all(lessThan(p,exchange_court.xy+exchange_court.zw));
        if (metres.y<1.1 && (at_records || at_exchange)) {
            vec4 bounds=at_records ? records_court : exchange_court;
            vec2 scale=488./(bounds.zw*vec2(2048.,1024.));
            vec2 chart=(p-bounds.xy)*scale + vec2((at_records ? 524. : 1036.)/2048.,12./1024.);
            stone=textureGrad(modules,chart,metres_dx*scale,metres_dy*scale).rgb;
            surface=textureGrad(module_finish,chart,metres_dx*scale,metres_dy*scale);
        } else if (!upstairs && all(greaterThanEqual(uv,vec2(0.))) && all(lessThanEqual(uv,vec2(1.)))) {
            stone = texture(courses, uv).rgb;
            surface = texture(finish, uv);
        } else {
            int index = flight ? 0 : (upstairs ? 3 : (region==1 ? 4 : (region==2 ? 7 : (region==3 ? 5 : (region==4 ? 6 : 0)))));
            vec2 cell = vec2(float(index%4),float(index/4));
            vec2 swatch_uv = (cell*512. + 12. + fract(repeat_uv)*488.)/vec2(2048.,1024.);
            stone = textureGrad(modules, swatch_uv, dx, dy).rgb;
            surface = textureGrad(module_finish, swatch_uv, dx, dy);
        }
        vec4 chips = texture(aggregate, p/.86);
        if (flight) {
            float to_nose = UV.x-1.;
            float pixel = max(fwidth(to_nose),.0002);
            float groove = min(abs(to_nose-.032),abs(to_nose-.061));
            float line = (1.-smoothstep(.004-pixel*.5,.004+pixel*.5,groove))*(1.-smoothstep(.045,.15,pixel));
            float dressed = (1.-smoothstep(.075-pixel,.075+pixel,to_nose));
            stone *= 1.+.055*dressed-.28*line;
            // A stair runner is polished by shoes. Dust settles by the stringers behind the noses.
            float sides = smoothstep(.55,1.60,abs(UV.y))*(1.-.75*dressed);
            float deposit = sides*clamp(.42+1.8*(chips.b-.49),.13,.76);
            stone *= vec3(1.)-deposit*vec3(.46,.50,.54);
            surface.b = mix(.38,.60,dressed)+.17*deposit;
            surface.a = .28;
        }
        brass = smoothstep(.62,.91,surface.a);
        seal = clamp(surface.a/.56,0.,1.)*(1.-brass);
        if (region==0 && !upstairs && distance(p,fountain_centre)<5.) {
            // The civic sheet bakes the footprint of the fountain spray into roughness and sealer.
            wet = seal*(1.-smoothstep(.12,.31,surface.b));
        }
        if (region>0 && !upstairs) {
            int id = region-1;
            vec4 bounds = light_regions[region];
            vec2 cell = vec2(float(id%2),float(id/2));
            vec2 at = (cell*768.+4.+(p-bounds.xy)/bounds.zw*760.)/1536.;
            vec3 laid = texture(inlays,at).rgb;
            vec3 stone_tint = region==1 ? vec3(.48,.71,.64) : (region==2 ? vec3(.72,.57,.61)
                : (region==3 ? vec3(1.10,.80,.62) : vec3(1.49,1.37,1.12)));
            // Dry quarters use blue for traffic residue. The Lido stores wet and dry
            // mineral on opposite sides of one neutral BC1 code, with a filtering dead band.
            bool tidal = region==3;
            float signed_edge = laid.b-16./31.;
            // One blue endpoint of drift occurs in BC1 blocks with a brass edge.
            float band = 1.25/31.;
            wet = tidal ? max(0.,signed_edge-band)*(.47/(15./31.-band)) : 0.;
            float residue = tidal ? max(0.,-signed_edge-band)/(16./31.-band) : laid.b;
            stone *= mix(vec3(1.),stone_tint,laid.r)*(1.-.58*wet);
            stone = mix(stone,vec3(.77,.62,.37),laid.g);
            brass = max(brass,.95*laid.g);
            // Every district hones its stone inlays.
            seal = max(seal,max(.65*laid.r,wet));
            surface.b = mix(surface.b,max(.30,surface.b-.05),laid.r);
            surface.b = mix(mix(surface.b,.10,wet),.26,laid.g);
            residue *= (1.-.83*laid.g);
            if(tidal) stone = mix(stone,vec3(.91,.865,.76),residue*.79);
            else stone *= vec3(1.)-residue*vec3(.57,.63,.68);
            surface.b = mix(surface.b,.78,residue*.90);
            seal *= 1.-.76*residue;
        }
        float apron = at_exchange && !upstairs ? 1.-smoothstep(.32,.48,max(stone.r,max(stone.g,stone.b))) : 0.;
        float cast = max(apron,seal*smoothstep(.012,.095,stone.g-stone.r));
        bool poured = cast>.50;
        // Untinted newspaper and nickel have their own fill. Let the printed
        // chips show in the dark binder around them. A stair tread is a single cut.
        vec2 offset = poured ? vec2(0.) : flag_offset(p,vec2(1.2));
        if (at_records && metres.y>.70 && metres.y<1.1) offset=flag_offset(p-records_stair.xy,vec2(records_stair.z/4.,.92));
        if (flight) offset=fract(floor(metres.y*8.+.5)*vec2(.391,.763));
        vec4 face = quarry_cut(p,metres_dx,metres_dy,offset,poured);
        float figure = poured ? mix(.38,.75,apron) : (region==3 ? .83 : .98);
        if (at_exchange && !poured) figure *= smoothstep(.0,.65,1.-seal);
        figure *= (1.-brass)*(1.-.8*wet);
        stone *= mix(vec3(1.),clamp(face.rgb,vec3(.32),vec3(3.6)),figure);
        surface.b += figure*(face.a-(poured ? .48 : .40));
        stone *= 1. + (chips.b - .49)*mix(.25,.04,seal);
        vec2 slope = (surface.rg-.5)*mix(2.,1.35,seal) + (chips.rg-.5)*mix(.27,.035,seal);
        vec3 perturbed = normalize(normal_world + vec3(slope.x,0.,slope.y));
        NORMAL = normalize(mat3(VIEW_MATRIX) * perturbed);
        surface.b = clamp(surface.b + (chips.a-.58)*mix(.16,.035,seal),.075,.92);
        if (region >= 0) {
            IRRADIANCE = indirect_light(metres,region);
            vec3 eye = PROJECTION_MATRIX[3][3] > .5 ? INV_VIEW_MATRIX[2].xyz : normalize(CAMERA_POSITION_WORLD-metres);
            vec3 ray = reflect(-eye, perturbed);
            vec4 incident = local_radiance(metres,ray,surface.b,region);
            if (wet>.01) incident = street_radiance(incident,metres,perturbed,surface.b,wet);
            // At a shallow angle the sealing layer obscures some of the mineral beneath it.
            // Limit the art-directed exposure gain to smooth finishes in light-coloured stone.
            float grazing = 1.-clamp(dot(eye,perturbed),0.,1.);
            float polished = seal*(1.-smoothstep(.19,.42,surface.b));
            float pale = smoothstep(.38,.70,max(stone.r,stone.g));
            transmission = 1.-seal*.08-polished*pale*(.18+.22*grazing*grazing);
            float bright = smoothstep(.06,.85,dot(incident.rgb,vec3(.2126,.7152,.0722)));
            incident.rgb *= 1.+seal*(.5+1.45*bright)+polished*pale*(.95+3.1*bright);
            RADIANCE = incident;
        }
    } else {
        // Saw marks, mineral and joints carry round the front of a kerb or
        // riser. Project independently of its slope, including rounded returns.
        bool soffit = normal_world.y<-.60;
        vec3 tangent = soffit ? vec3(1.,0.,0.) : normalize(vec3(normal_world.z,0.,-normal_world.x));
        vec2 face = soffit ? metres.xz : vec2(abs(normal_world.x)>abs(normal_world.z) ? metres.z : metres.x,metres.y);
        vec4 cut = texture(aggregate,face/vec2(.83,.44));
        float phase = face.x/1.2;
        float width = max(fwidth(phase),.0001);
        float line = 1.-smoothstep(.006-width*.5,.006+width*.5,.5-abs(fract(phase)-.5));
        line = mix(line,.012,smoothstep(.20,.8,width));
        if (soffit) {
            float row = face.y/2.4;
            float footprint = max(fwidth(row),.0001);
            float bed = 1.-smoothstep(.004-footprint*.5,.004+footprint*.5,.5-abs(fract(row)-.5));
            line = max(line,mix(bed,.008,smoothstep(.20,.8,footprint)));
        }
        vec4 cut_face=quarry_cut(face,dFdx(face),dFdy(face),flag_offset(face,vec2(1.2,.72)),false);
        stone *= mix(vec3(1.),cut_face.rgb,soffit ? .35 : .94)*(.81+.31*cut.b)*(1.-.23*line);
        float foot=soffit ? 0. : (1.-smoothstep(.015,.34+.22*(cut.b-.49),metres.y));
        stone *= vec3(1.)-foot*vec3(.24,.28,.34);
        AO=1.-.22*foot;
        if (normal_world.z>.75 && metres.y<.77 && all(greaterThanEqual(p,records_stair.xy-vec2(.02)))
                && all(lessThanEqual(p,records_stair.xy+records_stair.zw+vec2(.02)))) {
            float course=fract(metres.y/.125);
            float joint_shadow=.08*(1.-smoothstep(.03,.27,course))+.18*smoothstep(.42,.65,course);
            stone=vec3(.61,.56,.50)*cut_face.rgb*(1.-joint_shadow-.18*line);
        }
        if (soffit) {
            float shelter=gallery_joint(metres,normal_world);
            stone*=1.-shelter;
            AO=1.-shelter;
        }
        surface.b = clamp(cut_face.a+.10*cut.a+.09*foot,.32,.73);
        NORMAL = normalize(mat3(VIEW_MATRIX)*(normal_world+tangent*(cut.r-.5)*.15+vec3(0.,(cut.g-.5)*.15,0.)));
    }
    ALBEDO = stone*transmission;
    ROUGHNESS = surface.b;
    METALLIC = brass*.92;
    SPECULAR = mix(.5,.95,seal);
}
