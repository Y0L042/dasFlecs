options gen2
options rtti

// Generates docs/cheatsheet.html, a quick reference for dasFlecs.
//
//   bash manage.sh gen-docs           check the snippets, then write the page
//   bash manage.sh gen-docs --check   fail if the page on disk is out of date
//
// The page has two tiers:
//   - explained: the daslang API (flecs_cpp, flecs_helpers, flecs_macros), in the sections,
//     order and prose of cheatsheet_notes.das, with an example from snippets/ per section.
//     Signatures come from reflecting the built modules; comments from the `//!` doc comments
//     in dasFlecs/flecs/*.das unless the notes give one.
//   - reference: every function of the generated `flecs` module, grouped like the flecs
//     headers, with the header's brief as the comment; then ids, structs, enums and what
//     isn't bound.
//
// Generation fails when the page would be incomplete or stale; see cheatsheet_notes.das.

require flecs/flecs_boost
require cheatsheet_notes
require daslib/ast_boost
require daslib/rtti
require daslib/fio
require daslib/strings_boost
require strings
require math

let COMMENT_COLUMN = 64     // aligned comments start at most here
let MAX_LINE = 118          // longer lines put their comment on the line above

struct Line {
    text : string           // plain text, used to measure alignment; empty on blank lines
    html : string
    comment : string
    is_code : bool
}

struct Sig {
    key : string            // name(arg1,arg2): identifies one overload
    text : string
    html : string
    arity : int
}

var errors : array<string>

// ── text helpers ───────────────────────────────────────────────────────────────

def fail(message : string) {
    errors |> push(message)
}

