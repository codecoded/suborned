shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;

uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
varying float opacity;

void vertex() {
    // The long edge follows the shot in 3D. Its thickness faces the lens even
    // when the player orbits. Round puffs retain their volume face-on.
    vec3 centre = MODELVIEW_MATRIX[3].xyz;
    vec3 axis = MODELVIEW_MATRIX[0].xyz;
    float width = length(MODELVIEW_MATRIX[1].xyz);
    if (INSTANCE_CUSTOM.b > 0.5) {
        vec2 side = vec2(-axis.y, axis.x) / max(length(axis.xy), 0.0001);
        VERTEX = centre + axis * VERTEX.x + vec3(side * width * VERTEX.y, 0.0);
    } else {
        float roll = INSTANCE_CUSTOM.a * 6.2831853;
        vec2 right = vec2(cos(roll), sin(roll));
        vec2 up = vec2(-right.y, right.x);
        VERTEX = centre + vec3(right * VERTEX.x * length(axis) + up * VERTEX.y * width, 0.0);
    }
    float tile = floor(INSTANCE_CUSTOM.r * 16.0);
    UV = (vec2(mod(tile, 4.0), floor(tile * 0.25)) + UV) * 0.25;
    opacity = INSTANCE_CUSTOM.g;
}

void fragment() {
    vec4 pigment = texture(sheet, UV);
    ALBEDO = pigment.rgb;
    ALPHA = pigment.a * opacity;
}
