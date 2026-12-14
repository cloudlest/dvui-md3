const dvui = @import("dvui");
const std = @import("std");

pub const State = enum {
    idle,
    hovered,
    focused,
    pressed,
    dragged,

    pub fn opacity(self: State) f32 {
        return switch (self) {
            .idle => 0,
            .hovered => 0.08,
            .focused, .pressed => 0.10,
            .dragged => 0.16,
        };
    }
};

pub const disabled_container = 0.12;
pub const disabled_content = 0.38;

pub fn color(rgb: u24) dvui.Color {
    return .{ .r = @truncate(rgb >> 16), .g = @truncate(rgb >> 8), .b = @truncate(rgb) };
}

pub fn blend(base: u24, ink: u24, opacity: f32) u24 {
    const alpha = std.math.clamp(opacity, 0, 1);
    var result: u24 = 0;
    for ([_]u5{ 16, 8, 0 }) |shift| {
        const from: f32 = @floatFromInt((base >> shift) & 255);
        const to: f32 = @floatFromInt((ink >> shift) & 255);
        const channel: u24 = @intFromFloat(@round(std.math.lerp(from, to, alpha)));
        result |= channel << shift;
    }
    return result;
}

test "state layers composite independently per sRGB channel" {
    try std.testing.expectEqual(0xebebeb, blend(0xffffff, 0, State.hovered.opacity()));
    try std.testing.expectEqual(0x1a001a, blend(0, 0xff00ff, State.pressed.opacity()));
    try std.testing.expectEqual(0x292929, blend(0, 0xffffff, State.dragged.opacity()));
    try std.testing.expectEqual(0x1f1f1f, blend(0, 0xffffff, disabled_container));
    try std.testing.expectEqual(0x616161, blend(0, 0xffffff, disabled_content));
}
