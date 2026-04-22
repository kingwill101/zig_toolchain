const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const lib = b.addLibrary(.{
        .name = "c_text_metrics_example",
        .linkage = .dynamic,
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/root.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    configureTextMetricsC(b, lib);
    b.installArtifact(lib);

    const tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/root.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    configureTextMetricsC(b, tests);

    const run_tests = b.addRunArtifact(tests);
    const test_step = b.step("test", "Run C text metrics Zig unit tests");
    test_step.dependOn(&run_tests.step);
}

fn configureTextMetricsC(b: *std.Build, compile: *std.Build.Step.Compile) void {
    compile.linkLibC();
    compile.root_module.addIncludePath(b.path("c"));
    compile.root_module.addCSourceFiles(.{
        .root = b.path("c"),
        .files = &.{"text_metrics.c"},
        .flags = &.{ "-std=c11", "-Wall", "-Wextra" },
    });
}
