uniform vec4 aspect = vec4(2.0, -1.0, 1.0, 1.0); // phase, numeral, fraction of clock ring, rim intensity
uniform vec4 mint : source_color = vec4(.31, 1.0, .66, 1.);
uniform vec4 amber : source_color = vec4(1., .55, .055, 1.);
uniform vec4 red : source_color = vec4(1., .255, .215, 1.);

vec3 signal_colour() {
    if (aspect.x < .5) return mint.rgb;
    if (aspect.x < 1.5) return amber.rgb;
    return red.rgb;
}
bool stud_lit(float distance_from_centre) {
    return aspect.x != 1.0 || distance_from_centre < aspect.z;
}
