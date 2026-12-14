const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const Role = @import("../tokens/typography.zig").Role;
const control = @import("control.zig");
const color = layer.color;

pub const Destination = struct {
    label: []const u8,
    icon: ?control.Icon = null,
    selected_icon: ?control.Icon = null,
    disabled: bool = false,
    tag: ?[]const u8 = null,
};

pub const Tabs = struct {
    pub const Style = enum { primary, secondary };
    style: Style = .primary,
    icon_only: bool = false,
    disabled: bool = false,
};

fn moveFocus(wd: *dvui.WidgetData, items: []const Destination, i: usize, source: control.Source) ?usize {
    for (dvui.events()) |*event| {
        if (!dvui.eventMatchSimple(event, wd) or event.evt != .key) continue;
        const key = event.evt.key;
        if (key.action == .up) continue;
        const direction: usize = switch (key.code) {
            .left, .up, .end => items.len - 1,
            .right, .down, .home => 1,
            else => continue,
        };
        var next = switch (key.code) {
            .home => items.len - 1,
            .end => @as(usize, 0),
            else => i,
        };
        for (items) |_| {
            next = (next + direction) % items.len;
            if (!items[next].disabled) break;
        }
        event.handle(@src(), wd);
        const target = wd.parent.extendId(source, next);
        dvui.focusWidget(target, null, event.num);
        dvui.refresh(null, @src(), target);
        return next;
    }
    return null;
}

fn destination(source: control.Source, item: Destination, items: []const Destination, i: usize, rect: dvui.Rect, selected: *usize, disabled: bool) control.Interaction {
    var wd = control.begin(source, .{}, item.label, .{ .id_extra = i, .tag = item.tag, .rect = rect, .role = .tab });
    defer control.end(&wd);
    const state = control.interact(&wd, disabled);
    if (state.clicked) selected.* = i;
    if (!disabled) {
        if (moveFocus(&wd, items, i, source)) |next| selected.* = next;
    }
    if (wd.accesskit_node()) |node| {
        const ak = dvui.AccessKit;
        ak.nodeSetSelected(node, selected.* == i);
        if (disabled) {
            ak.nodeSetDisabled(node);
        } else {
            ak.nodeAddAction(node, ak.Action.focus);
            ak.nodeAddAction(node, ak.Action.click);
        }
    }
    return state;
}

fn tabWidth(item: Destination, config: Tabs) f32 {
    if (config.icon_only) return 24;
    const label = Role.title_small.font().textSize(item.label).w;
    if (item.icon == null) return label;
    if (config.style == .primary) return @max(label, 24);
    return label + 32;
}

fn drawTab(rs: dvui.RectScale, item: Destination, config: Tabs, state: control.Interaction, active: bool) void {
    const c = theme.currentTheme().colors;
    const primary = config.style == .primary;
    const selected = if (primary) c.primary else c.on_surface;
    const ink = color(if (active) selected else c.on_surface_variant);
    const disabled = config.disabled or item.disabled;
    const tint = if (disabled) color(c.on_surface).opacity(layer.disabled_content) else ink;
    if (state.opacity > 0) control.fill(rs, 0, ink.opacity(state.opacity));
    if (state.focused) {
        var ring = rs.r.insetAll(3.5 * rs.s);
        if (active) ring.h -= 4 * rs.s;
        ring.stroke(.round(8 * rs.s), .{ .color = .{ .color = color(c.secondary) }, .thickness = 3 * rs.s });
    }
    const graphic = if (active) item.selected_icon orelse item.icon else item.icon;
    var label = rs;
    if (graphic) |glyph| {
        var icon = control.centered(rs, 24, 24);
        if (!config.icon_only) {
            if (primary) {
                icon.r.y -= 11 * rs.s;
                label.r.y += 13 * rs.s;
            } else {
                icon.r.x -= (tabWidth(item, config) - 24) * rs.s / 2;
                label.r.x += 32 * rs.s;
                label.r.w -= 32 * rs.s;
            }
        }
        control.icon(icon, glyph, tint);
    }
    if (!config.icon_only) control.text(label, Role.title_small.font(), item.label, tint);
}

pub fn tabs(src: control.Source, items: []const Destination, selected: *usize, config: Tabs, opts: dvui.Options) bool {
    if (items.len == 0) return false;
    const c = theme.currentTheme().colors;
    const previous = selected.*;
    const count: f32 = @floatFromInt(items.len);
    const primary = config.style == .primary;
    var min_width: f32 = 48;
    var height: f32 = 48;
    for (items) |item| {
        min_width = @max(min_width, @ceil(tabWidth(item, config)) + 32);
        if (primary and !config.icon_only and item.icon != null) height = 64;
    }
    const defaults = dvui.Options{
        .name = "Tabs",
        .role = .tab_list,
        .min_size_content = .{ .w = count * min_width, .h = height },
    };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(opts));
    defer box.deinit();
    const rs = box.data().contentRectScale();
    const width = rs.r.w / rs.s;
    const unit = width / count;
    control.fill(rs, 0, color(c.surface));
    const line = rs.rectToPhysical(.{ .y = height - 1, .w = width, .h = 1 });
    line.fill(.{}, .{ .color = .{ .color = color(c.outline_variant) } });
    for (items, 0..) |item, i| {
        const x = @as(f32, @floatFromInt(i)) * unit;
        const rect = dvui.Rect{ .x = x, .w = unit, .h = height };
        const state = destination(@src(), item, items, i, rect, selected, config.disabled or item.disabled);
        drawTab(rs.rectToRectScale(rect), item, config, state, selected.* == i);
    }
    if (selected.* < items.len) {
        const active = items[selected.*];
        const w = if (primary) @min(unit, tabWidth(active, config)) else unit;
        const x = (@as(f32, @floatFromInt(selected.*)) + 0.5) * unit - w / 2;
        const left = motion.transition(box.data().id, "left", x, 250_000);
        const span = motion.transition(box.data().id, "span", w, 250_000);
        const thickness: f32 = if (primary) 3 else 2;
        const rect = rs.rectToPhysical(.{ .x = left, .y = height - thickness, .w = span, .h = thickness });
        const radius = if (primary) 3 * rs.s else 0;
        const corners = dvui.CornerRect.Physical{ .tl = .round(radius), .tr = .round(radius) };
        const muted = color(c.on_surface).opacity(layer.disabled_content);
        const tint = if (config.disabled or active.disabled) muted else color(c.primary);
        rect.fill(corners, .{ .color = .{ .color = tint }, .fade = if (primary) 1 else 0 });
    }
    return selected.* != previous;
}

test "changing tabs animates the indicator and moves keyboard focus" {
    const Scene = struct {
        var selected: usize = 0;
        fn frame() !dvui.App.Result {
            const items = [_]Destination{
                .{ .label = "Mail", .tag = "mail" },
                .{ .label = "Chat", .disabled = true },
                .{ .label = "Meetings", .tag = "meetings" },
            };
            _ = tabs(@src(), &items, &selected, .{}, .{ .tag = "tabs" });
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.pressKey(.tab, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.pressKey(.right, .none);
    _ = try dvui.testing.step(Scene.frame);
    const id = (try dvui.testing.tagGet("tabs")).id;
    const animation = dvui.animationGet(id, "left").?;
    try std.testing.expect(animation.value() > animation.start_val and animation.value() < animation.end_val);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("meetings");
    try std.testing.expectEqual(2, Scene.selected);
    try dvui.testing.moveTo("mail");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(0, Scene.selected);
}
