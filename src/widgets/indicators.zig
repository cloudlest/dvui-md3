const std = @import("std");
const dvui = @import("dvui");
const control = @import("control.zig");
const theme = @import("../theme.zig");
const motion = @import("../tokens/motion.zig");
const shapes = @import("../tokens/shapes.zig");
const Role = @import("../tokens/typography.zig").Role;
const color = @import("../tokens/layer.zig").color;

pub fn badge(src: control.Source, label: ?[]const u8, opts: dvui.Options) void {
    const c = theme.currentTheme().colors;
    const font = Role.label_small.font();
    const size = if (label) |text|
        dvui.Size{ .w = @max(16, @ceil(font.textSize(text).w) + 8), .h = 16 }
    else
        dvui.Size.all(6);
    const defaults = dvui.Options{ .name = "Badge", .min_size_content = size };
    var wd = dvui.WidgetData.init(src, .{}, defaults.override(opts));
    wd.register();
    defer control.end(&wd);
    const rs = control.centered(wd.contentRectScale(), size.w, size.h);
    control.fill(rs, size.h * 0.5, color(c.@"error"));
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

    fn sample(frames: []const Keyframe, time: f32, initial: f32) f32 {
        var start: f32 = 0;
        var value = initial;
        for (frames) |frame| {
            if (time <= frame.at) {
                const x = (time - start) / @max(0.0001, frame.at - start);
                const amount = motion.cubicBezier(frame.curve[0], frame.curve[1], frame.curve[2], frame.curve[3], x);
                return std.math.lerp(value, frame.value, amount);
            }
            start = frame.at;
            value = frame.value;
        }
        return value;
    }
};

fn pillSegment(track: dvui.RectScale, x_dp: f32, w_dp: f32, h_dp: f32, tint: dvui.Color) void {
    if (w_dp <= 0.5) return;
    const seg = track.rectToRectScale(.{ .x = x_dp, .y = 0, .w = w_dp, .h = h_dp });
    control.fill(seg, h_dp * 0.5, tint);
}

fn drawIndeterminateDetached(track: dvui.RectScale, time: f32, active_tint: dvui.Color, track_tint: dvui.Color) void {
    const width_dp = track.r.w / track.s;
    const height_dp = track.r.h / track.s;
    const gap: f32 = 4;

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

    const p_start = (primary_x - 1.45167 + (1 - primary_w) * 0.5) * width_dp;
    const p_end = p_start + primary_w * width_dp;
    const s_start = (secondary_x - 0.548889 + (1 - secondary_w) * 0.5) * width_dp;
    const s_end = s_start + secondary_w * width_dp;

    // Sort active intervals so the detached secondary_container track fills only the clear spans around them.
    var intervals: [2][2]f32 = undefined;
    var count: usize = 0;
    for ([_][2]f32{ .{ s_start, s_end }, .{ p_start, p_end } }) |iv| {
        const a = std.math.clamp(iv[0], 0, width_dp);
        const b = std.math.clamp(iv[1], 0, width_dp);
        if (b - a > 1) {
            intervals[count] = .{ a, b };
            count += 1;
        }
    }
    if (count == 2 and intervals[1][0] < intervals[0][0]) {
        const tmp = intervals[0];
        intervals[0] = intervals[1];
        intervals[1] = tmp;
    }

    var cursor: f32 = 0;
    for (intervals[0..count]) |iv| {
        const track_end = iv[0] - gap;
        if (track_end > cursor) {
            pillSegment(track, cursor, track_end - cursor, height_dp, track_tint);
        }
        pillSegment(track, iv[0], iv[1] - iv[0], height_dp, active_tint);
        cursor = @max(cursor, iv[1] + gap);
    }
    if (width_dp > cursor) {
        pillSegment(track, cursor, width_dp - cursor, height_dp, track_tint);
    }
}

