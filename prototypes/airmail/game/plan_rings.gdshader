shader_type canvas_item;
render_mode unshaded;

uniform vec4 cell_colour : source_color = vec4(.569, .933, .882, 1.);
uniform vec4 ally_colour : source_color = vec4(.561, .722, .671, 1.);
uniform vec4 contact_colour : source_color = vec4(1., .878, .639, 1.);
uniform vec4 ink : source_color = vec4(.098, .180, .188, 1.);

void fragment() {
    // Four neighbouring UV tiles carry the ring styles on a single canvas mesh.
    float kind = floor((UV.x + 2.) / 4.);
    vec2 p = UV - vec2(kind * 4., 0.);
    float radius = length(p);
    float footprint = max(.0001, fwidth(radius));
    float edge = abs(radius - 1.) / footprint;
    float half_line = .5 * clamp(1. / (430. * SCREEN_PIXEL_SIZE.y), 1.4, 3.);
    float coverage = 1. - smoothstep(half_line + .55, half_line + 1.45, edge);
    vec4 fill = cell_colour;
    if (kind > .5) {
        float angle = mod(atan(p.y, p.x) + TAU, TAU);
        float start = .35;
        float end = PI - .35;
        if (kind < 1.5) {
            fill = ally_colour;
        } else if (kind < 2.5) {
            fill = contact_colour;
            angle = mod(angle, TAU / 3.);
            start = .18;
            end = TAU / 3. - .18;
        } else {
            angle = mod(angle, TAU / 4.);
            start = .08;
            end = .83;
        }
        coverage *= smoothstep(start - footprint, start, angle)
            * (1. - smoothstep(end, end + footprint, angle));
    }
    COLOR = vec4(mix(fill.rgb, ink.rgb, smoothstep(half_line - .35, half_line + .35, edge)), coverage);
}
