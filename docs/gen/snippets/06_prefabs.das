options gen2
require flecs/flecs_boost

struct Attack {
    value : float
}

struct Defense {
    value : float
}

[export]
def main() {
    var world = FlecsWorld()
    // Defense is shared with instances instead of copied
    world.component(type<Defense>).entity().add(EcsOnInstantiate, EcsInherit)

    let ship = world.prefab("SpaceShip").set(Attack(value = 50.0)).set(Defense(value = 25.0))
    let inst = world.entity("my_ship").is_a(ship)

    // Attack was copied (owned), Defense is inherited (shared with the prefab)
    print("attack {inst.get(type<Attack>).value}, owns {inst.owns(type<Attack>)}\n")
    print("defense {inst.get(type<Defense>).value}, owns {inst.owns(type<Defense>)}\n")

    // queries skip prefabs; world.count() doesn't (it counts tables, prefab included)
    ecs_query(world) $(e : FlecsEntity; a : Attack) {
        print("query matched {e.name()}
")
    }
    print("world.count: {world.count(type<Attack>)}
")
    world.fini()
}

// Output:
// attack 50, owns true
// defense 25, owns false
// query matched my_ship
// world.count: 2
