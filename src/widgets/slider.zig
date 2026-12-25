const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const shape = @import("../tokens/shape.zig");
const Role = @import("../tokens/typography.zig").Role;
const control = @import("control.zig");
const color = layer.color;

pub const SliderMetrics = struct {
    track_thickness: f32,
    handle_length: f32,
    track_radius: f32,
    icon_size: f32,
};

pub const Slider = struct {
    pub const Size = enum {
        xs,
        s,
        m,
        l,
        xl,

        pub fn metrics(self: Size) SliderMetrics {
            return switch (self) {
                .xs => .{ .track_thickness = 16, .handle_length = 44, .track_radius = shape.small, .icon_size = 0 },
                .s => .{ .track_thickness = 24, .handle_length = 44, .track_radius = shape.small, .icon_size = 0 },
                .m => .{ .track_thickness = 40, .handle_length = 52, .track_radius = shape.medium, .icon_size = 24 },
                .l => .{ .track_thickness = 56, .handle_length = 68, .track_radius = shape.large, .icon_size = 24 },
                .xl => .{ .track_thickness = 96, .handle_length = 108, .track_radius = shape.extra_large, .icon_size = 32 },
            };
        }
    };

    min: f32 = 0,
    max: f32 = 100,
    /// Zero allows continuous movement. Otherwise the endpoints divide the range into this many equal intervals.
    intervals: u16 = 0,
    size: Size = .xs,
    vertical: bool = false,
    stops: bool = true,
    end_stops: bool = true,
    leading_icon: ?control.Icon = null,
    trailing_icon: ?control.Icon = null,
    show_label: bool = true,
    format: ?*const fn (f32) []const u8 = null,
    disabled: bool = false,

    fn increment(self: Slider) f32 {
        const count: f32 = if (self.intervals == 0) 100 else @floatFromInt(self.intervals);
        return (self.max - self.min) / count;
    }

    fn constrain(self: Slider, value: f32) f32 {
        const bounded = std.math.clamp(value, self.min, self.max);
        if (self.intervals == 0) return bounded;
        const step = self.increment();
        const index = @round((bounded - self.min) / step);
        if (index >= @as(f32, @floatFromInt(self.intervals))) return self.max;
        return self.min + index * step;
    }

    fn fromPoint(self: Slider, functional: dvui.Rect.Physical, pt: dvui.Point.Physical) f32 {
        const fraction = if (self.vertical)
            1.0 - (pt.y - functional.y) / @max(1, functional.h)
        else
            (pt.x - functional.x) / @max(1, functional.w);
        return self.constrain(std.math.lerp(self.min, self.max, std.math.clamp(fraction, 0, 1)));
    }
};

