extends RefCounted

const PLAN = preload("res://records/harbour_gardens.json")
const STOCK = preload("res://records/harbour_garden_stock.glb")
const FINISH = preload("res://records/harbour_botanicals.tres")

# Ground grilles sit flush and only the trunk needs clearance. The elevated
# trees grow in bowls. Troughs sit outboard and baskets hang above head height.
static func reserve(grid: AStarGrid2D, bounds: Rect2, level: int):
    if level>1: return
    var step=grid.cell_size.x
    for block in PLAN.data.values():
        for tree in block.get("trees",[]):
            var terrace=tree[0]=="TerraceCarob"
            var at=Vector2(tree[1],tree[3])
            if level!=int(terrace) or not bounds.has_point(at): continue
            var radius=(.87 if terrace else .36)*tree[5]+.32
            var centre=Vector2i((at/step).round())
            var n=ceili(radius/step)+1
            for z in range(-n,n+1):
                for x in range(-n,n+1):
                    var cell=centre+Vector2i(x,z)
                    if grid.is_in_boundsv(cell) and (Vector2(cell)*step).distance_squared_to(at)<=radius*radius:
                        grid.set_point_solid(cell)

# The district bake keeps one material and one imported LOD chain per street.
static func install(world):
    var stock=STOCK.instantiate()
    for patch in stock.get_children():
        var block=PLAN.data[String(patch.name)]
        var parent=world.harbour
        if block.has("parent"):
            parent=world.harbour.get_node(NodePath(block.parent))
        var at=patch.transform
        patch.owner=null
        stock.remove_child(patch)
        parent.add_child(patch)
        patch.global_transform=at
        patch.lod_bias=.24
        patch.material_override=FINISH
    stock.free()
