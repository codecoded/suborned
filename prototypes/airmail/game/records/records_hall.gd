extends RefCounted

const P = preload("res://records/records_plan.gd")
const Stair = preload("res://records/records_stair.gd")
const Well = preload("res://records/records_stairwell.gd")
const Joinery = preload("res://records/records_joinery.gd")
const Walls = preload("res://records/records_walls.gd")
const Build = preload("res://court_builder.gd")
const Clerk = preload("res://assets/c6.glb")
var materials
var lifts = {}
var flights = []
var front_leaves = []
var staff_leaf
var wicket
var outer_front
var outer_west
var inside = false
var linings=[]
var lightwell=[]
var interior_root

func group(parent,title):
    var node=Node3D.new()
    node.name=title
    parent.add_child(node)
    return node

func build(w,root):
    var glass=w.paint("records_clear","#c3d7df",.11,.15)
    glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    glass.cull_mode=BaseMaterial3D.CULL_DISABLED
    glass.albedo_color=Color(.74,.83,.88,.16)
    materials=preload("res://records/records_finishes.gd").palette(w)
    interior_root=root
    ground(w,root)
    linings=Walls.lining(w,self,root)
    lightwell=Well.install(w,self,root)
    outer_front=group(w,"Public door and fanlight")
    outer_west=group(w,"West glazing and staff door")
    frontage(w)
    west_openings(w)
    for i in P.LEVELS.size():
        var level=P.LEVELS[i]
        var storey=group(root,"Landing "+str(level))
        lifts[level]=storey
        var b=Build.new(storey,materials)
        Stair.landing(b,level)
        if level!=0: Walls.slab_sight(w,storey,P.HALF_LANDING if level in [4,6] else P.FRONT_LANDING,P.floor_y(level))
        if level==P.STUDY: index_gallery(w,b,storey)
        elif level==P.STAFF: staff_passage(w,b,storey)
        b.finish(["records_sand","records_blue","walnut"])
        if i==4: break
        var node=group(root,"West stair "+str(i+1))
        flights.append(node)
        b=Build.new(node,materials)
        Stair.flight(b,i)
        b.finish(["records_sand","records_blue"])

func plaque(w,parent,b,words,p,width,height,letters,angle=0.):
    var out=Vector3.BACK.rotated(Vector3.UP,angle)
    b.box(p,Vector3(width+.05,height+.055,.062),"brass",angle)
    b.box(p+out*.035,Vector3(width,height,.034),"records_blue",angle)
    var label=w.letter(parent,words,p+out*.055,letters,"#ffe5af",angle)
    label.visibility_range_end=28.

func ground(w,root):
    var b=Build.new(root,materials)
    var y=P.floor_y(0)
    Stair.slab(b,Rect2(-3.4,-14.71,6.8,5.),y,"records_terrazzo")
    Stair.slab(b,Rect2(-2.73,-9.71,5.46,2.91),y,"records_terrazzo")
    Stair.slab(b,Rect2(-4.20,-14.10,.80,1.72),y,"records_terrazzo")
    for x in [-2.62,2.62]:
        b.box(Vector3(x,y+.62,-8.12),Vector3(.17,1.24,3.18),"walnut")
        b.box(Vector3(x,y+1.26,-8.12),Vector3(.19,.052,3.18),"brass")
    for side in [-1.,1.]: Joinery.inlaid_curve(b,side)
    # The low bench and the counter face one another across the public aisle.
    Joinery.settle(b,Vector3(-2.12,y,-8.34))
    Joinery.glass_counter(b,y)
    plaque(w,root,b,"ENQUIRIES",Vector3(2.1,y+.77,-9.566),1.23,.25,.13)
    for x in [-.83,.83]:
        b.beam(Vector3(x,y,-9.71),Vector3(x,y+1.13,-9.71),.057,"brass",10)
    wicket=group(root,"Appointment wicket")
    wicket.position=Vector3(-.83,y,-9.71)
    var gate=Build.new(wicket,materials)
    gate.box(Vector3(.79,.66,0),Vector3(1.55,.53,.068),"records_blue")
    gate.beam(Vector3(.03,1.,0),Vector3(1.56,1.,0),.041,"brass",10)
    for x in [.07,.77,1.51]: gate.beam(Vector3(x,.89,0),Vector3(x,.99,0),.019,"brass")
    gate.finish()
    var desk=P.TABLE.get_center()
    Joinery.rounded(b,Vector3(desk.x,y+.76,desk.y),P.TABLE.size.x,.11,P.TABLE.size.y,.08,"walnut")
    for x in [-.51,.51]:
        b.box(Vector3(desk.x+x,y+.36,desk.y),Vector3(.16,.72,.77),"walnut")
        b.box(Vector3(desk.x+x,y+.065,desk.y),Vector3(.21,.13,.81),"brass")
    var at=Vector3(desk.x-.23,y+.83,desk.y-.05)
    Joinery.optical_reader(w,b,at)
    Joinery.book(b,at+Vector3(.43,.025,.09),-.14)
    lamp(w,b,Vector3(desk.x+.47,y+.83,desk.y-.33))
    b.box(Vector3(0,2.54,-14.88),Vector3(7.95,3.60,.20),"records_sand")
    b.box(Vector3(0,3.47,-14.71),Vector3(7.90,.12,.19),"brass")
    plaque(w,root,b,"PUBLIC READING ROOM",Vector3(0,3.71,-14.70),3.31,.49,.205)
    Well.reading_cornice(w,self,b)
    w.heritage.shopfit(root,"Records",Vector3(0,y,-14.63))
    b.finish(["walnut","records_sand","records_blue"])

