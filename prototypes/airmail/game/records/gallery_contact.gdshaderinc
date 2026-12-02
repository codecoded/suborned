// Near-field shelter baked from the gallery, its brackets, and the actual street-facing masonry.
// The top 768 rows address the ceiling. The lower 256 hold the fronts and four side returns.
uniform sampler2D gallery_contact : filter_linear_mipmap, repeat_disable;

float frontage_joint(vec3 p, vec3 n) {
    if (p.x< -75. || p.x> -35. || p.y<0. || p.y>12. || p.z< -32. || p.z> -26.35) return 0.;
    float u;
    float depth;
    float facing;
    if (n.z>.55) {
        u=clamp((p.x+75.)*16.,1.5,638.5);
        depth=-26.35-p.z;
        facing=n.z;
    } else if (n.x>.55 && p.x< -49.8) {
        int side=p.x< -61. ? 0 : clamp(int(ceil((p.x+57.9)/4.05))+1,1,3);
        float origin=side==0 ? -61. : -57.9+float(side-1)*4.05;
        depth=origin-p.x;
        facing=n.x;
        if (depth<0. || depth>2.95) return 0.;
        u=640.+96.*float(side)+clamp((p.z+32.)*16.,1.5,94.5);
    } else return 0.;
    vec2 uv=vec2(u,768.+clamp(p.y*(256./12.),1.5,254.5))/1024.;
    vec3 chart=texture(gallery_contact,uv).rgb;
    float matches=(1.-smoothstep(.14,.32,abs(chart.b*6.-depth)))*smoothstep(.55,.88,facing);
    return min(.63,.55*chart.r+.72*chart.g)*matches;
}

float gallery_joint(vec3 p, vec3 n) {
    vec2 uv=(p.xz-vec2(-96.,-32.))/vec2(64.,48.);
    if (n.y>.38 || any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.)))) return 0.;
    float gap=8.83-p.y;
    float face=frontage_joint(p,n);
    if (gap<-.04 || gap>1.10) return face;
    vec3 cut=texture(gallery_contact,vec2(uv.x,clamp(uv.y*.75,.001,.749))).rgb;
    if (n.y<-.72 && abs(gap)<.035) return clamp(.49*cut.r+.78*cut.g,0.,.73);
    float over=cut.b*(1.-smoothstep(.015,.69,max(gap,0.)));
    return max(face,over*mix(.25,.48,cut.g)*(1.-smoothstep(.24,.62,abs(n.y))));
}