fn interact(wd: *dvui.WidgetData, functional: dvui.Rect.Physical, value: *f32, config: Slider) control.Interaction {
    if (config.disabled) return control.interact(wd, true);
    dvui.tabIndexSet(wd.id, wd.options.tab_index, wd.rectScale().r);

    const pointer = dvui.dataGetPtrDefault(null, wd.id, "pointer", bool, false);
    const dragging = dvui.dataGetPtrDefault(null, wd.id, "dragging", bool, false);
    if (wd.id != dvui.focusedWidgetId()) pointer.* = false;

    const step = config.increment();
    const page = @max(step, (config.max - config.min) / 10);
    var state: layer.State = .idle;

    for (dvui.events()) |*e| {
        if (!dvui.eventMatchSimple(e, wd)) continue;
        switch (e.evt) {
            .mouse => |me| {
                if (me.action == .focus) {
                    dvui.focusWidget(wd.id, null, e.num);
                    pointer.* = true;
                } else if (me.action == .press and me.button.pointer()) {
                    dvui.captureMouse(wd, e.num);
                    dragging.* = false;
                    value.* = config.fromPoint(functional, me.p);
                } else if (me.action == .motion and dvui.captured(wd.id)) {
                    dragging.* = true;
                    value.* = config.fromPoint(functional, me.p);
                } else if (me.action == .release and me.button.pointer() and dvui.captured(wd.id)) {
                    dvui.captureMouse(null, e.num);
                } else if (me.action == .position) {
                    dvui.cursorSet(.hand);
                    state = .hovered;
                    continue;
                } else continue;
            },
            .key => |key| {
                if (key.action == .up) continue;
                const next = switch (key.code) {
                    .left, .down => value.* - step,
                    .right, .up => value.* + step,
                    .home => config.min,
                    .end => config.max,
                    .page_up => value.* + page,
                    .page_down => value.* - page,
                    else => continue,
                };
                pointer.* = false;
                value.* = config.constrain(next);
            },
            .text => |te| switch (te.action) {
                .value => |set| {
                    const next = std.fmt.parseFloat(f32, set.txt) catch continue;
                    if (std.math.isFinite(next)) value.* = config.constrain(next);
                },
                else => continue,
            },
            else => continue,
        }
        e.handle(@src(), wd);
    }

    const focused = dvui.focusedWidgetId() == wd.id and !pointer.*;
    if (focused) state = .focused;
    if (dvui.captured(wd.id)) state = if (dragging.*) .dragged else .pressed;

    return .{
        .state = state,
        .focused = focused,
        .opacity = std.math.clamp(motion.transitionFast(wd.id, "halo", state.opacity()), 0, 1),
    };
}

fn describe(wd: *dvui.WidgetData, config: Slider, value: f32) void {
    const ak = dvui.AccessKit;
    if (wd.accesskit_node()) |node| {
        if (config.disabled) {
            ak.nodeSetDisabled(node);
        } else {
            ak.nodeAddAction(node, ak.Action.focus);
            ak.nodeAddAction(node, ak.Action.set_value);
        }
        ak.nodeSetOrientation(
            node,
            if (config.vertical) ak.Orientation.vertical else ak.Orientation.horizontal,
        );
        ak.nodeSetNumericValue(node, value);
        ak.nodeSetMinNumericValue(node, config.min);
        ak.nodeSetMaxNumericValue(node, config.max);
        ak.nodeSetNumericValueStep(node, config.increment());
    }
}

fn drawStopDot(rs: dvui.RectScale, x_dp: f32, y_dp: f32, tint: dvui.Color) void {
    const dot = rs.rectToRectScale(.{ .x = x_dp - 2, .y = y_dp - 2, .w = 4, .h = 4 });
    control.fill(dot, 2, tint);
}

