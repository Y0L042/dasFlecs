options gen2

// Hand-written content of docs/cheatsheet.html: the order of the explained sections, their
// prose, which functions each one lists, and comments where the source has none.
//
// gen_cheatsheet.das fills in the signatures by reflecting the built modules, and takes
// function comments from the `//!` doc comments in dasFlecs/flecs/*.das. A comment given
// here replaces the doc comment. Generation fails when:
//   - a public function of flecs_cpp or flecs_helpers is in no section (and not in `skipped`)
//   - an entry names a function, overload, macro or annotation that no longer exists
//   - a listed function has no comment, here or in the source
//   - a function of the generated `flecs` module has no header entry and no `bridge_comment`
//
// Entry names: "name" (all overloads), "name/N" (the overload with N arguments, not counting
// `self`), "Class`method" for methods of the flecs_cpp structs.
// Text: `code` and **bold** are formatted. daslang strings interpolate {...}: write \{ \}.

module cheatsheet_notes shared public

require strings

enum ItemKind {
    Heading
    Function
    Form
}

struct Item {
    kind : ItemKind
    name : string           // Function: entry name. Form: macro or annotation to check ("" = none)
    code : string           // Form: the code shown
    comment : string
}

struct Section {
    id : string
    title : string
    palette : string        // grey, red, green, teal, blue, yellow, purple, orange, plain
    right : bool            // right column
    intro : array<string>   // paragraphs
    bullets : array<string>
    snippet : string        // file in docs/gen/snippets, "" = none
    items : array<Item>
}

def head(var s : Section; text : string) {
    s.items |> push(Item(kind = ItemKind.Heading, comment = text))
}

def fn(var s : Section; name : string; comment : string = "") {
    s.items |> push(Item(kind = ItemKind.Function, name = name, comment = comment))
}

def form(var s : Section; code, comment : string) {
    s.items |> push(Item(kind = ItemKind.Form, code = code, comment = comment))
}

// a form whose macro or annotation name is checked against flecs_macros
def checked_form(var s : Section; macro_name, code, comment : string) {
    s.items |> push(Item(kind = ItemKind.Form, name = macro_name, code = code, comment = comment))
}

// ── explained sections ──────────────────────────────────────────────────────────

def private sec_start() : Section {
    var s = Section(id = "start", title = "getting started", palette = "grey", snippet = "01_start.das")
    s.intro <- [
        "flecs is an Entity Component System. **Entities** are 64-bit ids. **Components** are plain structs stored on entities. **Queries** find every entity that has a given set of components, and **systems** are queries with a function that `world.progress()` runs every frame.",
        "dasFlecs has three layers, and they mix freely: the C++-style classes (`FlecsWorld`, `FlecsEntity`, the builders), the typed-block macros (`ecs_query`, `ecs_system`, `ecs_observer`), and the C API with typed helpers named after the C macros (`ecs_set`, `ecs_get`). Use `world.c_ptr()` and `e.id` to drop down a layer.",
        "Any daslang struct can be a component. It is registered with flecs the first time it is used, under the struct's name (`\"Position\"`). An empty struct is a tag."
    ]
    s |> head("world lifetime")
    s |> form("var world = FlecsWorld()", "creates a world (ecs_init)")
    s |> fn("FlecsWorld`progress")
    s |> fn("FlecsWorld`fini")
    s |> fn("FlecsWorld`c_ptr")
    s |> fn("FlecsWorld`is_valid", "the handle has a world")
    s |> form("FlecsWorld(world = w)", "wraps an existing ecs_world_t?")
    s |> head("handles")
    s |> form("e.id", "the ecs_entity_t of a FlecsEntity (also comp.id, sys.id)")
    s |> fn("flecs_entity", "a FlecsEntity for an id; same as FlecsEntity(world = w, id = e)")
    return <- s
}

