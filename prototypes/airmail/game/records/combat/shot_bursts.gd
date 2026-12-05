extends RefCounted

const Batch = preload("res://records/combat/shot_batch.gd")
const T = Batch.Tile
var batch := Batch.new()
var random := RandomNumberGenerator.new()
var light := OmniLight3D.new()
var light_left := 0.
var light_peak := 0.
const LIGHT_TIME = .095
const LIGHT_RANGE = 2.45

func setup(city):
    city.add_child(batch)
    light.name = "Reflected muzzle light"
    light.shadow_enabled = false
    light.omni_range = LIGHT_RANGE
    light.omni_attenuation = 1.4
    light.light_specular = .7
    light.hide()
    city.add_child(light)

func warm(city):
    if DisplayServer.get_name()=="headless": return
    batch.warm_material(city.camera)
    # Compatibility builds a separate shader program for local lighting. Let
    # the opening draw compile it on skin, street glass and paving together.
    # This very dim light also works on native, before the first order.
    var at:Vector3 = city.people.nodes[str(city.active)].global_position
    light.position = at+Vector3.UP*1.35
    light.omni_range = 10.
    light.light_energy = .001
    light.show()
    RenderingServer.frame_post_draw.connect(finish_warm,CONNECT_ONE_SHOT)

func finish_warm():
    if not is_instance_valid(light): return
    light.omni_range = LIGHT_RANGE
    if light_left<=0.: light.hide()

func clear():
    batch.clear()
    light_left = 0.
    light.hide()

func advance(dt: float):
    batch.advance(dt)
    if light_left > 0.:
        light_left = maxf(0., light_left-dt)
        light.light_energy = light_peak * pow(light_left/LIGHT_TIME,2.)
        light.visible = light_left > 0.

func flash(start: Vector3, direction: Vector3, kind: String, camera: Camera3D):
    var heavy := kind == "carbine"
    var tile := T.CARBINE if heavy else (T.RIVAL if kind=="rival" else T.PISTOL)
    var length := (.99 if heavy else .69) * random.randf_range(.89,1.08)
    var width := (.49 if heavy else .41) * random.randf_range(.87,1.10)
    var size := Vector2(length,width)
    # Root the flame at the socket while the outer tongues fold back.
    var life := .095 if heavy else .078
    batch.emit(tile,start+direction*length*.46,-direction*length*.23/life,0.,direction,
        size,size*Vector2(.53,.62),life,0.)
    var core := .28 if heavy else .21
    batch.emit(T.CORE,start+direction*.075,Vector3.ZERO,0.,Vector3.ZERO,
        Vector2.ONE*core,Vector2.ONE*core*.5,.068,0.,.97,random.randf()*TAU)
    var drift := direction*.49+Vector3.UP*.82
    batch.emit(T.SMOKE,start+direction*.14+Vector3.UP*.07,drift,-.25,Vector3.ZERO,
        Vector2(.18,.29),Vector2(.46,.72),.65,.055,.63,random.randf_range(-.35,.35),.42)
    if heavy:
        batch.emit(T.SMOKE,start+direction*.28,direction*.69+Vector3.UP*.55,-.3,Vector3.ZERO,
            Vector2(.22,.20),Vector2(.63,.49),.48,.075,.45,.86,-.55)
    # A simultaneous volley shares one short, unshadowed light. Favour the
    # closest equally fresh discharge. Each flash still has its own visible core.
    if light_left < LIGHT_TIME*.60 or camera.global_position.distance_squared_to(start) < camera.global_position.distance_squared_to(light.position):
        light.omni_range = LIGHT_RANGE
        light.position = start + direction*.20
        light.light_color = Color("#ffb78d") if kind=="rival" else Color("#ffd192")
        light_peak = 1.65 if heavy else 1.26
        light_left = LIGHT_TIME
        light.light_energy = light_peak
        light.show()