fn drawHorizontal(
    body: dvui.RectScale,
    fraction: f32,
    handle_thickness: f32,
    state: control.Interaction,
    config: Slider,
) dvui.RectScale {
    const c = theme.currentTheme().colors;
    const m = config.size.metrics();
    const width_dp = body.r.w / body.s;
    const height_dp = body.r.h / body.s;
    const track_y = (height_dp - m.track_thickness) * 0.5;
    const functional_w = @max(0, width_dp - 12);
    const center_x = 6 + functional_w * fraction;
    const gap: f32 = 6;

    const muted = color(c.on_surface);
    const active_fill = if (config.disabled) muted.opacity(layer.disabled_content) else color(c.primary);
    const inactive_fill = if (config.disabled) muted.opacity(layer.disabled_container) else color(c.secondary_container);

    const active_w = center_x - gap;
    if (active_w > 1) {
        const active_rs = body.rectToRectScale(.{ .x = 0, .y = track_y, .w = active_w, .h = m.track_thickness });
        const corners = shape.Corners.horizontal(m.track_radius, 2);
        control.fillCorners(active_rs, corners, active_fill);
    }

    const inactive_x = center_x + gap;
    const inactive_w = width_dp - inactive_x;
    if (inactive_w > 1) {
        const inactive_rs = body.rectToRectScale(.{ .x = inactive_x, .y = track_y, .w = inactive_w, .h = m.track_thickness });
        const corners = shape.Corners.horizontal(2, m.track_radius);
        control.fillCorners(inactive_rs, corners, inactive_fill);
    }

    const stop_span = @max(0, width_dp - 12);
    const mid_y = height_dp * 0.5;
    const active_dot = if (config.disabled) color(c.inverse_on_surface) else color(c.on_primary);
    const inactive_dot = if (config.disabled) muted.opacity(layer.disabled_content) else color(c.primary);

    if (config.stops and config.intervals > 0 and stop_span > 8) {
        const steps: usize = config.intervals;
        const count_f: f32 = @floatFromInt(steps);
        const spacing = stop_span / count_f;
        const stride: usize = @max(1, @as(usize, @intFromFloat(@ceil(8 / @max(spacing, 0.001)))));
        var idx: usize = 0;
        while (idx <= steps) : (idx += stride) {
            if (idx == 0 and config.leading_icon != null and m.icon_size > 0) continue;
            if (idx == steps and config.trailing_icon != null and m.icon_size > 0) continue;
            const t = @as(f32, @floatFromInt(idx)) / count_f;
            const dot_x = 6 + stop_span * t;
            if (@abs(dot_x - center_x) < gap + 3) continue;
            drawStopDot(body, dot_x, mid_y, if (dot_x < center_x) active_dot else inactive_dot);
        }
    } else if (config.end_stops and !(config.trailing_icon != null and m.icon_size > 0)) {
        const dot_x = width_dp - 6;
        if (@abs(dot_x - center_x) >= gap + 3) {
            drawStopDot(body, dot_x, mid_y, if (dot_x < center_x) active_dot else inactive_dot);
        }
    }

    if (m.icon_size > 0) {
        const pop_threshold: f32 = if (config.size == .xl) 48 else 40;
        const icon_y = (height_dp - m.icon_size) * 0.5;
        if (config.leading_icon) |glyph| {
            const pop = active_w < pop_threshold;
            const ix = if (pop) inactive_x + 6 else 8;
            const tint = if (config.disabled)
                muted.opacity(layer.disabled_content)
            else if (pop)
                color(c.primary)
            else
                color(c.on_primary);
            if (ix + m.icon_size <= width_dp - 4) {
                control.icon(body.rectToRectScale(.{ .x = ix, .y = icon_y, .w = m.icon_size, .h = m.icon_size }), glyph, tint);
            }
        }
        if (config.trailing_icon) |glyph| {
            const pop = inactive_w < pop_threshold;
            const ix = if (pop) active_w - 6 - m.icon_size else width_dp - 8 - m.icon_size;
            const tint = if (config.disabled)
                muted.opacity(layer.disabled_content)
            else if (pop)
                color(c.on_primary)
            else
                color(c.primary);
            if (ix >= 4) {
                control.icon(body.rectToRectScale(.{ .x = ix, .y = icon_y, .w = m.icon_size, .h = m.icon_size }), glyph, tint);
            }
        }
    }

    const handle_y = (height_dp - m.handle_length) * 0.5;
    const handle_rs = body.rectToRectScale(.{
        .x = center_x - handle_thickness * 0.5,
        .y = handle_y,
        .w = handle_thickness,
        .h = m.handle_length,
    });
    control.fill(handle_rs, handle_thickness * 0.5, active_fill);
    if (state.focused) {
        const ring = dvui.RectScale{ .r = handle_rs.r.outsetAll(5 * body.s), .s = body.s };
        control.outline(ring, handle_thickness * 0.5 + 5, 3, color(c.on_secondary_container));
    }
    return handle_rs;
}

