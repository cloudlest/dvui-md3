const std = @import("std");
const dvui = @import("dvui");
const control = @import("control.zig");
const content = @import("content.zig");
const actions = @import("actions.zig");
const Popup = @import("Popup.zig");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const shape = @import("../tokens/shape.zig");
const Elevation = @import("../tokens/elevation.zig").Level;
const Role = @import("../tokens/typography.zig").Role;
const color = layer.color;

pub const Time = struct {
    hour: u8 = 9,
    minute: u8 = 0,

    pub fn clamped(self: Time) Time {
        return .{
            .hour = @min(self.hour, 23),
            .minute = @min(self.minute, 59),
        };
    }

    pub fn isPm(self: Time) bool {
        return self.clamped().hour >= 12;
    }

    pub fn hour12(self: Time) u8 {
        const h = self.clamped().hour % 12;
        return if (h == 0) 12 else h;
    }

    pub fn format24(self: Time, buf: *[5]u8) []const u8 {
        const t = self.clamped();
        return std.fmt.bufPrint(buf, "{d:0>2}:{d:0>2}", .{ t.hour, t.minute }) catch "00:00";
    }

    pub fn format12(self: Time, buf: *[8]u8) []const u8 {
        const t = self.clamped();
        const suffix = if (t.isPm()) "PM" else "AM";
        return std.fmt.bufPrint(buf, "{d:0>2}:{d:0>2} {s}", .{ t.hour12(), t.minute, suffix }) catch "12:00 AM";
    }

    pub fn parse24(text: []const u8) ?Time {
        const trimmed = std.mem.trim(u8, text, " \t\r\n");
        const colon = std.mem.indexOfScalar(u8, trimmed, ':') orelse return null;
        const h = std.fmt.parseInt(u8, trimmed[0..colon], 10) catch return null;
        const m = std.fmt.parseInt(u8, trimmed[colon + 1 ..], 10) catch return null;
        if (h > 23 or m > 59) return null;
        return .{ .hour = h, .minute = m };
    }
};

pub const TimePickerDial = struct {
    pub const Mode = enum { hour, minute };
    pub const Result = union(enum) {
        none,
        cancelled,
        cleared,
        confirmed: Time,
    };

    title: []const u8 = "Select time",
    use_24h: bool = false,
    modal: bool = false,
    clearable: bool = false,
    show_actions: bool = true,
    immediate: bool = false,
    initial_mode: Mode = .hour,
    dismiss_on_outside: bool = true,
};

const DialState = struct {
    initialized: bool = false,
    edit: Time = .{ .hour = 9, .minute = 0 },
    last_external: Time = .{ .hour = 9, .minute = 0 },
    mode: TimePickerDial.Mode = .hour,
    angle_deg: f32 = 0,
    dragging: bool = false,
};

fn shortestAngleTarget(current_deg: f32, desired_deg: f32) f32 {
    const diff = desired_deg - current_deg;
    const turns = @round(diff / 360.0);
    return desired_deg - turns * 360.0;
}

fn updateTimeFromPointer(
    state: *DialState,
    config: TimePickerDial,
    dial_rs: dvui.RectScale,
    pt: dvui.Point.Physical,
) bool {
    const center = dial_rs.r.center();
    const dx = (pt.x - center.x) / dial_rs.s;
    const dy = (pt.y - center.y) / dial_rs.s;
    const dist = @sqrt(dx * dx + dy * dy);
    if (dist < 12) return false;

    const ang_deg = std.math.radiansToDegrees(std.math.atan2(dy, dx));
    const norm = @mod(@mod(ang_deg + 90.0, 360.0) + 360.0, 360.0);

    if (state.mode == .hour) {
        const slot_raw: u8 = @intFromFloat(@mod(@round(norm / 30.0), 12.0));
        if (config.use_24h) {
            const inner = dist < 82;
            state.edit.hour = if (inner)
                (if (slot_raw == 0) 0 else slot_raw + 12)
            else
                (if (slot_raw == 0) 12 else slot_raw);
        } else {
            const pm_offset: u8 = if (state.edit.isPm()) 12 else 0;
            state.edit.hour = (slot_raw % 12) + pm_offset;
        }
    } else {
        const m_raw: u8 = @intFromFloat(@mod(@round(norm / 6.0), 60.0));
        state.edit.minute = m_raw;
    }
    return true;
}

