const std = @import("std");
const Ast = std.zig.Ast;

const Allocator = std.mem.Allocator;

const Member = struct {
    name: []const u8,
    type: ?[]const u8 = null,
    value: ?[]const u8 = null,
};

const TypeDecl = struct {
    name: []const u8,
    kind: []const u8,
    layout: ?[]const u8 = null,
    tag_type: ?[]const u8 = null,
    members: []const Member,
};

const ParamDecl = struct {
    name: []const u8,
    type: []const u8,
};

const FunctionDecl = struct {
    name: []const u8,
    return_type: []const u8,
    params: []const ParamDecl,
};

const GlobalDecl = struct {
    name: []const u8,
    type: []const u8,
    mutable: bool,
};

const Document = struct {
    types: []const TypeDecl,
    functions: []const FunctionDecl,
    globals: []const GlobalDecl,
};

const RawMember = struct {
    name: []const u8,
    type: ?[]const u8 = null,
    value: ?[]const u8 = null,
};

const RawTypeDecl = struct {
    name: []const u8,
    scope: []const u8,
    kind: []const u8,
    layout: ?[]const u8 = null,
    tag_type: ?[]const u8 = null,
    members: []const RawMember,
};

const RawParamDecl = struct {
    name: []const u8,
    type: []const u8,
};

const RawFunctionDecl = struct {
    name: []const u8,
    scope: []const u8,
    return_type: []const u8,
    params: []const RawParamDecl,
};

const RawGlobalDecl = struct {
    name: []const u8,
    scope: []const u8,
    type: []const u8,
    mutable: bool,
};