func lamp(w,b,p):
    w.cylinder(b,p+Vector3.UP*.04,Vector3(.25,.07,.23),"brass")
    w.cylinder(b,p+Vector3.UP*.086,Vector3(.17,.095,.16),"brass")
    b.beam(p+Vector3.UP*.11,p+Vector3.UP*.40,.028,"brass")
    var shade=SphereMesh.new()
    shade.is_hemisphere=true
    shade.radius=.5
    shade.height=.5
    shade.radial_segments=18
    shade.rings=5
    w.solid(b,shade,p+Vector3.UP*.396,Vector3(.42,.38,.42),"lamp")
    w.cylinder(b,p+Vector3.UP*.398,Vector3(.426,.021,.426),"brass")

func index_gallery(w,b,storey):
    var y=P.floor_y(P.STUDY)
    Stair.slab(b,P.INDEX,y,"records_terrazzo",.18,"records_plaster")
    Well.soffit(w,self,storey,y,P.INDEX)
    Walls.slab_sight(w,storey,P.INDEX,y)
    Stair.guard_rail(b,Vector3(-4.17,y,P.INDEX.end.y),Vector3(3.93,y,P.INDEX.end.y))
    b.box(Vector3(-.14,y+1.49,-15.30),Vector3(8.23,2.98,.17),"records_plaster")
    b.box(Vector3(1.59,y+.54,-14.32),Vector3(3.76,1.08,.53),"walnut")
    b.box(Vector3(1.59,y+1.12,-14.32),Vector3(3.90,.084,.64),"brass")
    Joinery.book(b,Vector3(1.16,y+1.197,-14.18),-.15)
    for row in 3:
        for col in 8:
            var at=Vector3(-3.57+col*.57,y+.62+row*.45,-15.08)
            b.box(at,Vector3(.54,.414,.20),"walnut")
            b.box(at+Vector3(0,.011,.106),Vector3(.16,.068,.022),"brass")
            b.box(at+Vector3(0,.011,.121),Vector3(.123,.039,.009),"ivory")
            b.beam(at+Vector3(-.07,-.105,.13),at+Vector3(.07,-.105,.13),.016,"brass")
    plaque(w,storey,b,"DISTRICT INDEX",Vector3(-1.62,y+2.18,-15.16),2.46,.39,.175)
    lamp(w,b,Vector3(.24,y+1.18,-14.33))
    var clerk=Clerk.instantiate()
    clerk.name="Index clerk"
    storey.add_child(clerk)
    clerk.position=Vector3(2.31,y,-14.87)
    var player=clerk.find_child("AnimationPlayer",true,false)
    if player:
        for clip in player.get_animation_list():
            if "idle" in String(clip).to_lower():
                player.play(clip)
                break

