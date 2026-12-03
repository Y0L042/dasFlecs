options gen2
require flecs/flecs_boost

enum Faction {
    Red
    Blue
}

[ecs_component]                 // members are registered with flecs reflection
struct Unit {
    name : string
    faction : Faction
    pos : float2
}

var g_sets = 0                  // callbacks capture by copy: keep state at module level

[export]
def main() {
    var world = FlecsWorld()
    world.component(type<Unit>).on_set() @(it : ecs_iter_t const?) {
        g_sets += it.count
    }
    let e = world.entity("u1").set(Unit(name = "archer", faction = Faction.Blue, pos = float2(1, 2)))
    print("{e.to_json()}\n")
    print("on_set ran {g_sets} time(s)\n")
    world.fini()
}

// Output:
// {"name":"u1", "components":{"Unit":{"name":"archer", "faction":"Blue", "pos":[1, 2]}}}
// on_set ran 1 time(s)
