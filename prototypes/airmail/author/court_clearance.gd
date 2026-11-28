extends SceneTree
# Probe the actual fixed obstacles with the shutter in its starting position.
func _initialize(): call_deferred("run")

func least_radius(city, points):
    var radius = 5.
    var length_m = 0.
    for j in range(1,points.size()):
        var a:Vector2=points[j-1]
        var b:Vector2=points[j]
        var count=ceili(a.distance_to(b)/.10)
        length_m+=a.distance_to(b)
        for n in range(count+1):
            var at=a.lerp(b,float(n)/count)
            while radius>0. and not city.block.clear_at(at,radius):
                radius-=.025
    return [length_m, radius*2.]

func run():
    if "memory=1" not in OS.get_cmdline_user_args():
        quit(1)
        return
    var city=load("res://street.tscn").instantiate()
    root.add_child(city)
    await process_frame
    var walk=least_radius(city,[Vector2(-16.,-14.3),Vector2(-9.,-14.3),Vector2(-4.,-14.15),Vector2(13.8,-14.15)])
    var doorstep=least_radius(city,[Vector2(-11.72,-15.35),Vector2(-11.72,-19.9),Vector2(-12.,-21.63)])
    var turn=least_radius(city,[Vector2(6.60,-14.45),Vector2(7.60,-16.6),Vector2(8.40,-19.6),city.court.PRESS])
    var ok=walk[1]>=2.0 and doorstep[1]>=1.25 and turn[1]>=1.40
    print("Fixed clearance, sampled at 10 cm (path length / clear width, m): public ",walk,", post ",doorstep,", goods ",turn)
    if not ok:push_error("The clear public path, threshold or goods turn has been pinched.")
    city.leave_block()
    quit(0 if ok else 1)
