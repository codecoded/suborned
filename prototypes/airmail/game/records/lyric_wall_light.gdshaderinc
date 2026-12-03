// Linear data: local openness, square-root diffuse bounce, and compressed lamp irradiance.
uniform sampler2D baked_wall_irradiance : filter_linear, repeat_disable;
varying vec2 wall_light_uv;

void theatre_irradiance(inout vec3 dye, inout vec3 reflected, out float occlusion) {
    vec3 baked=texture(baked_wall_irradiance,wall_light_uv).rgb;
    float open=baked.r;
    float bounce=baked.g*baked.g;
    float lamp=baked.b/max(.19,1.-baked.b);
    vec3 pigment=dye;
    dye*=mix(vec3(.46,.53,.63),vec3(1.04,1.025,1.),open);
    reflected*=mix(.57,1.,open);
    reflected+=pigment*(vec3(.52,.40,.27)*bounce+vec3(.49,.39,.25)*lamp);
    occlusion=mix(.66,1.,open);
}
