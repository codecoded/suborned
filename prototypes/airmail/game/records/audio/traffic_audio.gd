extends RefCounted

var motors = []
var wanted = []
var next_scan = 0.

func setup(sound):
    for i in 4:
        motors.append({"car":-1, "gain":0., "player":sound.loop_voice("rival_car_engine")})

func nearest(fleet, focus):
    var distances = []
    for i in fleet.size():
        var car = fleet[i]
        if car.speed <= .12: continue
        var d = car.body.position.distance_squared_to(focus)
        if d < 72. * 72.: distances.append(Vector2(d, i))
    distances.sort()
    wanted.clear()
    for i in mini(motors.size(), distances.size()): wanted.append(int(distances[i].y))

func advance(sound, fleet, dt):
    next_scan -= dt
    if next_scan <= 0.:
        nearest(fleet, sound.listener.position)
        next_scan = .20
    var settings = sound.BANK.data.engine
    var gain = settings.gain
    for motor in motors:
        if motor.car == -1:
            for id in wanted:
                if not motors.any(func(other): return other.car == id):
                    motor.car = id
                    break
        if motor.car == -1: continue
        var car = fleet[motor.car]
        var on = motor.car in wanted and car.speed > .12
        motor.gain = move_toward(motor.gain, 1. if on else 0., dt / (settings.fade.inS if on else settings.fade.outS))
        var player = motor.player
        player.position = car.body.position + Vector3.UP * .6
        var t = clampf(inverse_lerp(gain.movingSpeedMps[0], gain.movingSpeedMps[1], car.speed), 0., 1.)
        player.pitch_scale = lerpf(gain.pitch[0], gain.pitch[1], t)
        var volume = settings.volume * .35 * lerpf(gain.volumeScale[0], gain.volumeScale[1], t)
        var offset = fmod((motor.car + 1) * .613, player.stream.get_length())
        sound.level(player, volume * motor.gain, offset)
        if not on and motor.gain <= 0.: motor.car = -1
