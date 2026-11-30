shader_type spatial;

// Civic courses follow the plan in metres. Distant districts and upper walkways
// share four repeatable finishes. The alpha channel in each finish stores metal.
uniform vec4 city_bounds;
uniform int district_course = 0;
uniform sampler2D courses : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D finish : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D modules : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D module_finish : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D aggregate : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cafe_glazing : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 cafe_door;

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
    vec2 dx = dFdx(repeat_uv) * (488. / 1024.);
    vec2 dy = dFdy(repeat_uv) * (488. / 1024.);
    bool upstairs = metres.y > 3.;
    vec3 stone = COLOR.rgb;
    vec3 reflected_shop = vec3(0.);
    vec4 surface = vec4(.5, .5, .67, 0.);
    if (normal_world.y > .60) {
        if (!upstairs && all(greaterThanEqual(uv,vec2(0.))) && all(lessThanEqual(uv,vec2(1.)))) {
            stone = texture(courses, uv).rgb;
            surface = texture(finish, uv);
        } else {
            int index = upstairs ? 3 : district_course;
            vec2 cell = vec2(float(index % 2), float(index / 2));
            vec2 swatch_uv = cell*.5 + (12. + fract(repeat_uv)*488.)/1024.;
            stone = textureGrad(modules, swatch_uv, dx, dy).rgb;
            surface = textureGrad(module_finish, swatch_uv, dx, dy);
        }
        vec4 chips = texture(aggregate, p/.86);
        stone *= 1. + (chips.b - .49)*.33;
        vec2 slope = (surface.rg-.5)*2. + (chips.rg-.5)*.27;
        vec3 perturbed = normalize(normal_world + vec3(slope.x,0.,slope.y));
        NORMAL = normalize(mat3(VIEW_MATRIX) * perturbed);
        surface.b += (chips.a-.58)*.16;
        // The terrazzo catches the existing shop windows. Intersect the reflected
        // eye ray with their plane; the glint stays at the window when the camera pans.
        vec2 court = p-cafe_door;
        if (!upstairs && court.x > 0. && court.x < 10. && abs(court.y-4.) < 16.) {
            vec3 eye = normalize(CAMERA_POSITION_WORLD-metres);
            vec3 ray = reflect(-eye, perturbed);
            float travel = court.x / max(-ray.x,.001);
            vec3 hit = metres + ray*travel;
            vec2 pane = vec2(.5-(hit.z-cafe_door.y-4.)/27.6, 1.-hit.y/9.2);
            float edge = min(min(pane.x,pane.y),min(1.-pane.x,1.-pane.y));
            float weight = smoothstep(0.,.045,edge)*(1.-smoothstep(.36,.59,surface.b));
            weight *= .07 + .40*pow(1.-max(dot(perturbed,eye),0.),3.);
            reflected_shop = textureLod(cafe_glazing,clamp(pane,0.,1.),2.5+surface.b*3.).rgb*weight;
            stone *= 1.-weight;
        }
    }
    ALBEDO = stone;
    EMISSION = reflected_shop;
    ROUGHNESS = clamp(surface.b,.22,.92);
    METALLIC = surface.a;
    SPECULAR = .43;
}
