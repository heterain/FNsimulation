const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const mod = b.addModule("sdl3", .{
        .root_source_file = b.path("src_zig_sdl/sdl.zig"),
        .target = target,
        .optimize = optimize,
    });

    mod.addIncludePath(b.path("sdl/include"));
}
