shader_type spatial;
render_mode unshaded,cull_disabled,shadows_disabled,depth_draw_never;
uniform sampler2D contact : filter_linear_mipmap,repeat_disable;
uniform vec4 poses[32];
uniform vec4 shapes[7];
varying vec2 footprint_uv;
varying flat vec2 tile;
varying float level_change;

void vertex() {
    int kind=int(UV.y+.5);
    vec4 shape=shapes[kind];
    vec4 pose=poses[int(UV.x+.5)];
    vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    vec2 delta=world.xz-pose.xz;
    float c=cos(pose.w),s=sin(pose.w);
    footprint_uv=(mat2(vec2(c,s),vec2(-s,c))*delta-shape.xy)*shape.zw;
    tile=vec2(float(kind%4),float(kind/4));
    level_change=abs(world.y-pose.y);
}
void fragment() {
    if(any(lessThan(footprint_uv,vec2(0.))) || any(greaterThan(footprint_uv,vec2(1.)))) discard;
    ALBEDO=vec3(.009,.010,.013);
    ALPHA=texture(contact,(tile+footprint_uv)/vec2(4.,2.)).r
        *(1.-smoothstep(.09,.24,level_change))*(1.-smoothstep(26.,36.,length(VERTEX)));
}
