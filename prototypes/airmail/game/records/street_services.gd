extends RefCounted

# [model, centre in metres, heading in degrees]. Front is +Z in the kit.
const WORKS=preload("res://records/tramworks_lane.json")
const SITES = {
    "exchange_press":["Newsstand",Vector2(-59.5,-25.75),0.],
    "exchange_drinks":["Sunpop",Vector2(-56.4,-26.65),0.],
    "clock_daily":["Atlas",Vector2(-44.4,-26.65),0.],
    "market_drinks":["Sunpop",Vector2(-71.2,28.2),180.],
    "tramworks_daily":["Atlas",Vector2(-42.2,25.6),180.],
    "lyric_drinks":["Sunpop",Vector2(51.2,-29.45),0.],
    "radio_daily":["Atlas",Vector2(-70.8,-228),90.],
    "lido_drinks":["Sunpop",Vector2(18,91),0.],
    "zephyr_press":["Newsstand",Vector2(-238,197),180.]
}
const WIDTH = {"Newsstand":3.4,"Atlas":1.07,"Sunpop":1.14}
const DEPTH = {"Newsstand":1.90,"Atlas":.90,"Sunpop":.90}
const HEIGHT = {"Newsstand":2.89,"Atlas":1.88,"Sunpop":1.99}

static func area(site):
    var size=Vector2(WIDTH[site[0]],DEPTH[site[0]])
    if int(absf(site[2]))%180==90: size=Vector2(size.y,size.x)
    return Rect2(site[1]-size*.5,size)

static func counter(id):
    var site=SITES[id]
    return site[1]+Vector2.DOWN.rotated(-deg_to_rad(site[2]))*(DEPTH[site[0]]*.5+1.18)

static func footprints():
    var footprints_list=SITES.values().map(area)
    var front=WORKS.data.front
    for stock in [WORKS.data.cart,WORKS.data.empties,WORKS.data.bin]:
        var centre=Vector2(front[0]-stock[0],front[1]-stock[1])
        var size=Vector2(stock[2],stock[3])
        footprints_list.append(Rect2(centre-size*.5,size))
    return footprints_list

static func reserve(grid,area_id):
    for footprint:Rect2 in footprints():
        if not area_id.has_point(footprint.get_center()): continue
        var rect=footprint.grow(.42)
        var low=Vector2i((rect.position/grid.cell_size).ceil())
        var high=Vector2i((rect.end/grid.cell_size).floor())
        grid.fill_solid_region(Rect2i(low,high-low+Vector2i.ONE).intersection(grid.region),true)

static func restore_foot(nav,at):
    # Only migrate cells this kit actually reserved. Old café and mission anchors
    # can legitimately stand inside purpose-built, otherwise unwalkable counters.
    for rect:Rect2 in footprints():
        var footprint=rect.grow(.42)
        if not footprint.grow(.71).has_point(at):continue
        var district=nav.levels.walk.region_at(at)
        var step=nav.levels.walk.grid(district,0).cell_size
        if footprint.has_point((at/step).round()*step) and not nav.clear(at):
            return nav.restore_point(at)
    return at

static func title(id):
    return {"Newsstand":"Harbour news kiosk","Sunpop":"Sunpop drinks","Atlas":"Atlas Daily"}[SITES[id][0]]

static func words(id,story):
    if SITES[id][0]=="Sunpop":
        return "Orange cream soda. A dollar turns the coin slide." if story.balance>0 else "The coin slide takes a dollar. Your pocket is empty."
    if story.phase=="safe" and story.carbon_filed and not story.docket_corrected:
        return "LATE EDITION   •   Records opens an inquiry into an unscheduled pickup at Fountain Quay."
    if story.phase=="safe": return "EVENING EDITION   •   Harbour's evening trains are running. The Records night desk has opened."
    if story.shift_passed: return "LATE EDITION   •   The public shift is over. Dispatch will still take a collection docket at the loading doors."
    return "STAFF NOTICES   •   Dispatch returns a dollar for every lunch tray brought back from the Records café."