pub fn linearProgress(src: control.Source, value: ?f32, opts: dvui.Options) void {
    var wd = begin(src, value, .{ .w = 80, .h = 4 }, opts);
    defer control.end(&wd);
    if (!wd.visible()) return;

    const c = theme.currentTheme().colors;
    const rs = wd.contentRectScale();
    const width_dp = rs.r.w / rs.s;
    const height_dp = @max(4, @min(12, rs.r.h / rs.s));
    const track = control.centered(rs, width_dp, height_dp);
    const active_tint = color(c.primary);
    const track_tint = color(c.secondary_container);

    if (value) |fraction| {
        const target = std.math.clamp(fraction, 0, 1);
        const length = std.math.clamp(motion.transitionFast(wd.id, "length", target), 0, 1);
        const gap: f32 = 4;
        const active_w = width_dp * length;

        if (active_w > 0.5) {
            pillSegment(track, 0, active_w, height_dp, active_tint);
        }
        const track_x = if (active_w > 0.5) active_w + gap else 0;
        const track_w = width_dp - track_x;
        if (track_w > 0.5) {
            pillSegment(track, track_x, track_w, height_dp, track_tint);
            if (track_w >= height_dp + 2) {
                const stop = track.rectToRectScale(.{
                    .x = width_dp - height_dp,
                    .y = 0,
                    .w = height_dp,
                    .h = height_dp,
                });
                control.fill(stop, height_dp * 0.5, active_tint);
            }
        }
    } else {
        drawIndeterminateDetached(track, phase(wd.id, 2_000_000), active_tint, track_tint);
    }
}

pub const WavyLinearProgress = struct {
    height: f32 = 10,
    thickness: f32 = 4,
    wavelength: f32 = 40,
    animate: bool = true,
};

pub fn wavyLinearProgress(
    src: control.Source,
    value: ?f32,
    config: WavyLinearProgress,
    opts: dvui.Options,
) void {
    const height_dp = @max(config.thickness, config.height);
    var wd = begin(src, value, .{ .w = 120, .h = height_dp }, opts);
    defer control.end(&wd);
    if (!wd.visible()) return;

    const c = theme.currentTheme().colors;
    const rs = wd.contentRectScale();
    const width_dp = rs.r.w / rs.s;
    const area = control.centered(rs, width_dp, height_dp);

    const thickness = config.thickness;
    const left = thickness * 0.5;
    const right = @max(left, width_dp - thickness * 0.5);
    const span = right - left;
    if (span <= 0) return;

    const fraction = if (value) |v|
        std.math.clamp(motion.transitionFast(wd.id, "length", std.math.clamp(v, 0, 1)), 0, 1)
    else
        0.6;

    const should_wave = config.animate and (value == null or fraction > 0.001);
    const wave_phase = if (should_wave) std.math.tau * phase(wd.id, 1_000_000) else 0;
    const start_x = if (value == null) left + span * 0.2 * (0.5 + 0.5 * @sin(wave_phase)) else left;
    const end_x = if (value == null)
        @min(right, start_x + span * 0.55)
    else
        left + span * fraction;

    const amp = @max(0, (height_dp - thickness) * 0.5);
    const mid_y = height_dp * 0.5;
    const freq_x = std.math.tau / @max(8, config.wavelength);
    const active_tint = color(c.primary);
    const track_tint = color(c.secondary_container);

    if (value == null and start_x - thickness - 4 > left) {
        var lead_track = dvui.Path.Builder.init(dvui.currentWindow().lifo());
        defer lead_track.deinit();
        lead_track.addPoint(area.pointToPhysical(.{ .x = left, .y = mid_y }));
        lead_track.addPoint(area.pointToPhysical(.{ .x = start_x - thickness - 4, .y = mid_y }));
        dvui.Path.stroke(&.{lead_track.build()}, .{
            .thickness = thickness * area.s,
            .color = .{ .color = track_tint },
            .endcap_style = .round,
        });
    }

    if (end_x > start_x + 0.2) {
        var wave = dvui.Path.Builder.init(dvui.currentWindow().lifo());
        defer wave.deinit();
        var x = start_x;
        while (x < end_x) : (x += 1.5) {
            const y = mid_y + amp * @sin(x * freq_x + wave_phase);
            wave.addPoint(area.pointToPhysical(.{ .x = x, .y = y }));
        }
        const end_y = mid_y + amp * @sin(end_x * freq_x + wave_phase);
        wave.addPoint(area.pointToPhysical(.{ .x = end_x, .y = end_y }));
        dvui.Path.stroke(&.{wave.build()}, .{
            .thickness = thickness * area.s,
            .color = .{ .color = active_tint },
            .endcap_style = .round,
            .join = .round,
        });
    }

    const track_start = if (end_x > start_x + 0.2) end_x + thickness + 4 else left;
    const track_alpha = std.math.clamp(right - track_start, 0, 1);
    if (track_alpha > 0.01) {
        var tail = dvui.Path.Builder.init(dvui.currentWindow().lifo());
        defer tail.deinit();
        tail.addPoint(area.pointToPhysical(.{ .x = track_start, .y = mid_y }));
        tail.addPoint(area.pointToPhysical(.{ .x = right, .y = mid_y }));
        dvui.Path.stroke(&.{tail.build()}, .{
            .thickness = thickness * area.s,
            .color = .{ .color = track_tint.opacity(track_alpha) },
            .endcap_style = .round,
        });
    }
}

