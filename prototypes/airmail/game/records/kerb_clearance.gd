extends RefCounted

const PLAN=preload("res://records/harbour_plan.json")

# The narrow pavement grid describes a person's centre. A porter taking a
# detour needs room for its overhang, or it can deadlock with a yielding car.
static func wide_cells(grid,radius):
    var result=[]
    var civic=PLAN.data.regions[0]
    var origin=Vector2i((Vector2(civic.bounds[0],civic.bounds[1])/grid.cell_size).round())
    if grid.region.position!=origin: return result
    var crossings=[]
    for c in PLAN.data.crossings:
        if c.width<=radius*2.: continue
        var size=Vector2(c.span+2.*(radius+grid.cell_size.x),c.width-2.*radius)
        if c.axis=="z": size=Vector2(size.y,size.x)
        crossings.append(Rect2(Vector2(c.at[0],c.at[1])-size*.5,size))
    var plots=[]
    var bounds=Rect2(Vector2(grid.region.position)*grid.cell_size,Vector2(grid.region.size)*grid.cell_size)
    for raw in PLAN.data.paving.plots:
        var plot=Rect2(raw[0],raw[1],raw[2],raw[3])
        if bounds.intersects(plot): plots.append(plot)
    for plot in plots:
        var band=radius*2.
        var outer=plot.grow(radius)
        var size=outer.size
        var strips=[Rect2(outer.position,Vector2(size.x,band)),Rect2(outer.position+Vector2(0,size.y-band),Vector2(size.x,band)),
            Rect2(outer.position,Vector2(band,size.y)),Rect2(outer.position+Vector2(size.x-band,0),Vector2(band,size.y))]
        for strip in strips:
            var lo=Vector2i((strip.position/grid.cell_size).ceil())
            var hi=Vector2i((strip.end/grid.cell_size).floor())+Vector2i.ONE
            var cells=Rect2i(lo,hi-lo).intersection(grid.region)
            for y in range(cells.position.y,cells.end.y):
                for x in range(cells.position.x,cells.end.x):
                    var cell=Vector2i(x,y)
                    if grid.is_point_solid(cell): continue
                    var p=Vector2(cell)*grid.cell_size
                    if crossings.any(func(c):return c.has_point(p)): continue
                    for normal in [Vector2.UP,Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT]:
                        if not plots.any(func(box):return box.has_point(p+normal*radius)):
                            result.append(cell)
                            break
    return result
