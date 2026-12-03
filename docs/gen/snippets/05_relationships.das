options gen2
require flecs/flecs_boost

[export]
def main() {
    var world = FlecsWorld()
    let likes = world.entity("Likes")
    let alice = world.entity("Alice")
    let bob = world.entity("Bob").add(likes, alice)     // pair (Likes, Alice)

    print("bob likes alice: {bob.has(likes, alice)}\n")
    print("bob likes: {bob.target(likes).name()}\n")

    // ChildOf is a built-in relationship: child_of(p) == add(EcsChildOf, p)
    let ship = world.entity("Ship")
    let engine = world.entity("Engine").child_of(ship)
    world.entity("Cockpit").child_of(ship)
    print("{engine.path()}, parent {engine.parent().name()}\n")
    ship.children() $(c) {
        print("  child {c.name()}\n")
    }

    // wildcard: every entity that likes anything
    var q = world.query_builder().with_(likes, EcsWildcard).build()
    q.each() $(e) {
        print("{e.name()} likes something\n")
    }
    q.destruct()
    world.fini()
}

// Output:
// bob likes alice: true
// bob likes: Alice
// Ship.Engine, parent Ship
//   child Engine
//   child Cockpit
// Bob likes something
