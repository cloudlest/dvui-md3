const std = @import("std");
const dvui = @import("dvui");

test "headless text capture" {
    var t = try dvui.testing.init(.{ .window_size = .{ .w = 200, .h = 80 } });
    defer t.deinit();
    try dvui.testing.settle(probe);
    try t.snapshot(@src(), probe, .{ .path = "capture" });
    try verifyCapture();
}

fn probe() !dvui.App.Result {
    dvui.windowRectPixels().fill(.{}, .{ .color = .{ .color = .fromHex("FFF7FF") } });
    dvui.labelNoFmt(@src(), "Material 3", .{}, .{ .gravity_x = 0.5, .gravity_y = 0.5 });
    return .ok;
}

fn verifyCapture() !void {
    const allocator = std.testing.allocator;
    const path = "snapshots/images/capture-md3.png";
    const bytes = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, path, allocator, .limited(1024 * 1024));
    defer allocator.free(bytes);

    const image = try dvui.Color.PMAImage.fromImageFile(path, allocator, bytes);
    defer allocator.free(image.pma);
    try std.testing.expectEqual(200, image.width);
    try std.testing.expectEqual(80, image.height);

    // A renderer without premultiplied texture blending can turn glyphs into opaque rectangles while still returning a valid PNG.
    var edges: usize = 0;
    for (image.pma) |pixel| {
        try std.testing.expectEqual(255, pixel.a);
        if (pixel.r > 30 and pixel.r < 230) edges += 1;
    }
    try std.testing.expect(edges > 40);
}

const md3 = @import("md3");
const foundations = @import("foundations.zig");

test "foundations" {
    var t = try dvui.testing.init(.{ .window_size = .{ .w = 794, .h = 540 } });
    defer t.deinit();
    md3.setTheme(.baseline(false));
    try dvui.testing.settle(foundations.frame);
    try t.snapshot(@src(), foundations.frame, .{ .path = "tokens-light" });
    md3.setTheme(.fromSeed(0x008675, true, .high));
    try dvui.testing.settle(foundations.frame);
    try t.snapshot(@src(), foundations.frame, .{ .path = "tokens-dark-high" });
}

test "actions" {
    try @import("action_snapshots.zig").render();
}

test "containers" {
    try @import("container_snapshots.zig").render();
}

test "selection" {
    try @import("selection_snapshots.zig").render();
}

test "slider" {
    try @import("slider_snapshots.zig").render();
}

test "chips" {
    try @import("chip_snapshots.zig").render();
}

test "segments" {
    try @import("segment_snapshots.zig").render();
}

test "fields" {
    try @import("field_snapshots.zig").render();
}

test "pickers" {
    try @import("picker_snapshots.zig").render();
}

test "indicators" {
    try @import("indicator_snapshots.zig").render();
}

test "tabs" {
    try @import("tab_snapshots.zig").render();
}

test "navigation" {
    try @import("navigation_snapshots.zig").render();
}

test "app bars" {
    try @import("app_bar_snapshots.zig").render();
}

test "dialogs" {
    try @import("dialog_snapshots.zig").render();
}

test "custom widget" {
    const Bookmarks = struct {
        pub const count = 2;
        pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
            var saved = index == 1;
            _ = @import("custom.zig").bookmark(@src(), &saved, disabled, opts);
        }
    };
    try @import("Sheet.zig").grid("custom", Bookmarks, 212, 96);
}

test "menus" {
    try @import("menu_snapshots.zig").render();
}

test "snackbars" {
    try @import("Sheet.zig").grid("snackbars", @import("snackbar_snapshots.zig"), 320, 144);
}

test "tooltips" {
    try @import("Sheet.zig").grid("tooltips", @import("tooltip_snapshots.zig"), 288, 216);
}

test "modal drawer" {
    try @import("Sheet.zig").grid("modal", @import("navigation_snapshots.zig").Modal, 312, 256);
}

test "gallery" {
    try @import("gallery_snapshots.zig").render();
}

test "additional actions" {
    try @import("variant_snapshots.zig").render();
}

test "title bars" {
    try @import("title_bar_snapshots.zig").render();
}
