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
    pub const Style = enum { primary, secondary, pill };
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

fn destination(
    source: control.Source,
    role: dvui.AccessKit.Role,
    items: []const Destination,
    i: usize,
    rect: dvui.Rect,
    selected: *usize,
    disabled: bool,
) control.Interaction {
    const item = items[i];
    var wd = control.begin(source, .{}, item.label, .{ .id_extra = i, .tag = item.tag, .rect = rect, .role = role });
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

fn pillTabs(src: control.Source, items: []const Destination, selected: *usize, disabled: bool, opts: dvui.Options) bool {
    const c = theme.currentTheme().colors;
    const count: f32 = @floatFromInt(items.len);
    const defaults = dvui.Options{
        .name = "Tabs",
        .role = .tab_list,
        .min_size_content = .{ .w = 100 * count, .h = 48 },
    };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(opts));
    defer box.deinit();

    const width = box.data().contentRect().w;
    const height = box.data().contentRect().h;
    const vh: f32 = @min(40, height);
    const track_y = (height - vh) / 2;
    const track_rs = box.data().contentRectScale().rectToRectScale(.{ .x = 0, .y = track_y, .w = width, .h = vh });
    const radius = vh / 2;
    control.fill(track_rs, radius, color(c.surface_container_high));
    control.outline(track_rs, radius, 1, color(layer.blend(c.surface_container_high, c.outline_variant, 0.7)));

    const pad: f32 = 3;
    const inner_w = @max(1, width - 2 * pad);
    const inner_h = @max(1, vh - 2 * pad);
    const slot_w = inner_w / count;
    const active_idx = @min(selected.*, items.len - 1);
    const slide = motion.transition(box.data().id, "pill", @as(f32, @floatFromInt(active_idx)), motion.medium);
    const indicator = track_rs.rectToRectScale(.{ .x = pad + slide * slot_w, .y = pad, .w = slot_w, .h = inner_h });
    control.fill(indicator, inner_h / 2, color(c.secondary_container));

    const before = selected.*;
    for (items, 0..) |item, i| {
        const item_disabled = disabled or item.disabled;
        const slot_rect = dvui.Rect{
            .x = pad + @as(f32, @floatFromInt(i)) * slot_w,
            .y = track_y + pad,
            .w = slot_w,
            .h = inner_h,
        };
        const state = destination(@src(), .tab, items, i, slot_rect, selected, item_disabled);
        const active = selected.* == i;
        const ink_hex = if (active) c.on_secondary_container else c.on_surface_variant;
        const ink = if (item_disabled) color(c.on_surface).opacity(layer.disabled_content) else color(ink_hex);
        const slot_rs = box.data().contentRectScale().rectToRectScale(slot_rect);
        if (state.opacity > 0) control.fill(slot_rs, inner_h / 2, color(ink_hex).opacity(state.opacity));
        if (state.focused) control.focusRing(slot_rs, inner_h / 2);
        control.text(slot_rs, Role.label_large.font(), item.label, ink);
    }
    return selected.* != before;
}