def private sec_world() : Section {
    var s = Section(id = "world", title = "world", palette = "grey", snippet = "02_world.das")
    s.intro <- [
        "The world owns every entity, component, query and system. Entities are found by name or by path: `world.entity(\"a.b\")` returns the entity `b` under `a`, creating both if needed.",
        "A **singleton** is a component set on the component's own entity, so there is one value per world (game settings, input state, time). Queries reach it with the `$` source in the query language: `Gravity($)`."
    ]
    s |> head("entities")
    s |> fn("FlecsWorld`entity")
    s |> fn("FlecsWorld`lookup")
    s |> fn("FlecsWorld`children")
    s |> fn("FlecsWorld`scope")
    s |> fn("FlecsWorld`count")
    s |> fn("FlecsWorld`each")
    s |> head("singletons")
    s |> fn("FlecsWorld`set")
    s |> fn("FlecsWorld`get")
    s |> fn("FlecsWorld`get_mut", "mutable singleton TT, null if not set; call modified() after changing it")
    s |> fn("FlecsWorld`ensure", "mutable singleton TT, added if missing")
    s |> fn("FlecsWorld`modified", "signals that singleton TT changed, triggering OnSet")
    s |> fn("FlecsWorld`has", "singleton TT is set")
    s |> fn("FlecsWorld`remove", "removes singleton TT")
    s |> fn("FlecsWorld`singleton")
    s |> head("modules")
    s |> fn("FlecsWorld`import")
    s |> fn("FlecsWorld`module_")
    s |> form("ecs_import_FlecsUnits(world.c_ptr())", "imports a flecs addon (ECS_IMPORT(world, FlecsUnits)); ecs_init doesn't import units, stats, metrics or alerts")
    return <- s
}

def private sec_entities() : Section {
    var s = Section(id = "entities", title = "entities", palette = "red", snippet = "03_entities.das")
    s.intro <- [
        "A `FlecsEntity` is a handle: a world pointer and an id. Copies are cheap and refer to the same entity. Methods that change the entity return it, so calls chain: `world.entity(\"Bob\").set(Position()).add(type<Walking>)`.",
        "`get()` returns a read-only pointer, or null when the component is missing. The pointer is valid until the entity's set of components changes. Writing through `get_mut()` or `ensure()` doesn't notify observers: call `modified()` afterwards, or use `set()`.",
        "`has()` is true for components inherited from a prefab; `owns()` only for the entity's own."
    ]
    s |> head("components and tags")
    s |> fn("FlecsEntity`set/1")
    s |> fn("FlecsEntity`get/1")
    s |> fn("FlecsEntity`get_mut")
    s |> fn("FlecsEntity`ensure")
    s |> fn("FlecsEntity`modified")
    s |> fn("FlecsEntity`add/1")
    s |> fn("FlecsEntity`remove/1", "removes a component, tag or id")
    s |> fn("FlecsEntity`has/1")
    s |> fn("FlecsEntity`owns/1")
    s |> fn("FlecsEntity`clear")
    s |> head("names and paths")
    s |> fn("FlecsEntity`name", "the entity's name, \"\" if it has none")
    s |> fn("FlecsEntity`set_name", "sets the name (unique among siblings)")
    s |> fn("FlecsEntity`path")
    s |> fn("FlecsEntity`lookup")
    s |> fn("FlecsEntity`symbol", "the symbol name (component entities: the C/das type name)")
    s |> fn("FlecsEntity`type_str")
    s |> fn("FlecsEntity`each_id")
    s |> head("lifetime")
    s |> fn("FlecsEntity`is_valid")
    s |> fn("FlecsEntity`is_alive", "the entity exists (not deleted)")
    s |> fn("FlecsEntity`destruct")
    s |> fn("FlecsEntity`enable", "enables a disabled entity")
    s |> fn("FlecsEntity`disable", "adds EcsDisabled: queries skip the entity")
    s |> fn("FlecsEntity`enabled", "the entity doesn't have EcsDisabled")
    s |> fn("FlecsEntity`get_world")
    s |> head("serialization (needs reflection, see components)")
    s |> fn("FlecsEntity`to_json", "the entity as JSON: name, tags, pairs and reflected components")
    s |> fn("FlecsEntity`from_json", "sets components from JSON")
    return <- s
}

def private sec_components() : Section {
    var s = Section(id = "components", title = "components and reflection", palette = "green", snippet = "04_components.das")
    s.intro <- [
        "A component is an entity too: `world.component(type<T>)` returns it, registering `T` if needed. The classes and helpers register on first use. Code that names a component in a query **string** (`\"Position, Velocity\"`) must register it first, with `ecs_id(world, type<T>)` or any helper, the same as `ECS_COMPONENT` in C.",
        "flecs sees a struct as raw bytes until it knows its members. With members, JSON, `ecs_ptr_to_expr`, flecs scripts and the explorer can show and edit the values. `[ecs_component]` registers them automatically; `comp.member()` does it by hand.",
        "**Hooks** are per-component callbacks: `on_add`, `on_set` and `on_remove` run before any observer, `on_validate` can reject a value. A component has at most one of each."
    ]
    s.bullets <- [
        "`[ecs_component]` member types: `bool`, integers, `float`, `double`, `string`, enums, nested `[ecs_component]` structs, `float2/3/4`, `int2/3/4`, and fixed arrays of these.",
        "Pointers, dynamic arrays, tables, lambdas and tuples are a compile error. A `uint64` field shows as `u64` (daslang drops the `ecs_entity_t` alias)."
    ]
    s |> head("registering")
    s |> checked_form("ecs_component", "[ecs_component] struct T \{ ... \}", "registers T's members on first use (enums with their constants)")
    s |> fn("FlecsWorld`component")
    s |> fn("ecs_id")
    s |> fn("ecs_component_name")
    s |> fn("ecs_component_register")
    s |> head("reflection by hand")
    s |> fn("FlecsComponent`member")
    s |> fn("FlecsComponent`constant")
    s |> fn("FlecsComponent`entity", "the component's entity, for add(EcsOnInstantiate, EcsInherit) and other traits")
    s |> head("hooks")
    s |> fn("FlecsComponent`on_add")
    s |> fn("FlecsComponent`on_set")
    s |> fn("FlecsComponent`on_remove")
    s |> fn("FlecsComponent`on_validate")
    return <- s
}

