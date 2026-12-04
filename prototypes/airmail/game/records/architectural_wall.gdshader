shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/architectural_finish.gdshaderinc"
#include "res://records/pier_finish.gdshaderinc"
#include "res://records/quay_cladding.gdshaderinc"
#include "res://records/wall_scuffs.gdshaderinc"
#include "res://records/records_porch_light.gdshaderinc"
// Fittings assembled in Godot use one stock material per finish.
uniform int fitting_finish = -1;
uniform vec4 fitting_pigment : source_color = vec4(1.);
uniform bool tower_bays=false;
uniform vec4 workroom_origin=vec4(0.,0.,0.,-1.); // centre in metres and atlas slot
uniform vec2 workroom_key=vec2(-1.); // three-bay group and floor on this shell
uniform vec4 porch_lamp=vec4(0.); // static luminous centre and scale, on its receiving wall
uniform sampler2D storeys : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D office_rooms : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 point;
varying vec3 facing;
varying flat int finish;
varying float openness;
void vertex(){
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    facing=MODEL_NORMAL_MATRIX*NORMAL;
    int grade; float sky;
    construction_grade(COLOR.a,grade,sky);
    finish=fitting_finish>=0 ? fitting_finish : grade;
    openness=fitting_finish>=0 ? 1. : sky;
}

vec2 turning_reel(vec2 art,vec2 centre,float turn) {
    // Five stamped spokes. Source the moving metal from the clear upper sector
    // so the drive rollers in front of the film stay attached to the machine.
    vec2 radius=vec2(.071,.255);
    vec2 q=(art-centre)/radius;
    float r=length(q);
    if(r<.17 || r>.91 || art.y>.440) return art;
    float pitch=TAU/5.;
    float angle=mod(atan(q.y,q.x)+PI*.5+turn+pitch*.5,pitch)-pitch*.5-PI*.5;
    return centre+radius*r*vec2(cos(angle),sin(angle));
}

vec3 occupied_office(vec2 cells, vec3 n, vec3 eye, vec2 dx, vec2 dy, float distance_to_pane) {
    float floor_id=floor(cells.y);
    // The machines occupy a full workroom, three adjoining panes wide.
    float suite=(cells.x+mod(floor_id,3.))/3.;
    vec2 start=clamp((vec2(fract(suite),fract(cells.y))-vec2(.055/3.,.24))/vec2(1.-.11/3.,.56),0.,1.);
    vec3 along=normalize(vec3(n.z,0.,-n.x));
    vec2 slope=-vec2(dot(eye,along)*.20,eye.y*.85)/max(.05,dot(n,eye));
    vec2 boundary=mix(start,1.-start,step(vec2(0.),slope));
    vec2 times=boundary/max(abs(slope),vec2(.00001));
    float depth=min(1.,min(times.x,times.y));
    vec2 st=.5+(start+depth*slope-.5)/(1.+depth/3.);
    float room=workroom_origin.w;
    vec2 mapped=vec2(st.x,1.-st.y);
    vec2 art=(mapped-.125)/.75;
    bool at_back=depth>.999 && distance_to_pane<46.;
    if(at_back && room==4.) {
        vec2 centre=vec2(art.x<.5?.297:.712,.269);
        mapped=.125+.75*turning_reel(art,centre,TIME*.43);
    }
    vec2 grid=vec2(4.,2.);
    vec2 tile=vec2(512.,192.);
    vec2 atlas=(vec2(mod(room,4.),floor(room/4.))+(6.5+mapped*(tile-13.))/tile)/grid;
    vec3 sample_rgb=textureGrad(office_rooms,atlas,dx*vec2(.31,1.)/grid,dy*vec2(.31,1.)/grid).rgb;
    if(at_back && room==2. && art.y>.075 && art.y<.46) {
        float lamp=smoothstep(.78,.97,min(sample_rgb.r,sample_rgb.g*1.15))*smoothstep(.12,.40,sample_rgb.r-sample_rgb.b);
        float signal=1.-smoothstep(.015,.115,abs(fract(TIME*.16-art.x+.5)-.5));
        sample_rgb+=vec3(.40,.24,.065)*lamp*signal;
    }
    return sample_rgb;
}

vec2 stock_uv(float slot, vec2 st) {
    vec2 tile=vec2(512.,192.);
    return (vec2(mod(slot,4.),floor(slot/4.))+(8.5+clamp(st,0.,1.)*(tile-17.))/tile)/vec2(4.,2.);
}

// Most bays show the quay in their glazing. A minority have a drawn shade
// or a visible room. Service louvres occupy consecutive bays on plant floors.
float window_stock(vec2 cell, bool dwelling, bool service) {
    float choice=mod(cell.x*5.+cell.y*7.+floor(cell.x/5.)*3.+floor(cell.y/3.),23.);
    if(service && mod(cell.y,4.)==1. && mod(floor(cell.x/3.),3.)==1.) return 7.;
    if(dwelling && choice<4.) return 5.;
    if(choice< (dwelling?8.:2.)) return 6.;
    if(!dwelling && !service && choice==3.) return 3.;
    return -1.;
}