func staff_passage(w,b,storey):
    var y=P.floor_y(P.STAFF)
    Stair.slab(b,Rect2(-4.2,-22.25,2.,9.83),y,"records_terrazzo",.18,"records_plaster")
    Stair.slab(b,P.TURN,y,"records_terrazzo",.18,"records_plaster")
    Walls.slab_sight(w,storey,P.PASSAGE,y)
    Walls.slab_sight(w,storey,P.TURN,y)
    Stair.slab(b,Rect2(-9.04,-23.82,.54,1.44),y,"records_sand")
    Stair.guard_rail(b,Vector3(-4.20,y,-22.25),Vector3(-4.20,y,-14.47))
    Stair.guard_rail(b,Vector3(-8.43,y,-22.25),Vector3(-4.20,y,-22.25))
    b.box(Vector3(-2.18,y+1.28,-18.20),Vector3(.13,2.56,11.5),"records_plaster")
    b.box(Vector3(-5.32,y+1.3,-24.02),Vector3(6.22,2.60,.13),"records_plaster")
    for z in [-15.9,-19.8,-23.07]:
        b.box(Vector3(-2.285,y+1.77,z),Vector3(.09,.91,.25),"brass")
        b.box(Vector3(-2.347,y+1.77,z),Vector3(.062,.69,.19),"lamp")
    plaque(w,storey,b,"STAFF GALLERY",Vector3(-5.55,y+1.55,-23.93),2.66,.42,.16)

func panel(b,x,z,base,width,height,vertical=false):
    var size=Vector3(.035,height,width) if vertical else Vector3(width,height,.035)
    b.box(Vector3(x,base+height*.5,z),size,"records_clear")

func frontage(w):
    var b=Build.new(outer_front,materials)
    var z=P.DATA.data.frontDoorZ
    for sign_x in [-1.,1.]:
        var leaf=group(outer_front,"Glazed leaf "+str(int(sign_x)))
        leaf.position=Vector3(sign_x*1.78,.75,z)
        front_leaves.append(leaf)
        var f=Build.new(leaf,materials)
        var mid=-sign_x*.89
        panel(f,mid,0,.24,1.66,2.44)
        for x in [0.,-sign_x*1.72]:
            f.box(Vector3(x,1.45,0),Vector3(.075,2.90,.10),"brass")
        for pair in [[.16,.32],[1.02,.071],[2.80,.21]]:
            f.box(Vector3(mid,pair[0],0),Vector3(1.76,pair[1],.092),"brass")
        f.beam(Vector3(-sign_x*1.53,.93,.105),Vector3(-sign_x*1.53,1.52,.105),.028,"brass")
        f.finish(["brass"])
        panel(b,sign_x*2.25,z,.75,.85,2.92)
        b.box(Vector3(sign_x*2.69,2.19,z),Vector3(.08,2.92,.12),"brass")
    for j in 14:
        var x=-3.74+j*7.48/14.
        var next=x+7.48/14.
        var z_arch=-4.04
        var base=5.05
        var left=.75+7.9+sqrt(maxf(0.,3.74*3.74-x*x))
        var right=.75+7.9+sqrt(maxf(0.,3.74*3.74-next*next))
        b.sheet(Vector3(x,base,z_arch),Vector3(next,base,z_arch),Vector3(next,right,z_arch),Vector3(x,left,z_arch),"records_clear")
    b.finish(["brass"])

func west_openings(w):
    var b=Build.new(outer_west,materials)
    var d=P.DATA.data
    var win=d.westWindow
    var middle=(win[0]+win[1])*.5
    panel(b,d.westWallX+.04,middle,win[2],win[1]-win[0],win[3]-win[2],true)
    for i in 5:
        var z=lerpf(win[0],win[1],i*.25)
        b.beam(Vector3(d.westWallX+.06,win[2],z),Vector3(d.westWallX+.06,win[3],z),.031,"brass")
    for y in [win[2],P.floor_y(P.STUDY),win[3]]:
        b.box(Vector3(d.westWallX+.065,y,middle),Vector3(.11,.091,win[1]-win[0]),"brass")
    staff_leaf=group(outer_west,"Staff skywalk door")
    staff_leaf.position=Vector3(d.westWallX,d.skywalkFloor,d.staffDoorZ-d.staffDoorWidth*.5)
    var f=Build.new(staff_leaf,materials)
    var mid=d.staffDoorWidth*.5
    panel(f,0,mid,.97,d.staffDoorWidth-.16,1.23,true)
    f.box(Vector3(0,.50,mid),Vector3(.084,.97,d.staffDoorWidth-.04),"records_blue")
    for z in [.046,d.staffDoorWidth-.046]: f.box(Vector3(0,1.20,z),Vector3(.12,2.40,.084),"brass")
    f.box(Vector3(0,2.30,mid),Vector3(.12,.16,d.staffDoorWidth),"brass")
    f.beam(Vector3(-.10,1.05,.22),Vector3(-.10,1.05,1.18),.036,"brass")
    f.finish(["records_blue","brass"])
    b.finish(["brass"])