def esc(s : string) : string {
    return replace(replace(replace(s, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
}

def is_ident_char(ch : int) : bool {
    return is_alpha(ch) || is_number(ch) || ch == '_'
}

def read_text(path : string) : string {
    var text = ""
    fopen(path, "rb") $(f) {
        if (f == null) {
            panic("can't read {path}")
        }
        text = fread(f)
    }
    return replace(text, "\r", "")
}

def read_lines(path : string) : array<string> {
    return <- split(read_text(path), "\n")
}

def collapse_spaces(s : string) : string {
    return build_string() $(var w) {
        var space = false
        for (ch in s) {
            if (ch == ' ' || ch == '\t' || ch == '\n') {
                space = true
            } else {
                if (space) {
                    w |> write_char(' ')
                    space = false
                }
                w |> write_char(ch)
            }
        }
    } |> strip()
}

// `code` -> <code>, **bold** -> <b>, after escaping
def inline_html(s : string) : string {
    let e = esc(s)
    var res = build_string() $(var w) {
        var in_code = false
        for (ch in e) {
            if (ch == '`') {
                w |> write(in_code ? "</code>" : "<code>")
                in_code = !in_code
            } else {
                w |> write_char(ch)
            }
        }
    }
    var bold = false
    while (find(res, "**") >= 0) {
        let at = find(res, "**")
        let tag = bold ? "</b>" : "<b>"
        res = "{slice(res, 0, at)}{tag}{slice(res, at + 2)}"
        bold = !bold
    }
    return res
}

// identifiers in s that start with "Ecs" (built-in ids named in prose and forms)
def ecs_names(s : string) : array<string> {
    var res : array<string>
    var i = 0
    let n = length(s)
    while (i < n) {
        if (is_ident_char(character_at(s, i)) && (i == 0 || !is_ident_char(character_at(s, i - 1)))) {
            var j = i
            while (j < n && is_ident_char(character_at(s, j))) {
                j++
            }
            let word = slice(s, i, j)
            if (starts_with(word, "Ecs") && length(word) > 3) {
                res |> push(word)
            }
            i = j
        } else {
            i++
        }
    }
    return <- res
}

def wrap_words(text : string; width : int) : array<string> {
    var res : array<string>
    var line = ""
    for (word in split(text, " ")) {
        if (empty(word)) {
            continue
        }
        if (!empty(line) && length(line) + 1 + length(word) > width) {
            res |> push(line)
            line = word
        } else {
            line = empty(line) ? word : "{line} {word}"
        }
    }
    if (!empty(line)) {
        res |> push(line)
    }
    return <- res
}

// ── code boxes ─────────────────────────────────────────────────────────────────

def heading_line(text : string) : Line {
    return Line(text = text, html = "<span class=\"h\">// {esc(text)}</span>")
}

def push_heading(var lines : array<Line>; text : string) {
    if (!empty(lines)) {
        lines |> push(Line())
    }
    lines |> push(heading_line(text))
}

def render_lines(lines : array<Line>) : string {
    return build_string() $(var w) {
        var i = 0
        while (i < length(lines)) {
            if (!lines[i].is_code) {
                w |> write("{lines[i].html}\n")
                i++
                continue
            }
            var run_end = i
            var width = 0
            while (run_end < length(lines) && lines[run_end].is_code) {
                let len = length(lines[run_end].text)
                if (len <= COMMENT_COLUMN) {
                    width = max(width, len)
                }
                run_end++
            }
            while (i < run_end) {
                let line = lines[i]
                if (!empty(line.comment)) {
                    let pad = max(width - length(line.text), 0) + 2
                    if (length(line.text) + pad + 3 + length(line.comment) > MAX_LINE) {
                        for (part in wrap_words(line.comment, MAX_LINE - 3)) {
                            w |> write("<span class=\"c\">// {esc(part)}</span>\n")
                        }
                        w |> write("{line.html}\n")
                    } else {
                        let spaces = repeat(" ", pad)
                        w |> write("{line.html}{spaces}<span class=\"c\">// {esc(line.comment)}</span>\n")
                    }
                } else {
                    w |> write("{line.html}\n")
                }
                i++
            }
        }
    }
}

def code_box(lines : array<Line>) : string {
    return "<pre><code>{render_lines(lines)}</code></pre>\n"
}

// ── daslang highlighting for snippets ──────────────────────────────────────────

def is_keyword(word : string) : bool {
    for (k in fixed_array("options", "require", "struct", "enum", "def", "var", "let", "if", "else", "elif",
                          "for", "in", "while", "return", "true", "false", "null", "type", "unsafe", "pass",
                          "break", "continue", "static_if", "module", "public", "private")) {
        if (k == word) {
            return true
        }
    }
    return false
}

def is_basic_type(word : string) : bool {
    for (k in fixed_array("bool", "int", "int8", "int16", "int64", "uint", "uint8", "uint64", "float", "double",
                          "string", "float2", "float3", "float4", "int2", "int3", "int4", "array", "table", "void")) {
        if (k == word) {
            return true
        }
    }
    return false
}

def highlight_line(line : string) : string {
    return build_string() $(var w) {
        let n = length(line)
        var i = 0
        while (i < n) {
            let ch = character_at(line, i)
            if (ch == '/' && i + 1 < n && character_at(line, i + 1) == '/') {
                w |> write("<span class=\"c\">{esc(slice(line, i))}</span>")
                break
            } elif (ch == '"') {
                var j = i + 1
                while (j < n && character_at(line, j) != '"') {
                    j += character_at(line, j) == '\\' ? 2 : 1
                }
                j = min(j + 1, n)
                w |> write("<span class=\"s\">{esc(slice(line, i, j))}</span>")
                i = j
            } elif (is_alpha(ch) || ch == '_') {
                var j = i
                while (j < n && is_ident_char(character_at(line, j))) {
                    j++
                }
                let word = slice(line, i, j)
                if (is_keyword(word)) {
                    w |> write("<span class=\"k\">{word}</span>")
                } elif (is_basic_type(word) || starts_with(word, "Flecs") || starts_with(word, "ecs_iter_t")) {
                    w |> write("<span class=\"t\">{word}</span>")
                } else {
                    w |> write(word)
                }
                i = j
            } else {
                w |> write(esc(slice(line, i, i + 1)))
                i++
            }
        }
    }
}

def snippet_html(path : string) : string {
    var text = read_text(path)
    while (ends_with(text, "\n")) {
        text = slice(text, 0, length(text) - 1)
    }
    let html = build_string() $(var w) {
        for (line in split(text, "\n")) {
            w |> write("{highlight_line(line)}\n")
        }
    }
    return "<pre><code class=\"example\">{html}</code></pre>\n"
}

// ── reflection: types and signatures ───────────────────────────────────────────

let RECEIVERS = fixed_array(("FlecsWorld", "world"), ("FlecsEntity", "e"), ("FlecsComponent", "comp"),
                            ("FlecsQuery", "q"), ("FlecsQueryBuilder", "qb"), ("FlecsSystem", "sys"),
                            ("FlecsSystemBuilder", "sb"), ("FlecsObserverBuilder", "ob"))

def receiver_of(cls : string) : string {
    for (r in RECEIVERS) {
        if (r._0 == cls) {
            return r._1
        }
    }
    return to_lower(cls)
}

// `describe` output, minus qualifiers a caller doesn't need. A const before ? stays: it
// says the pointee is read-only.
def tidy_type(s : string) : string {
    var t = s
    for (prefix in fixed_array("flecs_helpers::", "flecs_cpp::", "flecs::", "builtin::")) {
        t = replace(t, prefix, "")
    }
    t = replace(t, " implicit", "")
    t = replace(t, "-const", "")
    t = replace(t, "&", "")
    t = replace(t, " const?", "\u0001")     // keep pointee const
    t = replace(t, " const", "")
    t = replace(t, "\u0001", " const?")
    t = replace(t, "  ", " ")
    // block<(e:FlecsEntity):void> -> block<(e : FlecsEntity) : void>
    t = replace(t, ":", " : ")
    t = replace(t, " :  : ", "::")
    t = replace(t, ";", "; ")
    return strip(t)
}

def type_text(t : TypeDeclPtr) : string {
    if (t == null) {
        return "auto"
    }
    let alias = string(t.alias)
    let described = tidy_type(describe(t, false, false, false))
    if (!empty(alias) && !starts_with(described, "auto") && find(described, "<") < 0 && find(described, "?") < 0 && find(described, "[") < 0) {
        return alias
    }
    return described
}

// generic arguments: auto(X_T) takes an id, `t : auto(TT)` a type, other auto(TT) a value
def arg_type_text(arg_name : string; t : TypeDeclPtr) : string {
    let s = type_text(t)
    if (s == "auto") {
        return "id"
    }
    if (starts_with(s, "auto(") && ends_with(s, ")")) {
        let inner = slice(s, 5, length(s) - 1)
        if (ends_with(inner, "_T")) {
            return "id"
        }
        return arg_name == "t" ? "type<{inner}>" : inner
    }
    return s
}

def type_span(t : string) : string {
    return "<span class=\"t\">{esc(t)}</span>"
}

def make_sig(func : FunctionPtr) : Sig {
    let full = string(func.name)
    let tick = find(full, "`")
    let is_method = tick >= 0
    let first = is_method ? 1 : 0
    var text = ""
    var html = ""
    if (is_method) {
        let recv = receiver_of(slice(full, 0, tick))
        let method = slice(full, tick + 1)
        text = "{recv}.{method}("
        html = "{recv}.<span class=\"f\">{esc(method)}</span>("
    } else {
        text = "{full}("
        html = "<span class=\"f\">{esc(full)}</span>("
    }
    var names : array<string>
    for (i in range(first, length(func.arguments))) {
        let arg = func.arguments[i]
        let t = arg_type_text(string(arg.name), arg._type)
        if (t == "__context" || t == "__lineInfo") {
            continue    // filled in by daslang
        }
        let sep = empty(names) ? "" : "; "
        var init = ""
        if (arg.init != null) {
            init = " = {describe(arg.init)}"
        }
        text += "{sep}{arg.name} : {t}{init}"
        html += "{sep}{arg.name} : {type_span(t)}{esc(init)}"
        names |> push(string(arg.name))
    }
    text += ")"
    html += ")"
    let result = type_text(func.result)
    if (func.result != null && !func.result.isVoid && result != "auto" && result != "void") {
        text += " : {result}"
        html += " : {type_span(result)}"
    }
    let arg_list = join(names, ",")
    return Sig(key = "{full}({arg_list})", text = text, html = html, arity = length(names))
}

def find_module_named(name : string) : Module? {
    var found : Module?
    program_for_each_registered_module() $(mod) {
        if (string(mod.name) == name) {
            found = mod
        }
    }
    return found
}

// public functions and generics of a module, by name, overloads sorted by arity
def reflect_module(mod : Module?; var sigs : table<string; array<Sig>>) {
    for_each_function(mod, "") $(func) {
        if (!func.flags.privateFunction && !func.flags.generated) {
            sigs[string(func.name)] |> push(make_sig(func))
        }
    }
    for_each_generic(mod, "") $(func) {
        if (!func.flags.privateFunction) {
            sigs[string(func.name)] |> push(make_sig(func))
        }
    }
    for (list in values(sigs)) {
        sort(list) $(a, b) {
            return a.arity != b.arity ? a.arity < b.arity : a.text < b.text
        }
    }
}

// ── `//!` doc comments of the daslang modules ──────────────────────────────────

// argument names of a def line: "(a, b : T; c : block<(x : int) : void>)" -> a, b, c
def def_arg_names(args : string) : array<string> {
    var res : array<string>
    var depth = 0
    var group = ""
    var groups : array<string>
    for (ch in args) {
        if (ch == '(' || ch == '<') {
            depth++
        } elif (ch == ')' || ch == '>') {
            depth--
        }
        if (ch == ';' && depth == 0) {
            groups |> push(group)
            group = ""
        } else {
            group += to_char(ch)
        }
    }
    groups |> push(group)
    for (g in groups) {
        let colon = find(g, ":")
        if (colon < 0) {
            continue
        }
        for (name in split(slice(g, 0, colon), ",")) {
            var n = strip(name)
            if (starts_with(n, "var ")) {
                n = strip(slice(n, 4))
            }
            if (!empty(n)) {
                res |> push(n)
            }
        }
    }
    return <- res
}

def parse_docs(path : string; var docs : table<string; string>) {
    var cls = ""
    var pending_key = ""
    var doc = ""
    let lines <- read_lines(path)
    var index = 0
    while (index < length(lines)) {
        let raw = lines[index]
        var line = strip(raw)
        index++
        // a def whose arguments continue on the next lines
        if (starts_with(line, "def ")) {
            while (count_char(line, '(') > count_char(line, ')') && index < length(lines)) {
                line = "{line} {strip(lines[index])}"
                index++
            }
        }
        if (starts_with(raw, "struct ") && ends_with(line, "\{")) {
            cls = strip(slice(line, 7, length(line) - 1))
        } elif (raw == "\}") {
            cls = ""
        }
        if (!empty(pending_key) && starts_with(line, "//!")) {
            doc = empty(doc) ? strip(slice(line, 3)) : "{doc} {strip(slice(line, 3))}"
            continue
        }
        if (!empty(pending_key)) {
            if (!empty(doc)) {
                docs[pending_key] = doc
            }
            pending_key = ""
            doc = ""
        }
        if (starts_with(line, "def ") && find(line, "(") > 0) {
            var head = slice(line, 4)
            var is_private = false
            for (word in fixed_array("static ", "const ", "private ", "override ")) {
                while (starts_with(head, word)) {
                    is_private = is_private || word == "private "
                    head = slice(head, length(word))
                }
            }
            if (is_private) {
                continue
            }
            let open = find(head, "(")
            let name = strip(slice(head, 0, open))
            // the argument list ends at the ")" that closes the first "("
            var depth = 0
            var close = open
            for (i in range(open, length(head))) {
                let ch = character_at(head, i)
                if (ch == '(') {
                    depth++
                } elif (ch == ')') {
                    depth--
                    if (depth == 0) {
                        close = i
                        break
                    }
                }
            }
            let names <- def_arg_names(slice(head, open + 1, close))
            let full = empty(cls) ? name : "{cls}`{name}"
            let arg_list = join(names, ",")
            pending_key = "{full}({arg_list})"
        }
    }
}

// ── explained sections ─────────────────────────────────────────────────────────

struct Explained {
    sigs : table<string; array<Sig>>
    docs : table<string; string>
    documented : table<string; bool>
    macros : table<string; bool>
    bound_ids : table<string; bool>     // flecs globals and functions, to check Ecs* names in prose
}

def check_ecs_names(var ex : Explained; context_name, text : string) {
    for (name in ecs_names(text)) {
        if (!key_exists(ex.bound_ids, name)) {
            fail("{context_name}: {name} is not bound")
        }
    }
}

def add_function_item(var ex : Explained; var lines : array<Line>; section, name, comment : string) {
    var base = name
    var arity = -1
    let slash = find(name, "/")
    if (slash >= 0) {
        base = slice(name, 0, slash)
        arity = to_int(slice(name, slash + 1))
    }
    if (!key_exists(ex.sigs, base)) {
        fail("{section}: {base} is not a public function of flecs_cpp or flecs_helpers")
        return
    }
    var first = true
    for (sig in ex.sigs[base]) {
        if (arity >= 0 && sig.arity != arity) {
            continue
        }
        var text = ex.docs?[sig.key] ?? ""
        if (first && !empty(comment)) {
            text = comment
        }
        if (first && empty(text)) {
            fail("{section}: {sig.key} has no comment: add a //! doc comment or one in cheatsheet_notes.das")
        }
        ex.documented[sig.key] = true
        lines |> push(Line(text = sig.text, html = sig.html, comment = text, is_code = true))
        first = false
    }
    if (first) {
        fail("{section}: {base} has no overload with {arity} arguments")
    }
}

def section_html(var ex : Explained; root : string; s : Section) : string {
    check_ecs_names(ex, s.id, s.title)
    var html = "<section class=\"sec pal-{s.palette}\" id=\"{s.id}\">\n<p class=\"title\">{esc(s.title)}</p>\n"
    if (!empty(s.intro) || !empty(s.bullets)) {
        html += "<div class=\"note\">\n"
        for (p in s.intro) {
            check_ecs_names(ex, s.id, p)
            html += "<p>{inline_html(p)}</p>\n"
        }
        if (!empty(s.bullets)) {
            html += "<ul>\n"
            for (b in s.bullets) {
                check_ecs_names(ex, s.id, b)
                html += "<li>{inline_html(b)}</li>\n"
            }
            html += "</ul>\n"
        }
        html += "</div>\n"
    }
    if (!empty(s.snippet)) {
        let rel = "docs/gen/snippets/{s.snippet}"
        if (!stat_exists("{root}/{rel}")) {
            fail("{s.id}: snippet {rel} not found")
        } else {
            let path = "{root}/{rel}"
            html += "<p class=\"label\">example: {rel}</p>\n{snippet_html(path)}"
        }
    }
    var lines : array<Line>
    for (item in s.items) {
        if (item.kind == ItemKind.Heading) {
            check_ecs_names(ex, s.id, item.comment)
            lines |> push_heading(item.comment)
        } elif (item.kind == ItemKind.Function) {
            add_function_item(ex, lines, s.id, item.name, item.comment)
        } else {
            if (!empty(item.name) && !key_exists(ex.macros, item.name)) {
                fail("{s.id}: macro or annotation {item.name} not found in flecs_macros")
            }
            check_ecs_names(ex, s.id, item.code)
            lines |> push(Line(text = item.code, html = highlight_line(item.code), comment = item.comment, is_code = true))
        }
    }
    if (!empty(lines)) {
        html += code_box(lines)
    }
    return html + "</section>\n"
}

def stat_exists(path : string) : bool {
    var st : FStat
    return stat(path, st)
}

// System and observer builders share the query builder's term methods
def check_coverage(ex : Explained) {
    var keys_sorted : array<string>
    for (list in values(ex.sigs)) {
        for (sig in list) {
            keys_sorted |> push(sig.key)
        }
    }
    sort(keys_sorted)
    for (key in keys_sorted) {
        let name = slice(key, 0, find(key, "("))
        if (skipped(name) || key_exists(ex.documented, key)) {
            continue
        }
        var is_shared = false
        for (cls in fixed_array("FlecsSystemBuilder`", "FlecsObserverBuilder`")) {
            if (starts_with(key, cls) && key_exists(ex.documented, "FlecsQueryBuilder`{slice(key, length(cls))}")) {
                is_shared = true
            }
        }
        if (!is_shared) {
            fail("{key} is in no section of cheatsheet_notes.das (or add it to `skipped`)")
        }
    }
}

// ── flecs headers ──────────────────────────────────────────────────────────────

struct HeaderFn {
    name : string
    group : string
    brief : string
    decl : string
}

struct Headers {
    fns : array<HeaderFn>
    fn_index : table<string; int>
    ext_brief : table<string; string>       // extern ids and #defines
    ext_group : table<string; string>
    group_order : array<string>
    group_panel : table<string; string>     // group -> core, addons, other
    field_comments : table<string; string>  // "struct.field"
    value_comments : table<string; string>  // enum values
}

def first_sentence(text : string) : string {
    let t = collapse_spaces(text)
    let at = find(t, ". ")
    var res = at >= 0 ? slice(t, 0, at + 1) : t
    if (length(res) > 150) {
        res = "{slice(res, 0, 147)}..."
    }
    return res
}

def trailing_doc(line : string) : string {
    let at = find(line, "/**<")
    if (at < 0) {
        return ""
    }
    var t = slice(line, at + 4)
    let close = find(t, "*/")
    if (close >= 0) {
        t = slice(t, 0, close)
    }
    return first_sentence(t)
}

def last_identifier(s : string) : string {
    var end = length(s)
    while (end > 0 && !is_ident_char(character_at(s, end - 1))) {
        end--
    }
    var start = end
    while (start > 0 && is_ident_char(character_at(s, start - 1))) {
        start--
    }
    return slice(s, start, end)
}

def function_name(declaration : string) : string {
    return last_identifier(slice(declaration, 0, find(declaration, "(")))
}

def code_part(line : string) : string {
    var t = line
    for (marker in fixed_array("/**<", "//", "/*")) {
        let at = find(t, marker)
        if (at >= 0) {
            t = slice(t, 0, at)
        }
    }
    return strip(t)
}

def count_char(s : string; c : int) : int {
    var n = 0
    for (ch in s) {
        if (ch == c) {
            n++
        }
    }
    return n
}

// "ecs_id(EcsComponent)" and "FLECS_IDEcsComponentID_" are both ecs_id_EcsComponent
def extern_name(declaration : string) : string {
    let d = code_part(declaration)
    let at = find(d, "ecs_id(")
    if (at >= 0) {
        let close = find(d, ")", at)
        return "ecs_id_{strip(slice(d, at + 7, close))}"
    }
    var name = last_identifier(slice(d, 0, find(d, ";") >= 0 ? find(d, ";") : length(d)))
    if (starts_with(name, "FLECS_ID") && ends_with(name, "ID_")) {
        name = "ecs_id_{slice(name, 8, length(name) - 3)}"
    }
    return name
}

def parse_header(var h : Headers; path, panel, fallback_group : string) {
    let lines <- read_lines(path)
    var stack : array<string>
    var in_doc = false
    var doc = ""
    var doc_done = false
    var brief = ""             // brief of the doc comment just above
    var struct_depth = 0
    var struct_names : array<string>
    var struct_fields : array<tuple<string; string>>
    var in_enum = false
    var i = 0
    while (i < length(lines)) {
        let raw = lines[i]
        let line = strip(raw)
        i++
        let dg = find(line, "@defgroup ")
        if (dg >= 0) {
            let rest <- split(strip(slice(line, dg + 10)), " ")
            var title = ""
            for (k in range(1, length(rest))) {
                title = empty(title) ? rest[k] : "{title} {rest[k]}"
            }
            stack |> push(strip(replace(title, "*/", "")))
        }
        if (find(line, "@}") >= 0 && !empty(stack)) {
            stack |> pop()
        }
        if (in_doc) {
            var t = line
            let close = find(t, "*/")
            if (close >= 0) {
                t = slice(t, 0, close)
            }
            t = strip(t)
            if (starts_with(t, "*")) {
                t = strip(slice(t, 1))
            }
            if (empty(t) || starts_with(t, "@")) {
                doc_done = doc_done || !empty(doc)
            } elif (!doc_done) {
                doc = "{doc} {t}"
            }
            if (close >= 0) {
                in_doc = false
                brief = first_sentence(doc)
            }
            continue
        }
        if (starts_with(line, "/**") && !starts_with(line, "/**<")) {
            doc = ""
            doc_done = false
            in_doc = find(line, "*/") < 0
            var t = slice(line, 3)
            let close = find(t, "*/")
            if (close >= 0) {
                t = slice(t, 0, close)
            }
            t = strip(t)
            if (!starts_with(t, "@")) {
                doc = t
            }
            if (!in_doc) {
                brief = first_sentence(doc)
            }
            continue
        }
        var group = fallback_group
        var parts : array<string>
        for (title in stack) {
            if (title != "C API" && title != "Core" && title != "Addons" && title != "API defines") {
                parts |> push(title)
            }
        }
        if (!empty(parts)) {
            group = join(parts, " / ")
        }
        // struct and enum bodies
        if (struct_depth > 0) {
            let code = code_part(line)
            if (struct_depth == 1 && find(code, ";") >= 0 && !starts_with(code, "\}")) {
                var c = trailing_doc(line)
                if (empty(c)) {
                    c = brief
                }
                var decl = code
                let bracket = find(decl, "[")
                if (bracket >= 0) {
                    decl = slice(decl, 0, bracket)
                }
                struct_fields |> push((last_identifier(decl), c))
            }
            struct_depth += count_char(code, '{') - count_char(code, '}')
            if (struct_depth <= 0) {
                struct_depth = 0
                if (starts_with(code, "\}")) {
                    let close_name = last_identifier(code)
                    if (!empty(close_name)) {
                        struct_names |> push(close_name)
                    }
                }
                for (sn in struct_names) {
                    for (f in struct_fields) {
                        if (!empty(f._1)) {
                            h.field_comments["{sn}.{f._0}"] = f._1
                        }
                    }
                }
            }
            brief = ""
            continue
        }
        if (in_enum) {
            let code = code_part(line)
            if (starts_with(code, "\}")) {
                in_enum = false
            } elif (!empty(code)) {
                var name = code
                let eq = find(name, "=")
                if (eq >= 0) {
                    name = slice(name, 0, eq)
                }
                name = strip(replace(name, ",", ""))
                var c = trailing_doc(line)
                if (empty(c)) {
                    c = brief
                }
                if (!empty(c)) {
                    h.value_comments[name] = c
                }
            }
            brief = ""
            continue
        }
        if (empty(line)) {
            brief = ""
            continue
        }
        let code = code_part(line)
        if ((starts_with(code, "typedef struct") || starts_with(code, "struct ")) && ends_with(code, "\{")) {
            struct_depth = 1
            struct_names |> clear()
            struct_fields |> clear()
            let name = strip(replace(replace(slice(code, 0, length(code) - 1), "typedef struct", ""), "struct ", ""))
            if (!empty(name)) {
                struct_names |> push(name)
            }
            brief = ""
            continue
        }
        if (starts_with(code, "typedef enum") && ends_with(code, "\{")) {
            in_enum = true
            brief = ""
            continue
        }
        if (starts_with(line, "#define ")) {
            let rest = strip(slice(line, 8))
            var name = rest
            for (k in range(length(rest))) {
                let ch = character_at(rest, k)
                if (!is_ident_char(ch)) {
                    name = slice(rest, 0, k)
                    break
                }
            }
            var c = trailing_doc(line)
            if (empty(c)) {
                c = brief
            }
            if (!key_exists(h.ext_brief, name)) {
                h.ext_brief[name] = c
                h.ext_group[name] = group
            }
            brief = ""
            continue
        }
        let has_api = find(line, "FLECS_API") >= 0
        let looks_like_fn = !empty(brief) && find(code, "(") > 0 && !starts_with(code, "typedef") && !starts_with(code, "#") && !starts_with(code, "\}") && !starts_with(code, "return")
        if (has_api || looks_like_fn) {
            var decl = line
            var k = i
            while (find(decl, ";") < 0 && find(decl, "\{") < 0 && k < length(lines) && k < i + 20) {
                decl = "{decl} {strip(lines[k])}"
                k++
            }
            i = k
            var c = brief
            if (empty(c)) {
                c = trailing_doc(decl)
            }
            let d = replace(replace(replace(decl, "FLECS_ALWAYS_INLINE", ""), "FLECS_API", ""), "static inline", "")
            if (find(d, "extern ") >= 0 || find(code_part(d), "(") < 0) {
                let name = extern_name(d)
                if (!empty(name) && !key_exists(h.ext_brief, name)) {
                    h.ext_brief[name] = c
                    h.ext_group[name] = group
                }
            } else {
                let name = function_name(code_part(d))
                if (!empty(name) && !key_exists(h.fn_index, name)) {
                    h.fn_index[name] = length(h.fns)
                    h.fns |> push(HeaderFn(name = name, group = group, brief = c, decl = collapse_spaces(d)))
                    if (find_index(h.group_order, group) < 0) {
                        h.group_order |> push(group)
                        h.group_panel[group] = panel
                    }
                }
            }
            brief = ""
            continue
        }
        brief = ""
    }
}

// ── reference tier ─────────────────────────────────────────────────────────────

struct Reference {
    sigs : table<string; array<Sig>>
    documented : table<string; bool>
    panels : table<string; array<Line>>
    counts : table<string; int>
}

def details_html(var r : Reference; id, title, panel : string) : string {
    let box = code_box(r.panels[panel])
    return "<details class=\"sec pal-plain\" id=\"{id}\">\n<summary>{esc(title)}</summary>\n{box}</details>\n"
}

def add_raw(var r : Reference; panel, name, comment : string) {
    var first = true
    for (sig in r.sigs[name]) {
        r.panels[panel] |> push(Line(text = sig.text, html = sig.html, comment = first ? comment : "", is_code = true))
        first = false
        r.counts[panel] ++
    }
    r.documented[name] = true
}

def is_id_function(name : string; sigs : array<Sig>) : bool {
    return sigs[0].arity == 0 && (starts_with(name, "Ecs") || starts_with(name, "Flecs") || starts_with(name, "ecs_id_"))
}

def unbound_reason(f : HeaderFn) : string {
    if (find(f.decl, "...") >= 0 || find(f.decl, "va_list") >= 0) {
        return "variadic: build the string in daslang and use ecs_log / ecs_trace / ecs_warn / ecs_err"
    } elif (ends_with(f.name, "Import")) {
        return "addon import functions: call ecs_import_<Addon>(world) instead"
    } elif (starts_with(f.name, "flecs_") || starts_with(f.name, "ecs_cpp_") || ends_with(f.name, "_")) {
        return "internal, or support for the C++ API"
    } elif (starts_with(f.name, "ECS_")) {
        return "C macros: flecs_boost has typed replacements"
    } elif (find(f.decl, "_action_t") >= 0 || find(f.decl, "callback") >= 0 || find(f.decl, "_free_t") >= 0 || find(f.decl, "ctx_free") >= 0) {
        return "take a C callback the bridge doesn't wrap"
    }
    return "skipped by the binder (see the block list in dasFlecs/bind/bind_flecs.das)"
}

def build_reference(var r : Reference; var h : Headers; mod : Module?) {
    // header functions, by group
    for (group in h.group_order) {
        let panel = h.group_panel[group]
        var header_written = false
        for (f in h.fns) {
            if (f.group != group || !key_exists(r.sigs, f.name) || key_exists(r.documented, f.name)) {
                continue
            }
            if (is_id_function(f.name, r.sigs[f.name])) {
                continue
            }
            if (!header_written) {
                r.panels[panel] |> push_heading(group)
                header_written = true
            }
            var comment = f.brief
            if (empty(comment)) {
                comment = bridge_comment(f.name)
            }
            add_raw(r, panel, f.name, comment)
        }
    }

    // bound but not in the headers: the bridge, addon imports, and ids (below)
    var extra_names : array<string>
    for (name, list in keys(r.sigs), values(r.sigs)) {
        if (!key_exists(r.documented, name) && !is_id_function(name, list)) {
            extra_names |> push(name)
        }
    }
    sort(extra_names)
    var imports : array<string>
    var groups : table<string; array<string>>
    var group_list : array<string>
    for (name in extra_names) {
        if (starts_with(name, "ecs_import_")) {
            imports |> push(name)
            continue
        }
        let g = bridge_group(name)
        if (!key_exists(groups, g)) {
            group_list |> push(g)
        }
        groups[g] |> push(name)
    }
    for (g in group_list) {
        r.panels["additions"] |> push_heading(g)
        for (name in groups[g]) {
            let c = bridge_comment(name)
            if (empty(c)) {
                fail("flecs function {name} has no header entry: add it to bridge_comment in cheatsheet_notes.das")
            }
            add_raw(r, "additions", name, c)
        }
    }
    r.panels["additions"] |> push_heading("addon imports: ECS_IMPORT(world, Addon)")
    for (name in imports) {
        add_raw(r, "additions", name, "imports the {slice(name, 11)} addon")
    }

    // ids: extern globals, #define flags and the functions that return import-time ids
    var id_groups : table<string; array<Line>>
    var id_group_order : array<string>
    let other = "other constants"
    for_each_global(mod) $(value) {
        let name = string(value.name)
        let g = h.ext_group?[name] ?? other
        if (!key_exists(id_groups, g)) {
            id_group_order |> push(g)
        }
        let t = type_text(value._type)
        id_groups[g] |> push(Line(text = "let {name} : {t}", html = "<span class=\"k\">let</span> {name} : {type_span(t)}", comment = h.ext_brief?[name] ?? "", is_code = true))
        r.counts["ids"] ++
    }
    for (name, list in keys(r.sigs), values(r.sigs)) {
        if (!key_exists(r.documented, name) && is_id_function(name, list)) {
            let g = h.ext_group?[name] ?? other
            if (!key_exists(id_groups, g)) {
                id_group_order |> push(g)
            }
            for (sig in list) {
                id_groups[g] |> push(Line(text = sig.text, html = sig.html, comment = h.ext_brief?[name] ?? "", is_code = true))
                r.counts["ids"] ++
            }
            r.documented[name] = true
        }
    }
    // header order for the groups, "other" last; entries by name
    var ordered : array<string>
    for (g in h.group_order) {
        if (key_exists(id_groups, g)) {
            ordered |> push(g)
        }
    }
    var rest : array<string>
    for (g in id_group_order) {
        if (find_index(ordered, g) < 0 && g != other) {
            rest |> push(g)
        }
    }
    sort(rest)
    for (g in rest) {
        ordered |> push(g)
    }
    if (key_exists(id_groups, other)) {
        ordered |> push(other)
    }
    for (g in ordered) {
        sort(id_groups[g]) $(a, b) {
            return a.text < b.text
        }
        r.panels["ids"] |> push_heading(g)
        for (line in id_groups[g]) {
            r.panels["ids"] |> push(line)
        }
    }

    // not bound
    var reasons : table<string; array<string>>
    var reason_order : array<string>
    for (f in h.fns) {
        if (!key_exists(r.sigs, f.name)) {
            let reason = unbound_reason(f)
            if (!key_exists(reasons, reason)) {
                reason_order |> push(reason)
            }
            reasons[reason] |> push(f.name)
            r.counts["unbound"] ++
        }
    }
    for (reason in reason_order) {
        r.panels["unbound"] |> push_heading(reason)
        for (line in wrap_words(join(reasons[reason], " "), 100)) {
            r.panels["unbound"] |> push(Line(text = line, html = esc(line)))
        }
    }
}

struct Field {
    name : string
    type_name : string
    offset : uint
}

def add_structs(var r : Reference; h : Headers; mod : Module?) {
    var reflected : table<string; array<Field>>
    module_for_each_annotation(mod) $(value) {
        if (value.isBasicStructureAnnotation) {
            var ann = unsafe(reinterpret<BasicStructureAnnotation?>(value))
            var fields : array<Field>
            for_each_field(*ann) $(name, _cpp_name, xtype, offset) {
                fields |> push(Field(name = name, type_name = type_text(xtype), offset = offset))
            }
            reflected |> emplace(string(value.name), fields)
        }
    }
    var names : array<string>
    for (name in keys(reflected)) {
        names |> push(name)
    }
    sort(names)
    for (name in names) {
        sort(reflected[name]) $(a, b) {
            return a.offset < b.offset
        }
        if (!empty(r.panels["structs"])) {
            r.panels["structs"] |> push(Line())
        }
        r.panels["structs"] |> push(Line(text = "struct {name}", html = "<span class=\"k\">struct</span> <span class=\"f\">{name}</span>", is_code = true))
        for (f in reflected[name]) {
            r.panels["structs"] |> push(Line(text = "    {f.name} : {f.type_name}", html = "    {f.name} : {type_span(f.type_name)}",
                                             comment = h.field_comments?["{name}.{f.name}"] ?? "", is_code = true))
        }
        r.counts["structs"] ++
    }
}

def add_enums(var r : Reference; h : Headers; mod : Module?) {
    var names : array<string>
    var entries : table<string; array<tuple<string; string>>>
    for_each_enumeration(mod) $(value) {
        var list : array<tuple<string; string>>
        for (entry in value.list) {
            list |> push((string(entry.name), describe(entry.value)))
        }
        names |> push(string(value.name))
        entries |> emplace(string(value.name), list)
    }
    sort(names)
    for (name in names) {
        if (!empty(r.panels["enums"])) {
            r.panels["enums"] |> push(Line())
        }
        r.panels["enums"] |> push(Line(text = "enum {name}", html = "<span class=\"k\">enum</span> <span class=\"f\">{name}</span>", is_code = true))
        for (item in entries[name]) {
            r.panels["enums"] |> push(Line(text = "    {item._0} = {item._1}", html = "    {item._0} = {esc(item._1)}",
                                           comment = h.value_comments?[item._0] ?? "", is_code = true))
        }
        r.counts["enums"] ++
    }
}

// ── page ───────────────────────────────────────────────────────────────────────

def arg_value(args : array<string>; name : string) : string {
    let at = find_index(args, name)
    if (at < 0 || at + 1 >= length(args)) {
        panic("missing {name}")
    }
    return args[at + 1]
}

def header_version(lines : array<string>) : string {
    var parts : array<string>
    for (key in fixed_array("MAJOR", "MINOR", "PATCH")) {
        let prefix = "#define FLECS_VERSION_{key} "
        for (line in lines) {
            if (starts_with(line, prefix)) {
                let rest <- split(strip(slice(line, length(prefix))), " ")
                parts |> push(rest[0])
            }
        }
    }
    if (length(parts) != 3) {
        panic("FLECS_VERSION_* not found in flecs.h")
    }
    return join(parts, ".")
}

def report_errors() : bool {
    if (empty(errors)) {
        return false
    }
    print("gen_cheatsheet: failed\n")
    for (e in errors) {
        print("  {e}\n")
    }
    return true
}

def header_files(inc_dir : string; sub : string) : array<string> {
    var res : array<string>
    dir("{inc_dir}/{sub}") $(n) {
        if (ends_with(n, ".h")) {
            res |> push("{inc_dir}/{sub}/{n}")
        }
    }
    sort(res)
    return <- res
}

// daslang.exe uses the result as the process exit code.
[export]
def main : int {
    let args <- get_command_line_arguments()
    let root = arg_value(args, "--root")
    let flecs_src = arg_value(args, "--flecs-src")
    let check = find_index(args, "--check") >= 0
    let inc_dir = "{flecs_src}/include"

    let flecs_h <- read_lines("{inc_dir}/flecs.h")
    let version = header_version(flecs_h)
    let module_version = flecs_version()
    if (find(module_version, version) < 0) {
        fail("the built module is flecs {module_version} but the headers are {version}. Run manage.sh build.")
        report_errors()
        return 1
    }

    // explained tier
    var ex : Explained
    reflect_module(find_module_named("flecs_cpp"), ex.sigs)
    reflect_module(find_module_named("flecs_helpers"), ex.sigs)
    parse_docs("{root}/dasFlecs/flecs/flecs_cpp.das", ex.docs)
    parse_docs("{root}/dasFlecs/flecs/flecs_helpers.das", ex.docs)
    let macros_mod = find_module_named("flecs_macros")
    for_each_call_macro(macros_mod) $(name) {
        ex.macros[clone_string(name)] = true
    }
    module_for_each_annotation(macros_mod) $(value) {
        ex.macros[string(value.name)] = true
    }
    let flecs_mod = find_module_named("flecs")
    for_each_global(flecs_mod) $(value) {
        ex.bound_ids[string(value.name)] = true
    }
    for_each_function(flecs_mod, "") $(func) {
        ex.bound_ids[string(func.name)] = true
    }

    let notes <- sections()
    var left = ""
    var right = ""
    var nav : array<string>
    for (s in notes) {
        let html = section_html(ex, root, s)
        if (s.right) {
            right += html
        } else {
            left += html
        }
        nav |> push("<a href=\"#{s.id}\">{esc(s.title)}</a>")
    }
    check_coverage(ex)

    // reference tier
    var h : Headers
    parse_header(h, "{inc_dir}/flecs.h", "core", "flecs.h")
    for (f in header_files(inc_dir, "flecs/addons")) {
        let base = slice(f, length(inc_dir) + 1)
        if (base != "flecs/addons/flecs_cpp.h" && base != "flecs/addons/flecs_c.h" && base != "flecs/addons/os_api_impl.h") {
            parse_header(h, f, "addons", slice(base, 13))
        }
    }
    for (f in header_files(inc_dir, "flecs/datastructures")) {
        parse_header(h, f, "other", "datastructures: {slice(f, length(inc_dir) + 22)}")
    }
    parse_header(h, "{inc_dir}/flecs/os_api.h", "other", "os_api.h")

    var r : Reference
    for_each_function(flecs_mod, "") $(func) {
        if (!func.flags.privateFunction) {
            r.sigs[string(func.name)] |> push(make_sig(func))
        }
    }
    for (list in values(r.sigs)) {
        sort(list) $(a, b) {
            return a.arity != b.arity ? a.arity < b.arity : a.text < b.text
        }
    }
    build_reference(r, h, flecs_mod)
    add_structs(r, h, flecs_mod)
    add_enums(r, h, flecs_mod)

    if (report_errors()) {
        return 1
    }

    let n_core = r.counts?["core"] ?? 0
    let n_addons = r.counts?["addons"] ?? 0
    let n_other = r.counts?["other"] ?? 0
    let n_additions = r.counts?["additions"] ?? 0
    let n_ids = r.counts?["ids"] ?? 0
    let n_structs = r.counts?["structs"] ?? 0
    let n_enums = r.counts?["enums"] ?? 0
    let n_unbound = r.counts?["unbound"] ?? 0
    var raw_left = details_html(r, "c-core", "core: flecs.h ({n_core} functions)", "core")
    raw_left += details_html(r, "c-additions", "dasFlecs additions: callbacks, strings, logging ({n_additions} functions)", "additions")
    raw_left += details_html(r, "c-other", "datastructures and OS ({n_other} functions)", "other")
    raw_left += details_html(r, "c-enums", "enums ({n_enums})", "enums")
    raw_left += details_html(r, "c-unbound", "not bound ({n_unbound} header functions)", "unbound")
    var raw_right = details_html(r, "c-addons", "addons ({n_addons} functions)", "addons")
    raw_right += details_html(r, "c-ids", "built-in ids and constants ({n_ids})", "ids")
    raw_right += details_html(r, "c-structs", "structs ({n_structs})", "structs")
    nav |> push("<a href=\"#c-core\">C: core</a>")
    nav |> push("<a href=\"#c-addons\">C: addons</a>")
    nav |> push("<a href=\"#c-ids\">C: ids</a>")
    nav |> push("<a href=\"#c-structs\">C: structs</a>")
    nav |> push("<a href=\"#c-unbound\">not bound</a>")

    var page = read_text("{root}/docs/gen/cheatsheet.template.html")
    page = replace(page, "@@VERSION@@", version)
    page = replace(page, "@@NAV@@", join(nav, ""))
    page = replace(page, "@@LEFT@@", left)
    page = replace(page, "@@RIGHT@@", right)
    page = replace(page, "@@RAW_LEFT@@", raw_left)
    page = replace(page, "@@RAW_RIGHT@@", raw_right)

    let out_path = "{root}/docs/cheatsheet.html"
    if (check) {
        var up_to_date = false
        fopen(out_path, "rb") $(f) {
            if (f != null) {
                up_to_date = replace(fread(f), "\r", "") == page
            }
        }
        if (!up_to_date) {
            print("docs/cheatsheet.html is out of date. Run: bash manage.sh gen-docs\n")
            return 1
        }
        print("docs/cheatsheet.html is up to date\n")
        return 0
    }
    fopen(out_path, "wb") $(f) {
        if (f == null) {
            panic("can't write {out_path}")
        }
        fwrite(f, page)
    }
    var explained = 0
    for (k in keys(ex.documented)) {
        explained++
    }
    print("wrote docs/cheatsheet.html: flecs {version}, {length(notes)} sections, {explained} daslang signatures, ")
    print("{n_core + n_addons + n_other + n_additions} C functions, {n_ids} ids, ")
    print("{n_structs} structs, {n_enums} enums, {n_unbound} not bound\n")
    return 0
}
