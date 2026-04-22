const std = @import("std");
const abi = @import("api.zig").abi;
const probe = @import("probe.zig");

test "probeJson reports aggregate stats for nested JSON" {
    const json =
        \\{"name":"dart","features":["ffi",true,null,3],"meta":{"stars":4}}
    ;

    const result = probe.probeJson(json.ptr, json.len);
    try std.testing.expectEqual(abi.JsonProbeStatus.ok, result.status);
    try std.testing.expectEqual(abi.JsonValueKind.object, result.root_kind);
    try std.testing.expectEqual(@as(u32, 3), result.top_level_length);
    try std.testing.expectEqual(@as(u32, 2), result.object_count);
    try std.testing.expectEqual(@as(u32, 1), result.array_count);
    try std.testing.expectEqual(@as(u32, 2), result.string_count);
    try std.testing.expectEqual(@as(u32, 2), result.number_count);
    try std.testing.expectEqual(@as(u32, 1), result.bool_count);
    try std.testing.expectEqual(@as(u32, 1), result.null_count);
    try std.testing.expectEqual(@as(u64, 21), result.total_key_bytes);
    try std.testing.expectEqual(@as(u64, 7), result.total_string_bytes);
    try std.testing.expectEqual(@as(u32, 3), result.max_depth);
}

test "probeJson returns structured failures" {
    const invalid = probe.probeJson("{\"name\": [1, 2, }".ptr, "{\"name\": [1, 2, }".len);
    try std.testing.expectEqual(abi.JsonProbeStatus.invalid_json, invalid.status);

    const empty = probe.probeJson(&.{}, 0);
    try std.testing.expectEqual(abi.JsonProbeStatus.empty_input, empty.status);
}

test "rootObjectHasKey matches direct object keys" {
    const json = "{\"name\":\"dart\",\"meta\":{\"stars\":4},\"enabled\":true}";

    try std.testing.expect(probe.rootObjectHasKey(json.ptr, json.len, "name".ptr, "name".len));
    try std.testing.expect(probe.rootObjectHasKey(json.ptr, json.len, "meta".ptr, "meta".len));
    try std.testing.expect(!probe.rootObjectHasKey(json.ptr, json.len, "missing".ptr, "missing".len));
    try std.testing.expect(!probe.rootObjectHasKey("[1, 2, 3]".ptr, "[1, 2, 3]".len, "name".ptr, "name".len));
}