def private sec_relationships() : Section {
    var s = Section(id = "relationships", title = "relationships and hierarchies", palette = "teal", snippet = "05_relationships.das")
    s.intro <- [
        "A **pair** `(Relationship, Target)` is added to an entity like a component: `bob.add(likes, alice)` adds `(Likes, Alice)`. Both halves are entities, so an entity can have many pairs with the same relationship. A pair can hold data: `e.set(Distance(km = 5.0), city)` stores a `Distance` on `(Distance, city)`.",
        "Built-in relationships: `EcsChildOf` makes a hierarchy (deleting the parent deletes its children, names are unique per parent), `EcsIsA` makes inheritance (prefabs), `EcsDependsOn` orders pipeline phases. Traits are tags on the relationship entity: `likes.add(EcsExclusive)` allows one target, also `EcsSymmetric`, `EcsTransitive`, `EcsReflexive`, `EcsTraversable`.",
        "In queries, `EcsWildcard` (`*`) matches every target and yields one result per pair; `EcsAny` (`_`) matches once."
    ]
    s |> head("pairs")
    s |> fn("FlecsEntity`add/2")
    s |> fn("FlecsEntity`remove/2", "removes the pair (rel, tgt)")
    s |> fn("FlecsEntity`has/2", "has the pair (rel, tgt), owned or inherited")
    s |> fn("FlecsEntity`owns/2", "has the pair (rel, tgt) itself")
    s |> fn("FlecsEntity`set/2")
    s |> fn("FlecsEntity`get/2")
    s |> fn("FlecsEntity`set_second")
    s |> fn("FlecsEntity`get_second")
    s |> fn("FlecsEntity`target")
    s |> fn("FlecsEntity`depends_on")
    s |> head("hierarchies")
    s |> fn("FlecsEntity`child_of")
    s |> fn("FlecsEntity`set_parent")
    s |> fn("FlecsEntity`parent")
    s |> fn("FlecsEntity`children")
    s |> fn("FlecsEntity`children_recursive")
    s |> fn("FlecsEntity`children_array", "direct children as an array")
    s |> head("built-in ids")
    s |> form("EcsChildOf EcsIsA EcsDependsOn", "relationships")
    s |> form("EcsWildcard EcsAny EcsThis EcsVariable", "query wildcards and variables")
    s |> form("EcsExclusive EcsSymmetric EcsTransitive EcsReflexive", "relationship traits (add to the relationship)")
    s |> form("EcsTraversable EcsAcyclic EcsCanToggle EcsSparse", "more traits")
    s |> form("(EcsWith, B)", "on component A: adding A also adds B")
    s |> form("EcsOnInstantiate + EcsCopy/EcsInherit/EcsDontInherit", "what instances do with a component")
    s |> form("EcsOnDelete EcsOnDeleteTarget + EcsRemove/EcsDelete/EcsPanic", "cleanup policies")
    s |> form("EcsPrefab EcsDisabled EcsModule EcsFlecs EcsWorld", "built-in tags and entities")
    return <- s
}

def private sec_prefabs() : Section {
    var s = Section(id = "prefabs", title = "prefabs", palette = "orange", snippet = "06_prefabs.das")
    s.intro <- [
        "A prefab is a template entity. It has the `EcsPrefab` tag, so queries skip it. `e.is_a(prefab)` makes `e` an instance: it gets the prefab's components, and the prefab's children are created as children of `e`. Prefabs can inherit from prefabs.",
        "By default each instance gets its own copy of every component (`(EcsOnInstantiate, EcsCopy)`). Add `(EcsOnInstantiate, EcsInherit)` to a component to share the prefab's value instead: `has()` is true, `owns()` false, and changing the prefab changes every instance. `auto_override` asks for a copy even for an inherited component."
    ]
    s |> fn("FlecsWorld`prefab")
    s |> fn("FlecsEntity`is_a")
    s |> fn("FlecsEntity`auto_override")
    s |> fn("FlecsEntity`set_auto_override")
    s |> form("world.component(type<T>).entity().add(EcsOnInstantiate, EcsInherit)", "instances share the prefab's T")
    s |> form("query_builder()...query_flags(EcsQueryMatchPrefab)", "a query that also matches prefabs")
    return <- s
}