const Extractor = struct {
    allocator: Allocator,
    raw_types: std.ArrayList(RawTypeDecl),
    raw_functions: std.ArrayList(RawFunctionDecl),
    raw_globals: std.ArrayList(RawGlobalDecl),
    visited_files: std.StringHashMap(void),

    fn init(allocator: Allocator) Extractor {
        return .{
            .allocator = allocator,
            .raw_types = .empty,
            .raw_functions = .empty,
            .raw_globals = .empty,
            .visited_files = std.StringHashMap(void).init(allocator),
        };
    }

    fn collect(
        self: *Extractor,
        root_source_file: []const u8,
    ) anyerror!Document {
        const resolved_root = try std.fs.cwd().realpathAlloc(
            self.allocator,
            root_source_file,
        );
        try self.collectModule(resolved_root, "");
        return self.finalize();
    }

    fn collectModule(
        self: *Extractor,
        module_path: []const u8,
        scope: []const u8,
    ) anyerror!void {
        if (self.visited_files.contains(module_path)) {
            return;
        }
        try self.visited_files.put(module_path, {});

        const source = try std.fs.cwd().readFileAlloc(
            self.allocator,
            module_path,
            1024 * 1024,
        );
        const source_z = try self.allocator.dupeZ(u8, source);

        var tree = try Ast.parse(self.allocator, source_z, .zig);
        defer tree.deinit(self.allocator);

        const module_dir = std.fs.path.dirname(module_path) orelse ".";
        try self.visitDeclNodes(
            &tree,
            tree.rootDecls(),
            scope,
            module_dir,
        );
    }

    fn visitDeclNodes(
        self: *Extractor,
        tree: *const Ast,
        decl_nodes: []const Ast.Node.Index,
        scope: []const u8,
        module_dir: []const u8,
    ) anyerror!void {
        var fn_buffer: [1]Ast.Node.Index = undefined;
        var container_buffer: [2]Ast.Node.Index = undefined;

        for (decl_nodes) |node| {
            if (tree.fullFnProto(&fn_buffer, node)) |fn_proto| {
                try self.maybeCollectFunction(tree, fn_proto, scope);
                continue;
            }

            if (tree.fullVarDecl(node)) |var_decl| {
                try self.collectVarDecl(
                    tree,
                    &container_buffer,
                    var_decl,
                    scope,
                    module_dir,
                );
            }
        }
    }

    fn maybeCollectFunction(
        self: *Extractor,
        tree: *const Ast,
        fn_proto: anytype,
        scope: []const u8,
    ) anyerror!void {
        const storage = tokenOrNull(tree, fn_proto.extern_export_inline_token);
        if (storage == null or !std.mem.eql(u8, storage.?, "export")) {
            return;
        }

        if (fn_proto.name_token == null) {
            return;
        }

        const return_type_node = fn_proto.ast.return_type.unwrap() orelse
            return error.MissingReturnType;

        var params = std.ArrayList(RawParamDecl).empty;
        var iterator = fn_proto.iterate(tree);
        while (iterator.next()) |param| {
            const type_node = param.type_expr orelse
                return error.UnsupportedParameter;
            const name_token = param.name_token orelse
                return error.UnsupportedUnnamedParameter;

            try params.append(self.allocator, .{
                .name = try self.allocator.dupe(
                    u8,
                    tree.tokenSlice(name_token),
                ),
                .type = try self.allocator.dupe(
                    u8,
                    nodeSource(tree, type_node),
                ),
            });
        }

        try self.raw_functions.append(self.allocator, .{
            .name = try self.allocator.dupe(
                u8,
                tree.tokenSlice(fn_proto.name_token.?),
            ),
            .scope = try self.allocator.dupe(u8, scope),
            .return_type = try self.allocator.dupe(
                u8,
                nodeSource(tree, return_type_node),
            ),
            .params = try params.toOwnedSlice(self.allocator),
        });
    }

    fn collectVarDecl(
        self: *Extractor,
        tree: *const Ast,
        container_buffer: *[2]Ast.Node.Index,
        var_decl: anytype,
        scope: []const u8,
        module_dir: []const u8,
    ) anyerror!void {
        const name = tree.tokenSlice(var_decl.ast.mut_token + 1);
        const qualified_name = try qualifyName(self.allocator, scope, name);

        if (tokenOrNull(tree, var_decl.extern_export_token)) |storage| {
            if (std.mem.eql(u8, storage, "export")) {
                const type_node = var_decl.ast.type_node.unwrap() orelse
                    return error.MissingGlobalType;

                try self.raw_globals.append(self.allocator, .{
                    .name = try self.allocator.dupe(u8, name),
                    .scope = try self.allocator.dupe(u8, scope),
                    .type = try self.allocator.dupe(
                        u8,
                        nodeSource(tree, type_node),
                    ),
                    .mutable = std.mem.eql(
                        u8,
                        tree.tokenSlice(var_decl.ast.mut_token),
                        "var",
                    ),
                });
                return;
            }
        }

        if (!std.mem.eql(u8, tree.tokenSlice(var_decl.ast.mut_token), "const")) {
            return;
        }

        const init_node = var_decl.ast.init_node.unwrap() orelse return;
        const init_source = nodeSource(tree, init_node);

        if (try importPathFromNodeSource(self.allocator, init_source)) |import_path| {
            const resolved_path = try std.fs.path.resolve(
                self.allocator,
                &.{ module_dir, import_path },
            );
            try self.collectModule(resolved_path, qualified_name);
            return;
        }

        const container = tree.fullContainerDecl(container_buffer, init_node) orelse
            return;
        const kind = tree.tokenSlice(container.ast.main_token);
        if (!std.mem.eql(u8, kind, "struct") and
            !std.mem.eql(u8, kind, "union") and
            !std.mem.eql(u8, kind, "enum"))
        {
            return;
        }

        var members = std.ArrayList(RawMember).empty;
        for (container.ast.members) |member_node| {
            const field = tree.fullContainerField(member_node) orelse continue;

            if (field.ast.tuple_like and !std.mem.eql(u8, kind, "enum")) {
                return error.UnsupportedTupleLikeField;
            }

            try members.append(self.allocator, .{
                .name = try self.allocator.dupe(
                    u8,
                    tree.tokenSlice(field.ast.main_token),
                ),
                .type = if (std.mem.eql(u8, kind, "enum"))
                    null
                else if (field.ast.type_expr.unwrap()) |type_node|
                    try self.allocator.dupe(u8, nodeSource(tree, type_node))
                else
                    null,
                .value = if (field.ast.value_expr.unwrap()) |value_node|
                    try self.allocator.dupe(u8, nodeSource(tree, value_node))
                else
                    null,
            });
        }

        try self.raw_types.append(self.allocator, .{
            .name = qualified_name,
            .scope = qualified_name,
            .kind = try self.allocator.dupe(u8, kind),
            .layout = if (tokenOrNull(tree, container.layout_token)) |layout|
                try self.allocator.dupe(u8, layout)
            else
                null,
            .tag_type = if (container.ast.arg.unwrap()) |arg_node|
                try self.allocator.dupe(u8, nodeSource(tree, arg_node))
            else
                null,
            .members = try members.toOwnedSlice(self.allocator),
        });

        try self.visitDeclNodes(
            tree,
            container.ast.members,
            qualified_name,
            module_dir,
        );
    }

    fn finalize(self: *Extractor) anyerror!Document {
        var known_types = std.StringHashMap(void).init(self.allocator);
        for (self.raw_types.items) |type_decl| {
            try known_types.put(type_decl.name, {});
        }

        var types = std.ArrayList(TypeDecl).empty;
        for (self.raw_types.items) |type_decl| {
            var members = std.ArrayList(Member).empty;
            for (type_decl.members) |member| {
                try members.append(self.allocator, .{
                    .name = member.name,
                    .type = if (member.type) |type_source|
                        try canonicalizeTypeSource(
                            self.allocator,
                            type_source,
                            type_decl.scope,
                            &known_types,
                        )
                    else
                        null,
                    .value = member.value,
                });
            }

            try types.append(self.allocator, .{
                .name = type_decl.name,
                .kind = type_decl.kind,
                .layout = type_decl.layout,
                .tag_type = if (type_decl.tag_type) |type_source|
                    try canonicalizeTypeSource(
                        self.allocator,
                        type_source,
                        type_decl.scope,
                        &known_types,
                    )
                else
                    null,
                .members = try members.toOwnedSlice(self.allocator),
            });
        }

        var functions = std.ArrayList(FunctionDecl).empty;
        for (self.raw_functions.items) |function_decl| {
            var params = std.ArrayList(ParamDecl).empty;
            for (function_decl.params) |param| {
                try params.append(self.allocator, .{
                    .name = param.name,
                    .type = try canonicalizeTypeSource(
                        self.allocator,
                        param.type,
                        function_decl.scope,
                        &known_types,
                    ),
                });
            }

            try functions.append(self.allocator, .{
                .name = function_decl.name,
                .return_type = try canonicalizeTypeSource(
                    self.allocator,
                    function_decl.return_type,
                    function_decl.scope,
                    &known_types,
                ),
                .params = try params.toOwnedSlice(self.allocator),
            });
        }

        var globals = std.ArrayList(GlobalDecl).empty;
        for (self.raw_globals.items) |global_decl| {
            try globals.append(self.allocator, .{
                .name = global_decl.name,
                .type = try canonicalizeTypeSource(
                    self.allocator,
                    global_decl.type,
                    global_decl.scope,
                    &known_types,
                ),
                .mutable = global_decl.mutable,
            });
        }

        return .{
            .types = try types.toOwnedSlice(self.allocator),
            .functions = try functions.toOwnedSlice(self.allocator),
            .globals = try globals.toOwnedSlice(self.allocator),
        };
    }
};

