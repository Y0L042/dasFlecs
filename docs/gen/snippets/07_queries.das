options gen2
require flecs/flecs_boost

struct Position {
    x : float
    y : float
}

struct Velocity {
    x : float
    y : float
}

struct Frozen {}

[export]
def main() {
    var world = FlecsWorld()
    world.entity("a").set(Position(x = 1.0)).set(Velocity(x = 1.0))
    world.entity("b").set(Position(x = 5.0))
    world.entity("c").set(Position(x = 9.0)).set(Velocity(x = 1.0)).add(type<Frozen>)

    // typed block: one call per entity (table by table, so not in creation order). `v : Velocity?` is optional (null if missing)
    ecs_query(world) $ [REQUIRE_NOT(Frozen)] (e : FlecsEntity; var p : Position; v : Velocity?) {
        if (v != null) {
            p.x += v.x
        }
        print("{e.name()}: {p.x}\n")
    }

    // stop at the first entity whose block returns true
    let found = ecs_find_query(world) $(p : Position) { return p.x > 4.0; }
    print("found: {found}\n")

    // builder: a query object you keep, then iterate with ecs_each or q.each
    var q = world.query_builder().with_(type<Position>).with_(type<Frozen>).build()
    ecs_each(q) $(e : FlecsEntity; p : Position) {
        print("frozen {e.name()} at {p.x}\n")
    }
    print("{q.count()} frozen\n")
    q.destruct()
    world.fini()
}

// Output:
// b: 5
// a: 2
// found: true
// frozen c at 9
// 1 frozen