pub fn circularProgress(src: control.Source, value: ?f32, opts: dvui.Options) void {
    var wd = begin(src, value, .all(48), opts);
    defer control.end(&wd);
    if (!wd.visible()) return;

    const c = theme.currentTheme().colors;
    const rs = wd.contentRectScale();
    const side_dp = @min(rs.r.w, rs.r.h) / rs.s;
    const radius_dp = @max(4, side_dp * 0.5 - 6);
    const tau = 2 * std.math.pi;
    const active_tint = color(c.primary);
    const track_tint = color(c.secondary_container);

    if (value) |fraction| {
        const target = std.math.clamp(fraction, 0, 1);
        const amount = std.math.clamp(motion.transitionFast(wd.id, "sweep", target), 0, 1);
        const sweep = tau * amount;
        const start_angle: f32 = -std.math.pi * 0.5;
        const gap_angle = (4.0 + 4.0) / @max(8, radius_dp);

        if (amount <= 0.001) {
            var full_track = dvui.Path.Builder.init(dvui.currentWindow().lifo());
            defer full_track.deinit();
            full_track.addArc(rs.r.center(), radius_dp * rs.s, start_angle + tau, start_angle);
            dvui.Path.stroke(&.{full_track.build()}, .{
                .thickness = 4 * rs.s,
                .color = .{ .color = track_tint },
                .closed = true,
            });
            return;
        }

        if (amount < 0.999) {
            const track_start = start_angle + sweep + gap_angle;
            const track_end = start_angle + tau - gap_angle;
            if (track_end > track_start + 0.02) {
                var rem = dvui.Path.Builder.init(dvui.currentWindow().lifo());
                defer rem.deinit();
                rem.addArc(rs.r.center(), radius_dp * rs.s, track_end, track_start);
                dvui.Path.stroke(&.{rem.build()}, .{
                    .thickness = 4 * rs.s,
                    .color = .{ .color = track_tint },
                    .endcap_style = .round,
                });
            }
        }

        var active = dvui.Path.Builder.init(dvui.currentWindow().lifo());
        defer active.deinit();
        active.addArc(rs.r.center(), radius_dp * rs.s, start_angle + sweep, start_angle);
        dvui.Path.stroke(&.{active.build()}, .{
            .thickness = 4 * rs.s,
            .color = .{ .color = active_tint },
            .endcap_style = .round,
            .closed = amount >= 0.999,
        });
    } else {
        // Five expansions advance the starting point by eight full rotations, keeping the repeat boundary continuous.
        const cycles = 5 * phase(wd.id, 5 * 1_333_000);
        const pulse = @mod(cycles, 1);
        const expand = (1 - @cos(tau * pulse)) * 0.5;
        const sweep = std.math.degreesToRadians(16 + 250 * expand);
        const advance = @floor(cycles) + @as(f32, if (pulse <= 0.5) 0 else 1 - expand);
        const start_angle = -std.math.pi * 0.5 + std.math.degreesToRadians(306 * cycles + 270 * advance);
        const gap_angle = 8.0 / @max(8, radius_dp);

        const track_start = start_angle + sweep + gap_angle;
        const track_end = start_angle + tau - gap_angle;
        if (track_end > track_start + 0.02) {
            var rem = dvui.Path.Builder.init(dvui.currentWindow().lifo());
            defer rem.deinit();
            rem.addArc(rs.r.center(), radius_dp * rs.s, track_end, track_start);
            dvui.Path.stroke(&.{rem.build()}, .{
                .thickness = 4 * rs.s,
                .color = .{ .color = track_tint },
                .endcap_style = .round,
            });
        }

        var path = dvui.Path.Builder.init(dvui.currentWindow().lifo());
        defer path.deinit();
        path.addArc(rs.r.center(), radius_dp * rs.s, start_angle + sweep, start_angle);
        dvui.Path.stroke(&.{path.build()}, .{
            .thickness = 4 * rs.s,
            .color = .{ .color = active_tint },
            .endcap_style = .round,
        });
    }
}

