const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const space = @import("../color/space.zig");
const Contrast = @import("../color/Contrast.zig");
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
    disabled: bool = false,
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
    const duration: i32 = if (selected) 350_000 else 150_000;
    const progress = motion.transition(wd.id, "check", if (selected) 1 else 0, duration);
    if (progress < 1) control.outline(box, 2, 2, ink);
    if (progress > 0) {
        const side = 18 * progress;
        const mark = centered(box, side, side);
        control.fill(mark, 2, ink);
        const c = theme.currentTheme().colors;
        const foreground = if (config.invalid) c.on_error else c.on_primary;
        const tint = color(if (config.disabled) c.surface else foreground);
        if (mixed) {
            control.fill(centered(box, 10 * progress, 2 * progress), 0, tint);
        } else {
            control.checkmark(mark, tint);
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
    const dot = motion.transition(wd.id, "dot", if (active) 10 else 0, motion.medium);
    if (dot > 0) control.fill(centered(ring, dot, dot), dot / 2, ink);
    return state.clicked;
}

fn thumbIcon(c: ColorScheme, idle: bool) u24 {
    if (!idle) return c.on_primary_container;
    // High contrast can move both foreground roles to the same end of the tone scale.
    const background = space.dot(space.toLinear(c.on_primary), space.luminance);
    const icon = space.dot(space.toLinear(c.on_primary_container), space.luminance);
    if (Contrast.ratioOfYs(background, icon) < 3) return c.primary;
    return c.on_primary_container;
}

pub fn switchButton(src: Source, value: *bool, config: Switch, opts: dvui.Options) bool {
    var wd = begin(src, .ak_switch, opts);
    defer control.end(&wd);
    const state = control.interact(&wd, config.disabled);
    if (state.clicked) value.* = !value.*;
    const on = value.*;
    control.toggleNode(&wd, on, config.disabled);

    const track = centered(wd.contentRectScale(), 52, 32);
    const c = theme.currentTheme().colors;
    const progress = motion.transition(wd.id, "thumb", if (on) 1 else 0, motion.long);
    const off_track = color(c.surface_container_highest);
    const muted = color(c.on_surface);
    const track_fill = if (config.disabled)
        off_track.lerp(muted, progress).opacity(layer.disabled_container)
    else
        off_track.lerp(color(c.primary), progress);
    control.fill(track, 16, track_fill);
    if (progress < 1) {
        const border = if (config.disabled) muted.opacity(layer.disabled_container) else color(c.outline);
        control.outline(track, 16, 2, border.opacity(1 - progress));
    }
    if (state.focused) control.focusRing(track, 16);

    const glyph = if (on) config.on_icon else config.off_icon;
    const pressed = state.state == .pressed;
    const resting: f32 = if (on or glyph != null) 24 else 16;
    const size = motion.transition(wd.id, "diameter", if (pressed) 28 else resting, if (pressed) motion.short else 250_000);
    var thumb = centered(track, size, size);
    thumb.r.x += (20 * progress - 10) * track.s;
    if (state.opacity > 0) {
        const halo = color(if (on) c.primary else c.on_surface);
        control.fill(centered(thumb, 40, 40), 20, halo.opacity(state.opacity));
    }

    const idle = state.state == .idle;
    const off_thumb = color(if (idle) c.outline else c.on_surface_variant);
    const on_thumb = color(if (idle) c.on_primary else c.primary_container);
    const handle = if (config.disabled)
        muted.opacity(layer.disabled_content).lerp(color(c.surface), progress)
    else
        off_thumb.lerp(on_thumb, progress);
    control.fill(thumb, size / 2, handle);
    if (glyph) |icon| {
        const ink = if (on) color(thumbIcon(c, idle)) else off_track;
        const disabled_ink = if (on) muted else off_track;
        const tint = if (config.disabled) disabled_ink.opacity(layer.disabled_content) else ink;
        control.icon(centered(thumb, 16, 16), icon, tint);
    }
    return state.clicked;
}

test "idle switch icons remain distinct from the thumb at high contrast" {
    for ([_]bool{ false, true }) |dark| {
        const c = theme.Theme.fromSeed(0x9e275c, dark, .high).colors;
        try std.testing.expectEqual(c.primary, thumbIcon(c, true));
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
            _ = switchButton(@src(), &enabled, .{ .disabled = disabled }, .{ .tag = "switch" });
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
