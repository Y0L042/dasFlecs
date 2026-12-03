options gen2
require flecs/flecs_boost

struct Gravity {
    value : float
}

struct Position {
    x : float
    y : float
}

[export]
def main() {
    var world = FlecsWorld()

    // singleton: one value stored on the world itself
    world.set(Gravity(value = 9.8))
    world.get_mut(type<Gravity>).value = 1.6
    print("gravity {world.get(type<Gravity>).value}\n")

    // scope: entities created inside become children of `level`
    let level = world.entity("level")
    world.scope(level) {
        world.entity("a").set(Position())
        world.entity("b").set(Position())
    }
    print("{world.count(type<Position>)} entities with Position\n")
    world.each(type<Position>) $(e) {
        print("  {e.path()}\n")
    }
    print("lookup: {world.lookup("level.b").name()}\n")
    world.fini()
}

// Output:
// gravity 1.6
// 2 entities with Position
//   level.a
//   level.b
// lookup: b
