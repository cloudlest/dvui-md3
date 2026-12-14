const std = @import("std");

pub fn build(b: *std.Build) void {
    _ = b.addModule("dvui_md3", .{ .root_source_file = b.path("src/root.zig") });
    if (!b.isRoot()) return;

    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const headless = b.lazyDependency("dvui", .{
        .target = target,
        .optimize = optimize,
        .backend = .testing,
        .freetype = false,
        .@"tree-sitter" = false,
    }) orelse return;
    const sdl = b.lazyDependency("dvui", .{
        .target = target,
        .optimize = optimize,
        .backend = .sdl3,
        .freetype = false,
        .@"tree-sitter" = false,
        .@"snapshot-images" = "md3",
    }) orelse return;

    const library = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });
    library.addImport("dvui", headless.module("dvui_testing"));
    const unit = b.addTest(.{ .root_module = library });
    const test_step = b.step("test", "Run color, token and headless interaction tests");
    test_step.dependOn(&b.addRunArtifact(unit).step);

    const graphics = sdl.module("dvui_sdl3");
    const md3 = b.createModule(.{ .root_source_file = b.path("src/root.zig") });
    md3.addImport("dvui", graphics);
    const filters = b.option([]const []const u8, "snapshot-filter", "Render matching snapshot groups") orelse &.{};
    const snapshots = b.addTest(.{ .root_module = example(b, "examples/snapshots.zig", graphics, md3), .filters = filters });
    const render = b.addRunArtifact(snapshots);
    render.has_side_effects = true;
    render.setEnvironmentVariable("SDL_VIDEO_DRIVER", "offscreen");
    render.setEnvironmentVariable("SDL_RENDER_DRIVER", "opengl");
    render.setEnvironmentVariable("LIBGL_ALWAYS_SOFTWARE", "1");
    render.setEnvironmentVariable("EGL_LOG_LEVEL", "fatal");
    render.setEnvironmentVariable("DVUI_SNAPSHOT_WRITE", "1");
    b.step("snapshots", "Render PNGs under snapshots/images").dependOn(&render.step);

    const gallery = b.addExecutable(.{
        .name = "gallery",
        .root_module = example(b, "examples/gallery.zig", graphics, md3),
    });
    b.step("gallery", "Run the SDL3 gallery").dependOn(&b.addRunArtifact(gallery).step);
    b.step("check-gallery", "Build the gallery without launching it").dependOn(&gallery.step);

    if (target.result.cpu.arch == .x86_64 and target.result.os.tag == .linux) {
        for ([_]*std.Build.Step.Compile{ unit, snapshots, gallery }) |compile| {
            compile.use_llvm = false;
            compile.incremental = true;
        }
    }
}

fn example(b: *std.Build, path: []const u8, graphics: *std.Build.Module, md3: *std.Build.Module) *std.Build.Module {
    const module = b.createModule(.{
        .root_source_file = b.path(path),
        .target = graphics.resolved_target,
        .optimize = graphics.optimize,
    });
    module.addImport("dvui", graphics);
    module.addImport("md3", md3);
    return module;
}
