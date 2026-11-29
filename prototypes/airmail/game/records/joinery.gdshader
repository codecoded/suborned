shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec4 coral : source_color = vec4(.79,.39,.284,1.);
uniform vec4 cream : source_color = vec4(.94,.847,.678,1.);
uniform vec4 teal : source_color = vec4(.105,.378,.366,1.);
uniform vec4 nickel : source_color = vec4(.775,.804,.774,1.);
uniform vec4 gold : source_color = vec4(.696,.506,.281,1.);
uniform vec4 opal : source_color = vec4(1.,.825,.572,1.);
varying vec3 world_point;
void vertex(){ world_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment(){
    int slot=int(UV2.x+.5);
    vec3 base = nickel.rgb;
    float roughness = .21;
    float metallic = .78;
    if(slot==0){
        float width=clamp(fwidth(UV.x),.005,.45);
        float stripe=smoothstep(.25-width,.25+width,abs(fract(UV.x-.25)-.5));
        stripe=mix(stripe,.5,smoothstep(.20,.85,fwidth(UV.x)));
        float seam=1.-.075*(1.-smoothstep(.015,.055+width,abs(fract(UV.x)-.5)));
        base=mix(cream.rgb,coral.rgb,stripe)*seam;
        base*=mix(.87,1.,smoothstep(.0,.26,UV.y));
        base=mix(base,teal.rgb,.85*smoothstep(.965,.99,UV.y));
        roughness=.84;
        metallic=0.;
    }else if(slot==2){
        base=teal.rgb; roughness=.23; metallic=.28;
    }else if(slot==3){
        base=opal.rgb; EMISSION=opal.rgb*.52; roughness=.29; metallic=.04;
    }else if(slot==4){
        base=gold.rgb; roughness=.29;
    }else if(slot==5){
        base=cream.rgb*.86; roughness=.45; metallic=.09;
        if(world_point.y>4.47){
            vec2 p=vec2(max(abs(world_point.x)-2.22,0.),world_point.z+.48);
            float r=length(p);
            float edge=max(fwidth(r),.009);
            float inset=1.-smoothstep(.55-edge,.55+edge,r);
            float gasket=1.-smoothstep(.025,.025+edge,abs(.55-r));
            float bar=1.-smoothstep(.022,.022+edge,abs(fract(world_point.x/.77+.5)-.5)*.77);
            vec3 panel=mix(teal.rgb*.81,nickel.rgb*.85,max(bar,gasket));
            base=mix(base,panel,inset);
            roughness=mix(roughness,.19,inset);
            metallic=mix(metallic,.39,inset);
        }
    }
    ALBEDO=base;
    ROUGHNESS=roughness;
    METALLIC=metallic;
}