fn drawSegmentChip(
    src: control.Source,
    id_extra: usize,
    digits: []const u8,
    aria: []const u8,
    active: bool,
    width_dp: f32,
) bool {
    const c = theme.currentTheme().colors;
    var wd = control.begin(src, .{ .w = width_dp, .h = 80 }, aria, .{ .id_extra = id_extra });
    defer control.end(&wd);
    const inter = control.interact(&wd, false);
    const rs = wd.borderRectScale();

    const active_mix = std.math.clamp(motion.transitionFast(wd.id, "seg_on", if (active) 1 else 0), 0, 1);
    const bg_hex = layer.blend(c.surface_container_highest, c.primary_container, active_mix);
    const fg_hex = layer.blend(c.on_surface, c.on_primary_container, active_mix);

    control.fill(rs, shape.small, color(bg_hex));
    if (inter.opacity > 0) control.fill(rs, shape.small, color(fg_hex).opacity(inter.opacity));
    if (inter.focused) control.focusRing(rs, shape.small);
    control.text(rs, Role.display_large.font(), digits, color(fg_hex));
    return inter.clicked;
}

fn drawAmPmToggle(state: *DialState) bool {
    const c = theme.currentTheme().colors;
    const col = dvui.box(@src(), .{ .dir = .vertical }, .{
        .min_size_content = .{ .w = 52, .h = 80 },
    });
    defer col.deinit();

    var changed = false;
    const is_pm = state.edit.isPm();
    const labels = [_][]const u8{ "AM", "PM" };
    for (labels, 0..) |lbl, idx| {
        if (idx == 1) _ = dvui.spacer(@src(), .{ .min_size_content = .{ .h = 4 } });
        const want_pm = idx == 1;
        const on = is_pm == want_pm;

        var wd = control.begin(@src(), .{ .w = 52, .h = 38 }, lbl, .{ .id_extra = idx });
        defer control.end(&wd);
        const inter = control.interact(&wd, false);
        const rs = wd.borderRectScale();

        // Morph between rectangular 8dp inactive outline and 19dp full-pill tertiary_container active state.
        const morph = std.math.clamp(motion.transitionFastSpatial(wd.id, "ampm_morph", if (on) 1 else 0), 0, 1);
        const radius = std.math.lerp(@as(f32, 8), @as(f32, 19), morph);

        if (morph > 0.01) {
            control.fill(rs, radius, color(c.tertiary_container).opacity(morph));
        }
        if (morph < 0.99) {
            control.outline(rs, radius, 1, color(c.outline).opacity(1.0 - morph));
        }
        const fg = color(layer.blend(c.on_surface_variant, c.on_tertiary_container, morph));
        if (inter.opacity > 0) control.fill(rs, radius, fg.opacity(inter.opacity));
        if (inter.focused) control.focusRing(rs, radius);
        control.text(rs, Role.title_medium.font(), lbl, fg);

        if (inter.clicked and is_pm != want_pm) {
            state.edit.hour = if (want_pm) state.edit.hour + 12 else state.edit.hour - 12;
            changed = true;
        }
    }
    return changed;
}