fn drawVertical(
    body: dvui.RectScale,
    fraction: f32,
    handle_thickness: f32,
    state: control.Interaction,
    config: Slider,
) dvui.RectScale {
    const c = theme.currentTheme().colors;
    const m = config.size.metrics();
    const width_dp = body.r.w / body.s;
    const height_dp = body.r.h / body.s;
    const track_x = (width_dp - m.track_thickness) * 0.5;
    const functional_h = @max(0, height_dp - 12);
    const center_y = 6 + functional_h * (1.0 - fraction);
    const gap: f32 = 6;

    const muted = color(c.on_surface);
    const active_fill = if (config.disabled) muted.opacity(layer.disabled_content) else color(c.primary);
    const inactive_fill = if (config.disabled) muted.opacity(layer.disabled_container) else color(c.secondary_container);

    const inactive_h = center_y - gap;
    if (inactive_h > 1) {
        const inactive_rs = body.rectToRectScale(.{ .x = track_x, .y = 0, .w = m.track_thickness, .h = inactive_h });
        const corners = shape.Corners.vertical(m.track_radius, 2);
        control.fillCorners(inactive_rs, corners, inactive_fill);
    }

    const active_y = center_y + gap;
    const active_h = height_dp - active_y;
    if (active_h > 1) {
        const active_rs = body.rectToRectScale(.{ .x = track_x, .y = active_y, .w = m.track_thickness, .h = active_h });
        const corners = shape.Corners.vertical(2, m.track_radius);
        control.fillCorners(active_rs, corners, active_fill);
    }

    const stop_span = @max(0, height_dp - 12);
    const mid_x = width_dp * 0.5;
    const active_dot = if (config.disabled) color(c.inverse_on_surface) else color(c.on_primary);
    const inactive_dot = if (config.disabled) muted.opacity(layer.disabled_content) else color(c.primary);

    if (config.stops and config.intervals > 0 and stop_span > 8) {
        const steps: usize = config.intervals;
        const count_f: f32 = @floatFromInt(steps);
        const spacing = stop_span / count_f;
        const stride: usize = @max(1, @as(usize, @intFromFloat(@ceil(8 / @max(spacing, 0.001)))));
        var idx: usize = 0;
        while (idx <= steps) : (idx += stride) {
            const t = @as(f32, @floatFromInt(idx)) / count_f;
            const dot_y = 6 + stop_span * (1.0 - t);
            if (@abs(dot_y - center_y) < gap + 3) continue;
            drawStopDot(body, mid_x, dot_y, if (dot_y > center_y) active_dot else inactive_dot);
        }
    } else if (config.end_stops) {
        const dot_y: f32 = 6;
        if (@abs(dot_y - center_y) >= gap + 3) {
            drawStopDot(body, mid_x, dot_y, if (dot_y > center_y) active_dot else inactive_dot);
        }
    }

    const handle_x = (width_dp - m.handle_length) * 0.5;
    const handle_rs = body.rectToRectScale(.{
        .x = handle_x,
        .y = center_y - handle_thickness * 0.5,
        .w = m.handle_length,
        .h = handle_thickness,
    });
    control.fill(handle_rs, handle_thickness * 0.5, active_fill);
    if (state.focused) {
        const ring = dvui.RectScale{ .r = handle_rs.r.outsetAll(5 * body.s), .s = body.s };
        control.outline(ring, handle_thickness * 0.5 + 5, 3, color(c.on_secondary_container));
    }
    return handle_rs;
}

fn drawValueLabel(handle_rs: dvui.RectScale, value: f32, config: Slider, progress: f32) void {
    const c = theme.currentTheme().colors;
    var buffer: [64]u8 = undefined;
    const label = if (config.format) |format|
        format(value)
    else
        std.fmt.bufPrint(&buffer, "{d:.0}", .{value}) catch return;

    const font = Role.label_large.font();
    const width = @max(48, @ceil(font.textSize(label).w) + 24);
    const height: f32 = 36;
    var pill = control.centered(handle_rs, width, height);
    if (config.vertical) {
        pill.r.x -= (handle_rs.r.w * 0.5) + (width * 0.5 + 8) * handle_rs.s;
    } else {
        pill.r.y = handle_rs.r.y - (height + 4 + 4 * (1 - progress)) * handle_rs.s;
    }

    const bg = color(c.inverse_surface).opacity(progress);
    const fg = color(c.inverse_on_surface).opacity(progress);
    control.fill(pill, height * 0.5, bg);
    control.text(pill, font, label, fg);
}

