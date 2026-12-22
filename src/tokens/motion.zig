const dvui = @import("dvui");
const std = @import("std");

pub const short: i32 = 100_000;
pub const medium: i32 = 200_000;
pub const long: i32 = 300_000;
pub const enter_duration: i32 = 180_000;
pub const exit_duration: i32 = 140_000;

pub const EasingFn = *const fn (f32) f32;

pub fn cubicBezier(x1: f32, y1: f32, x2: f32, y2: f32, progress: f32) f32 {
    if (progress <= 0) return 0;
    if (progress >= 1) return 1;

    // Invert the time axis of the cubic Bezier before evaluating its value axis.
    var low: f32 = 0;
    var high: f32 = 1;
    for (0..14) |_| {
        const t = (low + high) / 2;
        const u = 1 - t;
        const x = 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t;
        if (x < progress) low = t else high = t;
    }

    const t = (low + high) / 2;
    const u = 1 - t;
    return 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t;
}

pub fn standard(progress: f32) f32 {
    return cubicBezier(0.2, 0, 0, 1, progress);
}

pub fn standardDecelerate(progress: f32) f32 {
    return cubicBezier(0, 0, 0, 1, progress);
}

pub fn standardAccelerate(progress: f32) f32 {
    return cubicBezier(0.3, 0, 1, 1, progress);
}

pub fn emphasizedDecelerate(progress: f32) f32 {
    return cubicBezier(0.05, 0.7, 0.1, 1, progress);
}

pub fn emphasizedAccelerate(progress: f32) f32 {
    return cubicBezier(0.3, 0, 0.8, 0.15, progress);
}

pub fn transitionWith(id: dvui.Id, key: []const u8, target: f32, duration: i32, easing: EasingFn) f32 {
    const goal = dvui.dataGetPtrDefault(null, id, key, f32, target);
    if (dvui.reduce_motion) {
        goal.* = target;
        return target;
    }

    const active = dvui.animationGet(id, key);
    const value = if (active) |animation| animation.value() else goal.*;
    if (goal.* != target) {
        goal.* = target;
        dvui.animation(id, key, .{
            .start_val = value,
            .end_val = target,
            .end_time = duration,
            .easing = easing,
        });
    }
    return value;
}

pub fn transition(id: dvui.Id, key: []const u8, target: f32, duration: i32) f32 {
    return transitionWith(id, key, target, duration, standard);
}

pub fn presence(id: dvui.Id, key: []const u8, open: bool, enter_us: i32, exit_us: i32) f32 {
    const target: f32 = if (open) 1 else 0;
    const duration = if (open) enter_us else exit_us;
    const easing: EasingFn = if (open) &emphasizedDecelerate else &emphasizedAccelerate;
    return transitionWith(id, key, target, duration, easing);
}

pub fn enter(id: dvui.Id, key: []const u8, duration: i32) f32 {
    if (dvui.reduce_motion) return 1;
    if (dvui.firstFrame(id)) {
        dvui.animation(id, key, .{
            .start_val = 0,
            .end_val = 1,
            .end_time = duration,
            .easing = emphasizedDecelerate,
        });
        return 0;
    }
    if (dvui.animationGet(id, key)) |animation| return animation.value();
    return 1;
}

test "motion can reverse mid-transition and skips scheduling under reduced motion" {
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
    try std.testing.expectEqual(1, transition(.zero, "reduced_key", 0, medium) + 1);
    try std.testing.expectEqual(1, transition(.zero, "reduced_key", 1, medium));
    try std.testing.expect(dvui.animationGet(.zero, "reduced_key") == null);
}

test "MD3 easing curves match endpoints and deceleration shape" {
    try std.testing.expectEqual(@as(f32, 0), standard(0));
    try std.testing.expectEqual(@as(f32, 1), standard(1));
    try std.testing.expectEqual(@as(f32, 0), emphasizedDecelerate(0));
    try std.testing.expectEqual(@as(f32, 1), emphasizedDecelerate(1));
    try std.testing.expectEqual(@as(f32, 0), emphasizedAccelerate(0));
    try std.testing.expectEqual(@as(f32, 1), emphasizedAccelerate(1));
    try std.testing.expect(emphasizedDecelerate(0.5) > emphasizedAccelerate(0.5));
}
