const dvui = @import("dvui");
const std = @import("std");

pub const short = 100_000;
pub const medium = 200_000;
pub const long = 300_000;

fn standard(progress: f32) f32 {
    // Invert the time axis of cubic-bezier(0.2, 0, 0, 1) before evaluating its value axis.
    var low: f32 = 0;
    var high: f32 = 1;
    for (0..14) |_| {
        const t = (low + high) / 2;
        const x = 0.6 * t * (1 - t) * (1 - t) + t * t * t;
        if (x < progress) low = t else high = t;
    }
    const t = (low + high) / 2;
    return t * t * (3 - 2 * t);
}

pub fn transition(id: dvui.Id, key: []const u8, target: f32, duration: i32) f32 {
    const goal = dvui.dataGetPtrDefault(null, id, key, f32, target);
    const active = dvui.animationGet(id, key);
    const value = if (active) |animation| animation.value() else goal.*;
    if (goal.* != target) {
        goal.* = target;
        dvui.animation(id, key, .{
            .start_val = value,
            .end_val = target,
            .end_time = duration,
            .easing = standard,
        });
    }
    return if (dvui.reduce_motion) target else value;
}

test "motion can reverse mid-transition and respects reduced motion" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    const frame = struct {
        fn draw() !dvui.App.Result {
            return .ok;
        }
    }.draw;
    const key = "md3_position";
    try std.testing.expectEqual(0, transition(.zero, key, 0, medium));
    try std.testing.expectEqual(0, transition(.zero, key, 1, medium));
    _ = try dvui.testing.step(frame);
    const mid = transition(.zero, key, 0, medium);
    try std.testing.expect(mid > 0.5 and mid < 1);
    const previous = dvui.reduce_motion;
    defer dvui.reduce_motion = previous;
    dvui.reduce_motion = true;
    try std.testing.expectEqual(1, transition(.zero, key, 1, medium));
}
