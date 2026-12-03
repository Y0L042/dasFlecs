options gen2
require flecs/flecs_boost

struct Position {
    x : float
}

var g_log : array<string>       // system bodies are lambdas: keep state at module level

[export]
def main() {
    var world = FlecsWorld()
    world.entity("e").set(Position(x = 0.0))

    // systems run in phase order (OnLoad .. OnStore), then in declaration order
    ecs_system(world.system("Print").kind(EcsPostUpdate)) $(p : Position) {
        g_log |> push("print {p.x}")
    }
    ecs_system(world, "Move", EcsOnUpdate) $(it : ecs_iter_t const?; var p : Position) {
        p.x += it.delta_time            // it: the iterator (delta_time, world, ...)
    }
    // kind(0ul): not in the pipeline, runs only when you call run()
    let manual = ecs_system(world.system("Manual").kind(0ul)) $(p : Position) {
        g_log |> push("manual")
    }

    world.progress(0.5)
    world.progress(0.5)
    manual.run()
    for (line in g_log) {
        print("{line}\n")
    }
    world.fini()
}

// Output:
// print 0.5
// print 1
// manual
