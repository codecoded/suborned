extends SceneTree
# godot --headless --script pack_harbour.gd -- <export scratch> <project records directory>
func buffer(f: FileAccess) -> PackedByteArray:
    return f.get_buffer(f.get_32())

func _initialize():
    var args = OS.get_cmdline_user_args()
    var src = args[0]
    var dst = args[1]
    var f = FileAccess.open(src+"/city.meshes",FileAccess.READ)
    var dims = JSON.parse_string(FileAccess.get_file_as_string(src+"/facade.json"))
    var img = Image.create_from_data(int(dims[0]),int(dims[1]),false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes(src+"/facade.rgba"))
    img.generate_mipmaps()
    var texture = ImageTexture.create_from_image(img)
    var trim_dims = JSON.parse_string(FileAccess.get_file_as_string(src+"/transit-trim.json"))
    var trim = Image.create_from_data(int(trim_dims[0]),int(trim_dims[1]),false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes(src+"/transit-trim.rgba"))
    var trim_path = dst+"/transit_trim.png"
    if "--check" in args:
        if Image.load_from_file(trim_path).get_data()!=trim.get_data():
            push_error("Transit trim atlas differs")
            quit(1)
            return
    elif trim.save_png(trim_path)!=OK:
        quit(1)
        return
    var contact_path = dst+"/gallery_contact.png"
    var contact = FileAccess.get_file_as_bytes(src+"/gallery_contact.png")
    if contact.is_empty():
        push_error("Missing gallery contact bake")
        quit(1)
        return
    if "--check" in args:
        if contact != FileAccess.get_file_as_bytes(contact_path):
            push_error("Gallery contact bake differs")
            quit(1)
            return
    else:
        var output = FileAccess.open(contact_path,FileAccess.WRITE)
        if output==null:
            quit(1)
            return
        output.store_buffer(contact)
        output.close()
    var materials = {}
    var city = Node3D.new()
    city.name = "Harbour"
    var trains = Node3D.new()
    trains.name = "RollingStock"
    var sections = {}
    var railway_sections = {}
    for i in f.get_32():
        var id = buffer(f).get_string_from_utf8().split("__")
        var kind = id[0]
        var section = id[1]
        var a = []
        a.resize(Mesh.ARRAY_MAX)
        a[Mesh.ARRAY_VERTEX] = buffer(f).to_vector3_array()
        a[Mesh.ARRAY_NORMAL] = buffer(f).to_vector3_array()
        a[Mesh.ARRAY_COLOR] = buffer(f).to_color_array()
        var uv = buffer(f).to_vector2_array()
        if not uv.is_empty(): a[Mesh.ARRAY_TEX_UV] = uv
        a[Mesh.ARRAY_INDEX] = buffer(f).to_int32_array()
        # These envelopes feed the paving bake. The player installs their detailed fittings.
        if section in ["tickets", "lyric_fittings"]: continue
        var lods = {}
        if kind in ["railnear","railmid","railfar"]:
            # Send one draw to the renderer. Each index set addresses its own authored
            # profile in the same vertex buffer. All three share an AABB and a finish.
            var address = "__".join(id.slice(1))
            if kind=="railnear":
                railway_sections[address]=[a,{}]
                continue
            var saved=railway_sections[address]
            var high: Array=saved[0]
            var indices: PackedInt32Array=a[Mesh.ARRAY_INDEX]
            var first=high[Mesh.ARRAY_VERTEX].size()
            for k in indices.size(): indices[k]+=first
            for attr in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
                high[attr].append_array(a[attr])
            saved[1][.061 if kind=="railmid" else .229]=indices
            if kind=="railmid": continue
            kind="railway"
            a=high
            lods=saved[1]
            railway_sections.erase(address)
        if not materials.has(kind):
            var m = StandardMaterial3D.new()
            m.resource_name = kind
            m.vertex_color_use_as_albedo = true
            m.vertex_color_is_srgb = true
            m.roughness = .73
            if kind in ["tower","distant"]:
                m.albedo_texture = texture
                m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
            if kind in ["window","glass","liftglass","alloy"]:
                m.metallic = .34 if kind=="window" else .48
                m.roughness = .23
            if kind in ["glass","liftglass"]:
                m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
                m.albedo_color = Color(.66,.85,.87,.21)
                m.cull_mode = BaseMaterial3D.CULL_DISABLED
            if kind=="amberglass":
                m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
                m.albedo_color=Color(1.,.94,.82,.50)
                m.metallic=.13
                m.roughness=.19
                m.cull_mode=BaseMaterial3D.CULL_DISABLED
            materials[kind] = m
        var geo: ArrayMesh
        var reduce_mesh = kind in ["hardware","viaduct"] and section!="liftcar"
        if kind=="opal" and section!="cafe_edge": reduce_mesh=true
        if section=="quay_house" and kind=="solid": reduce_mesh=true
        if reduce_mesh:
            # A distant punched post can cover a single pixel. Build index LODs per
            # existing sector so close fittings keep their eyes without city-wide cost.
            var reducer = ImporterMesh.new()
            reducer.add_surface(Mesh.PRIMITIVE_TRIANGLES,a,[],{},materials[kind],"",Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
            reducer.generate_lods(25.,60.,[])
            geo = reducer.get_mesh()
        else:
            geo = ArrayMesh.new()
            geo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],lods,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
        if kind=="walnut":
            var tangent_frame = SurfaceTool.new()
            tangent_frame.create_from(geo,0)
            tangent_frame.generate_tangents()
            geo = tangent_frame.commit(null,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
        geo.surface_set_material(0,materials[kind])
        if section=="liftcar":
            var car_path = dst+"/transit_cab.res"
            if "--check" in args:
                var other = load(car_path) as ArrayMesh
                if not other or geo.surface_get_arrays(0)!=other.surface_get_arrays(0):
                    push_error("Lift car geometry differs")
                    quit(1)
                    return
            elif ResourceSaver.save(geo,car_path,ResourceSaver.FLAG_COMPRESS)!=OK:
                quit(1)
                return
            continue
        var mesh = MeshInstance3D.new()
        mesh.mesh = geo
        if kind in ["hardware","viaduct"]: mesh.lod_bias=.30
        mesh.name = "_".join(id.slice(2)) if section=="train" else (kind+"_"+"_".join(id.slice(2)))
        if kind in ["distant","glass","liftglass","amberglass"]: mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if section=="train":
            trains.add_child(mesh)
            mesh.owner=trains
        else:
            if not sections.has(section):
                var group = Node3D.new()
                group.name = section
                city.add_child(group)
                group.owner = city
                sections[section] = group
            sections[section].add_child(mesh)
            mesh.owner = city
    assert(railway_sections.is_empty())
    for pair in [[city,"harbour_city"],[trains,"harbour_train"]]:
        if "--check" in args:
            if not matches_file(pair[0],dst+"/"+pair[1]+".scn"):
                quit(1)
                return
            pair[0].free()
            continue
        var packed = PackedScene.new()
        if packed.pack(pair[0])!=OK or ResourceSaver.save(packed,dst+"/"+pair[1]+".scn",ResourceSaver.FLAG_COMPRESS)!=OK:
            quit(1)
            return
        pair[0].free()
    quit()

func matches_file(source: Node3D, path: String) -> bool:
    var installed=load(path).instantiate()
    var meshes=source.find_children("*","MeshInstance3D",true,false)
    var good=meshes.size()==installed.find_children("*","MeshInstance3D",true,false).size()
    for mesh in meshes:
        var address=source.get_path_to(mesh)
        var other=installed.get_node_or_null(address)
        var check_lods = String(mesh.name).begins_with("railway_") or (mesh.get_parent().name=="quay_house" and String(mesh.name).begins_with("solid_"))
        if other and check_lods:
            if mesh.mesh.get("_surfaces")[0].get("lods",[]) != other.mesh.get("_surfaces")[0].get("lods",[]):
                push_error("Mesh LODs differ at "+str(address))
                good=false
                break
        if other==null or mesh.mesh.surface_get_arrays(0)!=other.mesh.surface_get_arrays(0) or mesh.transform!=other.transform:
            push_error("Geometry differs at "+str(address))
            good=false
            break
    print("Native geometry ",installed.name,": ",meshes.size()," matching batches" if good else " MISMATCH")
    installed.free()
    return good
