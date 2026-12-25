const std = @import("std");
const dvui = @import("dvui");
const shape = @import("../tokens/shape.zig");
const WindowFrame = @This();

radius: f32 = shape.medium,
resize_border: f32 = 6,

pub const expressive = WindowFrame{
    .radius = shape.large,
    .resize_border = 6,
};

pub const State = enum { restored, maximized, fullscreen };
pub const Hit = enum { outside, client, top_left, top, top_right, right, bottom_right, bottom, bottom_left, left };

/// Use the native drawable size and physical pixels per dp, excluding application zoom.
pub fn resolve(self: WindowFrame, size: dvui.Size.Physical, scale: f32, state: State) Geometry {
    const limit = @max(0, @min(size.w, size.h) / 2);
    const factor = if (state == .restored) @max(0, scale) else 0;
    return .{
        .size = size,
        .radius = std.math.clamp(self.radius * factor, 0, limit),
        .resize_border = std.math.clamp(self.resize_border * factor, 0, limit),
    };
}

pub const Geometry = struct {
    size: dvui.Size.Physical,
    radius: f32,
    resize_border: f32,

    // Sample the same pixel center for the shape mask and the pointer, mirrored into the nearest corner.
    fn sample(self: Geometry, point: dvui.Point.Physical) ?struct { x: f32, y: f32, depth: f32 } {
        if (point.x < 0 or point.y < 0 or point.x >= self.size.w or point.y >= self.size.h) return null;
        const px = @floor(point.x) + 0.5;
        const py = @floor(point.y) + 0.5;
        const x = @min(px, self.size.w - px);
        const y = @min(py, self.size.h - py);
        const dx = self.radius - x;
        const dy = self.radius - y;
        const depth = if (dx > 0 and dy > 0) self.radius - @sqrt(dx * dx + dy * dy) else @min(x, y);
        return .{ .x = x, .y = y, .depth = depth };
    }

    pub fn alphaAt(self: Geometry, point: dvui.Point.Physical) u8 {
        const pixel = self.sample(point) orelse return 0;
        return coverage(pixel.depth);
    }

    fn coverage(depth: f32) u8 {
        return @intFromFloat(@round(std.math.clamp(depth + 0.5, 0, 1) * 255));
    }

    pub fn hitTest(self: Geometry, point: dvui.Point.Physical) Hit {
        const pixel = self.sample(point) orelse return .outside;
        if (coverage(pixel.depth) == 0) return .outside;
        if (self.resize_border == 0 or pixel.depth >= self.resize_border) return .client;

        const left = point.x < self.size.w / 2;
        const top = point.y < self.size.h / 2;
        const corner = @max(self.radius, self.resize_border);
        if (pixel.x < corner and pixel.y < corner) {
            if (top) return if (left) .top_left else .top_right;
            return if (left) .bottom_left else .bottom_right;
        }
        if (pixel.x < pixel.y) return if (left) .left else .right;
        return if (top) .top else .bottom;
    }
};

test "rounded frame uses the same antialiased edge for sizing and visibility" {
    const geometry = (WindowFrame{}).resolve(.{ .w = 100, .h = 60 }, 1, .restored);
    try std.testing.expectEqual(12, geometry.radius);
    try std.testing.expectEqual(6, geometry.resize_border);
    try std.testing.expectEqual(0, geometry.alphaAt(.{}));
    try std.testing.expectEqual(255, geometry.alphaAt(.{ .x = 12 }));
    try std.testing.expectEqual(255, geometry.alphaAt(.{ .x = 50, .y = 30 }));
    const alpha = geometry.alphaAt(.{ .x = 3, .y = 3 });
    try std.testing.expect(alpha > 0 and alpha < 255);
    try std.testing.expectEqual(alpha, geometry.alphaAt(.{ .x = 96, .y = 56 }));

    const cases = [_]struct { f32, f32, Hit }{
        .{ 0, 0, .outside },        .{ 99, 0, .outside },     .{ 0, 59, .outside },
        .{ 99, 59, .outside },      .{ 3, 3, .top_left },     .{ 99, 9, .top_right },
        .{ 90, 59, .bottom_right }, .{ 6, 53, .bottom_left }, .{ 50, 0, .top },
        .{ 99, 30, .right },        .{ 50, 59, .bottom },     .{ 0, 30, .left },
        .{ 50, 6, .client },        .{ 9, 9, .client },       .{ 100, 30, .outside },
    };
    for (cases) |case| try std.testing.expectEqual(case[2], geometry.hitTest(.{ .x = case[0], .y = case[1] }));
}

test "frame scaling, window states and independent square and fixed size options" {
    const config = WindowFrame{};
    const size = dvui.Size.Physical.all(100);
    const scaled = config.resolve(size, 1.5, .restored);
    try std.testing.expectEqual(18, scaled.radius);
    try std.testing.expectEqual(9, scaled.resize_border);
    for ([_]State{ .maximized, .fullscreen }) |state| {
        const square = config.resolve(size, 1.5, state);
        try std.testing.expectEqual(255, square.alphaAt(.{}));
        try std.testing.expectEqual(.client, square.hitTest(.{}));
    }
    const square = (WindowFrame{ .radius = 0 }).resolve(size, 1, .restored);
    try std.testing.expectEqual(.top_left, square.hitTest(.{}));
    try std.testing.expectEqual(.top, square.hitTest(.{ .x = 6 }));
    const fixed = (WindowFrame{ .resize_border = 0 }).resolve(size, 1, .restored);
    try std.testing.expectEqual(.client, fixed.hitTest(.{ .x = 3, .y = 3 }));
    try std.testing.expectEqual(.outside, fixed.hitTest(.{}));
    const tiny = config.resolve(.{ .w = 20, .h = 3 }, 2, .restored);
    try std.testing.expectEqual(1.5, tiny.radius);
    try std.testing.expectEqual(1.5, tiny.resize_border);
    try std.testing.expectEqual(.outside, config.resolve(.{}, 1, .restored).hitTest(.{}));
}
