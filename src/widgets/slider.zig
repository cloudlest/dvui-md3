const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const Elevation = @import("../tokens/elevation.zig").Level;
const Role = @import("../tokens/typography.zig").Role;
const control = @import("control.zig");
const color = layer.color;

pub const Slider = struct {
    min: f32 = 0,
    max: f32 = 100,
    /// Zero allows continuous movement. Otherwise the endpoints divide the range into this many equal intervals.
    intervals: u16 = 0,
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

    fn fromPoint(self: Slider, track: dvui.Rect.Physical, x: f32) f32 {
        const fraction = (x - track.x) / @max(1, track.w);
        return self.constrain(std.math.lerp(self.min, self.max, fraction));
    }
};

fn interact(wd: *dvui.WidgetData, track: dvui.Rect.Physical, value: *f32, config: Slider) control.Interaction {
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
                    value.* = config.fromPoint(track, me.p.x);
                } else if (me.action == .motion and dvui.captured(wd.id)) {
                    dragging.* = true;
                    value.* = config.fromPoint(track, me.p.x);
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
        .opacity = motion.transition(wd.id, "halo", state.opacity(), motion.short),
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
        ak.nodeSetOrientation(node, ak.Orientation.horizontal);
        ak.nodeSetNumericValue(node, value);
        ak.nodeSetMinNumericValue(node, config.min);
        ak.nodeSetMaxNumericValue(node, config.max);
        ak.nodeSetNumericValueStep(node, config.increment());
    }
}

fn drawTrack(track: dvui.RectScale, fraction: f32, config: Slider) void {
    const c = theme.currentTheme().colors;
    const muted = color(c.on_surface);
    const start = if (config.disabled) muted.opacity(layer.disabled_content) else color(c.primary);
    const end = if (config.disabled) muted.opacity(layer.disabled_container) else color(c.surface_container_highest);
    var active = track;
    active.r.w *= fraction;
    var inactive = track;
    inactive.r.x += active.r.w;
    inactive.r.w -= active.r.w;
    if (config.disabled) {
        // Leave the thumb interior clear so the translucent disabled track cannot show through it.
        active.r.w -= 10 * track.s;
        inactive.r.x += 10 * track.s;
        inactive.r.w -= 10 * track.s;
    }
    if (active.r.w > 0) control.fill(active, 2, start);
    if (inactive.r.w > 0) control.fill(inactive, 2, end);

    if (track.r.w < 4 * track.s) return;
    const count: f32 = @floatFromInt(@max(1, config.intervals));
    const spacing = track.r.w / count;
    const stride: usize = @intFromFloat(@ceil(4 * track.s / @max(spacing, 0.001)));
    const steps: usize = @max(1, config.intervals);
    for (0..1 + (steps + stride - 1) / stride) |i| {
        if (config.intervals == 0 and i == 0) continue;
        const position: f32 = @floatFromInt(@min(steps, i * stride));
        const offset = std.math.clamp(position * spacing, 2 * track.s, track.r.w - 2 * track.s);
        if (@abs(offset - track.r.w * fraction) < 10 * track.s) continue;
        const selected = position < fraction * count;
        const tick = color(if (selected) c.on_primary else c.on_surface_variant);
        const ink = if (config.disabled) muted else tick;
        var dot = track;
        dot.r.x += offset - track.s;
        dot.r.y += track.s;
        dot.r.w = 2 * track.s;
        dot.r.h = dot.r.w;
        control.fill(dot, 1, ink.opacity(0.38));
    }
}

fn drawLabel(thumb: dvui.RectScale, value: f32, config: Slider, progress: f32) void {
    const c = theme.currentTheme().colors;
    var buffer: [64]u8 = undefined;
    const label = if (config.format) |format|
        format(value)
    else
        std.fmt.bufPrint(&buffer, "{d}", .{value}) catch return;
    const font = Role.label_medium.font();
    const width = @max(28, font.textSize(label).w + 8);
    var bubble = control.centered(thumb, width, 28);
    bubble.r.y -= (30 + 10 * progress) * thumb.s;
    const tint = color(c.primary).opacity(progress);
    const point = bubble.r.center();
    const s = thumb.s;
    var path = dvui.Path.Builder.init(dvui.currentWindow().lifo());
    defer path.deinit();
    path.addPoint(.{ .x = point.x - 10 * s, .y = point.y + 10 * s });
    path.addPoint(.{ .x = point.x, .y = point.y + 20 * s });
    path.addPoint(.{ .x = point.x + 10 * s, .y = point.y + 10 * s });
    path.build().fillConvex(.{ .color = .{ .color = tint }, .fade = 1 });
    control.fill(bubble, 14, tint);
    control.text(bubble, font, label, color(c.on_primary).opacity(progress));
}

pub fn slider(src: control.Source, value: *f32, config: Slider, opts: dvui.Options) bool {
    std.debug.assert(config.max > config.min);
    const defaults = dvui.Options{
        .name = "Slider",
        .role = .slider,
        .min_size_content = .{ .w = 200, .h = 48 },
    };
    var wd = dvui.WidgetData.init(src, .{}, defaults.override(opts));
    wd.register();
    defer control.end(&wd);
    const rs = wd.contentRectScale();
    const track = control.centered(rs, @max(0, rs.r.w / rs.s - 48), 4);
    const previous = value.*;
    const state = interact(&wd, track.r, value, config);
    if (previous != value.*) dvui.refresh(null, @src(), wd.id);
    const display = config.constrain(value.*);
    describe(&wd, config, display);
    const fraction = (display - config.min) / (config.max - config.min);
    drawTrack(track, fraction, config);
    var thumb = control.centered(track, 20, 20);
    thumb.r.x += track.r.w * (fraction - 0.5);
    const c = theme.currentTheme().colors;
    const primary = color(c.primary);
    const halo = control.centered(thumb, 40, 40);
    if (state.opacity > 0) control.fill(halo, 20, primary.opacity(state.opacity));
    if (state.focused) control.focusRing(thumb, 10);
    if (!config.disabled) Elevation.one.shadow(thumb, 10, c.shadow);
    const ink = if (config.disabled) color(c.on_surface).opacity(layer.disabled_content) else primary;
    control.fill(thumb, 10, ink);
    const visible = config.show_label and state.state != .idle;
    const progress = motion.transition(wd.id, "label", if (visible) 1 else 0, motion.short);
    if (progress > 0 and !config.disabled) drawLabel(thumb, display, config, progress);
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