fn nodeSource(tree: *const Ast, node: Ast.Node.Index) []const u8 {
    const span = tree.nodeToSpan(node);
    return tree.source[span.start..span.end];
}

fn tokenOrNull(tree: *const Ast, token: ?Ast.TokenIndex) ?[]const u8 {
    return if (token) |t| tree.tokenSlice(t) else null;
}

fn qualifyName(
    allocator: Allocator,
    scope: []const u8,
    name: []const u8,
) anyerror![]const u8 {
    if (scope.len == 0) {
        return allocator.dupe(u8, name);
    }

    return std.fmt.allocPrint(allocator, "{s}.{s}", .{ scope, name });
}

fn importPathFromNodeSource(
    allocator: Allocator,
    source: []const u8,
) anyerror!?[]const u8 {
    const trimmed = std.mem.trim(u8, source, " \t\r\n");
    if (!std.mem.startsWith(u8, trimmed, "@import(") or
        !std.mem.endsWith(u8, trimmed, ")"))
    {
        return null;
    }

    const argument = std.mem.trim(
        u8,
        trimmed["@import(".len .. trimmed.len - 1],
        " \t\r\n",
    );
    if (argument.len < 2 or argument[0] != '"' or argument[argument.len - 1] != '"') {
        return null;
    }

    const import_path = argument[1 .. argument.len - 1];
    if (!std.mem.endsWith(u8, import_path, ".zig")) {
        return null;
    }

    return @as([]const u8, try allocator.dupe(u8, import_path));
}

fn canonicalizeTypeSource(
    allocator: Allocator,
    source: []const u8,
    scope: []const u8,
    known_types: *const std.StringHashMap(void),
) anyerror![]const u8 {
    const normalized = try normalizeTypeSource(allocator, source);

    if (std.mem.startsWith(u8, normalized, "[*c]")) {
        return canonicalizePointerType(
            allocator,
            normalized["[*c]".len..],
            scope,
            known_types,
            .c,
        );
    }

    if (std.mem.startsWith(u8, normalized, "[*")) {
        return canonicalizeManyPointerType(
            allocator,
            normalized,
            scope,
            known_types,
        );
    }

    if (std.mem.startsWith(u8, normalized, "*")) {
        return canonicalizePointerType(
            allocator,
            normalized["*".len..],
            scope,
            known_types,
            .one,
        );
    }

    if (normalized.len != 0 and normalized[0] == '[') {
        return normalized;
    }

    if (isPrimitiveType(normalized)) {
        return normalized;
    }

    if (try resolveQualifiedTypeName(
        allocator,
        scope,
        normalized,
        known_types,
    )) |resolved_name| {
        return resolved_name;
    }

    return normalized;
}