fn drawClockFace(
    id: dvui.Id,
    state: *DialState,
    config: TimePickerDial,
) struct { changed: bool, finished_minute: bool } {
    const c = theme.currentTheme().colors;
    const dial_size: f32 = 256;
    const center_dp: f32 = 128;
    const outer_r: f32 = 100;
    const inner_r: f32 = 66;
    const disc_r: f32 = 24;

    var wd = control.begin(@src(), .all(dial_size), "Clock dial", .{
        .gravity_x = 0.5,
    });
    defer control.end(&wd);

    const rs = control.centered(wd.borderRectScale(), dial_size, dial_size);
    var changed = false;
    var finished_minute = false;

    for (dvui.events()) |*e| {
        if (!dvui.eventMatchSimple(e, &wd)) continue;
        switch (e.evt) {
            .mouse => |me| {
                if (me.action == .focus) {
                    dvui.focusWidget(wd.id, null, e.num);
                } else if (me.action == .press and me.button.pointer()) {
                    e.handle(@src(), &wd);
                    dvui.captureMouse(&wd, e.num);
                    state.dragging = true;
                    if (updateTimeFromPointer(state, config, rs, me.p)) {
                        changed = true;
                        dvui.refresh(null, @src(), wd.id);
                    }
                } else if (me.action == .motion and dvui.captured(wd.id)) {
                    e.handle(@src(), &wd);
                    if (updateTimeFromPointer(state, config, rs, me.p)) {
                        changed = true;
                        dvui.refresh(null, @src(), wd.id);
                    }
                } else if (me.action == .release and me.button.pointer() and dvui.captured(wd.id)) {
                    e.handle(@src(), &wd);
                    dvui.captureMouse(null, e.num);
                    state.dragging = false;
                    if (state.mode == .hour) {
                        state.mode = .minute;
                    } else {
                        finished_minute = true;
                    }
                    dvui.refresh(null, @src(), wd.id);
                }
            },
            .key => |ke| {
                if (ke.action != .down and ke.action != .repeat) continue;
                switch (ke.code) {
                    .right, .up => {
                        e.handle(@src(), &wd);
                        if (state.mode == .hour) {
                            state.edit.hour = (state.edit.hour + 1) % 24;
                        } else {
                            state.edit.minute = (state.edit.minute + 1) % 60;
                        }
                        changed = true;
                    },
                    .left, .down => {
                        e.handle(@src(), &wd);
                        if (state.mode == .hour) {
                            state.edit.hour = (state.edit.hour + 23) % 24;
                        } else {
                            state.edit.minute = (state.edit.minute + 59) % 60;
                        }
                        changed = true;
                    },
                    else => {},
                }
            },
            else => {},
        }
    }

    const desired_deg: f32 = if (state.mode == .hour)
        @as(f32, @floatFromInt(state.edit.hour % 12)) * 30.0 - 90.0
    else
        @as(f32, @floatFromInt(state.edit.minute)) * 6.0 - 90.0;

    state.angle_deg = shortestAngleTarget(state.angle_deg, desired_deg);
    const anim_deg = motion.transitionFastSpatial(id, "dial_angle", state.angle_deg);
    const rad = std.math.degreesToRadians(anim_deg);

    const active_ring_r: f32 = if (state.mode == .hour and config.use_24h and (state.edit.hour == 0 or state.edit.hour > 12))
        inner_r
    else
        outer_r;
    const anim_r = motion.transitionFastSpatial(id, "dial_radius", active_ring_r);

    // 1. Circular dial face.
    control.fill(rs, center_dp, color(c.surface_container_highest));
    if (wd.id == dvui.focusedWidgetId()) {
        control.focusRing(rs, center_dp);
    }

    // 2. Base numbers in on_surface / on_surface_variant.
    const num_font = Role.body_large.font();
    const inner_font = Role.body_medium.font();
    for (0..12) |slot| {
        const s_rad = std.math.degreesToRadians(@as(f32, @floatFromInt(slot)) * 30.0 - 90.0);
        const sx = center_dp + outer_r * @cos(s_rad);
        const sy = center_dp + outer_r * @sin(s_rad);
        var buf: [8]u8 = undefined;
        const lbl = if (state.mode == .hour)
            std.fmt.bufPrint(&buf, "{d}", .{if (slot == 0) @as(usize, 12) else slot}) catch ""
        else
            std.fmt.bufPrint(&buf, "{d:0>2}", .{slot * 5}) catch "";
        const slot_rs = rs.rectToRectScale(.{ .x = sx - 20, .y = sy - 20, .w = 40, .h = 40 });
        control.text(slot_rs, num_font, lbl, color(c.on_surface));

        if (state.mode == .hour and config.use_24h) {
            const ix = center_dp + inner_r * @cos(s_rad);
            const iy = center_dp + inner_r * @sin(s_rad);
            var ibuf: [8]u8 = undefined;
            const ilbl = std.fmt.bufPrint(&ibuf, "{d:0>2}", .{if (slot == 0) @as(usize, 0) else slot + 12}) catch "";
            const in_rs = rs.rectToRectScale(.{ .x = ix - 16, .y = iy - 16, .w = 32, .h = 32 });
            control.text(in_rs, inner_font, ilbl, color(c.on_surface_variant));
        }
    }

    // 3. Rotating primary hand, center pin, and 48dp selector disc.
    const tip_x = center_dp + anim_r * @cos(rad);
    const tip_y = center_dp + anim_r * @sin(rad);
    const primary_tint = color(c.primary);

    var hand = dvui.Path.Builder.init(dvui.currentWindow().lifo());
    defer hand.deinit();
    hand.addPoint(rs.pointToPhysical(.{ .x = center_dp, .y = center_dp }));
    hand.addPoint(rs.pointToPhysical(.{ .x = tip_x, .y = tip_y }));
    dvui.Path.stroke(&.{hand.build()}, .{
        .thickness = 2 * rs.s,
        .color = .{ .color = primary_tint },
        .endcap_style = .round,
    });

    control.fill(rs.rectToRectScale(.{ .x = center_dp - 4, .y = center_dp - 4, .w = 8, .h = 8 }), 4, primary_tint);
    const disc_rs = rs.rectToRectScale(.{
        .x = tip_x - disc_r,
        .y = tip_y - disc_r,
        .w = disc_r * 2,
        .h = disc_r * 2,
    });
    control.fill(disc_rs, disc_r, primary_tint);

    // If the minute hand rests between 5-minute labels, paint a small 4dp center dot inside the disc.
    if (state.mode == .minute and (state.edit.minute % 5 != 0)) {
        control.fill(
            rs.rectToRectScale(.{ .x = tip_x - 2, .y = tip_y - 2, .w = 4, .h = 4 }),
            2,
            color(c.on_primary),
        );
    }

    // 4. Inverted on_primary number layer clipped to the rotating disc window.
    {
        const prev_clip = dvui.clip(disc_rs.r.insetAll(2 * rs.s));
        defer dvui.clipSet(prev_clip);
        for (0..12) |slot| {
            const s_rad = std.math.degreesToRadians(@as(f32, @floatFromInt(slot)) * 30.0 - 90.0);
            const sx = center_dp + outer_r * @cos(s_rad);
            const sy = center_dp + outer_r * @sin(s_rad);
            var buf: [8]u8 = undefined;
            const lbl = if (state.mode == .hour)
                std.fmt.bufPrint(&buf, "{d}", .{if (slot == 0) @as(usize, 12) else slot}) catch ""
            else
                std.fmt.bufPrint(&buf, "{d:0>2}", .{slot * 5}) catch "";
            const slot_rs = rs.rectToRectScale(.{ .x = sx - 20, .y = sy - 20, .w = 40, .h = 40 });
            control.text(slot_rs, num_font, lbl, color(c.on_primary));

            if (state.mode == .hour and config.use_24h) {
                const ix = center_dp + inner_r * @cos(s_rad);
                const iy = center_dp + inner_r * @sin(s_rad);
                var ibuf: [8]u8 = undefined;
                const ilbl = std.fmt.bufPrint(&ibuf, "{d:0>2}", .{if (slot == 0) @as(usize, 0) else slot + 12}) catch "";
                const in_rs = rs.rectToRectScale(.{ .x = ix - 16, .y = iy - 16, .w = 32, .h = 32 });
                control.text(in_rs, inner_font, ilbl, color(c.on_primary));
            }
        }
    }

    return .{ .changed = changed, .finished_minute = finished_minute };
}

