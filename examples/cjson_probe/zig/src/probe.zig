const std = @import("std");
const abi = @import("api.zig").abi;

const c = @cImport({
    @cInclude("cJSON.h");
});

pub fn probeJson(data: [*]const u8, len: usize) abi.JsonProbeResult {
    if (len == 0) {
        return emptyResult(.empty_input);
    }

    const root = c.cJSON_ParseWithLengthOpts(@ptrCast(data), len, null, 0) orelse {
        return emptyResult(.invalid_json);
    };
    defer c.cJSON_Delete(root);

    var result = emptyResult(.ok);
    result.root_kind = kindFromNode(root);
    result.top_level_length = childCount(root);
    visitNode(root, 1, &result);
    return result;
}

pub fn rootObjectHasKey(
    data: [*]const u8,
    len: usize,
    key_data: [*]const u8,
    key_len: usize,
) bool {
    if (len == 0 or key_len == 0) {
        return false;
    }

    const root = c.cJSON_ParseWithLengthOpts(@ptrCast(data), len, null, 0) orelse {
        return false;
    };
    defer c.cJSON_Delete(root);

    if (c.cJSON_IsObject(root) == 0) {
        return false;
    }

    const key = key_data[0..key_len];
    var child = root.*.child;
    while (child != null) : (child = child.*.next) {
        if (child.*.string) |raw_key| {
            if (std.mem.eql(u8, std.mem.span(raw_key), key)) {
                return true;
            }
        }
    }

    return false;
}

fn emptyResult(status: abi.JsonProbeStatus) abi.JsonProbeResult {
    return .{
        .status = status,
        .root_kind = .invalid,
        .top_level_length = 0,
        .object_count = 0,
        .array_count = 0,
        .string_count = 0,
        .number_count = 0,
        .bool_count = 0,
        .null_count = 0,
        .total_key_bytes = 0,
        .total_string_bytes = 0,
        .max_depth = 0,
    };
}

fn childCount(node: *c.cJSON) u32 {
    if (c.cJSON_IsObject(node) == 0 and c.cJSON_IsArray(node) == 0) {
        return 0;
    }
    return @intCast(c.cJSON_GetArraySize(node));
}

fn visitNode(node: *c.cJSON, depth: u32, result: *abi.JsonProbeResult) void {
    if (depth > result.max_depth) {
        result.max_depth = depth;
    }

    switch (kindFromNode(node)) {
        .invalid => {},
        .object => result.object_count += 1,
        .array => result.array_count += 1,
        .string => {
            result.string_count += 1;
            if (node.*.valuestring) |value_string| {
                result.total_string_bytes += std.mem.span(value_string).len;
            }
        },
        .number => result.number_count += 1,
        .boolean => result.bool_count += 1,
        .null_value => result.null_count += 1,
    }

    if (c.cJSON_IsObject(node) == 0 and c.cJSON_IsArray(node) == 0) {
        return;
    }

    var child = node.*.child;
    while (child != null) : (child = child.*.next) {
        if (c.cJSON_IsObject(node) != 0) {
            if (child.*.string) |key| {
                result.total_key_bytes += std.mem.span(key).len;
            }
        }
        visitNode(child, depth + 1, result);
    }
}

fn kindFromNode(node: *c.cJSON) abi.JsonValueKind {
    if (c.cJSON_IsObject(node) != 0) {
        return .object;
    }
    if (c.cJSON_IsArray(node) != 0) {
        return .array;
    }
    if (c.cJSON_IsString(node) != 0) {
        return .string;
    }
    if (c.cJSON_IsNumber(node) != 0) {
        return .number;
    }
    if (c.cJSON_IsBool(node) != 0) {
        return .boolean;
    }
    if (c.cJSON_IsNull(node) != 0) {
        return .null_value;
    }
    return .invalid;
}
