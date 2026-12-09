extends RefCounted

const P = preload("res://records/records_plan.gd")
const Stair = preload("res://records/records_stair.gd")
const Well = preload("res://records/records_stairwell.gd")
const Joinery = preload("res://records/records_joinery.gd")
const Walls = preload("res://records/records_walls.gd")
const Build = preload("res://court_builder.gd")
const Print = preload("res://records/records_print.gd")
const Clerk = preload("res://assets/c6.glb")

# A return wall, a case and its shelf lighting form one camera piece. Opaque
# surfaces remain in the city's sight model even when the camera passes behind.
static func section(w,h,parent,title,bounds,outside):
    var node=h.group(parent,title)
    Well.camera_section(w,h,node,bounds,outside)
    return Build.new(node,h.materials)

static func view(h,active,eye,focus):
    for piece in h.interior_root.get_meta("upper_room_sections",[]):
        var box:AABB=piece[1]
        var outside:Vector3=piece[2]
        var centre=box.get_center()
        # A camera above a non-walkable ceiling, or outside the foreground
        # lining, sees its roof or blank back across the room before the
        # narrow centre ray actually touches it. Keep the inhabited face.
        var outer_face=outside.dot(eye-centre)>.05
        var subject_inside=outside.dot(focus-centre)<.78
        if outside==Vector3.UP: subject_inside=focus.y<box.end.y+.30
        piece[0].visible=not active or (not (outer_face and subject_inside) and box.grow(.12).intersects_segment(eye,focus)==null)

static func index_gallery(w,h,b,storey):
    var y=P.floor_y(P.STUDY)
    Stair.slab(b,P.INDEX,y,"records_terrazzo",.18,"records_ceiling_paint")
    Well.soffit(w,h,storey,y,P.INDEX)
    Walls.slab_sight(w,storey,P.INDEX,y)
    # The gallery balustrade wraps the end until it dies into the side reveal.
    var z=P.INDEX.end.y-.03
    var x=P.INDEX.end.x-.024
    var start_x=P.DATA.data.upLaneX+P.DATA.data.width*.5+.046
    var start_z=Stair.landing_rect(P.STUDY).end.y-.025
    Stair.rail(b,Stair.fillet([Vector3(start_x,y,start_z),Vector3(x,y,z),Vector3(x,y,-15.19)],.33),9,false,true)
    index_wall(w,h,storey,y)
    index_end(w,h,storey,y)
    index_ceiling(w,h,storey,y)
    service_counter(w,h,b,y)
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

static func index_wall(w,h,parent,y):
    var z=-15.33
    var cases=section(w,h,parent,"Recessed card index",AABB(Vector3(-4.25,y,-15.86),Vector3(8.31,3.57,.69)),Vector3.FORWARD)
    var center=-.095
    cases.box(Vector3(center,y+1.8,-15.77),Vector3(8.31,3.6,.18),"records_wall_paint")
    # The clerical bay is paper on a fixed backboard. Its two long margins
    # frame the district plate between the walnut cases and the tube returns.
    cases.box(Vector3(2.12,y+1.41,-15.576),Vector3(3.56,2.49,.166),"walnut")
    Walls.paper(cases,Vector3(2.12,y+1.41,-15.488),3.49,2.42,Vector3.BACK)
    # The upper paper and its picture rail stop at the joinery stiles.
    Walls.paper(cases,Vector3(center,y+2.95,-15.674),8.13,.67,Vector3.BACK)
    cases.box(Vector3(center,y+.12,z-.13),Vector3(8.29,.24,.51),"walnut")
    cases.box(Vector3(center,y+2.64,z-.09),Vector3(8.30,.19,.49),"walnut")
    cases.box(Vector3(center,y+2.54,z+.095),Vector3(8.30,.034,.10),"brass")
    for px in [-4.16,-1.94,.30,3.95]:
        cases.box(Vector3(px,y+1.41,z-.046),Vector3(.11,2.47,.31),"walnut")
        cases.box(Vector3(px,y+1.41,z+.11),Vector3(.024,2.43,.029),"brass")
    for bay in 2:
        var left=-4.09+2.23*bay
        var width=2.09
        cases.box(Vector3(left+width*.5,y+1.30,z-.21),Vector3(width,2.30,.34),"walnut")
        for row in 4:
            for col in 4:
                var p=Vector3(left+(col+.5)*width/4.,y+.465+row*.391,z+.095)
                cases.box(p-Vector3.BACK*.039,Vector3(.489,.350,.079),"walnut")
                Print.face(cases,"drawer",p+Vector3.BACK*.003,Vector3.RIGHT*.485,Vector3.UP*.346)
        var shelf_y=y+1.95
        cases.box(Vector3(left+width*.5,shelf_y,z-.015),Vector3(width,.065,.37),"walnut")
        for j in (5 if bay==0 else 3):
            var height=.24+fmod(j*.13+bay*.12,.19)
            var p=Vector3(left+.22+j*.246,shelf_y+.035+height*.5,z-.01)
            cases.box(p,Vector3(.185,height,.24),"records_red" if j%3==0 else "walnut")
            cases.box(p+Vector3(0,-height*.14,.12),Vector3(.133,.049,.009),"ivory")
    # Behind the clerk: a mounted civic plate and a working pneumatic docket line.
    var hub=Vector3(1.99,y+1.67,z-.15)
    cases.box(hub,Vector3(2.00,1.34,.083),"walnut")
    cases.box(hub+Vector3.BACK*.053,Vector3(1.89,1.246,.043),"brass")
    Print.face(cases,"map",hub+Vector3.BACK*.08,Vector3.RIGHT*1.84,Vector3.UP*1.195)
    for px in [3.35,3.53]:
        var lower=Vector3(px,y+.28,z-.14)
        var top=Vector3(px,y+2.53,z-.14)
        cases.beam(lower,top,.051,"metal",10)
        for yy in [.37,1.21,2.39]:
            var ring=Vector3(px,y+yy,z-.14)
            cases.beam(ring-Vector3.UP*.027,ring+Vector3.UP*.027,.068,"brass",12)
    h.plaque(w,cases.host,cases,"DISTRICT INDEX",Vector3(-1.92,y+2.915,-15.645),2.9,.295,.16)
    Well.cornice(cases,center,-15.628,8.29,y+3.18)
    cases.finish(["walnut"])