fn drawDialBody(
    id: dvui.Id,
    value: *Time,
    config: TimePickerDial,
) TimePickerDial.Result {
    const c = theme.currentTheme().colors;
    const state = dvui.dataGetPtrDefault(null, id, "time_dial", DialState, .{});
    const clamped_ext = value.clamped();
    const ext_diff = state.last_external.hour != clamped_ext.hour or state.last_external.minute != clamped_ext.minute;

    if (!state.initialized or ext_diff) {
        state.initialized = true;
        state.edit = clamped_ext;
        state.last_external = clamped_ext;
        if (!ext_diff) state.mode = config.initial_mode;
        state.angle_deg = if (state.mode == .hour)
            @as(f32, @floatFromInt(clamped_ext.hour % 12)) * 30.0 - 90.0
        else
            @as(f32, @floatFromInt(clamped_ext.minute)) * 6.0 - 90.0;
    }

    const title_slot = dvui.spacer(@src(), .{
        .expand = .horizontal,
        .min_size_content = .{ .w = 120, .h = 18 },
    }).contentRectScale();
    content.label(title_slot, .label_medium, config.title, c.on_surface_variant, false);

    _ = dvui.spacer(@src(), .{ .min_size_content = .{ .h = 16 } });

    var any_change = false;
    {
        const disp = dvui.box(@src(), .{ .dir = .horizontal }, .{
            .gravity_x = 0.5,
            .min_size_content = .{ .h = 80 },
        });
        defer disp.deinit();

        const chip_w: f32 = if (config.use_24h) 108 else 88;
        var h_buf: [4]u8 = undefined;
        const h_val: u8 = if (config.use_24h) state.edit.hour else state.edit.hour12();
        const h_str = std.fmt.bufPrint(&h_buf, "{d:0>2}", .{h_val}) catch "12";
        if (drawSegmentChip(@src(), 1, h_str, "Select hour", state.mode == .hour, chip_w)) {
            state.mode = .hour;
        }

        const colon_slot = dvui.spacer(@src(), .{ .min_size_content = .{ .w = 20, .h = 80 } }).contentRectScale();
        const nudged = colon_slot.rectToRectScale(.{ .x = 0, .y = -5, .w = 20, .h = 80 });
        control.text(nudged, Role.display_large.font(), ":", color(c.on_surface));

        var m_buf: [4]u8 = undefined;
        const m_str = std.fmt.bufPrint(&m_buf, "{d:0>2}", .{state.edit.minute}) catch "00";
        if (drawSegmentChip(@src(), 2, m_str, "Select minute", state.mode == .minute, chip_w)) {
            state.mode = .minute;
        }

        if (!config.use_24h) {
            _ = dvui.spacer(@src(), .{ .min_size_content = .{ .w = 12 } });
            if (drawAmPmToggle(state)) any_change = true;
        }
    }

    _ = dvui.spacer(@src(), .{ .min_size_content = .{ .h = 20 } });
    const dial_out = drawClockFace(id, state, config);
    if (dial_out.changed) any_change = true;

    var result: TimePickerDial.Result = .none;
    if (any_change and config.immediate) {
        value.* = state.edit;
        state.last_external = state.edit;
        result = .{ .confirmed = state.edit };
    }

    if (config.show_actions) {
        _ = dvui.spacer(@src(), .{ .min_size_content = .{ .h = 16 } });
        const footer = dvui.box(@src(), .{ .dir = .horizontal }, .{
            .expand = .horizontal,
        });
        defer footer.deinit();

        if (config.clearable) {
            if (actions.button(@src(), "Clear", .{ .style = .text, .size = .s }, .{})) {
                state.edit = .{ .hour = 0, .minute = 0 };
                result = .cleared;
            }
        }
        _ = dvui.spacer(@src(), .{ .expand = .horizontal });
        if (actions.button(@src(), "Cancel", .{ .style = .text, .size = .s }, .{ .tag = null })) {
            state.edit = value.clamped();
            result = .cancelled;
        }
        _ = dvui.spacer(@src(), .{ .min_size_content = .{ .w = 8 } });
        if (actions.button(@src(), "OK", .{ .style = .text, .size = .s }, .{ .tag = null })) {
            value.* = state.edit;
            state.last_external = state.edit;
            result = .{ .confirmed = state.edit };
        }
    } else if (dial_out.finished_minute) {
        value.* = state.edit;
        state.last_external = state.edit;
        result = .{ .confirmed = state.edit };
    }

    return result;
}

