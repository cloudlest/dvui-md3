const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const shape = @import("../tokens/shape.zig");
const Role = @import("../tokens/typography.zig").Role;
const control = @import("control.zig");
const actions = @import("actions.zig");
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

pub const VariableTabs = struct {
    pub const Style = enum { primary, secondary };
    style: Style = .primary,
    disabled: bool = false,
    edge_padding: f32 = 16,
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
    const slide = motion.transitionFastSpatial(box.data().id, "pill", @as(f32, @floatFromInt(active_idx)));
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
    line.fill(.{}, .{ .color = .{ .color = color(c.surface_container_highest) } });
    for (items, 0..) |item, i| {
        const x = @as(f32, @floatFromInt(i)) * unit;
        const rect = dvui.Rect{ .x = x, .w = unit, .h = height };
        const state = destination(@src(), .tab, items, i, rect, selected, config.disabled or item.disabled);
        drawTab(rs.rectToRectScale(rect), item, config, state, selected.* == i);
    }
    if (selected.* < items.len) {
        const active = items[selected.*];
        const w = if (primary) @min(unit, @max(24, tabWidth(active, config))) else unit;
        const x = (@as(f32, @floatFromInt(selected.*)) + 0.5) * unit - w / 2;
        const left = motion.transitionFastSpatial(box.data().id, "left", x);
        const span = @max(8, motion.transitionFastSpatial(box.data().id, "span", w));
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

pub fn variableTabs(
    src: control.Source,
    items: []const Destination,
    selected: *usize,
    config: VariableTabs,
    opts: dvui.Options,
) bool {
    if (items.len == 0) return false;
    const c = theme.currentTheme().colors;
    const previous = selected.*;
    const primary = config.style == .primary;
    const tab_cfg = Tabs{
        .style = if (primary) .primary else .secondary,
        .disabled = config.disabled,
    };

    var total_w: f32 = config.edge_padding * 2;
    var height: f32 = 48;
    for (items) |item| {
        const content_w = @ceil(tabWidth(item, tab_cfg));
        total_w += @max(48, content_w + 32);
        if (primary and item.icon != null) height = 64;
    }

    const defaults = dvui.Options{
        .name = "Variable tabs",
        .role = .tab_list,
        .min_size_content = .{ .w = total_w, .h = height },
    };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(opts));
    defer box.deinit();

    const rs = box.data().contentRectScale();
    const width_dp = @max(total_w, rs.r.w / rs.s);
    control.fill(rs, 0, color(c.surface));
    const divider_line = rs.rectToPhysical(.{ .y = height - 1, .w = rs.r.w / rs.s, .h = 1 });
    divider_line.fill(.{}, .{ .color = .{ .color = color(c.surface_container_highest) } });
    _ = width_dp;

    var cursor_x: f32 = config.edge_padding;
    var active_x: f32 = config.edge_padding;
    var active_w: f32 = 48;

    for (items, 0..) |item, i| {
        const content_w = @ceil(tabWidth(item, tab_cfg));
        const slot_w = @max(48, content_w + 32);
        const rect = dvui.Rect{ .x = cursor_x, .y = 0, .w = slot_w, .h = height };
        const state = destination(@src(), .tab, items, i, rect, selected, config.disabled or item.disabled);
        const is_active = selected.* == i;
        drawTab(rs.rectToRectScale(rect), item, tab_cfg, state, is_active);

        if (is_active) {
            if (primary) {
                active_w = @min(slot_w - 8, @max(48, content_w));
                active_x = cursor_x + (slot_w - active_w) * 0.5;
            } else {
                active_w = slot_w;
                active_x = cursor_x;
            }
        }
        cursor_x += slot_w;
    }

    if (selected.* < items.len) {
        const active_item = items[selected.*];
        const left = motion.transitionFastSpatial(box.data().id, "var_left", active_x);
        const span = @max(12, motion.transitionFastSpatial(box.data().id, "var_span", active_w));
        const thickness: f32 = if (primary) 3 else 2;
        const bar_rect = rs.rectToPhysical(.{ .x = left, .y = height - thickness, .w = span, .h = thickness });
        const radius = if (primary) 3 * rs.s else 0;
        const corners = dvui.CornerRect.Physical{ .tl = .round(radius), .tr = .round(radius) };
        const muted = color(c.on_surface).opacity(layer.disabled_content);
        const tint = if (config.disabled or active_item.disabled) muted else color(c.primary);
        bar_rect.fill(corners, .{ .color = .{ .color = tint }, .fade = if (primary) 1 else 0 });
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
    try std.testing.expect(!animation.done() and animation.value() > animation.start_val);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("meetings");
    try std.testing.expectEqual(2, Scene.selected);
    try dvui.testing.moveTo("mail");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(0, Scene.selected);
}

pub const Navigation = struct {
    pub const Alignment = enum { top, center };

    show_labels: bool = true,
    disabled: bool = false,
    headline: ?[]const u8 = null,
    modal_open: ?*bool = null,
    expanded: ?*bool = null,
    collapsible: bool = false,
    toggle_tag: ?[]const u8 = null,
    alignment: Alignment = .top,
    fab_icon: ?control.Icon = null,
    fab_label: ?[]const u8 = null,
    fab_clicked: ?*bool = null,
};

const Placement = enum { bar, rail, drawer };

pub fn navigationBar(src: control.Source, items: []const Destination, selected: *usize, config: Navigation, opts: dvui.Options) bool {
    return navigation(src, .bar, items, selected, config, opts);
}

fn drawMenuGlyph(rs: dvui.RectScale, open_mix: f32, tint: dvui.Color) void {
    // Morph cleanly between a 3-bar hamburger and an open back/close glyph.
    const inset_top = 5.0;
    const inset_mid = 12.0;
    const inset_bot = 19.0;
    if (open_mix < 0.5) {
        for ([_]f32{ inset_top, inset_mid, inset_bot }) |y| {
            var p = dvui.Path.Builder.init(dvui.currentWindow().lifo());
            defer p.deinit();
            p.addPoint(rs.pointToPhysical(.{ .x = 4, .y = y }));
            p.addPoint(rs.pointToPhysical(.{ .x = 20, .y = y }));
            dvui.Path.stroke(&.{p.build()}, .{
                .thickness = 2 * rs.s,
                .color = .{ .color = tint },
                .endcap_style = .round,
            });
        }
    } else {
        for ([_]f32{ inset_top, inset_mid, inset_bot }, 0..) |y, idx| {
            var p = dvui.Path.Builder.init(dvui.currentWindow().lifo());
            defer p.deinit();
            const x0: f32 = if (idx == 1) 7 else 4;
            const x1: f32 = if (idx == 0 or idx == 2) 17 else 20;
            p.addPoint(rs.pointToPhysical(.{ .x = x0, .y = y }));
            p.addPoint(rs.pointToPhysical(.{ .x = x1, .y = y }));
            dvui.Path.stroke(&.{p.build()}, .{
                .thickness = 2 * rs.s,
                .color = .{ .color = tint },
                .endcap_style = .round,
            });
        }
        control.chevron(rs.rectToRectScale(.{ .x = 1, .y = 5, .w = 14, .h = 14 }), std.math.pi, tint);
    }
}

pub fn navigationRail(src: control.Source, items: []const Destination, selected: *usize, config: Navigation, opts: dvui.Options) bool {
    if (items.len == 0) return false;

    const has_expressive_rail = config.collapsible or config.expanded != null or config.fab_icon != null;
    if (!has_expressive_rail) {
        return navigation(src, .rail, items, selected, config, opts);
    }

    const c = theme.currentTheme().colors;
    const previous = selected.*;
    const id_for_anim = dvui.parentGet().extendId(src, opts.idExtra());
    const internal_open = dvui.dataGetPtrDefault(null, id_for_anim, "rail_open", bool, false);
    const open_ptr = config.expanded orelse internal_open;

    const expand_mix = std.math.clamp(
        motion.transitionSpatial(id_for_anim, "rail_expand", if (open_ptr.*) 1 else 0),
        0,
        1,
    );
    const rail_w = @round(std.math.lerp(@as(f32, 96), @as(f32, 220), expand_mix));

    const has_toggle = config.collapsible or config.expanded != null;
    const has_fab = config.fab_icon != null;
    var top_h: f32 = 16;
    if (has_toggle) top_h += 56;
    if (has_fab) top_h += 68;
    if (has_toggle or has_fab) top_h += 16;

    const item_step: f32 = std.math.lerp(@as(f32, 64), @as(f32, 56), expand_mix);
    const count_f: f32 = @floatFromInt(items.len);
    const items_total_h = count_f * item_step;
    const min_h = top_h + items_total_h + 24;

    const defaults = dvui.Options{
        .role = .navigation,
        .name = "Navigation rail",
        .min_size_content = .{ .w = rail_w, .h = min_h },
    };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(opts));
    defer box.deinit();

    const rs = box.data().contentRectScale();
    const width = rs.r.w / rs.s;
    const height = rs.r.h / rs.s;
    const clip = dvui.clip(rs.r);
    defer dvui.clipSet(clip);

    control.fill(rs, 0, color(c.surface_container));

    var cursor_y: f32 = 16;
    if (has_toggle) {
        const toggle_lbl = if (open_ptr.*) "Collapse navigation" else "Expand navigation";
        var toggle_wd = control.begin(@src(), .{ .w = 56, .h = 48 }, toggle_lbl, .{
            .rect = .{ .x = 20, .y = cursor_y, .w = 56, .h = 48 },
            .tag = config.toggle_tag,
            .tab_index = if (config.disabled) 0 else null,
        });
        const t_state = control.interact(&toggle_wd, config.disabled);
        if (t_state.clicked) open_ptr.* = !open_ptr.*;
        const t_rs = control.centered(toggle_wd.borderRectScale(), 48, 48);
        const t_ink = if (config.disabled)
            color(c.on_surface).opacity(layer.disabled_content)
        else
            color(c.on_surface_variant);
        if (t_state.opacity > 0) control.fill(t_rs, 24, t_ink.opacity(t_state.opacity));
        if (t_state.focused) control.focusRing(t_rs, 24);
        drawMenuGlyph(control.centered(t_rs, 24, 24), expand_mix, t_ink);
        control.end(&toggle_wd);
        cursor_y += 56;
    }

    if (config.fab_icon) |f_icon| {
        const f_clicked = if (expand_mix > 0.55 and config.fab_label != null)
            actions.extendedFab(@src(), config.fab_label.?, f_icon, .{
                .size = .normal,
                .disabled = config.disabled,
            }, .{ .rect = .{ .x = 20, .y = cursor_y, .w = @max(56, width - 40), .h = 56 } })
        else
            actions.fab(@src(), f_icon, .{
                .size = .normal,
                .disabled = config.disabled,
            }, .{ .rect = .{ .x = 20, .y = cursor_y, .w = 56, .h = 56 } });
        if (f_clicked) {
            if (config.fab_clicked) |flag| flag.* = true;
        }
        cursor_y += 68;
    }
    if (has_toggle or has_fab) cursor_y += 12;

    const start_y = if (config.alignment == .center and height > cursor_y + items_total_h + 16)
        cursor_y + (height - cursor_y - items_total_h) * 0.5
    else
        cursor_y;

    for (items, 0..) |item, i| {
        const y = start_y + @as(f32, @floatFromInt(i)) * item_step;
        const item_h: f32 = std.math.lerp(@as(f32, 56), @as(f32, 56), expand_mix);
        const item_w = @max(56, width - 40);
        const rect = dvui.Rect{ .x = 20, .y = y, .w = item_w, .h = item_h };
        const item_disabled = config.disabled or item.disabled;
        const state = destination(@src(), .link, items, i, rect, selected, item_disabled);
        const active = selected.* == i;

        const key = box.data().id.extendId(@src(), i);
        const active_prog = std.math.clamp(motion.transitionFastSpatial(key, "active", if (active) 1 else 0), 0, 1);
        drawCollapsibleRailItem(rs.rectToRectScale(rect), item, config.show_labels, item_disabled, active, state, active_prog, expand_mix);
    }

    return previous != selected.*;
}

fn drawCollapsibleRailItem(
    area: dvui.RectScale,
    item: Destination,
    show_labels: bool,
    disabled: bool,
    active: bool,
    state: control.Interaction,
    active_prog: f32,
    expand_mix: f32,
) void {
    const c = theme.currentTheme().colors;
    const width_dp = area.r.w / area.s;
    const graphic = if (active) item.selected_icon orelse item.icon else item.icon;
    const collapsed_labeled = show_labels and graphic != null;

    const collapsed_pill_h: f32 = if (collapsed_labeled) 32 else 56;
    const pill_w = std.math.lerp(@as(f32, 56), width_dp, expand_mix);
    const pill_h = std.math.lerp(collapsed_pill_h, @as(f32, 56), expand_mix);
    const pill = area.rectToRectScale(.{ .x = 0, .y = 0, .w = pill_w, .h = pill_h });

    const ink_hex = if (active) c.on_secondary_container else c.on_surface_variant;
    const muted = color(c.on_surface).opacity(layer.disabled_content);
    const tint = if (disabled) muted else color(ink_hex);

    if (active_prog > 0.001) {
        const anim_w = pill_w * (0.5 + 0.5 * active_prog);
        const highlight = control.centered(pill, anim_w, pill_h);
        const bg = if (disabled) color(c.on_surface).opacity(layer.disabled_container) else color(c.secondary_container);
        control.fill(highlight, pill_h * 0.5, bg.opacity(active_prog));
    }
    if (state.opacity > 0) {
        control.fill(pill, pill_h * 0.5, color(ink_hex).opacity(state.opacity));
    }
    if (state.focused) {
        control.focusRing(pill, pill_h * 0.5);
    }

    if (graphic) |glyph| {
        const icon_y = (pill_h - 24) * 0.5;
        const icon_rs = area.rectToRectScale(.{ .x = 16, .y = icon_y, .w = 24, .h = 24 });
        control.icon(icon_rs, glyph, tint);
    }

    if (expand_mix > 0.15) {
        const inline_alpha = std.math.clamp((expand_mix - 0.15) / 0.85, 0, 1);
        const lx: f32 = if (graphic == null) 16 else 52;
        const lw = @max(0, pill_w - lx - 16);
        if (lw > 4) {
            const l_rs = area.rectToRectScale(.{ .x = lx, .y = 0, .w = lw, .h = pill_h });
            leftLabel(l_rs, .label_large, item.label, tint.opacity(inline_alpha));
        }
    }

    if (collapsed_labeled and expand_mix < 0.85) {
        const sub_alpha = std.math.clamp(1.0 - expand_mix / 0.85, 0, 1);
        const sub_rs = area.rectToRectScale(.{ .x = -12, .y = 36, .w = 80, .h = 16 });
        const sub_tint = if (active and !disabled) color(c.secondary) else tint;
        control.text(sub_rs, Role.label_medium.font(), item.label, sub_tint.opacity(sub_alpha));
    } else if (graphic == null and expand_mix <= 0.15) {
        control.text(pill, Role.label_medium.font(), item.label, tint);
    }
}

pub const NavCmlx = struct {
    pub const Variant = enum {
        auto,
        compact,
        medium,
        large,
        extra_large,
    };

    pub const Resolved = enum {
        compact,
        medium,
        large,
        extra_large,

        pub fn isHorizontal(self: Resolved) bool {
            return self == .compact or self == .medium;
        }
    };

    variant: Variant = .auto,
    viewport_width: ?f32 = null,
    xl_breakpoint: f32 = 1200,
    disabled: bool = false,

    pub fn resolve(self: NavCmlx) Resolved {
        return switch (self.variant) {
            .compact => .compact,
            .medium => .medium,
            .large => .large,
            .extra_large => .extra_large,
            .auto => blk: {
                const w = self.viewport_width orelse dvui.windowRect().w;
                if (w < 600) break :blk .compact;
                if (w < 840) break :blk .medium;
                if (w < self.xl_breakpoint) break :blk .large;
                break :blk .extra_large;
            },
        };
    }
};

pub fn navCmlx(
    src: control.Source,
    items: []const Destination,
    selected: *usize,
    config: NavCmlx,
    opts: dvui.Options,
) bool {
    if (items.len == 0) return false;
    const c = theme.currentTheme().colors;
    const mode = config.resolve();
    const previous = selected.*;
    const count_f: f32 = @floatFromInt(items.len);

    var medium_w: f32 = 24;
    if (mode == .medium) {
        const med_font = Role.label_medium.font();
        for (items, 0..) |it, idx| {
            if (idx > 0) medium_w += 8;
            const iw: f32 = if (it.icon != null) 28 else 0;
            medium_w += 32 + iw + @ceil(med_font.textSize(it.label).w);
        }
    }
    const min_size: dvui.Size = switch (mode) {
        .compact => .{ .w = 72 * count_f, .h = 64 },
        .medium => .{ .w = medium_w, .h = 64 },
        .large => .{ .w = 96, .h = 16 + 68 * count_f },
        .extra_large => .{ .w = 220, .h = 40 + 56 * count_f },
    };
    const default_expand: dvui.Options.Expand = if (opts.rect != null) .none else if (mode.isHorizontal()) .horizontal else .vertical;
    const defaults = dvui.Options{
        .role = .navigation,
        .name = "Adaptive navigation",
        .expand = default_expand,
        .min_size_content = min_size,
    };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(opts));
    defer box.deinit();

    const rs = box.data().contentRectScale();
    const width_dp = rs.r.w / rs.s;
    const bg_hex = switch (mode) {
        .compact, .medium => c.surface_container,
        .large, .extra_large => c.surface_container_low,
    };
    control.fill(rs, 0, color(bg_hex));

    if (mode == .compact) {
        const unit = width_dp / count_f;
        for (items, 0..) |item, i| {
            const rect = dvui.Rect{
                .x = @as(f32, @floatFromInt(i)) * unit,
                .y = 0,
                .w = unit,
                .h = 64,
            };
            const item_disabled = config.disabled or item.disabled;
            const state = destination(@src(), .link, items, i, rect, selected, item_disabled);
            const active = selected.* == i;
            const key = box.data().id.extendId(@src(), i);
            const prog = std.math.clamp(motion.transitionFastSpatial(key, "cmlx", if (active) 1 else 0), 0, 1);

            const slot = rs.rectToRectScale(rect);
            const pill = control.centered(slot.rectToRectScale(.{ .x = 0, .y = 6, .w = unit, .h = 32 }), 56, 32);
            const ink_hex = if (active) c.on_secondary_container else c.on_surface_variant;
            const tint = if (item_disabled) color(c.on_surface).opacity(layer.disabled_content) else color(ink_hex);

            if (prog > 0.001) {
                const hi = control.centered(pill, 56 * prog, 32);
                control.fill(hi, 16, color(c.secondary_container).opacity(prog));
            }
            if (state.opacity > 0) control.fill(pill, 16, color(ink_hex).opacity(state.opacity));
            if (state.focused) control.focusRing(pill, 16);

            if (if (active) item.selected_icon orelse item.icon else item.icon) |glyph| {
                control.icon(control.centered(pill, 24, 24), glyph, tint);
            }
            const lbl_tint = if (active and !item_disabled) color(c.secondary) else tint;
            control.text(slot.rectToRectScale(.{ .x = 0, .y = 42, .w = unit, .h = 16 }), Role.label_medium.font(), item.label, lbl_tint);
        }
    } else if (mode == .medium) {
        const font = Role.label_medium.font();
        var total_items_w: f32 = 0;
        for (items, 0..) |item, i| {
            if (i > 0) total_items_w += 8;
            const icon_w: f32 = if (item.icon != null) 28 else 0;
            total_items_w += 32 + icon_w + @ceil(font.textSize(item.label).w);
        }
        var cursor_x = @max(12, (width_dp - total_items_w) * 0.5);
        for (items, 0..) |item, i| {
            const icon_w: f32 = if (item.icon != null) 28 else 0;
            const item_w = 32 + icon_w + @ceil(font.textSize(item.label).w);
            const rect = dvui.Rect{ .x = cursor_x, .y = 12, .w = item_w, .h = 40 };
            const item_disabled = config.disabled or item.disabled;
            const state = destination(@src(), .link, items, i, rect, selected, item_disabled);
            const active = selected.* == i;
            const key = box.data().id.extendId(@src(), i);
            const prog = std.math.clamp(motion.transitionFastSpatial(key, "cmlx", if (active) 1 else 0), 0, 1);

            const pill = rs.rectToRectScale(rect);
            const ink_hex = if (active) c.on_secondary_container else c.on_surface_variant;
            const tint = if (item_disabled) color(c.on_surface).opacity(layer.disabled_content) else color(ink_hex);

            if (prog > 0.001) {
                control.fill(pill, 20, color(c.secondary_container).opacity(prog));
            }
            if (state.opacity > 0) control.fill(pill, 20, color(ink_hex).opacity(state.opacity));
            if (state.focused) control.focusRing(pill, 20);

            var lx: f32 = 16;
            if (if (active) item.selected_icon orelse item.icon else item.icon) |glyph| {
                control.icon(pill.rectToRectScale(.{ .x = 16, .y = 8, .w = 24, .h = 24 }), glyph, tint);
                lx += 28;
            }
            leftLabel(pill.rectToRectScale(.{ .x = lx, .y = 0, .w = @max(0, item_w - lx - 12), .h = 40 }), .label_medium, item.label, tint);
            cursor_x += item_w + 8;
        }
    } else if (mode == .large) {
        for (items, 0..) |item, i| {
            const rect = dvui.Rect{
                .x = 0,
                .y = 12 + @as(f32, @floatFromInt(i)) * 68,
                .w = width_dp,
                .h = 64,
            };
            const item_disabled = config.disabled or item.disabled;
            const state = destination(@src(), .link, items, i, rect, selected, item_disabled);
            const active = selected.* == i;
            const key = box.data().id.extendId(@src(), i);
            const prog = std.math.clamp(motion.transitionFastSpatial(key, "cmlx", if (active) 1 else 0), 0, 1);

            const slot = rs.rectToRectScale(rect);
            const pill = control.centered(slot.rectToRectScale(.{ .x = 0, .y = 6, .w = width_dp, .h = 32 }), 56, 32);
            const ink_hex = if (active) c.on_secondary_container else c.on_surface_variant;
            const tint = if (item_disabled) color(c.on_surface).opacity(layer.disabled_content) else color(ink_hex);

            if (prog > 0.001) {
                const hi = control.centered(pill, 56 * prog, 32);
                control.fill(hi, 16, color(c.secondary_container).opacity(prog));
            }
            if (state.opacity > 0) control.fill(pill, 16, color(ink_hex).opacity(state.opacity));
            if (state.focused) control.focusRing(pill, 16);

            if (if (active) item.selected_icon orelse item.icon else item.icon) |glyph| {
                control.icon(control.centered(pill, 24, 24), glyph, tint);
            }
            const lbl_tint = if (active and !item_disabled) color(c.secondary) else tint;
            control.text(slot.rectToRectScale(.{ .x = 4, .y = 42, .w = width_dp - 8, .h = 16 }), Role.label_medium.font(), item.label, lbl_tint);
        }
    } else {
        for (items, 0..) |item, i| {
            const rect = dvui.Rect{
                .x = 20,
                .y = 20 + @as(f32, @floatFromInt(i)) * 56,
                .w = @max(56, width_dp - 40),
                .h = 56,
            };
            const item_disabled = config.disabled or item.disabled;
            const state = destination(@src(), .link, items, i, rect, selected, item_disabled);
            const active = selected.* == i;
            const key = box.data().id.extendId(@src(), i);
            const prog = std.math.clamp(motion.transitionFastSpatial(key, "cmlx", if (active) 1 else 0), 0, 1);

            const pill = rs.rectToRectScale(rect);
            const ink_hex = if (active) c.on_secondary_container else c.on_surface_variant;
            const tint = if (item_disabled) color(c.on_surface).opacity(layer.disabled_content) else color(ink_hex);

            if (prog > 0.001) {
                control.fill(pill, 28, color(c.secondary_container).opacity(prog));
            }
            if (state.opacity > 0) control.fill(pill, 28, color(ink_hex).opacity(state.opacity));
            if (state.focused) control.focusRing(pill, 28);

            var lx: f32 = 16;
            if (if (active) item.selected_icon orelse item.icon else item.icon) |glyph| {
                control.icon(pill.rectToRectScale(.{ .x = 16, .y = 16, .w = 24, .h = 24 }), glyph, tint);
                lx = 52;
            }
            leftLabel(pill.rectToRectScale(.{ .x = lx, .y = 0, .w = @max(0, rect.w - lx - 16), .h = 56 }), .label_large, item.label, tint);
        }
    }

    return previous != selected.*;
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
    const corners = shape.Corners.horizontal(0, shape.large);
    Elevation.one.shadowCorners(rs, corners, c.shadow);
    control.fillCorners(rs, corners, color(c.surface_container_low));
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
        .rail => dvui.Size{ .w = 96, .h = 16 + 64 * count },
        .drawer => dvui.Size{ .w = 360, .h = header + 56 * count + 12 },
    };
    const defaults = dvui.Options{ .role = .navigation, .name = "Navigation", .min_size_content = size };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(opts));
    defer box.deinit();
    const rs = box.data().contentRectScale();
    const width = rs.r.w / rs.s;
    const background = switch (placement) {
        .bar, .rail => c.surface_container,
        .drawer => c.surface_container_low,
    };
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
        const progress = std.math.clamp(motion.transitionFastSpatial(key, "active", if (active) 1 else 0), 0, 1);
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
        const text = if (active and !disabled) color(c.secondary) else tint;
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