def private sec_queries() : Section {
    var s = Section(id = "queries", title = "queries", palette = "blue", right = true, snippet = "07_queries.das")
    s.intro <- [
        "The typed-block macros turn the block's arguments into the query, and run the body once per matched entity with each argument bound to that entity's value. `return` moves to the next entity. There are no field indices or casts to write.",
        "`ecs_query` and `ecs_find_query` build their query the first time a call site runs (per world) and keep it; `world.fini()` / `flecs_fini` free them. Pass a `\"key\"` to share one query between call sites. For a query you keep yourself, use the builder and iterate it with `ecs_each(q)`."
    ]
    s.bullets <- [
        "`p : T` read-only term; `var p : T` read-write term; `p : T?` optional term, null when missing.",
        "`e : FlecsEntity` or `e : ecs_entity_t` binds the entity; `it : ecs_iter_t const?` binds the iterator (delta_time, world, event, ...). Neither adds a term.",
        "Query language: `Position, [in] Velocity` · `!Frozen` (not) · `?Velocity` (optional) · `A || B` (or) · `(Likes, *)` · `(Likes, $who)` (variable) · `Mass(up)` (from parent) · `Mass(cascade)` · `Gravity($)` (singleton) · `Position(Game)` (fixed source)."
    ]
    s |> head("typed blocks")
    s |> checked_form("ecs_query", "ecs_query(world) $(e : FlecsEntity; var p : P; v : V?) \{ ... \}", "runs the body per matched entity")
    s |> checked_form("ecs_query", "ecs_query(world, \"key\") $(...) \{ ... \}", "shares one cached query between call sites")
    s |> checked_form("ecs_query", "ecs_query(world, qb) $(...) \{ ... \}", "extra terms from a builder, placed before the block's")
    s |> checked_form("ecs_find_query", "ecs_find_query(world) $(...) \{ return cond; \}", "true at the first entity whose body returns true")
    s |> checked_form("ecs_each", "ecs_each(q) $(e : FlecsEntity; var p : P) \{ ... \}", "typed iteration of a FlecsQuery or ecs_query_t? built elsewhere")
    s |> head("block annotations: ecs_query(world) $ [CACHED, REQUIRE(Enemy)] (...) \{ \}")
    s |> checked_form("CACHED", "[CACHED]", "cached query: faster to iterate, slower to create")
    s |> checked_form("REQUIRE", "[REQUIRE(T, ...)]", "entity must also have T (no binding)")
    s |> checked_form("REQUIRE_NOT", "[REQUIRE_NOT(T, ...)]", "entity must not have T")
    s |> checked_form("UP", "[UP(arg)]", "arg is read from the nearest ancestor (ChildOf) that has it")
    s |> checked_form("SELF_UP", "[SELF_UP(arg)]", "arg from the entity itself, else from an ancestor")
    s |> checked_form("CASCADE", "[CASCADE(arg)]", "like UP, and parents are iterated before children")
    s |> checked_form("CASCADE_DESC", "[CASCADE_DESC(arg)]", "like CASCADE, children before parents")
    s |> head("building a query")
    s |> fn("FlecsWorld`query_builder", "a query builder (flecs::query_builder)")
    s |> fn("FlecsWorld`query")
    s |> fn("FlecsQueryBuilder`with_")
    s |> fn("FlecsQueryBuilder`without")
    s |> fn("FlecsQueryBuilder`term_at")
    s |> fn("FlecsQueryBuilder`in_")
    s |> fn("FlecsQueryBuilder`out")
    s |> fn("FlecsQueryBuilder`inout")
    s |> fn("FlecsQueryBuilder`inout_none")
    s |> fn("FlecsQueryBuilder`optional")
    s |> fn("FlecsQueryBuilder`not_")
    s |> fn("FlecsQueryBuilder`or_")
    s |> fn("FlecsQueryBuilder`and_")
    s |> fn("FlecsQueryBuilder`src")
    s |> fn("FlecsQueryBuilder`second")
    s |> fn("FlecsQueryBuilder`self_")
    s |> fn("FlecsQueryBuilder`up")
    s |> fn("FlecsQueryBuilder`cascade")
    s |> fn("FlecsQueryBuilder`desc")
    s |> fn("FlecsQueryBuilder`trav")
    s |> fn("FlecsQueryBuilder`expr")
    s |> fn("FlecsQueryBuilder`cached")
    s |> fn("FlecsQueryBuilder`cache_kind")
    s |> fn("FlecsQueryBuilder`detect_changes")
    s |> fn("FlecsQueryBuilder`query_flags")
    s |> fn("FlecsQueryBuilder`order_by")
    s |> fn("FlecsQueryBuilder`group_by")
    s |> fn("FlecsQueryBuilder`build")
    s |> head("using a query")
    s |> fn("FlecsQuery`each")
    s |> fn("FlecsQuery`run")
    s |> fn("FlecsQuery`iter")
    s |> fn("FlecsQuery`count")
    s |> fn("FlecsQuery`first")
    s |> fn("FlecsQuery`is_true")
    s |> fn("FlecsQuery`changed")
    s |> fn("FlecsQuery`find_var")
    s |> fn("FlecsQuery`to_json", "the query's results as JSON")
    s |> fn("FlecsQuery`is_valid", "the query was built")
    s |> fn("FlecsQuery`destruct")
    return <- s
}

