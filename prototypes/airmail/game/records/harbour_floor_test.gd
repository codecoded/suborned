extends RefCounted

func run(t):
    var world = t.g.world
    var paving = preload("res://records/harbour_paving.gdshader")
    var detail = preload("res://records/harbour_floor_details.tres")
    var asphalt = preload("res://roadkit/asphalt.gdshader")
    var checked = {}
    for node in world.harbour.find_children("*","MeshInstance3D",true,false):
        var kind = String(node.name).get_slice("_",0)
        var section = String(node.get_parent().name)
        var material = node.get_active_material(0)
        if section == "sidewalk" or kind == "pavers":
            t.expect(material is ShaderMaterial and material.shader==paving, "Laid stone at "+str(node.get_path()))
            checked["paving"] = true
        elif kind == "floorwork":
            t.expect(material==detail, "Authored ground finish at "+str(node.get_path()))
            checked[section] = true
        elif section == "carriageway":
            t.expect(material is ShaderMaterial and material.shader==asphalt,"Surfaced carriageway at "+str(node.get_path()))
            checked["carriageway"] = true
    for key in ["paving","carriageway","city_ground","Radiogram_House","Sunset_Lido","Zephyr_Hall"]:
        t.expect(checked.has(key),"Rendered floor kit covers "+key)
    for name in ["Rocket Lane kerb drain","Dispatch yard drain"]:
        var casting = world.get_node(NodePath(name)).get_active_material(0)
        t.expect(casting is ORMMaterial3D and casting.normal_enabled and casting.orm_texture!=null and
            casting.albedo_texture.get_width()==512 and casting.albedo_texture.get_height()==128,"Local casting detail at "+name)
    var lino = world.finishes.lino
    var indoor = world.records_hall.materials
    var stone = indoor.records_terrazzo
    t.expect(stone.get_shader_parameter("stock_index")==1 and lino.get_shader_parameter("marbling")!=null,
        "Records has mineral terrazzo and Dispatch has sheet linoleum")
    for key in ["records_terrazzo","records_sand","records_red","records_blue","walnut","brass","records_plaster","records_reeds"]:
        var colour=indoor[key].get_shader_parameter("stock_colour")
        var response=indoor[key].get_shader_parameter("stock_response")
        t.expect(colour!=null and response!=null and colour.get_width()==2048 and colour.get_height()==1024 and
            response.get_size()*2==colour.get_size() and stone.get_shader_parameter("stock_colour")==colour,
            "Shared indoor physical finish at "+key)