pub fn slider(src: control.Source, value: *f32, config: Slider, opts: dvui.Options) bool {
    std.debug.assert(config.max > config.min);
    const m = config.size.metrics();
    const cross_min = @max(48, m.handle_length);
    const min_size: dvui.Size = if (config.vertical)
        .{ .w = cross_min, .h = 200 }
    else
        .{ .w = 200, .h = cross_min };

    const defaults = dvui.Options{
        .name = "Slider",
        .role = .slider,
        .min_size_content = min_size,
    };
    var wd = dvui.WidgetData.init(src, .{}, defaults.override(opts));
    wd.register();
    defer control.end(&wd);

    const rs = wd.contentRectScale();
    const width_dp = rs.r.w / rs.s;
    const height_dp = rs.r.h / rs.s;

    const functional: dvui.Rect.Physical = if (config.vertical)
        rs.rectToPhysical(.{ .x = 0, .y = 6, .w = width_dp, .h = @max(1, height_dp - 12) })
    else
        rs.rectToPhysical(.{ .x = 6, .y = 0, .w = @max(1, width_dp - 12), .h = height_dp });

    const previous = value.*;
    const state = interact(&wd, functional, value, config);
    if (previous != value.*) dvui.refresh(null, @src(), wd.id);

    const target_value = config.constrain(value.*);
    describe(&wd, config, target_value);

    const target_fraction = (target_value - config.min) / (config.max - config.min);
    const animated_fraction = std.math.clamp(
        motion.transitionFast(wd.id, "md3_slider_frac", target_fraction),
        0,
        1,
    );

    const narrowed = !config.disabled and (state.focused or state.state == .pressed or state.state == .dragged);
    const handle_thickness = motion.transitionEffects(wd.id, "md3_slider_bar", if (narrowed) 2 else 4);

    const handle_rs = if (config.vertical)
        drawVertical(rs, animated_fraction, handle_thickness, state, config)
    else
        drawHorizontal(rs, animated_fraction, handle_thickness, state, config);

    const visible = config.show_label and state.state != .idle;
    const label_progress = std.math.clamp(
        motion.transitionEffects(wd.id, "md3_slider_lbl", if (visible) 1 else 0),
        0,
        1,
    );
    if (label_progress > 0.001 and !config.disabled) {
        drawValueLabel(handle_rs, target_value, config, label_progress);
    }

    return previous != value.*;
}

test "slider snaps across zero, clamps a captured drag and honors keyboard endpoints" {
    const Scene = struct {
        var value: f32 = -10;
        var disabled = false;
        fn frame() !dvui.App.Result {
            const config = Slider{ .min = -10, .max = 10, .intervals = 4, .disabled = disabled };
            _ = slider(@src(), &value, config, .{ .tag = "volume", .gravity_x = 0.5 });
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    const tag = try dvui.testing.tagGet("volume");
    try dvui.testing.moveTo("volume");
    _ = try t.window.addEventMouseButton(.left, .press);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(0, Scene.value);
    try std.testing.expect(dvui.captured(tag.id));
    var p = tag.rect.center();
    p.x += tag.rect.w;
    _ = try t.window.addEventMouseMotion(.{ .pt = p });
    _ = try t.window.addEventMouseButton(.left, .release);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(10, Scene.value);
    try std.testing.expect(!dvui.captured(tag.id));
    try dvui.testing.pressKey(.left, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(5, Scene.value);
    try dvui.testing.pressKey(.home, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(-10, Scene.value);
    try dvui.testing.pressKey(.end, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(10, Scene.value);
    Scene.disabled = true;
    try dvui.testing.moveTo("volume");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(10, Scene.value);
}