pub const LoadingIndicator = struct {
    size: f32 = 48,
    contained: bool = false,
};

pub fn loadingIndicator(src: control.Source, config: LoadingIndicator, opts: dvui.Options) void {
    var wd = begin(src, null, .all(config.size), opts);
    defer control.end(&wd);
    if (!wd.visible()) return;

    const c = theme.currentTheme().colors;
    const rs = control.centered(wd.contentRectScale(), config.size, config.size);

    if (config.contained) {
        control.fill(rs, config.size * 0.5, color(c.primary_container));
    }
    const fg = color(if (config.contained) c.on_primary_container else c.primary);

    const t = phase(wd.id, 5_000_000);
    const key_times = [_]f32{ 0, 0.14, 0.29, 0.43, 0.57, 0.71, 0.86, 1.0 };
    const rotations = [_]f32{ 0, 154, 309, 463, 617, 771, 926, 1080 };
    const seq = shapes.loading_sequence;

    var seg_idx: usize = 0;
    for (0..seq.len) |i| {
        if (t <= key_times[i + 1]) {
            seg_idx = i;
            break;
        }
    }

    const t0 = key_times[seg_idx];
    const t1 = key_times[seg_idx + 1];
    const local = std.math.clamp((t - t0) / @max(0.0001, t1 - t0), 0, 1);
    const eased = motion.cubicBezier(0.5, 0.2, 0.0, 0.8, local);

    const from_shape = seq[seg_idx];
    const to_shape = seq[(seg_idx + 1) % seq.len];
    const angle_deg = std.math.lerp(rotations[seg_idx], rotations[seg_idx + 1], eased);
    const glyph_extent = if (config.contained) config.size * (38.0 / 48.0) else config.size;
    const glyph_rs = control.centered(rs, glyph_extent, glyph_extent);

    shapes.drawMorphed(
        glyph_rs,
        from_shape,
        to_shape,
        eased,
        std.math.degreesToRadians(angle_deg),
        fg,
    );
}

pub const DecorativeShape = struct {
    size: f32 = 48,
    fill_color: ?u24 = null,
    morph_to: ?shapes.Kind = null,
    morph_amount: f32 = 0,
    rotation_deg: f32 = 0,
};

pub fn decorativeShape(
    src: control.Source,
    kind: shapes.Kind,
    config: DecorativeShape,
    opts: dvui.Options,
) void {
    const defaults = dvui.Options{ .name = "Material shape", .min_size_content = .all(config.size) };
    var wd = dvui.WidgetData.init(src, .{}, defaults.override(opts));
    wd.register();
    defer control.end(&wd);
    if (!wd.visible()) return;

    const c = theme.currentTheme().colors;
    const rs = control.centered(wd.contentRectScale(), config.size, config.size);
    const tint = color(config.fill_color orelse c.primary_container);
    const target = config.morph_to orelse kind;
    shapes.drawMorphed(
        rs,
        kind,
        target,
        std.math.clamp(config.morph_amount, 0, 1),
        std.math.degreesToRadians(config.rotation_deg),
        tint,
    );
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
            wavyLinearProgress(@src(), 0.5, .{}, .{ .tag = "wavy" });
            circularProgress(@src(), null, .{ .tag = "spinner" });
            loadingIndicator(@src(), .{ .contained = true }, .{ .tag = "loader" });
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
    const loader = try dvui.testing.tagGet("loader");
    try std.testing.expect(dvui.animationGet(spinner.id, "cycle") == null);
    try std.testing.expect(dvui.animationGet(track.id, "cycle") == null);
    try std.testing.expect(dvui.animationGet(loader.id, "cycle") == null);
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
