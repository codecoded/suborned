// Colour is sRGB. The independent linear page stores tangent slopes, roughness and joint runoff.
// Both pages use the same UVs and 16 wrapped data texels of padding per edge.
uniform sampler2D architectural_colour : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D architectural_sheet : filter_linear_mipmap_anisotropic, repeat_disable;

vec4 facing_stock(int kind, vec2 metres, bool upright, bool drum, inout vec3 dye) {
    vec2 origin=vec2(512.,768.), extent=vec2(512.,256.), span=vec2(.60,.28);
    vec3 reference=vec3(182.,180.,175.)/255.;
    vec3 mean=reference;
    vec2 panel=vec2(0.);
    float bevel=0.,mean_rough=.32,seam_width=.005;
    if(kind==1) {
        origin=vec2(0.); extent=vec2(512.); span=vec2(1.66); panel=vec2(1.60,.72);
        reference=vec3(222.,206.,185.)/255.; mean=vec3(215.,200.,175.)/255.; mean_rough=.46; bevel=.26;
        if(drum) {
            span=vec2(1.02); panel=vec2(2.,.80); seam_width=.0035; bevel=.23;
        }
    } else if(kind==2) {
        origin=vec2(512.,0.); extent=vec2(512.); span=vec2(.79); panel=vec2(1.30,.80);
        reference=vec3(255.,239.,218.)/255.; mean=vec3(235.,225.,204.)/255.; mean_rough=.202; bevel=.52;
    } else if(kind==6) {
        origin=vec2(0.,512.); extent=vec2(512.); span=vec2(1.55);
        reference=vec3(239.,222.,198.)/255.; mean=vec3(226.,211.,187.)/255.; mean_rough=.69;
    } else if(kind==3) {
        origin=vec2(512.); span=vec2(.98,.457); panel=vec2(1.2,1.36);
        reference=vec3(69.,88.,126.)/255.; mean=reference; mean_rough=.249; bevel=.31; seam_width=.003;
    }
    vec2 pos=metres, sign_uv=vec2(1.),offset=vec2(0.),fold=vec2(0.);
    vec2 dx=dFdx(metres),dy=dFdy(metres);
    float seam=0., lot=1.;
    if(panel.x>0.) {
        // An 86 cm foot course meets 80 cm drums; the same bed crosses every reed.
        if(drum) pos.y=max(.04,metres.y-.06);
        if(kind==1 && !drum) pos.x+=mod(floor(metres.y/panel.y),2.)*panel.x*.5;
        vec2 id=floor(pos/panel);
        vec2 within=fract(pos/panel);
        // Cuts begin at different points in the stock and keep sedimentary bedding horizontal.
        offset=fract(id*vec2(.618034,.414214)+id.yx*vec2(.353553,.732051));
        sign_uv=mix(vec2(-1.),vec2(1.),step(vec2(.5),offset));
        lot=1.+(offset.x-.5)*(kind==1 ? .082 : .038);
        vec2 edge=min(within,1.-within)*panel;
        vec2 fw=max(abs(dx)+abs(dy),vec2(.00025));
        vec2 joint=1.-smoothstep(vec2(seam_width*.37),vec2(seam_width)+fw*.65,edge);
        seam=drum ? joint.y*(1.-smoothstep(.018,.075,fw.y))
                  : max(joint.x,joint.y)*(1.-smoothstep(.018,.075,max(fw.x,fw.y)));
        vec2 shoulder=(1.-smoothstep(vec2(.0015),vec2(.021)+fw,edge))
                *sign(vec2(.5)-within)*(1.-smoothstep(vec2(.012),vec2(.045),fw));
        fold=-shoulder*bevel;
        if(drum) fold.x=0.;
    }
    vec2 size=extent-32.;
    vec2 gradx=dx/span*size*sign_uv,grady=dy/span*size*sign_uv;
    float footprint=max(length(gradx),length(grady));
    float detailed=1.-smoothstep(9.,29.,footprint);
    vec3 colour=harbour_pigment(mean);
    vec3 skin=vec3(.5,.5,mean_rough);
    float rain=0.;
    if(detailed>0.) {
        vec2 uv=(origin+16.+fract(metres/span*sign_uv+offset)*size)/1024.;
        float limit=min(1.,11./max(footprint,.0001))/1024.;
        colour=mix(colour,textureGrad(architectural_colour,uv,gradx*limit,grady*limit).rgb,detailed);
        skin=mix(skin,textureGrad(architectural_sheet,uv,gradx*limit,grady*limit).rgb,detailed);
        if(upright && panel.x>0. && !drum) {
            // Runoff stays below the constructed joints as the individual stone cuts turn.
            vec2 courses=kind==1 ? vec2(4.) : (kind==2 ? vec2(3.) : vec2(3.,2.));
            vec2 field=panel*courses;
            vec2 rain_uv=(origin+16.+fract(metres/field)*size)/1024.;
            rain=textureGrad(architectural_sheet,rain_uv,dx/field*size/1024.,dy/field*size/1024.).a*detailed;
        }
    }
    // Select the pale, fine-grained bed for turned stone. The relief still
    // uses the matched quarry sample, so pores catch light across the curve.
    if(drum) {
        vec3 honed_limestone=harbour_pigment(vec3(230.,210.,179.)/255.);
        colour=mix(honed_limestone,colour,.68);
        lot=mix(1.,lot,.55);
    }
    dye*=colour/max(harbour_pigment(reference),vec3(.01))*lot;
    float recess=kind==1 ? (drum ? .28 : .33) : (kind==2 ? .25 : .27);
    dye*=(1.-recess*seam)*(1.-rain*(kind==1 ? .23 : .16));
    vec2 slope=(skin.rg-.5)*sign_uv+fold*.5;
    float tone=clamp(.5+dot(colour/max(harbour_pigment(mean),vec3(.01))-1.,vec3(.24,.64,.12)),0.,1.);
    return vec4(.5+slope,tone,mix(skin.b,.67,max(seam,.65*rain)));
}