pub fn tabs(src: control.Source, items: []const Destination, selected: *usize, config: Tabs, opts: dvui.Options) bool {
    if (items.len == 0) return false;
    if (config.style == .pill) return pillTabs(src, items, selected, config.disabled, opts);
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
        const state = destination(@src(), .tab, items, i, rect, selected, config.disabled or item.disabled);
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

pub const Navigation = struct {
    show_labels: bool = true,
    disabled: bool = false,
    headline: ?[]const u8 = null,
    modal_open: ?*bool = null,
};

const Placement = enum { bar, rail, drawer };

pub fn navigationBar(src: control.Source, items: []const Destination, selected: *usize, config: Navigation, opts: dvui.Options) bool {
    return navigation(src, .bar, items, selected, config, opts);
}

pub fn navigationRail(src: control.Source, items: []const Destination, selected: *usize, config: Navigation, opts: dvui.Options) bool {
    return navigation(src, .rail, items, selected, config, opts);
}

pub fn navigationDrawer(src: control.Source, items: []const Destination, selected: *usize, config: Navigation, opts: dvui.Options) bool {
    const open = config.modal_open orelse return navigation(src, .drawer, items, selected, config, opts);
    if (!open.*) return false;
    const Popup = @import("Popup.zig");
    const Elevation = @import("../tokens/elevation.zig").Level;
    const screen = Popup.viewport(opts);
    var rect = screen;
    rect.w = @min(360, @max(1, screen.w - 56));
    var popup: Popup = undefined;
    popup.init(src, rect, true, opts);
    defer popup.deinit(!open.*);
    if (popup.dismissed(true)) {
        open.* = false;
        return false;
    }
    const rs = popup.window.data().contentRectScale();
    const c = theme.currentTheme().colors;
    Elevation.one.shadow(rs, 16, c.shadow);
    const corners = dvui.CornerRect.Physical{ .tr = .round(16 * rs.s), .br = .round(16 * rs.s) };
    rs.r.fill(corners, .{ .color = .{ .color = color(c.surface_container_low) }, .fade = 1 });
    const scroll = dvui.scrollArea(@src(), .{ .vertical_bar = .hide }, .{ .expand = .both, .background = false });
    defer scroll.deinit();
    return navigation(@src(), .drawer, items, selected, config, .{ .expand = .horizontal });
}

fn leftLabel(rs: dvui.RectScale, role: Role, label: []const u8, ink: dvui.Color) void {
    const font = role.font();
    const clip = dvui.clip(rs.r);
    defer dvui.clipSet(clip);
    var text = rs;
    text.r.w = font.textSize(label).w * rs.s;
    control.text(text, font, label, ink);
}

fn navigation(src: control.Source, placement: Placement, items: []const Destination, selected: *usize, config: Navigation, opts: dvui.Options) bool {
    if (items.len == 0) return false;
    const c = theme.currentTheme().colors;
    const previous = selected.*;
    const count: f32 = @floatFromInt(items.len);
    const header: f32 = if (config.headline != null) 56 else 12;
    const size = switch (placement) {
        .bar => dvui.Size{ .w = 80 * count, .h = 80 },
        .rail => dvui.Size{ .w = 80, .h = 16 + 64 * count },
        .drawer => dvui.Size{ .w = 360, .h = header + 56 * count + 12 },
    };
    const defaults = dvui.Options{ .role = .navigation, .name = "Navigation", .min_size_content = size };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(opts));
    defer box.deinit();
    const rs = box.data().contentRectScale();
    const width = rs.r.w / rs.s;
    const background = if (placement == .bar) c.surface_container else c.surface;
    if (placement != .drawer or config.modal_open == null) control.fill(rs, 0, color(background));
    if (placement == .drawer) {
        if (config.headline) |title| {
            const heading = rs.rectToRectScale(.{ .x = 28, .w = width - 56, .h = 56 });
            leftLabel(heading, .title_small, title, color(c.on_surface_variant));
        }
    }
    for (items, 0..) |item, i| {
        const index: f32 = @floatFromInt(i);
        const rect: dvui.Rect = switch (placement) {
            .bar => .{ .x = index * width / count, .w = width / count, .h = 80 },
            .rail => .{ .y = 8 + 64 * index, .w = width, .h = 64 },
            .drawer => .{ .x = 12, .y = header + index * 56, .w = width - 24, .h = 56 },
        };
        const disabled = config.disabled or item.disabled;
        const state = destination(@src(), .link, items, i, rect, selected, disabled);
        if (placement == .drawer and state.clicked) {
            if (config.modal_open) |open| open.* = false;
        }
        const active = selected.* == i;
        const key = box.data().id.extendId(@src(), i);
        const progress = motion.transition(key, "active", if (active) 1 else 0, motion.medium);
        drawDestination(rs.rectToRectScale(rect), placement, item, config.show_labels, disabled, active, state, progress);
    }
    return previous != selected.*;
}