def private sec_systems() : Section {
    var s = Section(id = "systems", title = "systems", palette = "yellow", right = true, snippet = "08_systems.das")
    s.intro <- [
        "A system is a query plus a function. `world.progress()` runs every system once, phase by phase: `EcsOnLoad`, `EcsPostLoad`, `EcsPreUpdate`, `EcsOnUpdate`, `EcsOnValidate`, `EcsPostUpdate`, `EcsPreStore`, `EcsOnStore`. Within a phase, systems run in the order they were created. A custom phase is an entity with `EcsPhase` that `depends_on()` another phase.",
        "The typed-block form runs its body per entity. With the builder, `iter()` takes a lambda that runs once per matched table (loop over `it.count` and read fields with `ecs_field_view`), and `run()` takes one that iterates the query itself.",
        "System bodies are **lambdas**: they run later, so the locals they use are copied when the system is created. Keep state that systems change at module level, or behind a pointer. Callbacks run on the thread that calls `progress()`; dasFlecs systems are single-threaded."
    ]
    s |> head("typed blocks")
    s |> checked_form("ecs_system", "ecs_system(world, \"Name\", EcsOnUpdate) $(var p : P; v : V) \{ ... \}", "a system in a phase, body per entity; returns FlecsSystem")
    s |> checked_form("ecs_system", "ecs_system(sb) $(it : ecs_iter_t const?; ...) \{ ... \}", "a system from a builder (kind, interval, extra terms)")
    s |> head("builder (term methods as on qb: with_, in_, up, ...)")
    s |> fn("FlecsWorld`system")
    s |> fn("FlecsSystemBuilder`kind")
    s |> fn("FlecsSystemBuilder`interval")
    s |> fn("FlecsSystemBuilder`rate")
    s |> fn("FlecsSystemBuilder`tick_source", "run when this timer or rate filter entity ticks")
    s |> fn("FlecsSystemBuilder`immediate")
    s |> fn("FlecsSystemBuilder`ctx")
    s |> fn("FlecsSystemBuilder`iter")
    s |> fn("FlecsSystemBuilder`run")
    s |> head("the system")
    s |> fn("FlecsSystem`run")
    s |> fn("FlecsSystem`enable", "puts the system back in the pipeline")
    s |> fn("FlecsSystem`disable", "keeps the system out of the pipeline until enable()")
    s |> fn("FlecsSystem`interval", "changes the interval, in seconds")
    s |> fn("FlecsSystem`get_interval", "the interval, in seconds (0 = every frame)")
    s |> fn("FlecsSystem`entity", "the system's entity")
    s |> head("frame time")
    s |> fn("FlecsWorld`set_target_fps", "progress() sleeps to cap the frame rate")
    s |> fn("FlecsWorld`delta_time", "the delta time of the last frame, in seconds")
    s |> fn("FlecsWorld`quit", "makes the next progress() return false")
    s |> fn("FlecsWorld`should_quit", "quit() was called")
    return <- s
}

