const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const shape = @import("../tokens/shape.zig");
const Elevation = @import("../tokens/elevation.zig").Level;
const color = layer.color;

pub const Source = std.builtin.SourceLocation;
pub const Icon = struct { name: []const u8, tvg: []const u8 };

pub const Interaction = struct {
    clicked: bool = false,
    focused: bool = false,
    state: layer.State = .idle,
    opacity: f32 = 0,
};

// Track focus visibility per window so popups and non-navigation shortcuts never leave sticky rings on mouse-clicked controls.
fn keyboardFocusVisible() bool {
    const window = dvui.currentWindow();
    const visible = dvui.dataGetPtrDefault(null, window.data().id, "md3_keyboard_focus", bool, false);
    for (dvui.events()) |*e| {
        switch (e.evt) {
            .mouse => |mouse| if (mouse.action == .press) {
                visible.* = false;
            },
            .key => |key| if (key.action != .up) switch (key.code) {
                .tab, .up, .down, .left, .right, .home, .end => visible.* = true,
                else => {},
            },
            else => {},
        }
    }
    return visible.*;
}

pub fn interact(wd: *dvui.WidgetData, disabled: bool) Interaction {
    if (disabled) {
        if (dvui.captured(wd.id)) dvui.captureMouse(null, 0);
        if (dvui.focusedWidgetId() == wd.id) dvui.focusWidget(null, null, null);
        return .{};
    }
    dvui.tabIndexSet(wd.id, wd.options.tab_index, wd.rectScale().r);

    const keyboard_focus = keyboardFocusVisible();
    var hovered = false;
    const clicked = dvui.clicked(wd, .{ .hovered = &hovered });
    const focused = dvui.focusedWidgetId() == wd.id and keyboard_focus;
    var state: layer.State = .idle;
    if (hovered) state = .hovered;
    if (focused) state = .focused;
    if (dvui.captured(wd.id)) state = .pressed;

    return .{
        .clicked = clicked,
        .focused = focused,
        .state = state,
        .opacity = std.math.clamp(motion.transitionFast(wd.id, "md3_state", state.opacity()), 0, 1),
    };
}

pub fn begin(src: Source, size: dvui.Size, label: []const u8, opts: dvui.Options) dvui.WidgetData {
    const defaults = dvui.Options{
        .name = "Material button",
        .role = .button,
        .label = .{ .text = label },
        .min_size_content = size,
    };
    var wd = dvui.WidgetData.init(src, .{}, defaults.override(opts));
    wd.register();
    return wd;
}

pub fn end(wd: *dvui.WidgetData) void {
    wd.minSizeSetAndRefresh();
    wd.minSizeReportToParent();
}

pub fn fill(rs: dvui.RectScale, radius: f32, tint: dvui.Color) void {
    fillCorners(rs, .all(radius), tint);
}

pub fn fillCorners(rs: dvui.RectScale, corners: shape.Corners, tint: dvui.Color) void {
    const max_r = @min(rs.r.w, rs.r.h) / (2 * @max(rs.s, 0.001));
    rs.r.fill(corners.clamped(max_r).physical(rs.s), .{ .color = .{ .color = tint }, .fade = 1 });
}

pub fn outline(rs: dvui.RectScale, radius: f32, width: f32, tint: dvui.Color) void {
    outlineCorners(rs, .all(radius), width, tint);
}

pub fn outlineCorners(rs: dvui.RectScale, corners: shape.Corners, width: f32, tint: dvui.Color) void {
    const max_r = @min(rs.r.w, rs.r.h) / (2 * @max(rs.s, 0.001));
    const inset_dp = width * 0.5;
    const rect = rs.r.insetAll(inset_dp * rs.s);
    const adjusted = corners.clamped(max_r).inset(inset_dp).physical(rs.s);
    rect.stroke(adjusted, .{
        .color = .{ .color = tint },
        .thickness = width * rs.s,
    });
}

pub fn focusRing(rs: dvui.RectScale, radius: f32) void {
    focusRingCorners(rs, .all(radius));
}

pub fn focusRingCorners(rs: dvui.RectScale, corners: shape.Corners) void {
    const max_r = @min(rs.r.w, rs.r.h) / (2 * @max(rs.s, 0.001));
    const rect = rs.r.outsetAll(3.5 * rs.s);
    const tint = color(theme.currentTheme().colors.secondary);
    const adjusted = corners.clamped(max_r).outset(3.5).physical(rs.s);
    rect.stroke(adjusted, .{
        .color = .{ .color = tint },
        .thickness = 3 * rs.s,
    });
}