fn drawDestination(
    area: dvui.RectScale,
    placement: Placement,
    item: Destination,
    show_labels: bool,
    disabled: bool,
    active: bool,
    state: control.Interaction,
    progress: f32,
) void {
    const c = theme.currentTheme().colors;
    const width = area.r.w / area.s;
    const graphic = if (active) item.selected_icon orelse item.icon else item.icon;
    const drawer = placement == .drawer;
    const labeled = show_labels and !drawer and graphic != null;
    const narrow = placement == .rail;
    const height: f32 = if (drawer or (narrow and !labeled)) 56 else 32;
    const pill_width: f32 = switch (placement) {
        .bar => 64,
        .rail => 56,
        .drawer => width,
    };
    var pill = control.centered(area, pill_width, height);
    if (labeled) pill.r.y -= 13 * area.s;
    const ink = if (active) c.on_secondary_container else c.on_surface_variant;
    const muted = color(c.on_surface).opacity(layer.disabled_content);
    const tint = if (disabled) muted else color(ink);
    if (progress > 0) {
        const highlight = control.centered(pill, pill_width * (0.5 + 0.5 * progress), height);
        const base = if (disabled) color(c.on_surface).opacity(layer.disabled_container) else color(c.secondary_container);
        control.fill(highlight, height / 2, base.opacity(progress));
    }
    if (state.opacity > 0) {
        const overlay = color(if (active) c.on_secondary_container else c.on_surface);
        control.fill(pill, height / 2, overlay.opacity(state.opacity));
    }
    if (state.focused) {
        if (drawer) {
            const ring = pill.r.insetAll(3.5 * area.s);
            ring.stroke(.round(24.5 * area.s), .{ .color = .{ .color = color(c.secondary) }, .thickness = 3 * area.s });
        } else control.focusRing(pill, height / 2);
    }
    if (graphic) |glyph| {
        var icon = control.centered(pill, 24, 24);
        if (drawer) icon.r.x = pill.r.x + 16 * area.s;
        control.icon(icon, glyph, tint);
    }
    if (drawer) {
        const x: f32 = if (graphic == null) 16 else 52;
        const label = area.rectToRectScale(.{ .x = x, .w = width - x - 16, .h = 56 });
        leftLabel(label, .label_large, item.label, tint);
    } else if (labeled) {
        const y = area.r.h / (2 * area.s) + 9;
        const label = area.rectToRectScale(.{ .y = y, .w = width, .h = 16 });
        const text = if (active and !disabled) color(c.on_surface) else tint;
        control.text(label, Role.label_medium.font(), item.label, text);
    } else if (graphic == null) {
        control.text(pill, Role.label_medium.font(), item.label, tint);
    }
}

test "bar, rail and drawer share a selection and respect disabled destinations" {
    const Scene = struct {
        var selected: usize = 0;
        var placement: Placement = .bar;
        fn frame() !dvui.App.Result {
            const items = [_]Destination{
                .{ .label = "Inbox", .tag = "inbox" },
                .{ .label = "Sent", .tag = "sent" },
                .{ .label = "Drafts", .tag = "drafts", .disabled = true },
            };
            _ = navigation(@src(), placement, &items, &selected, .{}, .{});
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    for ([_]Placement{ .bar, .rail, .drawer }) |placement| {
        Scene.placement = placement;
        Scene.selected = 0;
        try dvui.testing.settle(Scene.frame);
        for ([_][]const u8{ "sent", "drafts" }) |tag| {
            try dvui.testing.moveTo(tag);
            try dvui.testing.click(.left);
            try dvui.testing.settle(Scene.frame);
            try std.testing.expectEqual(1, Scene.selected);
        }
    }
}

test "modal drawer dismisses on activation even when the destination is unchanged" {
    const Scene = struct {
        var open = true;
        var selected: usize = 0;
        fn frame() !dvui.App.Result {
            const items = [_]Destination{.{ .label = "Inbox", .tag = "inbox" }};
            _ = navigationDrawer(@src(), &items, &selected, .{ .modal_open = &open }, .{});
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.moveTo("inbox");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(!Scene.open);
}
