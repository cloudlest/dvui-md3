const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const shape = @import("../tokens/shape.zig");
const control = @import("control.zig");
const actions = @import("actions.zig");

pub const ConnectedItem = struct {
    label: []const u8,
    icon: ?control.Icon = null,
    icon_only: bool = false,
    disabled: bool = false,
    tag: ?[]const u8 = null,
};

pub const ConnectedButtons = struct {
    pub const Style = enum { filled, tonal, elevated, outlined };

    selection: union(enum) {
        single: *usize,
        multiple: []bool,
    },
    style: Style = .filled,
    size: actions.Button.Size = .s,
    round: bool = false,
    show_check: bool = false,
    disabled: bool = false,

    fn selected(self: ConnectedButtons, index: usize) bool {
        return switch (self.selection) {
            .single => |value| value.* == index,
            .multiple => |values| values[index],
        };
    }

    fn activate(self: ConnectedButtons, index: usize) bool {
        switch (self.selection) {
            .single => |value| {
                if (value.* == index) return false;
                value.* = index;
            },
            .multiple => |values| values[index] = !values[index],
        }
        return true;
    }

    fn toButtonStyle(self: ConnectedButtons) actions.Button.Style {
        return switch (self.style) {
            .filled => .filled,
            .tonal => .tonal,
            .elevated => .elevated,
            .outlined => .outlined,
        };
    }
};

fn navigate(wd: *dvui.WidgetData, items: []const ConnectedItem, index: usize, source: control.Source) ?usize {
    for (dvui.events()) |*e| {
        if (!dvui.eventMatchSimple(e, wd) or e.evt != .key) continue;
        const key = e.evt.key;
        if (key.action == .up) continue;
        const delta = switch (key.code) {
            .left, .up => items.len - 1,
            .right, .down => 1,
            else => continue,
        };
        var next = index;
        for (items) |_| {
            next = (next + delta) % items.len;
            if (!items[next].disabled) break;
        }
        e.handle(@src(), wd);
        const target = wd.parent.extendId(source, next);
        dvui.focusWidget(target, null, e.num);
        dvui.refresh(null, @src(), target);
        return next;
    }
    return null;
}

fn innerIdleRadius(size: actions.Button.Size) f32 {
    return switch (size) {
        .xs, .s => shape.small,
        .m => shape.medium,
        .l, .xl => shape.large,
    };
}

fn drawSegmentContent(
    item: ConnectedItem,
    rs: dvui.RectScale,
    m: actions.ButtonMetrics,
    check: bool,
    offset_x: f32,
    tint: dvui.Color,
) void {
    const font = m.role.font();
    const shifted = rs.rectToRectScale(.{
        .x = offset_x,
        .y = 0,
        .w = rs.r.w / rs.s,
        .h = rs.r.h / rs.s,
    });
    const text_w = if (item.icon_only) 0 else font.textSize(item.label).w;
    const has_graphic = check or item.icon != null;
    const graphic_size = if (check) @min(m.icon_size, 18) else m.icon_size;

    if (has_graphic) {
        var icon_rs = control.centered(shifted, graphic_size, graphic_size);
        if (!item.icon_only) icon_rs.r.x -= (text_w + m.gap) * rs.s * 0.5;
        if (check) {
            control.checkmark(icon_rs, tint);
        } else if (item.icon) |glyph| {
            control.icon(icon_rs, glyph, tint);
        }
    }

    if (!item.icon_only) {
        var label_rs = shifted;
        if (has_graphic) {
            const extra = graphic_size + m.gap;
            label_rs.r.x += extra * rs.s * 0.5;
        }
        control.text(label_rs, font, item.label, tint);
    }
}

