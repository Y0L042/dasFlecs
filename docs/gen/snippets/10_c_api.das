options gen2
require flecs/flecs_boost

struct Position {
    x : float
    y : float
}

[export]
def main() {
    var world = ecs_init()
    ecs_id(world, type<Position>)                   // ECS_COMPONENT: register before "Position" is parsed
    let e = ecs_entity(world, "e")
    ecs_set(world, e, Position(x = 1.0, y = 2.0))
    print("has: {ecs_has(world, e, type<Position>)}\n")

    var q = ecs_query_expr(world, "Position")       // flecs query language
    ecs_query_each(world, q) $(it) {                // once per table
        ecs_field_view(it, type<Position>, 0) $(var arr) {
            for (i in range(it.count)) {
                arr[i].x += 10.0
                print("{ecs_get_name(world, ecs_iter_entity(it, i))}: {arr[i].x}\n")
            }
        }
    }
    ecs_query_fini(q)
    flecs_fini(world)                               // ecs_fini + forget this world's cached ids
}

// Output:
// has: true
// e: 11
