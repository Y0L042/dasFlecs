options gen2
require flecs/flecs_boost

struct Health {
    hp : int
}

var g_log : array<string>

[export]
def main() {
    var world = FlecsWorld()

    // runs right after Health is set (set, ensure + modified, ...)
    ecs_observer(world, EcsOnSet) $(e : FlecsEntity; h : Health) {
        g_log |> push("{e.name()} hp = {h.hp}")
    }
    // the builder form: several events, read which one fired from `it`
    ecs_observer(world.observer().event(EcsOnAdd).event(EcsOnRemove)) $(it : ecs_iter_t const?; e : FlecsEntity; h : Health) {
        g_log |> push("{e.name()} {it.event == EcsOnAdd ? "got" : "lost"} Health")
    }
    let e = world.entity("hero").set(Health(hp = 10))

    // custom event: any entity can be an event. An entity event is observed
    // with an (Any, src = entity) term; e.emit(event) fires it
    let hit = world.entity("Hit")
    world.observer().event(hit).with_(EcsAny).src(e).iter() @(it : ecs_iter_t const?) {
        g_log |> push("{e.name()} was hit")     // e: captured by copy
    }
    e.emit(hit)
    e.remove(type<Health>)
    for (line in g_log) {
        print("{line}\n")
    }
    world.fini()
}

// Output:
// hero got Health
// hero hp = 10
// hero was hit
// hero lost Health