func animate(g,dt):
    var opens=false
    var staff=false
    for id in g.people.nodes:
        var pos=g.people.nodes[id].position
        if absf(pos.x)<1.75 and absf(pos.z-P.DATA.data.frontDoorZ)<1.58 and pos.y<1.30: opens=true
        if absf(pos.z-P.SILL.y)<.92 and absf(pos.x-P.DATA.data.westWallX)<1.70 and absf(pos.y-P.floor_y(P.STAFF))<.68:
            if pos.x>P.DATA.data.westWallX or g.nav.levels.staff_admitted or g.people.trips.get(id,{}).get("stage")=="riding": staff=true
    var rate=dt*3.4
    for i in front_leaves.size():
        front_leaves[i].rotation.y=move_toward(front_leaves[i].rotation.y,(1. if i==0 else -1.)*float(opens)*1.49,rate)
    wicket.rotation.y=move_toward(wicket.rotation.y,float(g.nav.reading_open)*1.52,rate)
    staff_leaf.rotation.y=move_toward(staff_leaf.rotation.y,float(staff)*1.52,rate)

func view(g,active,height,eye):
    inside=active
    interior_root.visible=active or eye.distance_squared_to(Vector3(-2,6,-12))<78.*78.
    linings[0].visible=not active or eye.x<3.45
    linings[1].visible=not active or eye.x>-3.45
    g.camera.near=g.L.HARBOUR.data.lens.near
    if active:
        var aim=Vector3(g.focus.x,height+1.12,g.focus.y)
        var envelope=AABB(Vector3(-8.31,.60,-24.31),Vector3(16.62,15.55,20.80))
        if not envelope.has_point(eye):
            var entering=envelope.intersects_segment(eye,aim)
            if entering!=null:
                g.camera.near=maxf(g.camera.near,minf(eye.distance_to(entering)+.08,eye.distance_to(aim)-2.15))
    lightwell[0].visible=not active or eye.z>-19.77
    lightwell[1].visible=not active or eye.x>-8.24
    var show_front=not active or eye.z<=-6.51
    var show_west=not active or eye.x>=-8.48
    g.world.harbour.get_node("records").visible=show_front
    g.world.harbour.get_node("records_west").visible=show_west
    g.world.harbour.get_node("records_east").visible=not active or eye.x<=8.50
    g.world.harbour.get_node("records_rear").visible=not active or eye.z>=-24.50
    g.world.harbour.get_node("records_roof").visible=not active or eye.y<=15.8
    outer_front.visible=show_front
    outer_west.visible=show_west
    var focus=Vector3(g.focus.x,height+1.12,g.focus.y)
    for level in lifts:
        var y=P.floor_y(level)
        var hides_subject=false
        if active and level!=0 and y>height+.68:
            var bounds=[P.HALF_LANDING if level in [4,6] else P.FRONT_LANDING]
            if level==P.STUDY: bounds.append(P.INDEX)
            if level==P.STAFF: bounds.append_array([P.PASSAGE,P.TURN])
            for r in bounds:
                var volume=AABB(Vector3(r.position.x-.22,y-.32,r.position.y-.22),Vector3(r.size.x+.44,1.54,r.size.y+.44))
                if volume.intersects_segment(eye,focus)!=null:
                    hides_subject=true
                    break
        lifts[level].visible=not hides_subject
    for i in flights.size():
        # A stair stays connected to the next return landing when viewed from below.
        var y=P.floor_y(P.LEVELS[i])
        var start=P.lane_position(i,false)
        var finish=P.lane_position(i,true)
        var lower=Vector3(start.x-.83,y-.20,minf(start.y,finish.y))
        var size=Vector3(1.66,P.floor_y(P.LEVELS[i+1])-y+1.16,absf(finish.y-start.y))
        flights[i].visible=not active or y<height+.65 or AABB(lower,size).intersects_segment(eye,focus)==null
