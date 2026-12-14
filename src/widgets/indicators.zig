const std = @import("std");
const dvui = @import("dvui");
const control = @import("control.zig");
const theme = @import("../theme.zig");
const motion = @import("../tokens/motion.zig");
const Role = @import("../tokens/typography.zig").Role;
const color = @import("../tokens/layer.zig").color;

pub fn badge(src: control.Source, label: ?[]const u8, opts: dvui.Options) void {
    const c = theme.currentTheme().colors;
    const font = Role.label_small.font();
    const size = if (label) |text|
        dvui.Size{ .w = @max(16, font.textSize(text).w + 8), .h = 16 }
    else
        dvui.Size.all(6);
    const defaults = dvui.Options{ .name = "Badge", .min_size_content = size };
    var wd = dvui.WidgetData.init(src, .{}, defaults.override(opts));
    wd.register();
    defer control.end(&wd);
    const rs = control.centered(wd.contentRectScale(), size.w, size.h);
    control.fill(rs, size.h / 2, color(c.@"error"));
    if (label) |text| control.text(rs, font, text, color(c.on_error));
}

fn begin(src: control.Source, value: ?f32, size: dvui.Size, opts: dvui.Options) dvui.WidgetData {
    const defaults = dvui.Options{ .name = "Progress", .role = .progress_indicator, .min_size_content = size };
    var wd = dvui.WidgetData.init(src, .{}, defaults.override(opts));
    wd.register();
    if (wd.accesskit_node()) |node| {
        if (value) |fraction| {
            dvui.AccessKit.nodeSetMinNumericValue(node, 0);
            dvui.AccessKit.nodeSetMaxNumericValue(node, 1);
            dvui.AccessKit.nodeSetNumericValue(node, std.math.clamp(fraction, 0, 1));
        }
    }
    return wd;
}

fn phase(id: dvui.Id, period: i32) f32 {
    if (dvui.reduce_motion) return 0.35;
    return dvui.animationRepeat(id, "cycle", .{ .end_time = period }) orelse 0;
}

const Keyframe = struct {
    at: f32,
    value: f32,
    curve: [4]f32,

    fn cubic(t: f32, a: f32, b: f32) f32 {
        const u = 1 - t;
        return 3 * u * t * (u * a + t * b) + t * t * t;
    }

    fn sample(frames: []const Keyframe, time: f32, initial: f32) f32 {
        var start: f32 = 0;
        var value = initial;
        for (frames) |frame| {
            if (time <= frame.at) {
                const x = (time - start) / (frame.at - start);
                const curve = frame.curve;
                var low: f32 = 0;
                var high: f32 = 1;
                for (0..14) |_| {
                    const t = (low + high) / 2;
                    if (cubic(t, curve[0], curve[2]) < x) low = t else high = t;
                }
                const amount = cubic((low + high) / 2, curve[1], curve[3]);
                return std.math.lerp(value, frame.value, amount);
            }
            start = frame.at;
            value = frame.value;
        }
        return value;
    }
};

fn bar(rect: dvui.Rect.Physical, start: f32, length: f32, tint: dvui.Color) void {
    var r = rect;
    r.x += start * rect.w;
    r.w *= length;
    if (r.w > 0) r.fill(.{}, .{ .color = .{ .color = tint } });
}

fn indeterminateBars(rect: dvui.Rect.Physical, time: f32, tint: dvui.Color) void {
    // Material Web animates translation on each outer bar and scales its inner bar about the center.
    const primary_x = Keyframe.sample(&.{
        .{ .at = 0.2, .value = 0, .curve = .{ 0, 0, 1, 1 } },
        .{ .at = 0.5915, .value = 0.836714, .curve = .{ 0.5, 0, 0.701732, 0.495819 } },
        .{ .at = 1, .value = 2.00611, .curve = .{ 0.302435, 0.381352, 0.55, 0.956352 } },
    }, time, 0);
    const primary_w = Keyframe.sample(&.{
        .{ .at = 0.3665, .value = 0.08, .curve = .{ 0, 0, 1, 1 } },
        .{ .at = 0.6915, .value = 0.661479, .curve = .{ 0.334731, 0.12482, 0.785844, 1 } },
        .{ .at = 1, .value = 0.08, .curve = .{ 0.06, 0.11, 0.6, 1 } },
    }, time, 0.08);
    const secondary_x = Keyframe.sample(&.{
        .{ .at = 0.25, .value = 0.376519, .curve = .{ 0.15, 0, 0.515058, 0.409685 } },
        .{ .at = 0.4835, .value = 0.843862, .curve = .{ 0.31033, 0.284058, 0.8, 0.733712 } },
        .{ .at = 1, .value = 1.60278, .curve = .{ 0.4, 0.627035, 0.6, 0.902026 } },
    }, time, 0);
    const secondary_w = Keyframe.sample(&.{
        .{ .at = 0.1915, .value = 0.457104, .curve = .{ 0.205028, 0.057051, 0.57661, 0.453971 } },
        .{ .at = 0.4415, .value = 0.72796, .curve = .{ 0.152313, 0.196432, 0.648374, 1.00432 } },
        .{ .at = 1, .value = 0.08, .curve = .{ 0.257759, -0.003163, 0.211762, 1.38179 } },
    }, time, 0.08);
    const clip = dvui.clip(rect);
    defer dvui.clipSet(clip);
    bar(rect, primary_x - 1.45167 + (1 - primary_w) / 2, primary_w, tint);
    bar(rect, secondary_x - 0.548889 + (1 - secondary_w) / 2, secondary_w, tint);
}

