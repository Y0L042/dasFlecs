options gen2
require flecs/flecs_boost       // run with: daslang -load_module <dasFlecs> this.das

struct Position {
    x : float
    y : float
}

struct Velocity {
    x : float
    y : float
}

[export]
def main() {
    var world = FlecsWorld()                    // ecs_init()
    let bob = world.entity("Bob").set(Position(x = 0.0, y = 0.0)).set(Velocity(x = 1.0, y = 2.0))

    // typed block = query: Position read-write (var), Velocity read-only
    ecs_system(world, "Move", EcsOnUpdate) $(var p : Position; v : Velocity) {
        p.x += v.x
        p.y += v.y
    }

    world.progress()                            // run every system once
    world.progress()
    let p = bob.get(type<Position>)
    print("Bob is at {p.x}, {p.y}\n")
    world.fini()                                // ecs_fini + drop cached queries
}

// Output:
// Bob is at 2, 4
