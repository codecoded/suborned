extends "res://records/limb_modifier.gd"

# Only the four cell rigs receive this modifier. Every landing and tread is queried
# from its authored section, so an ascending foot never needs a physics ray.
const L = preload("res://records/office_layout.gd")
var actor
var flight = {}
var climbing = true
var chains = []

func _ready():
    super._ready()
    for side in ["Left","Right"]:
        var upper=side+"UpperLeg" if bones.has(side+"UpperLeg") else side+"UpLeg"
        var lower=side+"LowerLeg" if bones.has(side+"LowerLeg") else side+"Leg"
        chains.append([upper,lower,side+"Foot"])

func tread(at):
    var fraction=clampf((at-flight.foot).dot(flight.direction)/flight.run,0.,1.)
    # At the first nosing the shoe is on the first tread, at the last it is on the deck.
    var step=0 if fraction<=0. else mini(flight.count,1+floori(fraction*flight.count))
    return flight.base+float(step)*flight.rise/flight.count

func section(people,id):
    var p=people.point(actor)
    if people.trips.has(id):
        var trip=people.trips[id]
        var levels=people.nav.levels
        if trip.lift>=levels.lifts.size() and trip.stage=="riding":
            var stair=levels.stairs[trip.lift-levels.lifts.size()]
            var a=Vector2(stair.a.x,stair.a.z)
            var b=Vector2(stair.b.x,stair.b.z)
            return {"foot":a,"direction":a.direction_to(b),"run":a.distance_to(b),"base":levels.HEIGHT[stair.a.level],
                "rise":levels.HEIGHT[stair.b.level]-levels.HEIGHT[stair.a.level],"count":int(stair.risers)}
    for t in L.HARBOUR.data.terraces:
        for f in t.flights:
            if not L.rect(f.area).grow(.34).has_point(p): continue
            var foot=Vector2(f.at,f.foot) if f.crossX else Vector2(f.foot,f.at)
            var axis=Vector2.DOWN if f.crossX else Vector2.RIGHT
            return {"foot":foot,"direction":-axis*f.sign,"run":f.length,"rise":t.h,"base":0.,"count":int(f.risers)}
    return {}

func set_flight(people,id,kind):
    var wanted=kind in ["step_up","step_down"]
    if wanted and (not active or flight.is_empty()): flight=section(people,id)
    active=wanted and not flight.is_empty()
    climbing=kind=="step_up"

func _process_modification_with_delta(_dt):
    if flight.is_empty(): return
    var rig=get_skeleton()
    var facing=Vector2(actor.global_basis.z.x,actor.global_basis.z.z).normalized()
    var origin=Vector2(actor.global_position.x,actor.global_position.z)
    for chain in chains:
        var ankle=pose(rig,chain[2])
        var at=rig.to_global(ankle.origin)
        var sole=Vector2(at.x,at.z)+facing*.04
        var baked=actor.global_position.y+(sole-origin).dot(facing)*(.34 if climbing else -.34)
        var correction=clampf(tread(sole)-baked,-.19,.19)
        var knee=pose(rig,chain[1]).origin
        var hip=pose(rig,chain[0]).origin
        var pole=knee-(ankle.origin+hip)*.5
        if pole.length_squared()<.00001: continue
        bend_chain(rig,chain[0],chain[1],chain[2],rig.to_local(at+Vector3.UP*correction),pole.normalized())
        var contact=pose(rig,chain[2])
        contact.basis=ankle.basis
        rig.set_bone_global_pose(bones[chain[2]],contact)