void fragment() {
    vec3 n=normalize(facing), eye=normalize(CAMERA_POSITION_WORLD-point);
    vec3 dye,shaped,reflected;
    float rough,metal;
    vec3 pigment=fitting_finish>=0 ? fitting_pigment.rgb : harbour_pigment(COLOR.rgb);
    // The walls carrying the civic plaques have a dressed dado up to the porch soffit.
    int facing_kind=finish;
    if(porch_origin.y> -999. && finish==6 && abs(n.y)<.50 && point.y<porch_origin.y+3.79) {
        facing_kind=1;
    }
    bool dwelling=tower_bays && UV.x<-.5;
    bool service=tower_bays && UV.y<-.5;
    vec2 wall_uv=vec2(dwelling?-1.-UV.x:UV.x,service?-1.-UV.y:UV.y);
    bool transfer=exchange_clad && finish==3;
    bool clay=exchange_clad && !transfer && abs(n.y)<.45;
    if(clay) exchange_surface(wall_uv,n,eye,openness,dye,shaped,rough,metal,reflected);
    else infrastructure_surface(point,n,eye,pigment,facing_kind,openness,wall_uv,dye,shaped,rough,metal,reflected);
    if(scuff_centre.w>0.) wall_contact(point,n,finish==1 || finish==2 || finish==6,dye,rough);
    if(transfer) {
        dye=texture(fitting_albedo,UV).rgb*mix(.84,1.,openness);
        rough=.42; metal=.12;
    }
    if(tower_bays && (!exchange_clad || finish==1)) {
        vec4 bay=texture(storeys,wall_uv);
        if(clay) dye=mix(dye,pigment,bay.a);
        dye=mix(dye*bay.rgb,bay.rgb*vec3(.96,1.01,1.035),bay.a*.72);
        vec2 cells=wall_uv*vec2(4.,2.);
        vec2 dx=dFdx(cells)/vec2(.89,.56),dy=dFdy(cells)/vec2(.89,.56);
        float distance_to_pane=distance(point,CAMERA_POSITION_WORLD);
        float clear=smoothstep(.36,.94,bay.a)*(1.-smoothstep(100.,195.,distance_to_pane));
        clear*=1.-smoothstep(.12,.39,max(length(dx),length(dy)));
        float facing_eye=max(0.,dot(n,eye));
        vec3 ray=reflect(-eye,n);
        float rim=1.-max(dot(eye,n),0.);
        reflected=mix(reflected,harbour_reflected_light(ray)*(.095+.20*rim*rim),bay.a);
        rough=mix(rough,.245,bay.a);
        metal=mix(metal,.16,bay.a);
        shaped=normalize(mix(shaped,n,bay.a));
        if(clear>.001 && abs(n.y)<.75) {
            vec2 cell=floor(cells);
            vec2 key=vec2(floor((cells.x+mod(cell.y,3.))/3.),cell.y);
            float slot=window_stock(cell,dwelling,service);
            // Check both the address and the shell. Setbacks can reuse UV spans.
            bool hero=workroom_origin.w>=0. && all(equal(key,workroom_key))
                && distance(point,workroom_origin.xyz)<5.;
            vec2 pano=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-1.,1.))/PI);
            vec3 glass=textureLod(office_rooms,stock_uv(1.,pano),.65).rgb*vec3(.59,.71,.82);
            dye=mix(dye,dye*.30+glass*.80,clear);
            if(hero) {
                dye=mix(dye,occupied_office(cells,n,eye,dx,dy,distance_to_pane),clear*(.61+.29*facing_eye));
            } else if(slot>=0.) {
                vec2 st=(fract(cells)-vec2(.055,.24))/vec2(.89,.56);
                vec2 coord=stock_uv(slot,vec2(st.x,1.-st.y));
                vec3 interior=textureGrad(office_rooms,coord,dx*vec2(.24,-.46),dy*vec2(.24,-.46)).rgb;
                float strength=slot==7.?.92:(slot==6.?.53:.61);
                dye=mix(dye,interior,clear*strength*(.55+.45*facing_eye));
                if(slot==7.) { reflected*=1.-clear*.64; rough=mix(rough,.44,clear); }
            }
        }
    }
    float mapped=0.;
    if(porch_origin.y> -999.) mapped=records_irradiance(point,n,dye,reflected);
    if(porch_lamp.w>0. && mapped<1.) {
        vec3 to_lamp=porch_lamp.xyz-point;
        float d2=dot(to_lamp,to_lamp);
        if(d2<1.44) {
            float incidence=max(0.,dot(n,to_lamp))*inversesqrt(max(d2,.012));
            float fill=.108*porch_lamp.w*incidence*(1.-smoothstep(.56,1.44,d2))/(d2+.23);
            reflected+=dye*vec3(1.,.65,.33)*fill*(1.-mapped);
        }
    }
    ALBEDO=dye; ROUGHNESS=rough; METALLIC=metal; EMISSION=reflected;
    NORMAL=normalize(mat3(VIEW_MATRIX)*shaped);
    AO=mix(.54,1.,openness);
}
