const std = @import("std");
const builtin = @import("builtin");

pub fn build(b: *std.Build) void {
    var target_query = b.standardTargetOptionsQueryOnly(.{});

    if (target_query.os_tag == null) {
        target_query.os_tag = builtin.target.os.tag;
    }
    if (target_query.cpu_arch == null) {
        target_query.cpu_arch = builtin.target.cpu.arch;
    }

    if (target_query.os_tag == .windows and target_query.abi == null) {
        target_query.abi = .gnu;
    }

    const target = b.resolveTargetQuery(target_query);
    const optimize = b.standardOptimizeOption(.{});
    const target_os = target.result.os.tag;
    const target_abi = target.result.abi;

    const define_moulde = b.createModule(.{
        .root_source_file = b.path("src/define_space/TypeDefine.zig"),

        .target = target,
        .optimize = optimize,
    });

    const exe = b.addExecutable(.{
        .name = "FN_Simulation",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/SandBox/main.zig"),
            .target = target,
            .optimize = optimize,

            .imports = &.{
                .{ .name = "FNdefine", .module = define_moulde },
            },
        }),
    });

    const sdl_mod = b.addModule("sdl3", .{
        .root_source_file = b.path("Third_Party/SDL/src_zig_sdl/sdl.zig"),
        .target = target,
        .optimize = optimize,
    });
    sdl_mod.addIncludePath(b.path("Third_Party/SDL/sdl/include"));
    exe.root_module.addImport("sdl3", sdl_mod);

    const cmake_cfg = switch (optimize) {
        .Debug => "Debug",
        .ReleaseSafe, .ReleaseFast, .ReleaseSmall => "Release",
    };

    const sdl_src = "Third_Party/SDL/sdl";
    const sdl_build = "zig-out/sdl-vendor";

    const cmake_configure = makeCmakeConfigureStep(
        b,
        target_os,
        target_abi,
        sdl_src,
        sdl_build,
        cmake_cfg,
    );

    const cmake_build = b.addSystemCommand(&.{
        "cmake",
        "--build",
        sdl_build,
        "--config",
        cmake_cfg,
    });
    cmake_build.step.dependOn(&cmake_configure.step);
    exe.step.dependOn(&cmake_build.step);

    exe.addIncludePath(b.path("Third_Party/SDL/sdl/include"));

    switch (target_os) {
        .windows => {
            if (target_abi == .msvc) {
                exe.addLibraryPath(b.path(b.fmt("{s}\\{s}", .{ sdl_build, cmake_cfg })));
            } else {
                exe.addLibraryPath(b.path(sdl_build));
            }
        },
        else => {
            exe.addLibraryPath(b.path(sdl_build));
        },
    }

    exe.linkSystemLibrary("SDL3");

    switch (target_os) {
        .windows => {
            exe.linkSystemLibrary("user32");
            exe.linkSystemLibrary("gdi32");
            exe.linkSystemLibrary("winmm");
            exe.linkSystemLibrary("imm32");
            exe.linkSystemLibrary("ole32");
            exe.linkSystemLibrary("oleaut32");
            exe.linkSystemLibrary("version");
            exe.linkSystemLibrary("shell32");
            exe.linkSystemLibrary("setupapi");
            exe.linkSystemLibrary("hid");
            exe.linkSystemLibrary("advapi32");
        },
        .linux => {
            exe.linkSystemLibrary("m");
            exe.linkSystemLibrary("dl");
            exe.linkSystemLibrary("pthread");
        },
        .macos => {},
        else => {},
    }

    const enable_vulkan = b.option(bool, "vulkan", "Enable Vulkan") orelse true;

    if (enable_vulkan) {
        const vulkan_sdk = std.process.getEnvVarOwned(b.allocator, "VULKAN_SDK") catch
            @panic("VULKAN_SDK is not set");

        defer b.allocator.free(vulkan_sdk);

        const vk_include = b.fmt("{s}/Include", .{vulkan_sdk});
        exe.root_module.addIncludePath(.{ .cwd_relative = vk_include });

        if (target_os == .windows) {
            const vk_lib = b.fmt("{s}/Lib", .{vulkan_sdk});
            exe.addLibraryPath(.{ .cwd_relative = vk_lib });
        }

        switch (target_os) {
            .windows => exe.linkSystemLibrary("vulkan-1"),
            .linux => exe.linkSystemLibrary("vulkan"),
            .macos => exe.linkSystemLibrary("vulkan"),
            else => {},
        }
    }

    exe.linkLibC();

    const install_exe_name = if (target_os == .windows)
        "FN_Simulation.exe"
    else
        "FN_Simulation";

    const install_exe = b.addInstallBinFile(exe.getEmittedBin(), install_exe_name);
    b.getInstallStep().dependOn(&install_exe.step);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(&exe.step);

    if (b.args) |args| run_cmd.addArgs(args);

    const run_step = b.step("run", "Run FN_Simulation");
    run_step.dependOn(&run_cmd.step);
}

fn makeCmakeConfigureStep(
    b: *std.Build,
    target_os: std.Target.Os.Tag,
    target_abi: std.Target.Abi,
    sdl_src: []const u8,
    sdl_build: []const u8,
    cmake_cfg: []const u8,
) *std.Build.Step.Run {
    switch (target_os) {
        .windows => {
            if (target_abi == .gnu) {
                return b.addSystemCommand(&.{
                    "cmake",
                    "-S",
                    sdl_src,
                    "-B",
                    sdl_build,
                    "-G",
                    "Ninja",
                    b.fmt("-DCMAKE_BUILD_TYPE={s}", .{cmake_cfg}),
                    "-DCMAKE_C_COMPILER=F:/msys64/clang64/bin/clang.exe",
                    "-DCMAKE_CXX_COMPILER=F:/msys64/clang64/bin/clang++.exe",
                    "-DCMAKE_C_COMPILER_TARGET=x86_64-w64-windows-gnu",
                    "-DCMAKE_CXX_COMPILER_TARGET=x86_64-w64-windows-gnu",
                    "-DSDL_SHARED=OFF",
                    "-DSDL_STATIC=ON",
                    "-DSDL_TESTS=OFF",
                    "-DSDL_EXAMPLES=OFF",
                    "-DSDL_INSTALL=OFF",
                });
            } else {
                return b.addSystemCommand(&.{
                    "cmake",
                    "-S",
                    sdl_src,
                    "-B",
                    sdl_build,
                    "-G",
                    "Visual Studio 17 2022",
                    "-A",
                    "x64",
                    "-T",
                    "ClangCL",
                    "-DCMAKE_SYSTEM_VERSION=10.0.22621.0",
                    "-DSDL_SHARED=OFF",
                    "-DSDL_STATIC=ON",
                    "-DSDL_TESTS=OFF",
                    "-DSDL_EXAMPLES=OFF",
                    "-DSDL_INSTALL=OFF",
                });
            }
        },
        else => {
            return b.addSystemCommand(&.{
                "cmake",
                "-S",
                sdl_src,
                "-B",
                sdl_build,
                b.fmt("-DCMAKE_BUILD_TYPE={s}", .{cmake_cfg}),
                "-DSDL_SHARED=OFF",
                "-DSDL_STATIC=ON",
                "-DSDL_TESTS=OFF",
                "-DSDL_EXAMPLES=OFF",
                "-DSDL_INSTALL=OFF",
            });
        },
    }
}