static func index_end(w,h,parent,y):
    var b=section(w,h,parent,"East index return",AABB(Vector3(3.957,y,-15.83),Vector3(.23,3.59,3.4)),Vector3.RIGHT)
    b.box(Vector3(4.084,y+1.8,-14.14),Vector3(.22,3.6,3.41),"records_wall_paint")
    b.box(Vector3(3.98,y+.65,-14.14),Vector3(.09,1.3,3.38),"walnut")
    b.box(Vector3(3.956,y+1.31,-14.14),Vector3(.093,.047,3.38),"brass")
    for yy in [.17,3.20]:
        b.box(Vector3(3.97,y+yy,-14.11),Vector3(.16,.15,3.38),"records_wall_lower" if yy<1. else "records_ceiling_paint")
    for zz in [-15.49,-12.55]:
        b.box(Vector3(4.0,y+1.67,zz),Vector3(.15,3.34,.23),"records_wall_paint")
    b.finish(["walnut"])

static func index_ceiling(w,h,parent,y):
    # The back coffer stays above the standing clerk when the front ceiling is
    # cut by the squad camera. Both rows have a real recessed underside.
    var ceiling_y=y+3.43
    for row in 2:
        var z=-14.98+row*1.53
        var b=section(w,h,parent,"Index ceiling bay "+str(row+1),AABB(Vector3(-4.25,ceiling_y-.22,z-.775),Vector3(8.40,.40,1.55)),Vector3.UP)
        b.box(Vector3(-.05,ceiling_y+.10,z),Vector3(8.4,.20,1.53),"records_ceiling_paint")
        for edge in [-.73,.73]:
            b.box(Vector3(-.05,ceiling_y-.068,z+edge),Vector3(8.4,.135,.106),"walnut")
            b.box(Vector3(-.05,ceiling_y-.144,z+edge),Vector3(8.4,.018,.064),"brass")
        for px in [-4.13,-1.96,.28,3.98]:
            b.box(Vector3(px,ceiling_y-.052,z),Vector3(.10,.103,1.40),"records_ceiling_paint")
        if row==0:
            for px in [-2.78,1.47]: Well.saucer(w,b,Vector3(px,ceiling_y-.07,z+.07),.50)
        b.finish(["records_ceiling_paint"])

