shader_type spatial;
render_mode cull_disabled;

varying vec3 finish_colour;

vec2 rotate_plane(vec2 p, float a) {
    float c=cos(a),s=sin(a);
    return vec2(c*p.x-s*p.y,s*p.x+c*p.y);
}

void vertex() {
    float shift=INSTANCE_CUSTOM.r*TAU;
    float stroke=TIME*2.45+shift;
    float pull=.5-.5*cos(stroke);
    float lengthwise=INSTANCE_CUSTOM.a*3.3;
    float lap=TIME*.21+shift;
    vec2 lane=vec2(lengthwise*cos(lap),.56*sin(lap));
    vec2 heading=normalize(vec2(-lengthwise*sin(lap),.56*cos(lap)));
    float turn=atan(heading.x,heading.y);
    vec3 p=VERTEX,n=NORMAL;
    vec3 cap=mix(vec3(.92,.22,.054), vec3(.95,.83,.62),step(.49,INSTANCE_CUSTOM.b));
    vec3 skin=mix(vec3(.36,.155,.083),vec3(.85,.50,.32),INSTANCE_CUSTOM.g);
    if (UV2.y>.9) {
        p.x*=.82+.20*pull;
        p.z-=.11*pull;
        finish_colour=mix(vec3(.17,.48,.64),vec3(.48,.75,.83),sin(PI*UV2.x))*(.76+.18*pull);
    } else {
        // Weight the two bends from the shared crowd rig; the elbows lead the recovery.
        float side=sign(p.x);
        float shoulder=side*mix(1.29,-.32,pull);
        float elbow=side*(.31+.99*(.5-.5*cos(stroke-.65)));
        vec2 elbow_at=vec2(side*.424,1.36), shoulder_at=vec2(side*.18,1.37);
        p.xy=mix(p.xy,elbow_at+rotate_plane(p.xy-elbow_at,elbow),UV.y);
        p.xy=mix(p.xy,shoulder_at+rotate_plane(p.xy-shoulder_at,shoulder),UV.x);
        n.xy=mix(n.xy,rotate_plane(n.xy,elbow),UV.y);
        n.xy=mix(n.xy,rotate_plane(n.xy,shoulder),UV.x);
        float breathe=.03+.10*pull;
        float tilt=.18+breathe;
        float head_lift=smoothstep(1.45,1.68,VERTEX.y);
        p=vec3(p.x,-p.z+(p.y-1.34)*tilt+breathe*head_lift+.018*sin(stroke),p.y-1.20);
        n=vec3(n.x,-n.z+tilt*n.y,n.y+tilt*n.z);
        float crown=VERTEX.y+.24*VERTEX.z;
        finish_colour=skin;
        if (crown>1.63) finish_colour=mix(cap,vec3(.98,.91,.74),1.-smoothstep(.012,.024,abs(VERTEX.x-.04)));
        if (VERTEX.y>.84 && VERTEX.y<1.15 && abs(VERTEX.x)<.23) finish_colour=mix(vec3(.057,.081,.13),cap,step(1.11,VERTEX.y));
    }
    p.xz=rotate_plane(p.xz,-turn)+lane;
    n.xz=rotate_plane(n.xz,-turn);
    VERTEX=p;
    NORMAL=normalize(n);
}

void fragment() {
    ALBEDO=finish_colour;
    ROUGHNESS=.42;
    SPECULAR=.48;
}
