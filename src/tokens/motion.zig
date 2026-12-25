const dvui = @import("dvui");
const std = @import("std");

pub const fast_duration: i32 = 150_000;
pub const effects_duration: i32 = 233_000;
pub const slow_duration: i32 = 333_000;
pub const fast_spatial_duration: i32 = 383_000;
pub const spatial_duration: i32 = 450_000;
pub const slow_spatial_duration: i32 = 600_000;
pub const emphasized_duration: i32 = 500_000;

pub const short: i32 = fast_duration;
pub const medium: i32 = effects_duration;
pub const long: i32 = slow_duration;
pub const enter_duration: i32 = effects_duration;
pub const exit_duration: i32 = fast_duration;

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

fn cubicSegment(p0: [2]f32, p1: [2]f32, p2: [2]f32, p3: [2]f32, x: f32) f32 {
    var low: f32 = 0;
    var high: f32 = 1;
    for (0..18) |_| {
        const t = (low + high) * 0.5;
        const u = 1 - t;
        const mx = u * u * u * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t * t * t * p3[0];
        if (mx < x) low = t else high = t;
    }
    const t = (low + high) * 0.5;
    const u = 1 - t;
    return u * u * u * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t * t * t * p3[1];
}

// Evaluates Android SpringForce position from rest normalized so progress=1 lands cleanly at 1.
fn springAt(t_sec: f32, damping: f32, stiffness: f32) f32 {
    if (t_sec <= 0) return 0;
    const w0 = @sqrt(stiffness);
    if (@abs(damping - 1) < 1e-6) {
        const e = @exp(-w0 * t_sec);
        return 1 - (1 + w0 * t_sec) * e;
    }
    if (damping < 1) {
        const wd = w0 * @sqrt(1 - damping * damping);
        const e = @exp(-damping * w0 * t_sec);
        const sin_coeff = (damping * w0) / wd;
        return 1 - e * (@cos(wd * t_sec) + sin_coeff * @sin(wd * t_sec));
    }
    const root = @sqrt(damping * damping - 1);
    const zp = -damping * w0 + w0 * root;
    const zm = -damping * w0 - w0 * root;
    const coeff_b = -zm / (zm - zp);
    const coeff_a = -1 - coeff_b;
    return 1 + coeff_a * @exp(zm * t_sec) + coeff_b * @exp(zp * t_sec);
}

fn springCurve(damping: f32, stiffness: f32, duration_sec: f32, progress: f32) f32 {
    if (progress <= 0) return 0;
    if (progress >= 1) return 1;
    const end = springAt(duration_sec, damping, stiffness);
    if (end == 0) return progress;
    return springAt(progress * duration_sec, damping, stiffness) / end;
}

pub fn fastSpatial(progress: f32) f32 {
    return springCurve(0.6, 800, 0.383, progress);
}

pub fn spatial(progress: f32) f32 {
    return springCurve(0.8, 380, 0.450, progress);
}

pub fn slowSpatial(progress: f32) f32 {
    return springCurve(0.8, 200, 0.600, progress);
}

pub fn fastEffects(progress: f32) f32 {
    return springCurve(1.0, 3800, 0.150, progress);
}

pub fn effects(progress: f32) f32 {
    return springCurve(1.0, 1600, 0.233, progress);
}

pub fn slowEffects(progress: f32) f32 {
    return springCurve(1.0, 800, 0.333, progress);
}

pub fn emphasized(progress: f32) f32 {
    if (progress <= 0) return 0;
    if (progress >= 1) return 1;
    if (progress <= 0.166) {
        return cubicSegment(.{ 0, 0 }, .{ 0.05, 0 }, .{ 0.133, 0.06 }, .{ 0.166, 0.4 }, progress);
    }
    return cubicSegment(.{ 0.166, 0.4 }, .{ 0.208, 0.82 }, .{ 0.25, 1 }, .{ 1, 1 }, progress);
}

pub fn zeno(progress: f32) f32 {
    if (progress <= 0) return 0;
    if (progress >= 1) return 1;
    const end = std.math.pow(f32, 2, -8);
    return (1 - std.math.pow(f32, 2, -8 * progress)) / (1 - end);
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
    return transitionWith(id, key, target, duration, effects);
}

pub fn transitionFast(id: dvui.Id, key: []const u8, target: f32) f32 {
    return transitionWith(id, key, target, fast_duration, fastEffects);
}

pub fn transitionEffects(id: dvui.Id, key: []const u8, target: f32) f32 {
    return transitionWith(id, key, target, effects_duration, effects);
}

pub fn transitionSlow(id: dvui.Id, key: []const u8, target: f32) f32 {
    return transitionWith(id, key, target, slow_duration, slowEffects);
}

pub fn transitionFastSpatial(id: dvui.Id, key: []const u8, target: f32) f32 {
    return transitionWith(id, key, target, fast_spatial_duration, fastSpatial);
}

pub fn transitionSpatial(id: dvui.Id, key: []const u8, target: f32) f32 {
    return transitionWith(id, key, target, spatial_duration, spatial);
}

pub fn transitionSlowSpatial(id: dvui.Id, key: []const u8, target: f32) f32 {
    return transitionWith(id, key, target, slow_spatial_duration, slowSpatial);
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

test "Expressive spring and easing curves honor endpoints and spatial overshoot" {
    try std.testing.expectEqual(@as(f32, 0), fastSpatial(0));
    try std.testing.expectEqual(@as(f32, 1), fastSpatial(1));
    try std.testing.expect(fastSpatial(0.38) > 1.08);
    try std.testing.expect(spatial(0.54) > 1.005);
    try std.testing.expect(slowSpatial(0.55) > 1.005);
    try std.testing.expect(effects(0.5) > 0.9 and effects(0.5) <= 1.0);
    try std.testing.expectEqual(@as(f32, 0), emphasized(0));
    try std.testing.expectEqual(@as(f32, 1), emphasized(1));
    try std.testing.expectEqual(@as(f32, 0), zeno(0));
    try std.testing.expectEqual(@as(f32, 1), zeno(1));
    try std.testing.expect(emphasizedDecelerate(0.5) > emphasizedAccelerate(0.5));
}