pub fn timePickerDial(
    src: control.Source,
    value: *Time,
    config: TimePickerDial,
    opts: dvui.Options,
) TimePickerDial.Result {
    const c = theme.currentTheme().colors;
    const width: f32 = 328;
    const height: f32 = if (config.show_actions) 488 else 432;

    if (config.modal) {
        const screen = Popup.viewport(opts);
        const enter_id = dvui.parentGet().extendId(src, opts.idExtra());
        const progress = motion.enter(enter_id, "md3_time_enter", motion.enter_duration);
        const rect = dvui.Rect{
            .x = screen.x + (screen.w - width) * 0.5,
            .y = screen.y + (screen.h - height) * 0.5 + @round((1 - progress) * 14),
            .w = width,
            .h = height,
        };
        var popup: Popup = undefined;
        const defaults = dvui.Options{ .role = .dialog, .label = .{ .text = config.title } };
        popup.initAnimated(src, rect, true, true, progress, defaults.override(opts));
        var res: TimePickerDial.Result = .none;
        defer popup.deinit(res != .none);

        const prev_a = if (progress < 0.999) dvui.alpha(progress) else null;
        defer if (prev_a) |a| dvui.alphaSet(a);

        const rs = popup.window.data().contentRectScale();
        Elevation.three.shadow(rs, shape.extra_large, c.shadow);
        control.fill(rs, shape.extra_large, color(c.surface_container_high));

        const inner = dvui.box(@src(), .{ .dir = .vertical }, .{
            .expand = .both,
            .padding = .{ .x = 24, .y = 24, .w = 24, .h = 12 },
        });
        res = drawDialBody(popup.window.data().id, value, config);
        inner.deinit();

        if (popup.dismissed(config.dismiss_on_outside)) res = .cancelled;
        return res;
    }

    const defaults = dvui.Options{
        .name = "Time picker dial",
        .min_size_content = .{ .w = width - 48, .h = height - 36 },
        .padding = .{ .x = 24, .y = 24, .w = 24, .h = 12 },
    };
    var outer: dvui.BoxWidget = undefined;
    outer.init(src, .{ .dir = .vertical }, defaults.override(opts));
    defer outer.deinit();

    const rs = outer.data().borderRectScale();
    control.fill(rs, shape.extra_large, color(c.surface_container_high));
    return drawDialBody(outer.data().id, value, config);
}