test "collapsible navigationRail expands from 96dp to 220dp and navCmlx resolves breakpoints" {
    try std.testing.expectEqual(NavCmlx.Resolved.compact, (NavCmlx{ .viewport_width = 480 }).resolve());
    try std.testing.expectEqual(NavCmlx.Resolved.medium, (NavCmlx{ .viewport_width = 720 }).resolve());
    try std.testing.expectEqual(NavCmlx.Resolved.large, (NavCmlx{ .viewport_width = 960 }).resolve());
    try std.testing.expectEqual(NavCmlx.Resolved.extra_large, (NavCmlx{ .viewport_width = 1400 }).resolve());

    const Scene = struct {
        var selected: usize = 0;
        var expanded = false;

        fn frame() !dvui.App.Result {
            const items = [_]Destination{
                .{ .label = "Overview" },
                .{ .label = "Components" },
            };
            _ = navigationRail(@src(), &items, &selected, .{
                .collapsible = true,
                .expanded = &expanded,
                .toggle_tag = "rail_toggle",
            }, .{ .tag = "rail" });
            return .ok;
        }
    };

    var t = try dvui.testing.init(.{ .window_size = .{ .w = 600, .h = 400 } });
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    const collapsed_w = (try dvui.testing.tagGet("rail")).rect.w;

    try dvui.testing.moveTo("rail_toggle");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(Scene.expanded);
    const expanded_w = (try dvui.testing.tagGet("rail")).rect.w;
    try std.testing.expectEqual(96 * expanded_w, 220 * collapsed_w);
}