pub fn linearProgress(src: control.Source, value: ?f32, opts: dvui.Options) void {
    var wd = begin(src, value, .{ .w = 80, .h = 4 }, opts);
    defer control.end(&wd);
    if (!wd.visible()) return;
    const c = theme.currentTheme().colors;
    const rs = wd.contentRectScale();
    const track = control.centered(rs, rs.r.w / rs.s, 4);
    bar(track.r, 0, 1, color(c.surface_container_highest));
    if (value) |fraction| {
        const target = std.math.clamp(fraction, 0, 1);
        const length = motion.transition(wd.id, "length", target, 250_000);
        bar(track.r, 0, length, color(c.primary));
    } else {
        indeterminateBars(track.r, phase(wd.id, 2_000_000), color(c.primary));
    }
}

pub fn circularProgress(src: control.Source, value: ?f32, opts: dvui.Options) void {
    var wd = begin(src, value, .all(48), opts);
    defer control.end(&wd);
    if (!wd.visible()) return;
    const rs = wd.contentRectScale();
    const tau = 2 * std.math.pi;
    var angle: f32 = -std.math.pi / 2.0;
    var sweep: f32 = undefined;
    if (value) |fraction| {
        const target = std.math.clamp(fraction, 0, 1);
        sweep = tau * motion.transition(wd.id, "sweep", target, 500_000);
    } else {
        // Five expansions advance the starting point by eight full rotations, keeping the repeat boundary continuous.
        const cycles = 5 * phase(wd.id, 5 * 1_333_000);
        const pulse = @mod(cycles, 1);
        const expand = (1 - @cos(tau * pulse)) / 2;
        sweep = std.math.degreesToRadians(10 + 260 * expand);
        const advance = @floor(cycles) + @as(f32, if (pulse <= 0.5) 0 else 1 - expand);
        angle += std.math.degreesToRadians(306 * cycles + 270 * advance);
    }
    if (sweep <= 0) return;
    var path = dvui.Path.Builder.init(dvui.currentWindow().lifo());
    defer path.deinit();
    path.addArc(rs.r.center(), 18 * rs.s, angle + sweep, angle);
    const ink = color(theme.currentTheme().colors.primary);
    dvui.Path.stroke(&.{path.build()}, .{ .thickness = 4 * rs.s, .color = .{ .color = ink }, .closed = sweep >= tau });
}

test "reduced motion leaves indeterminate indicators still and determinate values bounded" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    const previous = dvui.reduce_motion;
    defer dvui.reduce_motion = previous;
    dvui.reduce_motion = true;
    const Scene = struct {
        fn frame() !dvui.App.Result {
            linearProgress(@src(), null, .{ .tag = "bar" });
            circularProgress(@src(), null, .{ .tag = "spinner" });
            linearProgress(@src(), 2, .{ .tag = "full" });
            circularProgress(@src(), -1, .{ .tag = "empty" });
            badge(@src(), null, .{ .tag = "small" });
            badge(@src(), "99+", .{ .tag = "large" });
            return .ok;
        }
    };
    try dvui.testing.settle(Scene.frame);
    const spinner = try dvui.testing.tagGet("spinner");
    const track = try dvui.testing.tagGet("bar");
    try std.testing.expect(dvui.animationGet(spinner.id, "cycle") == null);
    try std.testing.expect(dvui.animationGet(track.id, "cycle") == null);
    try std.testing.expectEqual(12 * track.rect.h, spinner.rect.h);
    const small = try dvui.testing.tagGet("small");
    const large = try dvui.testing.tagGet("large");
    try std.testing.expectEqual(6 * large.rect.h, 16 * small.rect.h);
    try std.testing.expect(large.rect.w > large.rect.h);
    const full = try dvui.testing.tagGet("full");
    const empty = try dvui.testing.tagGet("empty");
    try std.testing.expectEqual(1, dvui.dataGet(null, full.id, "length", f32).?);
    try std.testing.expectEqual(0, dvui.dataGet(null, empty.id, "sweep", f32).?);
}
