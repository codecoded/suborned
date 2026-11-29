import * as T from "three";
export function promenadeFinish() {
    const m = new T.MeshStandardMaterial({ vertexColors: true, roughness: 0.58, metalness: 0.1 });
    m.onBeforeCompile = (s) => {
        s.vertexShader =
            "varying vec2 promenadeXZ;\n" +
            s.vertexShader.replace("#include <begin_vertex>", "#include <begin_vertex>\npromenadeXZ=position.xz;");
        s.fragmentShader =
            "varying vec2 promenadeXZ;\n" +
            s.fragmentShader.replace(
                "#include <color_fragment>",
                `#include <color_fragment>
        vec2 q=promenadeXZ/vec2(2.8,1.4);
        q.x+=.5*mod(floor(q.y),2.);
        vec2 edge=abs(fract(q+.5)-.5);
        vec2 seam=1.-smoothstep(vec2(.004),vec2(.014)+fwidth(q)*.65,edge);
        float nearFade=1.-smoothstep(.05,.28,max(fwidth(q).x,fwidth(q).y));
        float tone=fract(sin(dot(floor(q),vec2(57.31,28.83)))*4135.23);
        diffuseColor.rgb*=(.97+.055*tone)*(1.-max(seam.x,seam.y)*.24*nearFade);`,
            );
    };
    return m;
}
export function brushedAlloy() {
    const m = new T.MeshStandardMaterial({ vertexColors: true, roughness: 0.31, metalness: 0.31 });
    m.onBeforeCompile = (s) => {
        s.fragmentShader = s.fragmentShader.replace(
            "#include <opaque_fragment>",
            `
        vec3 refl=inverseTransformDirection(reflect(-normalize(vViewPosition),normal),viewMatrix);
        vec3 strip=mix(vec3(.20,.135,.095),vec3(.07,.15,.19),smoothstep(-.17,-.025,refl.y));
        strip=mix(strip,vec3(.85,.96,1.),smoothstep(-.028,.065,refl.y));
        strip=mix(strip,vec3(.19,.33,.47),smoothstep(.10,.67,refl.y));
        outgoingLight=outgoingLight*.61+strip*.46;
        #include <opaque_fragment>`,
        );
    };
    return m;
}