test "Time parses and formats 12h and 24h strings accurately" {
    const morning = Time.parse24("09:05").?;
    try std.testing.expectEqual(@as(u8, 9), morning.hour);
    try std.testing.expectEqual(@as(u8, 5), morning.minute);
    try std.testing.expect(!morning.isPm());

    const midnight = Time{ .hour = 0, .minute = 30 };
    var b12: [8]u8 = undefined;
    try std.testing.expectEqualStrings("12:30 AM", midnight.format12(&b12));

    const afternoon = Time{ .hour = 15, .minute = 45 };
    try std.testing.expectEqualStrings("03:45 PM", afternoon.format12(&b12));
    var b24: [5]u8 = undefined;
    try std.testing.expectEqualStrings("15:45", afternoon.format24(&b24));
}

test "timePickerDial renders 12h and 24h clock faces cleanly" {
    const Scene = struct {
        var t12: Time = .{ .hour = 14, .minute = 25 };
        var t24: Time = .{ .hour = 21, .minute = 40 };

        fn frame() !dvui.App.Result {
            const row = dvui.box(@src(), .{ .dir = .horizontal }, .{});
            defer row.deinit();
            _ = timePickerDial(@src(), &t12, .{}, .{ .tag = "dial12" });
            _ = timePickerDial(@src(), &t24, .{ .use_24h = true, .initial_mode = .minute }, .{ .tag = "dial24" });
            return .ok;
        }
    };

    var t = try dvui.testing.init(.{ .window_size = .{ .w = 900, .h = 600 } });
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    const d12 = (try dvui.testing.tagGet("dial12")).rect;
    const d24 = (try dvui.testing.tagGet("dial24")).rect;
    try std.testing.expectEqual(d12.w, d24.w);
    try std.testing.expectEqual(d12.h, d24.h);
}
