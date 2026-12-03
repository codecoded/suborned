extends RefCounted

const GLOBE=preload("res://records/planetarium.glb")
const MODELS=preload("res://records/flagships.glb")
# Plot and offset are in the same Harbour plan frame as the train and Crown Terminal.
const SITES={
    "east-wall-n":["PowerSpire",Vector2(-13.,0.),"Harbour Power Spire"],
    "west-wall-n":["StarlightHotel",Vector2(-42.,0.),"Starlight Hotel"],
    "west-row-w1":["HarbourObservatory",Vector2(16.,0.),"Harbour Observatory"]}

static func centre(plot):
    return (Vector2(plot.a[0],plot.a[1])+Vector2(plot.b[0],plot.b[1]))*.5+SITES[plot.id][1]

func build(w,plan,parent):
    var source=MODELS.instantiate()
    var material=ShaderMaterial.new()
    material.shader=preload("res://records/flagship_finish.gdshader")
    material.set_shader_parameter("grain_sheet",preload("res://records/surface_grain.png"))
    material.set_shader_parameter("architectural_colour",preload("res://records/architectural_colour.jpg"))
    material.set_shader_parameter("architectural_sheet",preload("res://records/architectural_finishes.png"))
    for plot in plan.neighbourhood:
        if not SITES.has(plot.id): continue
        var at=centre(plot)
        var site=SITES[plot.id]
        var part=source.find_child(site[0],true,false)
        var tower=w.model(parent,part.mesh,Vector3(at.x,0.,at.y),Vector3.ONE,0.,material)
        tower.name=site[2]
        tower.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    source.free()
    var planet=GLOBE.instantiate()
    var hall=planet.find_child("HarbourPlanetarium",true,false)
    for site in plan.landmarks:
        if site.mesh!="Planetarium": continue
        var size=Vector3.ONE*site.height/hall.mesh.get_aabb().size.y
        var landmark=w.model(parent,hall.mesh,Vector3(site.at[0],0.,site.at[1]),size,deg_to_rad(site.yaw),material)
        landmark.name=site.name
        landmark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    planet.free()
