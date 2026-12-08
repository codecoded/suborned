extends "res://records/limb_modifier.gd"

const GAITS = preload("res://records/cell_gaits.json")
var actor
var flight = {}
var climbing = true
var phase = 0.
var chains = []

func _ready():
    super._ready()
    for side in ["Left","Right"]:
        var upper=side+"UpperLeg" if bones.has(side+"UpperLeg") else side+"UpLeg"
        var lower=side+"LowerLeg" if bones.has(side+"LowerLeg") else side+"Leg"
        chains.append([upper,lower,side+"Foot"])

func tread(distance: float) -> float:
    if distance<=0.: return flight.base
    if distance>=flight.run: return flight.base+flight.rise
    var index=floori(distance/going())
    # The galleries' mesh centres each face on its slope. The terrace builder
    # instead starts with a complete riser at the foot of its public stairs.
    return flight.base+(index+flight.first_riser)*flight.rise/flight.count

func going() -> float:
    return flight.run/float(flight.get("goings",flight.count))

func section(people,id):
    var p=people.point(actor)
    if people.trips.has(id):
        var trip=people.trips[id]
        var levels=people.nav.levels
        if trip.lift>=levels.lifts.size() and trip.stage=="riding":
            var stair=levels.stairs[trip.lift-levels.lifts.size()]
            if stair.get("threshold",false): return {}
            var a=Vector2(stair.a.x,stair.a.z)
            var b=Vector2(stair.b.x,stair.b.z)
            return {"foot":a,"direction":a.direction_to(b),"run":a.distance_to(b),"base":levels.stair_height(stair,stair.a.level),
                "rise":levels.stair_height(stair,stair.b.level)-levels.stair_height(stair,stair.a.level),"count":int(stair.risers),
                "goings":int(stair.risers)-1 if stair.has("records") else int(stair.risers),"first_riser":1. if stair.has("records") else .5}
    for t in people.L.HARBOUR.data.terraces:
        for f in t.flights:
            if not people.L.rect(f.area).grow(.34).has_point(p): continue
            var foot=Vector2(f.at,f.foot) if f.crossX else Vector2(f.foot,f.at)
            var axis=Vector2.DOWN if f.crossX else Vector2.RIGHT
            return {"foot":foot,"direction":-axis*f.sign,"run":f.length,"rise":t.h,"base":0.,"count":int(f.risers),"first_riser":1.}
    return {}

func set_flight(people,id,kind):
    var wanted=kind in ["step_up","step_down"]
    if wanted and (not active or flight.is_empty()): flight=section(people,id)
    active=wanted and not flight.is_empty()
    climbing=kind=="step_up"
    if active:
        var alternate=float(GAITS.data.operatives[int(id)].entry_phase)>=.5
        phase=fposmod((1. if climbing else -1.)*station()/(2.*going())+(.5 if alternate else 0.),1.)

func station() -> float:
    var here=Vector2(actor.global_position.x,actor.global_position.z)
    return (here-flight.foot).dot(flight.direction)

func _process_modification_with_delta(_dt):
    if flight.is_empty(): return
    var rig=get_skeleton()
    var facing=actor.global_basis.z.normalized()
    var direction=Vector3(flight.direction.x,0.,flight.direction.y)*(1. if climbing else -1.)
    var alignment=facing.dot(direction)
    var tread_depth=going()
    var config=GAITS.data.stairs
    var profile=config.step_up if climbing else config.step_down
    var sign_y=1. if climbing else -1.
    var root=station()
    for side in chains.size():
        var f=fposmod(phase+.5*side,1.)
        var swing=clampf((f-profile.release)/(1.-profile.release),0.,1.)
        var travel=smoothstep(profile.travel[0],profile.travel[1],swing)
        var h=profile.elevation
        var elevation=.5*(smoothstep(h[0],h[1],swing)+smoothstep(h[2],h[3],swing))
        var last_centre=root+sign_y*tread_depth*(.5-2.*f)
        var toe_height=lerpf(tread(last_centre),tread(last_centre+2.*sign_y*tread_depth),elevation)
        var baked_height=sign_y*config.riser*(.5+2.*(elevation-f))
        var stride_offset=.5+2.*(travel-f)
        var correction=direction*(tread_depth-alignment*config.tread)*stride_offset
        if alignment>.60: correction=facing*(tread_depth/alignment-config.tread)*stride_offset
        correction.y=toe_height-actor.global_position.y-baked_height
        var chain=chains[side]
        var ankle=pose(rig,chain[2])
        var target=rig.to_local(rig.to_global(ankle.origin)+correction)
        var pole=pose(rig,chain[1]).origin-(ankle.origin+pose(rig,chain[0]).origin)*.5
        if pole.length_squared()<.000001: continue
        bend_chain(rig,chain[0],chain[1],chain[2],target,pole.normalized())
        var corrected=pose(rig,chain[2])
        corrected.basis=ankle.basis
        rig.set_bone_global_pose(bones[chain[2]],corrected)
