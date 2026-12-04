#include "res://records/quay_print_layout.gdshaderinc"
// Matched channels from isolated fittings, shot square-on from the Blender master.
// One tile contains only the surface of one object. The room behind it remains three-dimensional.
uniform sampler2D fitting_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D fitting_properties : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D fitting_light : filter_linear_mipmap, repeat_disable;

void place_print(vec2 uv, vec4 cut, vec3 horizontal, vec3 n, vec3 eye, float sky, bool task_lamp,
        inout vec3 dye, inout vec3 shaped, inout float rough, inout float metal, inout vec3 reflected, inout float ao) {
    vec2 dimensions=vec2(1024.,512.);
    vec2 pos=(cut.xy+.5+clamp(uv,0.,1.)*(cut.zw-1.))/dimensions;
    vec2 dx=dFdx(uv)*(cut.zw-1.)/dimensions, dy=dFdy(uv)*(cut.zw-1.)/dimensions;
    vec4 colour=textureGrad(fitting_print,pos,dx,dy);
    vec4 props=textureGrad(fitting_properties,pos,dx,dy);
    vec3 lighting=textureGrad(fitting_light,pos,dx,dy).rgb;
    float cover=colour.a;
    vec2 slope=props.rg*2.-1.;
    vec3 surface=normalize(n*sqrt(max(.025,1.-dot(slope,slope)))+horizontal*slope.x+vec3(0.,slope.y,0.));
    vec3 tint=mix(vec3(1.),colour.rgb,props.a*.55);
    vec3 glint=exchange_sky(reflect(-eye,surface),1.1+5.*props.b)*tint*(.055+.45*props.a);
    // Light from the two installed Blender work lamps, captured on an eighth-white receiver.
    if(task_lamp) {
        float irradiance=8.*lighting.b;
        glint+=colour.rgb*vec3(1.,.87,.72)*(1.34*irradiance/(.85+irradiance));
    }
    dye=mix(dye,colour.rgb*mix(.88,1.,sky)*mix(.78,1.,lighting.r),cover);
    shaped=normalize(mix(shaped,surface,cover));
    rough=mix(rough,props.b,cover); metal=mix(metal,props.a,cover);
    reflected=mix(reflected,glint*mix(.67,1.,sky)*lighting.r+colour.rgb*lighting.g*.83,cover);
    ao*=mix(1.,lighting.r,cover);
}

bool wall_mark(vec2 wall, vec4 bounds, out vec2 uv) {
    uv=(wall-bounds.xy)/(bounds.zw-bounds.xy);
    uv.y=1.-uv.y;
    return all(greaterThanEqual(uv,vec2(0.))) && all(lessThanEqual(uv,vec2(1.)));
}

void exchange_marks(vec3 p, vec3 n, vec3 eye, float sky,
        inout vec3 dye, inout vec3 shaped, inout float rough, inout float metal, inout vec3 reflected, inout float ao) {
    vec2 uv;
    vec4 cut=vec4(0.);
    vec3 right=vec3(0.,0.,1.);
    if(n.x>.97) {
        vec2 wall=vec2(-p.z,p.y); right=-right;
        if(wall_mark(wall,vec4(-.973,.965,.524,2.047),uv)) cut=Q_DIRECTORY;
        else if(wall_mark(wall,vec4(-2.663,11.05,-1.16,13.98),uv)) cut=Q_INTAKE;
        else if(wall_mark(wall,vec4(-2.663,5.00,-1.16,7.52),uv)) cut=Q_INTAKE;
        else if(wall_mark(wall,vec4(-2.655,.648,-1.325,2.20),uv)) cut=Q_LOW_INTAKE;
    } else if(n.z>.97) {
        right=vec3(1.,0.,0.);
        if(wall_mark(p.xy,vec4(-.528,11.925,1.452,13.325),uv)) cut=Q_DIAL;
    } else if(n.z<-.97) {
        right=vec3(-1.,0.,0.);
        if(wall_mark(vec2(-p.x,p.y),vec4(-1.455,.577,-.405,2.14),uv)) cut=Q_HATCH;
    } else if(n.x<-.97 && wall_mark(p.zy,vec4(.51,4.18,.85,5.78),uv)) {
        cut=Q_SIGNAL;
    }
    if(cut.z>0.) place_print(uv,cut,right,n,eye,sky,false,dye,shaped,rough,metal,reflected,ao);
}
