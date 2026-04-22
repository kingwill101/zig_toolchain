const std = @import("std");
const Ast = std.zig.Ast;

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

fn nodeSource(tree: *const Ast, node: Ast.Node.Index) []const u8 {
    const span = tree.nodeToSpan(node);
    return tree.source[span.start..span.end];
}

fn tokenOrNull(tree: *const Ast, token: ?Ast.TokenIndex) ?[]const u8 {
    return if (token) |t| tree.tokenSlice(t) else null;
}

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);

    if (args.len != 2) {
        std.debug.print(
            "usage: zig run zig_api_dump.zig -- <root-source-file>\\n",
            .{},
        );
        return error.InvalidArguments;
    }

    const source = try std.fs.cwd().readFileAlloc(allocator, args[1], 1024 * 1024);
    defer allocator.free(source);

    const source_z = try allocator.dupeZ(u8, source);
    defer allocator.free(source_z);

    var tree = try Ast.parse(allocator, source_z, .zig);
    defer tree.deinit(allocator);

    var types = std.ArrayList(TypeDecl).empty;
    defer {
        for (types.items) |type_decl| allocator.free(type_decl.members);
        types.deinit(allocator);
    }

    var functions = std.ArrayList(FunctionDecl).empty;
    defer {
        for (functions.items) |function_decl| allocator.free(function_decl.params);
        functions.deinit(allocator);
    }

    var globals = std.ArrayList(GlobalDecl).empty;
    defer globals.deinit(allocator);

    var fn_buffer: [1]Ast.Node.Index = undefined;
    var container_buffer: [2]Ast.Node.Index = undefined;

    for (tree.rootDecls()) |node| {
        if (tree.fullFnProto(&fn_buffer, node)) |fn_proto| {
            const storage = tokenOrNull(&tree, fn_proto.extern_export_inline_token);
            if (storage == null or !std.mem.eql(u8, storage.?, "export")) continue;
            if (fn_proto.name_token == null) continue;

            const return_type_node = fn_proto.ast.return_type.unwrap() orelse
                return error.MissingReturnType;

            var params = std.ArrayList(ParamDecl).empty;
            defer params.deinit(allocator);

            var iterator = fn_proto.iterate(&tree);
            while (iterator.next()) |param| {
                const type_node = param.type_expr orelse return error.UnsupportedParameter;
                const name_token = param.name_token orelse return error.UnsupportedUnnamedParameter;

                try params.append(allocator, .{
                    .name = tree.tokenSlice(name_token),
                    .type = nodeSource(&tree, type_node),
                });
            }

            try functions.append(allocator, .{
                .name = tree.tokenSlice(fn_proto.name_token.?),
                .return_type = nodeSource(&tree, return_type_node),
                .params = try params.toOwnedSlice(allocator),
            });
            continue;
        }

        if (tree.fullVarDecl(node)) |var_decl| {
            const name = tree.tokenSlice(var_decl.ast.mut_token + 1);

            if (tokenOrNull(&tree, var_decl.extern_export_token)) |storage| {
                if (std.mem.eql(u8, storage, "export")) {
                    const type_node = var_decl.ast.type_node.unwrap() orelse
                        return error.MissingGlobalType;

                    try globals.append(allocator, .{
                        .name = name,
                        .type = nodeSource(&tree, type_node),
                        .mutable = std.mem.eql(
                            u8,
                            tree.tokenSlice(var_decl.ast.mut_token),
                            "var",
                        ),
                    });
                    continue;
                }
            }

            if (!std.mem.eql(u8, tree.tokenSlice(var_decl.ast.mut_token), "const")) {
                continue;
            }

            const init_node = var_decl.ast.init_node.unwrap() orelse continue;
            const container = tree.fullContainerDecl(&container_buffer, init_node) orelse continue;
            const kind = tree.tokenSlice(container.ast.main_token);
            if (!std.mem.eql(u8, kind, "struct") and
                !std.mem.eql(u8, kind, "union") and
                !std.mem.eql(u8, kind, "enum"))
            {
                continue;
            }

            var members = std.ArrayList(Member).empty;
            defer members.deinit(allocator);

            for (container.ast.members) |member_node| {
                const field = tree.fullContainerField(member_node) orelse continue;

                if (field.ast.tuple_like and !std.mem.eql(u8, kind, "enum")) {
                    return error.UnsupportedTupleLikeField;
                }

                try members.append(allocator, .{
                    .name = tree.tokenSlice(field.ast.main_token),
                    .type = if (std.mem.eql(u8, kind, "enum"))
                        null
                    else if (field.ast.type_expr.unwrap()) |type_node|
                        nodeSource(&tree, type_node)
                    else
                        null,
                    .value = if (field.ast.value_expr.unwrap()) |value_node|
                        nodeSource(&tree, value_node)
                    else
                        null,
                });
            }

            try types.append(allocator, .{
                .name = name,
                .kind = kind,
                .layout = if (tokenOrNull(&tree, container.layout_token)) |layout|
                    layout
                else
                    null,
                .tag_type = if (container.ast.arg.unwrap()) |arg_node|
                    nodeSource(&tree, arg_node)
                else
                    null,
                .members = try members.toOwnedSlice(allocator),
            });
        }
    }

    const document = Document{
        .types = types.items,
        .functions = functions.items,
        .globals = globals.items,
    };

    const stdout = std.fs.File.stdout().deprecatedWriter();
    try stdout.print("{f}\n", .{std.json.fmt(document, .{})});
}
