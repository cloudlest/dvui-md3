const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const ColorScheme = @import("../color/ColorScheme.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const control = @import("control.zig");
const color = layer.color;
const centered = control.centered;
const Source = control.Source;

pub const CheckState = enum { unchecked, checked, indeterminate };

pub const Checkbox = struct {
    disabled: bool = false,
    invalid: bool = false,
};

pub const RadioButton = struct {
    disabled: bool = false,
};

pub const Switch = struct {
    pub const Icons = enum { none, checked, both };

    disabled: bool = false,
    icons: Icons = .none,
    on_icon: ?control.Icon = null,
    off_icon: ?control.Icon = null,
};

fn begin(src: Source, role: dvui.AccessKit.Role, opts: dvui.Options) dvui.WidgetData {
    const defaults = dvui.Options{
        .name = @tagName(role),
        .role = role,
        .min_size_content = .{ .w = if (role == .ak_switch) 52 else 48, .h = 48 },
    };
    var wd = dvui.WidgetData.init(src, .{}, defaults.override(opts));
    wd.register();
    return wd;
}

fn selectionInk(rs: dvui.RectScale, state: control.Interaction, selected: bool, config: Checkbox) dvui.Color {
    const c = theme.currentTheme().colors;
    if (config.disabled) return color(c.on_surface).opacity(layer.disabled_content);

    // A press previews the state layer of the opposite selection until release.
    const preview = selected != (state.state == .pressed);
    const ripple = if (preview) c.primary else c.on_surface;
    const halo = centered(rs, 40, 40);
    const overlay = color(if (config.invalid) c.@"error" else ripple);
    if (state.opacity > 0) control.fill(halo, 20, overlay.opacity(state.opacity));
    if (state.focused) control.focusRing(halo, 20);

    if (config.invalid) return color(c.@"error");
    if (selected) return color(c.primary);
    return color(if (state.state == .idle) c.on_surface_variant else c.on_surface);
}

pub fn checkbox(src: Source, value: *CheckState, config: Checkbox, opts: dvui.Options) bool {
    var wd = begin(src, .check_box, opts);
    defer control.end(&wd);

    const state = control.interact(&wd, config.disabled);
    if (state.clicked) value.* = if (value.* == .checked) .unchecked else .checked;
    const selected = value.* != .unchecked;
    const mixed = value.* == .indeterminate;
    control.toggleNode(&wd, if (mixed) null else selected, config.disabled);

    const box = centered(wd.contentRectScale(), 18, 18);
    const ink = selectionInk(box, state, selected, config);
    const raw = if (selected)
        motion.transitionFastSpatial(wd.id, "check", 1)
    else
        motion.transitionFast(wd.id, "check", 0);
    const progress = std.math.clamp(raw, 0, 1.08);

    if (progress < 0.999) control.outline(box, 2, 2, ink);
    if (progress > 0.001) {
        const side = 18 * progress;
        const mark = centered(box, side, side);
        control.fill(mark, 2, ink);
        const c = theme.currentTheme().colors;
        const foreground = if (config.invalid) c.on_error else c.on_primary;
        const tint = color(if (config.disabled) c.surface else foreground);
        const mark_scale = std.math.clamp(progress, 0, 1);
        if (mixed) {
            control.fill(centered(box, 10 * mark_scale, 2 * mark_scale), 1, tint);
        } else {
            control.checkmark(centered(box, 18 * mark_scale, 18 * mark_scale), tint);
        }
    }
    return state.clicked;
}

pub fn radioButton(src: Source, selected: bool, config: RadioButton, opts: dvui.Options) bool {
    var wd = begin(src, .radio_button, opts);
    defer control.end(&wd);

    const state = control.interact(&wd, config.disabled);
    const active = selected or state.clicked;
    control.toggleNode(&wd, active, config.disabled);

    const ring = centered(wd.contentRectScale(), 20, 20);
    const ink = selectionInk(ring, state, active, .{ .disabled = config.disabled });
    control.outline(ring, 10, 2, ink);

    const raw_dot = if (active)
        motion.transitionFastSpatial(wd.id, "dot", 10)
    else
        motion.transitionFast(wd.id, "dot", 0);
    const dot = std.math.clamp(raw_dot, 0, 12);
    if (dot > 0.1) control.fill(centered(ring, dot, dot), dot * 0.5, ink);
    return state.clicked;
}

fn drawCross(rs: dvui.RectScale, tint: dvui.Color) void {
    const scale = rs.r.w / 16;
    const origin = dvui.RectScale{ .r = rs.r, .s = scale };
    inline for (.{
        .{ .{ 4.2, 4.2 }, .{ 11.8, 11.8 } },
        .{ .{ 11.8, 4.2 }, .{ 4.2, 11.8 } },
    }) |seg| {
        var path = dvui.Path.Builder.init(dvui.currentWindow().lifo());
        defer path.deinit();
        path.addPoint(origin.pointToPhysical(.{ .x = seg[0][0], .y = seg[0][1] }));
        path.addPoint(origin.pointToPhysical(.{ .x = seg[1][0], .y = seg[1][1] }));
        dvui.Path.stroke(&.{path.build()}, .{
            .thickness = 1.8 * scale,
            .color = .{ .color = tint },
            .endcap_style = .round,
        });
    }
}

fn thumbIconRole(c: ColorScheme, idle: bool) u24 {
    return if (idle) c.on_on_primary else c.on_primary_container;
}

pub fn switchButton(src: Source, value: *bool, config: Switch, opts: dvui.Options) bool {
    var wd = begin(src, .ak_switch, opts);
    defer control.end(&wd);

    const drag_start = dvui.dataGetPtrDefault(null, wd.id, "md3_sw_drag_x", f32, std.math.nan(f32));
    const swiped = dvui.dataGetPtrDefault(null, wd.id, "md3_sw_swiped", bool, false);
    var changed = false;

    if (!config.disabled) {
        for (dvui.events()) |*e| {
            if (!dvui.eventMatchSimple(e, &wd)) continue;
            switch (e.evt) {
                .mouse => |me| {
                    if (me.action == .press and me.button.pointer()) {
                        drag_start.* = me.p.x;
                        swiped.* = false;
                    } else if (me.action == .motion and !std.math.isNan(drag_start.*)) {
                        const dx = (me.p.x - drag_start.*) / wd.contentRectScale().s;
                        if (dx > 16 and !value.*) {
                            value.* = true;
                            swiped.* = true;
                            changed = true;
                        } else if (dx < -16 and value.*) {
                            value.* = false;
                            swiped.* = true;
                            changed = true;
                        }
                    }
                },
                .key => |key| if (key.action == .down) switch (key.code) {
                    .left => {
                        if (value.*) {
                            value.* = false;
                            changed = true;
                        }
                        e.handle(@src(), &wd);
                    },
                    .right => {
                        if (!value.*) {
                            value.* = true;
                            changed = true;
                        }
                        e.handle(@src(), &wd);
                    },
                    else => {},
                },
                else => {},
            }
        }
    }

    const state = control.interact(&wd, config.disabled);
    if (state.clicked) {
        if (!swiped.*) {
            value.* = !value.*;
            changed = true;
        }
        drag_start.* = std.math.nan(f32);
        swiped.* = false;
    }

    const on = value.*;
    control.toggleNode(&wd, on, config.disabled);

    const track = centered(wd.contentRectScale(), 52, 32);
    const c = theme.currentTheme().colors;
    const spatial_pos = motion.transitionFastSpatial(wd.id, "thumb", if (on) 1 else 0);
    const color_t = std.math.clamp(motion.transitionEffects(wd.id, "track", if (on) 1 else 0), 0, 1);

    const off_track = color(c.surface_container_highest);
    const muted = color(c.on_surface);
    const track_fill = if (config.disabled)
        off_track.lerp(muted, color_t).opacity(layer.disabled_container)
    else
        off_track.lerp(color(c.primary), color_t);
    control.fill(track, 16, track_fill);

    if (color_t < 0.999) {
        const border = if (config.disabled) muted.opacity(layer.disabled_container) else color(c.outline);
        control.outline(track, 16, 2, border.opacity(1 - color_t));
    }
    if (state.focused) control.focusRing(track, 16);

    const show_on_glyph = config.on_icon != null or config.icons != .none;
    const show_off_glyph = config.off_icon != null or config.icons == .both;
    const has_active_glyph = if (on) show_on_glyph else show_off_glyph;

    const pressed = !config.disabled and state.state == .pressed;
    const resting: f32 = if (on or show_off_glyph) 24 else 16;
    const size = std.math.clamp(
        motion.transitionFastSpatial(wd.id, "diameter", if (pressed) 28 else resting),
        12,
        30,
    );

    var thumb = centered(track, size, size);
    const offset_dp = std.math.clamp(20 * spatial_pos - 10, -13, 13);
    thumb.r.x += offset_dp * track.s;

    if (state.opacity > 0) {
        const halo = color(if (on) c.primary else c.on_surface);
        control.fill(centered(thumb, 48, 48), 24, halo.opacity(state.opacity));
    }

    const idle = state.state == .idle;
    const off_thumb = color(if (idle) c.outline else c.on_surface_variant);
    const on_thumb = color(if (idle and !state.focused) c.on_primary else c.primary_container);
    const handle = if (config.disabled)
        muted.opacity(layer.disabled_content).lerp(color(c.surface), color_t)
    else
        off_thumb.lerp(on_thumb, color_t);
    control.fill(thumb, size * 0.5, handle);

    if (has_active_glyph) {
        const ink = if (on) color(thumbIconRole(c, idle and !state.focused)) else off_track;
        const disabled_ink = if (on) muted.opacity(layer.disabled_content) else off_track.opacity(layer.disabled_content);
        const tint = if (config.disabled) disabled_ink else ink;
        const icon_rs = centered(thumb, 16, 16);
        if (on) {
            if (config.on_icon) |glyph| {
                control.icon(icon_rs, glyph, tint);
            } else {
                control.checkmark(icon_rs, tint);
            }
        } else {
            if (config.off_icon) |glyph| {
                control.icon(icon_rs, glyph, tint);
            } else {
                drawCross(icon_rs, tint);
            }
        }
    }

    return changed;
}

test "idle switch icons maintain 6:1 or better contrast against on_primary via on_on_primary" {
    const Contrast = @import("../color/Contrast.zig");
    const Hct = @import("../color/Hct.zig");
    for ([_]bool{ false, true }) |dark| {
        const c = theme.Theme.fromVariant(0x9e275c, .expressive, dark, .high).colors;
        const thumb_tone = Hct.fromRgb(c.on_primary).tone;
        const icon_tone = Hct.fromRgb(thumbIconRole(c, true)).tone;
        try std.testing.expect(Contrast.ratioOfTones(thumb_tone, icon_tone) >= 6.0);
    }
}

test "mixed checkbox, switch and radio group respond to keyboard and pointer activation" {
    const Scene = struct {
        var check: CheckState = .indeterminate;
        var enabled = false;
        var selected: usize = 0;
        var disabled = false;

        fn frame() !dvui.App.Result {
            _ = checkbox(@src(), &check, .{ .disabled = disabled }, .{ .tag = "check" });
            _ = switchButton(@src(), &enabled, .{ .disabled = disabled, .icons = .checked }, .{ .tag = "switch" });
            for ([_][]const u8{ "first", "second" }, 0..) |tag, index| {
                const opts = dvui.Options{ .tag = tag, .id_extra = index };
                if (radioButton(@src(), selected == index, .{ .disabled = disabled }, opts)) selected = index;
            }
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.pressKey(.tab, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("check");
    try dvui.testing.pressKey(.space, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(CheckState.checked, Scene.check);
    for ([_][]const u8{ "check", "switch", "second" }) |tag| {
        try dvui.testing.moveTo(tag);
        try dvui.testing.click(.left);
        try dvui.testing.settle(Scene.frame);
    }
    try std.testing.expectEqual(CheckState.unchecked, Scene.check);
    try std.testing.expect(Scene.enabled);
    try std.testing.expectEqual(1, Scene.selected);

    Scene.disabled = true;
    for ([_][]const u8{ "check", "switch", "first" }) |tag| {
        try dvui.testing.moveTo(tag);
        try dvui.testing.click(.left);
        try dvui.testing.settle(Scene.frame);
    }
    try std.testing.expectEqual(CheckState.unchecked, Scene.check);
    try std.testing.expect(Scene.enabled);
    try std.testing.expectEqual(1, Scene.selected);
}