def private sec_observers() : Section {
    var s = Section(id = "observers", title = "observers and events", palette = "purple", right = true, snippet = "09_observers.das")
    s.intro <- [
        "An observer runs as soon as an event happens to an entity that matches its query, instead of once per frame. Built-in events: `EcsOnAdd` (component added, value not set yet), `EcsOnSet` (value set, or `modified()`), `EcsOnRemove` (before removal, the value is still readable).",
        "Any entity can be a custom event. `e.emit(event)` fires it for `e`; observe it with a `(EcsAny, src = e)` term, as in the example. For events that match components, use `ecs_emit` with `desc.ids`.",
        "`yield_existing()` also fires the observer, when it is created, for entities that already match. Observer bodies are lambdas, with the same capture rules as systems."
    ]
    s |> head("typed blocks")
    s |> checked_form("ecs_observer", "ecs_observer(world, EcsOnSet) $(e : FlecsEntity; p : P) \{ ... \}", "an observer for one event, body per entity")
    s |> checked_form("ecs_observer", "ecs_observer(ob) $(it : ecs_iter_t const?; ...) \{ ... \}", "from a builder; it.event tells which event fired")
    s |> head("builder (term methods as on qb: with_, in_, up, ...)")
    s |> fn("FlecsWorld`observer", "an observer builder (flecs::observer_builder)")
    s |> fn("FlecsObserverBuilder`event")
    s |> fn("FlecsObserverBuilder`yield_existing")
    s |> fn("FlecsObserverBuilder`iter")
    s |> fn("FlecsObserverBuilder`run")
    s |> head("emitting")
    s |> fn("FlecsEntity`emit")
    s |> fn("FlecsEntity`emit_payload")
    return <- s
}

def private sec_c_helpers() : Section {
    var s = Section(id = "helpers", title = "C-style helpers (flecs_helpers)", palette = "grey", right = true, snippet = "10_c_api.das")
    s.intro <- [
        "Typed wrappers over the C API, named after the flecs C macros, for code that works with `ecs_world_t?` and `ecs_entity_t` (and for porting the flecs C examples). They register components on first use, like the classes. Component ids are cached per world, so finalize with `flecs_fini(world)` instead of `ecs_fini`.",
        "In table callbacks (`ecs_query_each`, system and observer lambdas), `ecs_field_view(it, type<T>, index)` gives field `index` as an array of `it.count` values, or one value when the field is shared (inherited, singleton or fixed source)."
    ]
    s |> head("components")
    s |> fn("ecs_set")
    s |> fn("ecs_get")
    s |> fn("ecs_get_mut")
    s |> fn("ecs_ensure")
    s |> fn("ecs_modified", "signals that component TT of e changed, triggering OnSet (ecs_modified)")
    s |> fn("ecs_add", "adds component or tag TT to e (ecs_add)")
    s |> fn("ecs_remove", "removes TT from e (ecs_remove)")
    s |> fn("ecs_has", "e has TT, owned or inherited (ecs_has)")
    s |> fn("ecs_count")
    s |> fn("ecs_get_by_id")
    s |> fn("ecs_set_hooks")
    s |> head("singletons")
    s |> fn("ecs_singleton_set")
    s |> fn("ecs_singleton_get", "singleton TT, null if not set (ecs_singleton_get)")
    s |> fn("ecs_singleton_ensure", "singleton TT, added if missing (ecs_singleton_ensure)")
    s |> fn("ecs_singleton_modified", "signals that singleton TT changed (ecs_singleton_modified)")
    s |> head("entities")
    s |> fn("ecs_entity")
    s |> fn("ecs_tag")
    s |> fn("ecs_prefab")
    s |> fn("ecs_new_w")
    s |> fn("ecs_insert")
    s |> fn("ecs_get_path")
    s |> fn("ecs_entity_each")
    s |> fn("ecs_module")
    s |> head("pairs")
    s |> fn("ecs_pair")
    s |> fn("ecs_is_pair")
    s |> fn("ecs_is_pair_or_flag")
    s |> fn("ecs_pair_first")
    s |> fn("ecs_pair_second")
    s |> fn("ecs_pair_first_raw")
    s |> fn("ecs_pair_second_raw")
    s |> fn("ecs_add_pair", "adds (rel, tgt) to e (ecs_add_pair)")
    s |> fn("ecs_remove_pair", "removes (rel, tgt) from e (ecs_remove_pair)")
    s |> fn("ecs_has_pair", "e has (rel, tgt) (ecs_has_pair)")
    s |> fn("ecs_new_w_pair", "new entity with the pair (rel, tgt) (ecs_new_w_pair)")
    s |> fn("ecs_set_pair")
    s |> fn("ecs_set_pair_second")
    s |> fn("ecs_get_pair")
    s |> fn("ecs_get_pair_second")
    s |> head("hierarchies")
    s |> fn("ecs_children_each")
    s |> fn("ecs_children_array")
    s |> fn("ecs_children_count")
    s |> fn("ecs_children_each_recursive")
    s |> fn("ecs_ordered_children_array")
    s |> fn("ecs_set_children_order")
    s |> head("queries and iteration")
    s |> fn("ecs_query_expr")
    s |> checked_form("ecs_query", "ecs_query(world, \"expr\")", "same as ecs_query_expr (the macro forwards it)")
    s |> fn("ecs_query_each")
    s |> fn("ecs_query_count_entities")
    s |> fn("ecs_each_table")
    s |> checked_form("ecs_each", "ecs_each(world, type<T>) $(it) \{ ... \}", "same as ecs_each_table")
    s |> fn("ecs_field_view")
    s |> fn("ecs_field")
    s |> fn("ecs_iter_entity")
    s |> head("systems and observers from expressions")
    s |> fn("ecs_system_expr")
    s |> checked_form("ecs_system", "ecs_system(world, \"Name\", phase, \"expr\") @(it) \{ ... \}", "same as ecs_system_expr")
    s |> fn("ecs_observer_expr")
    s |> checked_form("ecs_observer", "ecs_observer(world, event, \"expr\") @(it) \{ ... \}", "same as ecs_observer_expr")
    s |> head("world and logging")
    s |> fn("flecs_fini")
    s |> fn("flecs_forget_world")
    s |> fn("flecs_query_cache_count")
    s |> fn("ecs_log_push")
    s |> fn("ecs_log_pop", "undoes ecs_log_push (ecs_log_pop())")
    return <- s
}