func tracer(start: Vector3, end: Vector3, kind: String) -> float:
    var axis := start.direction_to(end)
    var length := start.distance_to(end)
    if length < .36: return 0.
    var flight := clampf(length/120.,.050,.19)
    var tail := minf(length*.40,2.2 if kind=="carbine" else 1.5)
    var width := .060 if kind=="carbine" else .045
    # One moving exposure of the round; its leading edge arrives at the contact.
    var speed := axis*(length-tail)/flight
    batch.emit(T.RIVAL_TRACER if kind=="rival" else T.TRACER,
        start+axis*tail*.5,speed,0.,axis,Vector2(tail,width),Vector2(tail,width),flight,0.)
    return flight

func chips(at: Vector3, normal: Vector3, tile: int, count: int, delay: float):
    var tangent := normal.cross(Vector3.RIGHT if absf(normal.x)<.85 else Vector3.UP).normalized()
    var bitangent := normal.cross(tangent)
    for i in count:
        var phi := TAU*(i+random.randf_range(-.33,.33))/count
        var spread := tangent*cos(phi) + bitangent*sin(phi)
        var speed := normal*random.randf_range(.8,2.)+spread*random.randf_range(.6,2.1)+Vector3.UP*.6
        var scale := random.randf_range(.035,.071)
        var size := Vector2(scale,scale*random.randf_range(.35,.80))
        var life := random.randf_range(.18,.37)
        # End a falling fleck at the receiving plane.
        if normal.y>.75: life = minf(life,2.*speed.y/10.)
        batch.emit(tile,at+normal*.026,speed,10.,Vector3.ZERO,size,size*.64,maxf(.08,life),
            delay,1.,phi,random.randf_range(-8.,8.))

func contact(at: Vector3, normal: Vector3, response: String, delay: float):
    if response=="air": return
    if response=="metal":
        batch.emit(T.ARC,at+normal*.065,Vector3.ZERO,0.,Vector3.ZERO,
            Vector2.ONE*.66,Vector2.ONE*.19,.13,delay,1.,random.randf_range(-.45,.45))
        var tangent := normal.cross(Vector3.UP if absf(normal.y)<.9 else Vector3.RIGHT).normalized()
        var fan := random.randf_range(-.6,1.3)
        for i in 10:
            var angle := fan + random.randf_range(-.55,.55)
            if i>=7: angle += random.randf_range(1.4,4.5)
            var spread := tangent*cos(angle) + normal.cross(tangent)*sin(angle)
            var kick := normal*random.randf_range(.7,1.7) + spread*random.randf_range(2.1,4.1)
            var axis := kick.normalized()
            var size := Vector2(random.randf_range(.14,.38),random.randf_range(.019,.038))
            var onset := delay+(.105 if i==9 else random.randf_range(0.,.018))
            batch.emit(T.SPARK,at+axis*.06,kick,6.,axis,size,size*Vector2(.48,.68),
                random.randf_range(.14,.31),onset)
        chips(at,normal,T.GLASS,5,delay)
        batch.emit(T.SMOKE,at+normal*.09,normal*.23+Vector3.UP*.48,-.12,Vector3.ZERO,
            Vector2(.09,.16),Vector2(.28,.45),.58,delay+.09,.43,-.2,.6)
    elif response=="stone":
        batch.emit(T.DUST,at+normal*.12,normal*.75+Vector3.UP*.29,-.35,Vector3.ZERO,
            Vector2(.19,.16),Vector2(.82,.68),.59,delay,.89,random.randf_range(-.55,.55),.48)
        chips(at,normal,T.STONE,6,delay)
    elif response=="cloth":
        batch.emit(T.CLOTH,at+normal*.06,normal*.54+Vector3.UP*.20,0.,Vector3.ZERO,
            Vector2(.14,.11),Vector2(.46,.33),.35,delay,.72,random.randf_range(-.6,.6))
        chips(at,normal,T.FIBRE,3,delay)
