options gen2
require flecs/flecs_boost

struct Health {
    hp : int
}

struct Enemy {}     // empty struct = tag

[export]
def main() {
    var world = FlecsWorld()
    let e = world.entity("Orc").set(Health(hp = 10)).add(type<Enemy>)

    e.get_mut(type<Health>).hp -= 3         // write in place, no OnSet
    e.ensure(type<Health>).hp += 1          // adds the component if missing
    e.modified(type<Health>)                // now emit OnSet for the in-place change
    print("{e.name()}: hp {e.get(type<Health>).hp}, enemy {e.has(type<Enemy>)}\n")
    print("type: {e.type_str()}\n")

    e.remove(type<Enemy>)
    e.disable()                             // skipped by queries until enable()
    print("enemy {e.has(type<Enemy>)}, enabled {e.enabled()}\n")

    e.destruct()                            // delete the entity
    print("alive {e.is_alive()}\n")
    world.fini()
}

// Output:
// Orc: hp 8, enemy true
// type: Health, Enemy, (Identifier,Name)
// enemy false, enabled false
// alive false