def private sec_gotchas() : Section {
    var s = Section(id = "gotchas", title = "gotchas and callbacks", palette = "red", right = true)
    s.intro <- [
        "The flecs C callbacks take daslang lambdas: `ecs_system_init(world, desc, lambda)` and `ecs_observer_init` (or `ecs_system_desc_callback(desc, lambda)` first), type hooks with `ecs_hooks_*` on an `ecs_type_hooks_t`, `ecs_query_desc_order_by` / `group_by`, opaque type serializers (`ecs_opaque_*`), script functions (`ecs_function_init`, `ecs_method_init`, async), script input hooks and `ecs_import`. They are listed under \"dasFlecs additions\" below."
    ]
    s.bullets <- [
        "**Context lifetime.** A lambda belongs to the daslang context that created it, and that context must outlive the world.",
        "**Captures are copies.** Systems, observers and hooks are lambdas: they see copies of the locals they use. Keep state they change at module level or behind a pointer.",
        "**Threads.** Callbacks run on the thread that calls `progress()`, `ecs_run` or the operation that fired them. Don't use `ecs_set_threads` worker threads with daslang callbacks.",
        "**Finalize with `world.fini()` or `flecs_fini(world)`**, not `ecs_fini`: they also drop the world's cached component ids and call-site queries. A new world at the same address would otherwise reuse stale ids.",
        "**Register before parsing.** Query strings, `ecs_system_expr` and flecs scripts only know components that are already registered: call `ecs_id(world, type<T>)` first.",
        "**Pointers from get() are short-lived.** Adding or removing a component can move the entity to another table; get the pointer again afterwards.",
        "**Strings flecs allocates** (`ecs_get_path_w_sep`, `ecs_ptr_to_json`, ...) must be freed: `ecs_take(s)` returns a daslang copy and frees the original.",
        "**Empty strings.** A computed empty daslang string can reach C as null, a `\"\"` literal as a pointer to an empty string. Where flecs treats the two differently, pass something explicit (`FlecsEntity.lookup` passes `\"::\"` as the root prefix).",
        "**Keyword names.** Struct fields named like daslang keywords get a leading underscore (`it._table`), methods a trailing one (`with_`, `in_`, `not_`, `or_`, `self_`, `module_`).",
        "**`return` in a typed block** moves to the next entity. In `ecs_find_query`, returning `true` stops the search."
    ]
    return <- s
}

def sections() : array<Section> {
    var res : array<Section>
    res |> emplace(sec_start())
    res |> emplace(sec_world())
    res |> emplace(sec_entities())
    res |> emplace(sec_components())
    res |> emplace(sec_relationships())
    res |> emplace(sec_prefabs())
    res |> emplace(sec_queries())
    res |> emplace(sec_systems())
    res |> emplace(sec_observers())
    res |> emplace(sec_c_helpers())
    res |> emplace(sec_gotchas())
    return <- res
}

// Public functions that are plumbing for the classes and macros, not for users.
def skipped(name : string) : bool {
    for (n in fixed_array("flecs_unconst", "flecs_id_of", "flecs_qb", "flecs_sb", "flecs_ob", "flecs_qb_prepend",
                          "flecs_query_ptr", "flecs_query_world", "flecs_world_ptr", "_flecs_query_get",
                          "flecs_check_field", "flecs_field_ptr", "flecs_primitive_id", "flecs_enum_id",
                          "flecs_meta_type", "flecs_struct_member", "flecs_reflect_component", "```dummy```")) {
        if (n == name) {
            return true
        }
    }
    return false
}

