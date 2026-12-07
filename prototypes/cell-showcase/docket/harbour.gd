extends RefCounted

const CITY=preload("res://assets/sky_district.glb")
const SKY=preload("res://horizon_surface.gdshader")
const WORKS=preload("res://records/tramworks_receiving.glb")
const ENAMEL=preload("res://records/tramworks.tres")

static func backdrop(set):
    var parent=set.built
    # The sorting loft and the motor sheds share a rear lane. Their roofs screen
    # the foot of the skyline from the dispatch apron at the lower squad angle.
    for frontage in [[-14.,17.,5.6,-12.4],[1.6,13.,4.3,-15.],[15.,13.8,6.4,-12.6]]:
        var x=float(frontage[0])
        var width=float(frontage[1])
        var h=float(frontage[2])
        var z=float(frontage[3])
        set.rounded(Vector3(x,h*.5,z),Vector3(width,h,6.2),.52,"stone")
        set.rounded(Vector3(x,h-.28,z),Vector3(width+.14,.13,6.38),.57,"bronze")
        var count=floori((width-.9)/1.45)
        var step=(width-1.5)/count
        for bay in count:
            var bx=x-width*.5+.75+(bay+.5)*step
            set.box(parent,Vector3(bx,h-1.37,z+3.112),Vector3(step-.12,1.39,.042),"glass")
            set.box(parent,Vector3(bx,h-1.56,z+3.143),Vector3(step-.12,.036,.032),"bronze")
    var works=WORKS.instantiate()
    works.position=Vector3(-6.9,0,-6.8)
    works.scale=Vector3(.68,.68,.68)
    parent.add_child(works)
    for part in works.find_children("*","MeshInstance3D",true,false):
        part.material_override=ENAMEL
    var source=CITY.instantiate()
    var finish=ShaderMaterial.new()
    finish.shader=SKY
    # Reuse the skyline silhouettes in proportion to this block, with a clear
    # view between the two workplaces. All are on the far side of the courtyard.
    for plot in [["Terrace",-31.,-39.,18.,13.],["StepSpire",-21.,-49.,9.,22.],
        ["CivicFins",-9.,-52.,14.,25.],["Skyport",8.,-45.,15.,14.],["Lookout",18.,-51.,10.,21.],["Terrace",30.,-37.,16.,14.]]:
        var piece=source.find_child(plot[0],true,false)
        var bounds=piece.mesh.get_aabb()
        var tower=MeshInstance3D.new()
        tower.mesh=piece.mesh
        tower.material_override=finish
        tower.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        tower.scale=Vector3(plot[3]/bounds.size.x,plot[4]/bounds.size.y,plot[3]/bounds.size.x)
        tower.position=Vector3(plot[1],-bounds.position.y*tower.scale.y,plot[2])
        parent.add_child(tower)
    source.free()
