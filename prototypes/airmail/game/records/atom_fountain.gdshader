shader_type spatial;
#include "res://records/harbour_floor_light.gdshaderinc"
uniform sampler2D finishes : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool bake_static = false;
varying flat int material_id;
varying vec3 world_position;
void vertex() {
    int tag = int(UV2.x+.5);
    material_id = tag%8;
    int orbit_id = tag/8;
    if (bake_static && orbit_id>0) {
        VERTEX = vec3(0.,2.33,0.);
    } else if (orbit_id>0) {
        float rate = orbit_id==1 ? .075 : (orbit_id==2 ? -.055 : .04);
        float angle = rate*TIME;
        mat2 turn = mat2(vec2(cos(angle),-sin(angle)),vec2(sin(angle),cos(angle)));
        VERTEX.xz = turn*VERTEX.xz;
        NORMAL.xz = turn*NORMAL.xz;
        TANGENT.xz = turn*TANGENT.xz;
        BINORMAL.xz = turn*BINORMAL.xz;
    }
    world_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
    if (material_id==4) {
        ALBEDO=vec3(.39,.79,.74);
        EMISSION=vec3(.34,.67,.62)*.85;
        ROUGHNESS=.29;
    } else {
        vec2 cell=vec2(float(material_id%2),float(material_id/2));
        vec2 uv=(cell*256.+4.+fract(UV)*248.)/512.;
        vec2 dx=dFdx(UV)*(248./512.);
        vec2 dy=dFdy(UV)*(248./512.);
        vec4 coat=textureGrad(finishes,uv,dx,dy);
        vec4 grain=textureGrad(relief,uv,dx,dy);
        ALBEDO=coat.rgb;
        ROUGHNESS=clamp(coat.a,.11,.90);
        METALLIC=grain.a;
        AO=grain.b;
        NORMAL_MAP=vec3(grain.rg,1.);
        if (material_id>=2) {
            vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
            vec3 eye=PROJECTION_MATRIX[3][3]>.5 ? INV_VIEW_MATRIX[2].xyz : normalize(CAMERA_POSITION_WORLD-world_position);
            RADIANCE=local_radiance(world_position,reflect(-eye,n),ROUGHNESS,0);
        }
    }
}
