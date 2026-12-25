const dvui = @import("dvui");
const ColorScheme = @import("../color/ColorScheme.zig");
const layer = @import("layer.zig");
const shape = @import("shape.zig");

pub const Level = enum {
    zero,
    one,
    two,
    three,
    four,
    five,

    pub fn surface(self: Level, scheme: ColorScheme) u24 {
        return switch (self) {
            .zero => scheme.surface,
            .one => scheme.surface_container_low,
            .two => scheme.surface_container,
            .three => scheme.surface_container_high,
            .four => layer.blend(scheme.surface_container_high, scheme.surface_container_highest, 0.5),
            .five => scheme.surface_container_highest,
        };
    }

    pub fn shadow(self: Level, rs: dvui.RectScale, radius: f32, rgb: u24) void {
        self.shadowCorners(rs, .all(radius), rgb);
    }

    pub fn shadowCorners(self: Level, rs: dvui.RectScale, corners: shape.Corners, rgb: u24) void {
        if (self == .zero) return;
        const metrics = shadows[@backingInt(self) - 1];
        drawShadow(rs, corners, rgb, metrics.ambient, 0.15);
        drawShadow(rs, corners, rgb, metrics.key, 0.30);
    }
};

const Shadow = struct { y: f32, blur: f32, spread: f32 = 0 };
const shadows = [_]struct { key: Shadow, ambient: Shadow }{
    .{ .key = .{ .y = 1, .blur = 2 }, .ambient = .{ .y = 1, .blur = 3, .spread = 1 } },
    .{ .key = .{ .y = 1, .blur = 2 }, .ambient = .{ .y = 2, .blur = 6, .spread = 2 } },
    .{ .key = .{ .y = 1, .blur = 3 }, .ambient = .{ .y = 4, .blur = 8, .spread = 3 } },
    .{ .key = .{ .y = 2, .blur = 3 }, .ambient = .{ .y = 6, .blur = 10, .spread = 4 } },
    .{ .key = .{ .y = 4, .blur = 4 }, .ambient = .{ .y = 8, .blur = 12, .spread = 6 } },
};

fn drawShadow(rs: dvui.RectScale, corners: shape.Corners, rgb: u24, metrics: Shadow, opacity: f32) void {
    const inset_dp = metrics.blur - metrics.spread;
    const inset = inset_dp * rs.s;
    var r = rs.r.insetAll(inset);
    r.y += metrics.y * rs.s;
    const tint = layer.color(rgb).opacity(opacity);
    const adjusted = corners.inset(inset_dp).physical(rs.s);
    r.fill(adjusted, .{ .color = .{ .color = tint }, .fade = 2 * metrics.blur * rs.s });
}