static func service_counter(w,h,b,y):
    var c=Vector3(1.865,y,-14.48)
    Joinery.rounded(b,c+Vector3.UP*.089,3.73,.178,.67,.20,"walnut")
    Joinery.rounded(b,c+Vector3.UP*.58,3.63,.86,.60,.20,"walnut")
    Joinery.rounded(b,c+Vector3.UP*.215,3.65,.025,.619,.20,"brass")
    Joinery.rounded(b,c+Vector3.UP*1.035,3.73,.09,.67,.20,"walnut")
    Joinery.rounded(b,c+Vector3.UP*1.096,3.76,.036,.69,.22,"brass")
    Joinery.rounded(b,c+Vector3.UP*1.134,3.78,.049,.70,.22,"walnut")
    # Three book-matched framed panels and a tread rail on the public face.
    for col in 3:
        var px=.691+1.16*col
        b.box(Vector3(px,y+.604,-14.172),Vector3(1.077,.61,.027),"walnut")
        for hgt in [.292,.916]:
            b.box(Vector3(px,y+hgt,-14.159),Vector3(1.105,.022,.033),"brass")
        for edge in [-.54,.54]:
            b.box(Vector3(px+edge,y+.602,-14.159),Vector3(.022,.62,.033),"brass")
    Joinery.book(b,Vector3(1.16,y+1.185,-14.28),-.15)
    for i in 3:
        b.box(Vector3(3.03+i*.014,y+1.177+i*.026,-14.47),Vector3(.31,.022,.231),"ivory",.08-i*.037)
    h.lamp(w,b,Vector3(.28,y+1.166,-14.43))

static func staff_passage(w,h,b,storey):
    var y=P.floor_y(P.STAFF)
    Stair.slab(b,Rect2(-4.2,-22.25,2.,9.83),y,"records_terrazzo",.18,"records_ceiling_paint")
    Stair.slab(b,P.TURN,y,"records_terrazzo",.18,"records_ceiling_paint")
    Walls.slab_sight(w,storey,P.PASSAGE,y)
    Walls.slab_sight(w,storey,P.TURN,y)
    Stair.slab(b,Rect2(-9.04,-23.82,.54,1.44),y,"records_sand")
    Stair.rail(b,Stair.fillet([Vector3(-8.43,y,-22.265),Vector3(-4.215,y,-22.265),Vector3(-4.215,y,-14.47)],.30),11)
    var east=section(w,h,storey,"Staff passage lining",AABB(Vector3(-2.26,y,-24.05),Vector3(.22,3.35,11.60)),Vector3.RIGHT)
    east.box(Vector3(-2.132,y+1.68,-18.23),Vector3(.184,3.36,11.66),"records_wall_paint")
    Walls.painted_dado(east,Vector3(-2.224,y,-23.935),Vector3(-2.224,y,-12.40),Vector3.LEFT)
    for z in [-15.90,-19.8,-23.07]:
        # Backplates start above the continuous enamel wash. A shallow timber
        # block takes the metal fixings and sits directly on the painted wall.
        east.box(Vector3(-2.251,y+1.77,z),Vector3(.073,.96,.34),"walnut")
        Well.light(w,east,Vector3(-2.370,y+1.77,z),-PI*.5)
    east.finish(["walnut"])
    var end=section(w,h,storey,"Staff door return",AABB(Vector3(-8.5,y,-24.12),Vector3(6.38,3.37,.20)),Vector3.FORWARD)
    end.box(Vector3(-5.31,y+1.68,-24.02),Vector3(6.38,3.36,.17),"records_wall_paint")
    Walls.painted_dado(end,Vector3(-8.31,y,-23.935),Vector3(-2.224,y,-23.935),Vector3.BACK)
    Well.cornice(end,-5.31,-23.96,6.34,y+3.2)
    h.plaque(w,end.host,end,"STAFF GALLERY",Vector3(-5.52,y+1.66,-23.91),2.42,.38,.15)
    end.finish()
    # Ceiling boards turn with the passage, shifted beyond the height of the staff door.
    for bay in [[Rect2(-4.22,-22.25,2.14,9.81),true],[Rect2(-8.50,-24.06,6.42,1.81),false]]:
        var r:Rect2=bay[0]
        var cy=y+3.34
        var cap=section(w,h,storey,"Staff passage soffit",AABB(Vector3(r.position.x,cy-.15,r.position.y),Vector3(r.size.x,.35,r.size.y)),Vector3.UP)
        Stair.slab(cap,r,cy+.18,"records_ceiling_paint",.20,"records_ceiling_paint")
        var count=5 if bay[1] else 3
        for i in count:
            var t=(i+.5)/count
            var p=Vector3(r.get_center().x,cy-.05,lerpf(r.position.y,r.end.y,t)) if bay[1] else Vector3(lerpf(r.position.x,r.end.x,t),cy-.05,r.get_center().y)
            cap.box(p,Vector3(r.size.x,.10,.13) if bay[1] else Vector3(.13,.10,r.size.y),"records_ceiling_paint")
        cap.finish(["records_ceiling_paint"])