pub const Paint = struct {
    fill_color: ?u24 = null,
    ink: u24,
    border: ?u24 = null,
    border_width: f32 = 1,
    elevation: Elevation = .zero,

    pub fn draw(self: Paint, rs: dvui.RectScale, radius: f32, state: Interaction, disabled: bool) dvui.Color {
        return self.drawCorners(rs, .all(radius), state, disabled);
    }

    pub fn drawCorners(
        self: Paint,
        rs: dvui.RectScale,
        corners: shape.Corners,
        state: Interaction,
        disabled: bool,
    ) dvui.Color {
        const c = theme.currentTheme().colors;
        if (disabled) {
            const muted = color(c.on_surface);
            if (self.fill_color != null) fillCorners(rs, corners, muted.opacity(layer.disabled_container));
            if (self.border != null) outlineCorners(rs, corners, self.border_width, muted.opacity(layer.disabled_container));
            return muted.opacity(layer.disabled_content);
        }

        self.elevation.shadowCorners(rs, corners, c.shadow);
        if (self.fill_color) |base| {
            fillCorners(rs, corners, color(layer.blend(base, self.ink, state.opacity)));
        } else if (state.opacity > 0) {
            fillCorners(rs, corners, color(self.ink).opacity(state.opacity));
        }
        if (self.border) |border| outlineCorners(rs, corners, self.border_width, color(border));
        if (state.focused) focusRingCorners(rs, corners);
        return color(self.ink);
    }
};

pub fn icon(rs: dvui.RectScale, glyph: Icon, tint: dvui.Color) void {
    dvui.renderIcon(glyph.name, glyph.tvg, rs, .{ .colormod = tint }, .{}) catch |err| {
        dvui.logError(@src(), err, "rendering Material icon {s}", .{glyph.name});
    };
}

pub fn text(rs: dvui.RectScale, font: dvui.Font, label: []const u8, tint: dvui.Color) void {
    const size = font.textSize(label);
    const center = rs.r.center();
    const x = center.x - size.w * rs.s / 2;
    const y = center.y - size.h * rs.s / 2;
    const old = dvui.clip(rs.r);
    defer dvui.clipSet(old);
    dvui.renderText(.{
        .font = font,
        .text = label,
        .rs = rs,
        .p = .{ .x = x, .y = y },
        .color = tint,
    }) catch |err| dvui.logError(@src(), err, "rendering Material label", .{});
}

pub fn centered(rs: dvui.RectScale, width: f32, height: f32) dvui.RectScale {
    const center = rs.r.center();
    const w = width * rs.s;
    const h = height * rs.s;
    return .{
        .s = rs.s,
        .r = .{ .x = center.x - w / 2, .y = center.y - h / 2, .w = w, .h = h },
    };
}

pub fn toggleNode(wd: *dvui.WidgetData, selected: ?bool, disabled: bool) void {
    const ak = dvui.AccessKit;
    if (wd.accesskit_node()) |node| {
        if (disabled) {
            ak.nodeSetDisabled(node);
        } else {
            ak.nodeAddAction(node, ak.Action.focus);
            ak.nodeAddAction(node, ak.Action.click);
        }
        if (selected) |value| {
            ak.nodeSetToggled(node, if (value) ak.Toggled.ak_true else ak.Toggled.ak_false);
        } else {
            ak.nodeSetToggled(node, ak.Toggled.mixed);
        }
    }
}

pub fn checkmark(rs: dvui.RectScale, tint: dvui.Color) void {
    const scale = rs.r.w / 18;
    const origin = dvui.RectScale{ .r = rs.r, .s = scale };
    var path = dvui.Path.Builder.init(dvui.currentWindow().lifo());
    defer path.deinit();
    path.addPoint(origin.pointToPhysical(.{ .x = 3.7, .y = 9.3 }));
    path.addPoint(origin.pointToPhysical(.{ .x = 7, .y = 12.6 }));
    path.addPoint(origin.pointToPhysical(.{ .x = 14.3, .y = 5.3 }));
    dvui.Path.stroke(&.{path.build()}, .{ .thickness = 2 * scale, .color = .{ .color = tint } });
}

pub fn chevron(rs: dvui.RectScale, angle: f32, tint: dvui.Color) void {
    const side = @min(rs.r.w, rs.r.h);
    const scale = side / 16;
    const center = rs.r.center();
    const cos = @cos(angle);
    const sin = @sin(angle);
    const pts = [_][2]f32{ .{ -2.5, -4.5 }, .{ 2.5, 0 }, .{ -2.5, 4.5 } };
    var path = dvui.Path.Builder.init(dvui.currentWindow().lifo());
    defer path.deinit();
    for (pts) |pt| {
        path.addPoint(.{
            .x = center.x + (pt[0] * cos - pt[1] * sin) * scale,
            .y = center.y + (pt[0] * sin + pt[1] * cos) * scale,
        });
    }
    dvui.Path.stroke(&.{path.build()}, .{
        .thickness = 1.75 * scale,
        .color = .{ .color = tint },
        .join = .round,
        .endcap_style = .round,
    });
}

test "focus ring stays hidden after mouse clicks and non-navigation keys" {
    const Scene = struct {
        var first_focused = false;
        var second_focused = false;

        fn frame() !dvui.App.Result {
            var first = begin(@src(), .{ .w = 80, .h = 40 }, "First", .{ .tag = "first" });
            defer end(&first);
            first_focused = interact(&first, false).focused;

            var second = begin(@src(), .{ .w = 80, .h = 40 }, "Second", .{ .tag = "second" });
            defer end(&second);
            second_focused = interact(&second, false).focused;
            return .ok;
        }
    };

    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);

    try dvui.testing.moveTo("first");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(!Scene.first_focused);

    try dvui.testing.pressKey(.w, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(!Scene.first_focused);

    try dvui.testing.pressKey(.tab, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(Scene.second_focused);

    try dvui.testing.moveTo("second");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(!Scene.second_focused);
}