const PointerKind = enum { one, c };

fn canonicalizePointerType(
    allocator: Allocator,
    source: []const u8,
    scope: []const u8,
    known_types: *const std.StringHashMap(void),
    kind: PointerKind,
) anyerror![]const u8 {
    const trimmed = std.mem.trim(u8, source, " ");
    const is_const = std.mem.startsWith(u8, trimmed, "const ");
    const child_source = if (is_const)
        trimmed["const ".len..]
    else
        trimmed;
    const child = try canonicalizeTypeSource(
        allocator,
        child_source,
        scope,
        known_types,
    );

    return switch (kind) {
        .one => std.fmt.allocPrint(
            allocator,
            "*{s}{s}",
            .{ if (is_const) "const " else "", child },
        ),
        .c => std.fmt.allocPrint(
            allocator,
            "[*c] {s}{s}",
            .{ if (is_const) "const " else "", child },
        ),
    };
}

fn canonicalizeManyPointerType(
    allocator: Allocator,
    source: []const u8,
    scope: []const u8,
    known_types: *const std.StringHashMap(void),
) anyerror![]const u8 {
    const close_index = std.mem.indexOfScalar(u8, source, ']') orelse
        return source;
    const header = source[2..close_index];
    const after_bracket = std.mem.trim(u8, source[close_index + 1 ..], " ");
    const is_const = std.mem.startsWith(u8, after_bracket, "const ");
    const child_source = if (is_const)
        after_bracket["const ".len..]
    else
        after_bracket;
    const child = try canonicalizeTypeSource(
        allocator,
        child_source,
        scope,
        known_types,
    );

    if (header.len == 0) {
        return std.fmt.allocPrint(
            allocator,
            "[*] {s}{s}",
            .{ if (is_const) "const " else "", child },
        );
    }

    if (header[0] != ':') {
        return source;
    }

    const sentinel = std.mem.trim(u8, header[1..], " ");
    return std.fmt.allocPrint(
        allocator,
        "[*: {s}] {s}{s}",
        .{ sentinel, if (is_const) "const " else "", child },
    );
}

fn normalizeTypeSource(
    allocator: Allocator,
    source: []const u8,
) anyerror![]const u8 {
    var buffer = std.ArrayList(u8).empty;
    var pending_space = false;

    for (source) |char| {
        if (std.ascii.isWhitespace(char)) {
            pending_space = buffer.items.len != 0;
            continue;
        }

        if (pending_space) {
            try buffer.append(allocator, ' ');
            pending_space = false;
        }

        try buffer.append(allocator, char);
    }

    return buffer.toOwnedSlice(allocator);
}

fn resolveQualifiedTypeName(
    allocator: Allocator,
    scope: []const u8,
    source: []const u8,
    known_types: *const std.StringHashMap(void),
) anyerror!?[]const u8 {
    var current_scope = scope;
    while (true) {
        const candidate = if (current_scope.len == 0)
            try allocator.dupe(u8, source)
        else
            try std.fmt.allocPrint(
                allocator,
                "{s}.{s}",
                .{ current_scope, source },
            );
        if (known_types.contains(candidate)) {
            return candidate;
        }

        if (current_scope.len == 0) {
            break;
        }

        current_scope = parentScope(current_scope);
    }

    return null;
}

fn parentScope(scope: []const u8) []const u8 {
    const last_dot = std.mem.lastIndexOfScalar(u8, scope, '.') orelse
        return "";
    return scope[0..last_dot];
}

fn isPrimitiveType(source: []const u8) bool {
    inline for (primitive_types) |primitive| {
        if (std.mem.eql(u8, source, primitive)) {
            return true;
        }
    }

    return false;
}

const primitive_types = [_][]const u8{
    "anyopaque",
    "bool",
    "c_char",
    "c_int",
    "c_long",
    "c_longdouble",
    "c_longlong",
    "c_short",
    "c_uint",
    "c_ulong",
    "c_ulonglong",
    "c_ushort",
    "f32",
    "f64",
    "i16",
    "i32",
    "i64",
    "i8",
    "isize",
    "u16",
    "u32",
    "u64",
    "u8",
    "usize",
    "void",
};

pub fn main() !void {
    var arena_state = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer arena_state.deinit();
    const allocator = arena_state.allocator();

    const args = try std.process.argsAlloc(allocator);
    if (args.len != 2) {
        std.debug.print(
            "usage: zig run zig_api_dump.zig -- <root-source-file>\\n",
            .{},
        );
        return error.InvalidArguments;
    }

    var extractor = Extractor.init(allocator);
    const document = try extractor.collect(args[1]);

    const stdout = std.fs.File.stdout().deprecatedWriter();
    try stdout.print("{f}\n", .{std.json.fmt(document, .{})});
}