pub fn connectedButtons(
    src: control.Source,
    items: []const ConnectedItem,
    config: ConnectedButtons,
    opts: dvui.Options,
) bool {
    if (items.len == 0) return false;
    if (config.selection == .multiple) std.debug.assert(config.selection.multiple.len == items.len);
    _ = theme.currentTheme();

    const m = config.size.metrics();
    const font = m.role.font();
    const gap: f32 = 2;

    var min_item_w: f32 = @max(48, m.height);
    for (items) |item| {
        if (item.icon_only) continue;
        const extra: f32 = if (item.icon != null or config.show_check) m.icon_size + m.gap else 0;
        min_item_w = @max(min_item_w, @ceil(font.textSize(item.label).w + 2 * m.pad_x + extra));
    }

    const count: f32 = @floatFromInt(items.len);
    const total_gap = gap * @as(f32, @floatFromInt(items.len - 1));
    const hit_h = @max(48, m.height);
    const defaults = dvui.Options{
        .name = "Connected buttons",
        .min_size_content = .{ .w = min_item_w * count + total_gap, .h = hit_h },
    };

    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(opts));
    defer box.deinit();

    const area = box.data().contentRectScale();
    const avail_w = area.r.w / area.s;
    const avail_h = area.r.h / area.s;
    const item_w = @max(1, (avail_w - total_gap) / count);

    var changed = false;
    var focused_rs: ?dvui.RectScale = null;
    var focused_corners: shape.Corners = .{};
    const source = @src();

    for (items, 0..) |item, i| {
        const x = @as(f32, @floatFromInt(i)) * (item_w + gap);
        const rect = dvui.Rect{ .x = x, .w = item_w, .h = avail_h };
        var wd = control.begin(source, .{}, item.label, .{
            .id_extra = i,
            .tag = item.tag,
            .rect = rect,
            .role = if (config.selection == .single) .radio_button else .check_box,
        });
        defer control.end(&wd);

        const disabled = item.disabled or config.disabled;
        const state = control.interact(&wd, disabled);
        if (state.clicked) changed = config.activate(i) or changed;
        if (!disabled) {
            if (navigate(&wd, items, i, source)) |next| {
                if (config.selection == .single) changed = config.activate(next) or changed;
            }
        }

        const selected = config.selected(i);
        control.toggleNode(&wd, selected, disabled);

        const is_first = i == 0;
        const is_last = i + 1 == items.len;
        const pressed = !disabled and state.state == .pressed;
        const hovered = !disabled and state.state == .hovered;

        const base_inner: f32 = if (config.round or selected)
            m.pill_radius
        else if (hovered)
            m.square_radius
        else
            innerIdleRadius(config.size);
        const target_inner = if (pressed) m.pressed_radius else base_inner;
        const target_outer = if (pressed) m.pressed_radius else m.pill_radius;

        const target_left = if (is_first) target_outer else target_inner;
        const target_right = if (is_last) target_outer else target_inner;

        const left_r = std.math.clamp(
            motion.transitionFastSpatial(wd.id, "md3_cb_l", target_left),
            2,
            m.pill_radius,
        );
        const right_r = std.math.clamp(
            motion.transitionFastSpatial(wd.id, "md3_cb_r", target_right),
            2,
            m.pill_radius,
        );
        const corners = shape.Corners.horizontal(left_r, right_r);

        const btn_config = actions.Button{
            .style = config.toButtonStyle(),
            .size = config.size,
            .selected = selected,
            .disabled = disabled,
        };
        const rs = control.centered(wd.contentRectScale(), item_w, m.height);
        var paint_state = state;
        paint_state.focused = false;
        const tint = btn_config.paint(state).drawCorners(rs, corners, paint_state, disabled);

        if (state.focused) {
            focused_rs = rs;
            focused_corners = corners;
        }

        drawSegmentContent(
            item,
            rs,
            m,
            selected and config.show_check,
            corners.opticalOffsetX(),
            tint,
        );
    }

    if (focused_rs) |rs| {
        control.focusRingCorners(rs, focused_corners);
    }
    return changed;
}

test "connected buttons skip disabled choices and morph single and multiple selections" {
    const Scene = struct {
        var single: usize = 0;
        var multiple = [_]bool{ true, false, false };
        var multi = false;
        fn frame() !dvui.App.Result {
            const choices = [_]ConnectedItem{
                .{ .label = "Day", .tag = "day" },
                .{ .label = "Week", .disabled = true },
                .{ .label = "Month", .tag = "month" },
            };
            const config = ConnectedButtons{
                .selection = if (multi) .{ .multiple = &multiple } else .{ .single = &single },
            };
            _ = connectedButtons(@src(), &choices, config, .{});
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.pressKey(.tab, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("day");
    try dvui.testing.pressKey(.right, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("month");
    try std.testing.expectEqual(2, Scene.single);
    Scene.multi = true;
    try dvui.testing.moveTo("month");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqualSlices(bool, &.{ true, false, true }, &Scene.multiple);
}