// ── generated C API: functions without a header entry ───────────────────────────
// The hand-written bridge (dasFlecs/src/dasFlecs.bridge.cpp) and a few header functions the
// header parser can't attribute. Groups follow dasFlecs.main.cpp.

def bridge_group(name : string) : string {
    if (name == "flecs_version" || name == "flecs_callback_count") {
        return "module"
    } elif (name == "ecs_take" || starts_with(name, "ecs_os_")) {
        return "strings and memory"
    } elif (name == "ecs_log" || name == "ecs_trace" || name == "ecs_warn" || name == "ecs_err" || name == "ecs_fatal") {
        return "logging"
    } elif (starts_with(name, "ecs_system_desc_") || starts_with(name, "ecs_observer_desc_")) {
        return "systems and observers: set a lambda on a descriptor, then call ecs_system_init / ecs_observer_init"
    } elif (starts_with(name, "ecs_hooks_")) {
        return "type hooks: build an ecs_type_hooks_t, then ecs_set_hooks(world, type<T>, hooks)"
    } elif (starts_with(name, "ecs_query_desc_")) {
        return "query callbacks: set on an ecs_query_desc_t before ecs_query_init"
    } elif (starts_with(name, "ecs_opaque_") || starts_with(name, "ecs_ser_") || name == "ecs_meta_op_constants") {
        return "opaque types: set callbacks on an EcsOpaque, then ecs_opaque_init"
    }
    return "header functions"
}

def bridge_comment(name : string) : string {
    if (name == "flecs_version") {
        return "version of the bound flecs"
    } elif (name == "flecs_callback_count") {
        return "number of live callback holders (for leak checks)"
    } elif (name == "ecs_take") {
        return "copies a string flecs allocated into a daslang string, then frees it"
    } elif (name == "ecs_os_free") {
        return "frees memory or a string allocated by flecs"
    } elif (name == "ecs_os_malloc") {
        return "allocates with the flecs allocator"
    } elif (name == "ecs_os_calloc") {
        return "allocates zeroed memory with the flecs allocator"
    } elif (name == "ecs_os_realloc") {
        return "reallocates memory from the flecs allocator"
    } elif (name == "ecs_os_strdup") {
        return "duplicates a string with the flecs allocator (null for \"\")"
    } elif (name == "ecs_os_sleep") {
        return "sleeps for sec seconds and nanosec nanoseconds"
    } elif (name == "ecs_os_now") {
        return "current time in seconds"
    } elif (name == "ecs_log") {
        return "logs msg at a level (0 trace, -2 warning, -3 error, -4 fatal) with the daslang file and line"
    } elif (name == "ecs_trace") {
        return "logs a trace message (ecs_trace)"
    } elif (name == "ecs_warn") {
        return "logs a warning (ecs_warn)"
    } elif (name == "ecs_err") {
        return "logs an error (ecs_err)"
    } elif (name == "ecs_fatal") {
        return "logs a fatal error (ecs_fatal)"
    } elif (name == "ecs_system_desc_callback" || name == "ecs_observer_desc_callback") {
        return "sets desc.callback: the lambda runs once per matched table"
    } elif (name == "ecs_system_desc_run" || name == "ecs_observer_desc_run") {
        return "sets desc.run: the lambda iterates the query itself"
    } elif (starts_with(name, "ecs_hooks_")) {
        return "sets hooks.{slice(name, 10)} to the lambda"
    } elif (name == "ecs_query_desc_order_by") {
        return "sorts results with a compare lambda (also set desc.order_by to the component)"
    } elif (name == "ecs_query_desc_group_by") {
        return "groups tables with a lambda that returns the group id"
    } elif (name == "ecs_query_desc_on_group_create") {
        return "called when a group is created; returns the group context"
    } elif (name == "ecs_query_desc_on_group_delete") {
        return "called when a group is deleted"
    } elif (starts_with(name, "ecs_opaque_serialize")) {
        return "sets the opaque type's {slice(name, 11)} callback"
    } elif (starts_with(name, "ecs_opaque_")) {
        return "sets the opaque type's {slice(name, 11)} callback"
    } elif (name == "ecs_ser_value") {
        return "calls ser.value from a serialize callback"
    } elif (name == "ecs_ser_member") {
        return "calls ser.member from a serialize callback"
    } elif (name == "ecs_meta_op_constants") {
        return "op.is.constants: the anonymous union the binder skips"
    }
    return ""
}
