const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const lib = b.addLibrary(.{
        .name = "cjson_probe_example",
        .linkage = .dynamic,
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/root.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    configureCjson(b, lib);
    b.installArtifact(lib);

    const tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/probe_test.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    configureCjson(b, tests);

    const run_tests = b.addRunArtifact(tests);
    const test_step = b.step("test", "Run vendored cJSON Zig unit tests");
    test_step.dependOn(&run_tests.step);
}

fn configureCjson(b: *std.Build, compile: *std.Build.Step.Compile) void {
    // This example intentionally vendors a third-party C library and consumes
    // its public header through `@cImport` on the Zig side.
    compile.linkLibC();
    compile.root_module.addIncludePath(b.path("vendor/cjson"));
    compile.root_module.addCSourceFiles(.{
        .root = b.path("vendor/cjson"),
        .files = &.{"cJSON.c"},
        .flags = &.{ "-std=c89", "-Wall", "-Wextra" },
    });
}
