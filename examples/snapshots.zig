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
