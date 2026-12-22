const std = @import("std");
const dvui = @import("dvui");
const design = @import("../design.zig");
const control = @import("control.zig");
const Popup = @import("Popup.zig");
const color = design.color;

pub const MenuItem = struct {
    label: []const u8,
    supporting: ?[]const u8 = null,
    icon: ?control.Icon = null,
    disabled: bool = false,
    tag: ?[]const u8 = null,
    divider_before: bool = false,

    fn height(self: MenuItem, density: Menu.Density) f32 {
        return switch (density) {
            .standard => if (self.supporting == null) 40 else 56,
            .compact => if (self.supporting == null) 34 else 50,
        };
    }
};

pub const Menu = struct {
    pub const Result = union(enum) { none, dismiss, chosen: usize };
    pub const Density = enum { standard, compact };

    anchor: dvui.Rect.Physical,
    selected: ?usize = null,
    min_width: f32 = 140,
    max_width: f32 = 300,
    density: Density = .standard,
    focus_first: bool = false,
    open: ?bool = null,
};

const MenuLayout = struct {
    bounds: dvui.Rect,
    flipped: bool,
};

fn menuLayout(items: []const MenuItem, config: Menu) MenuLayout {
    const anchor = dvui.windowRectScale().rectFromPhysical(config.anchor);
    const screen = dvui.windowRect();
    const label_role: design.Typography = if (config.density == .compact) .body_medium else .label_large;

    var width = config.min_width;
    var height: f32 = 12;
    for (items) |item| {
        const inset: f32 = if (item.icon == null) 52 else 82;
        const text = label_role.font().textSize(item.label);
        width = @max(width, text.w + inset);
        if (item.supporting) |detail| {
            width = @max(width, design.Typography.body_small.font().textSize(detail).w + inset);
        }
        if (item.divider_before) height += 9;
        height += item.height(config.density);
    }

    const gap: f32 = 4;
    const below = anchor.y + anchor.h + gap;
    const flip = below + height > screen.h - 8 and anchor.y - gap > screen.h - below;
    const room = if (flip) anchor.y - gap else screen.h - below;
    height = @min(height, @max(1, room - 8));
    width = @min(@max(1, screen.w - 16), std.math.clamp(@ceil(width), 140, config.max_width));
    return .{
        .bounds = .{
            .x = @max(8, @min(anchor.x, screen.w - width - 8)),
            .y = if (flip) anchor.y - gap - height else below,
            .w = width,
            .h = height,
        },
        .flipped = flip,
    };
}

pub fn menu(src: control.Source, items: []const MenuItem, config: Menu, opts: dvui.Options) Menu.Result {
    if (items.len == 0) return if (config.open == false) .none else .dismiss;

    const id_for_anim = dvui.parentGet().extendId(src, opts.idExtra());
    const interactive = config.open orelse true;
    const progress = if (config.open) |is_open| blk: {
        const value = design.motion.presence(id_for_anim, "md3_menu", is_open, design.motion.enter_duration, design.motion.exit_duration);
        if (!is_open and value <= 0.001) return .none;
        break :blk value;
    } else design.motion.enter(id_for_anim, "md3_menu_enter", design.motion.enter_duration);

    const layout = menuLayout(items, config);
    var bounds = layout.bounds;
    const slide: f32 = (1 - progress) * (if (layout.flipped) @as(f32, 6) else -6);
    bounds.y += @round(slide);

    var popup: Popup = undefined;
    const defaults = dvui.Options{ .role = .menu, .name = "Menu" };
    popup.initAnimated(src, bounds, false, interactive, 0, defaults.override(opts));
    var result: Menu.Result = .none;
    defer popup.deinit(result != .none);

    if (popup.dismissed(true)) {
        result = .dismiss;
        return result;
    }

    const prev_alpha = if (progress < 0.999) dvui.alpha(progress) else null;
    defer if (prev_alpha) |old| dvui.alphaSet(old);

    const c = design.colors();
    const rs = popup.window.data().contentRectScale();
    const radius: f32 = if (config.density == .compact) 10 else 12;
    design.Elevation.two.shadow(rs, radius, c.shadow);
    design.fill(rs, radius, color(c.surface_container_high));
    design.outline(rs, radius, 1, color(c.outline_variant));

    const scroll = dvui.scrollArea(@src(), .{ .vertical_bar = .hide }, .{ .expand = .both, .background = false });
    defer scroll.deinit();

    _ = dvui.spacer(@src(), .{ .min_size_content = .{ .h = 6 } });
    var focus = interactive and config.focus_first and dvui.firstFrame(popup.window.data().id);
    for (items, 0..) |item, i| {
        if (item.divider_before) {
            const sep = dvui.spacer(@src(), .{
                .id_extra = i,
                .expand = .horizontal,
                .min_size_content = .{ .h = 9 },
            }).contentRectScale();
            const rule = sep.rectToRectScale(.{ .x = 12, .y = 4, .w = @max(0, sep.r.w / sep.s - 24), .h = 1 });
            design.fill(rule, 0, color(c.outline_variant));
        }

        const selected = config.selected == i;
        const row_h = item.height(config.density);
        const options = dvui.Options{ .id_extra = i, .tag = item.tag, .role = .menu_item, .expand = .horizontal };
        var wd = control.begin(@src(), .{ .h = row_h }, item.label, options);
        defer control.end(&wd);

        if (focus and !item.disabled) {
            dvui.focusWidget(wd.id, null, null);
            focus = false;
        }
        const state = design.interact(&wd, item.disabled or !interactive);
        if (interactive and state.clicked) result = .{ .chosen = i };
        if (state.focused) dvui.scrollTo(.{ .screen_rect = wd.rectScale().r });
        drawRow(wd.contentRectScale(), item, config.density, selected, state);
    }
    _ = dvui.spacer(@src(), .{ .min_size_content = .{ .h = 6 } });

    if (interactive) {
        for (dvui.events()) |*event| {
            if (event.handled or event.evt != .key or event.evt.key.action == .up) continue;
            switch (event.evt.key.code) {
                .up => dvui.tabIndexPrev(event.num),
                .down => dvui.tabIndexNext(event.num),
                else => continue,
            }
            event.handle(@src(), popup.window.data());
        }
    }
    return result;
}

fn drawRow(rs: dvui.RectScale, item: MenuItem, density: Menu.Density, selected: bool, state: design.Interaction) void {
    const c = design.colors();
    const h = item.height(density);
    const width = rs.r.w / rs.s;
    const pill_radius: f32 = if (density == .compact) 6 else 8;
    const pill = rs.rectToRectScale(.{ .x = 6, .y = 1, .w = @max(0, width - 12), .h = h - 2 });
    const ink = if (selected) c.on_secondary_container else c.on_surface;

    if (selected) design.fill(pill, pill_radius, color(c.secondary_container));
    if (state.opacity > 0) design.fill(pill, pill_radius, color(ink).opacity(state.opacity));
    if (state.focused) {
        const inner = dvui.RectScale{ .r = pill.r.insetAll(1.5 * rs.s), .s = rs.s };
        design.outline(inner, pill_radius, 2, color(c.secondary));
    }

    const previous = if (item.disabled) dvui.alpha(design.layer.disabled_content) else null;
    defer if (previous) |alpha| dvui.alphaSet(alpha);

    const icon_side: f32 = if (density == .compact) 16 else 18;
    if (item.icon) |glyph| {
        const icon_rect = rs.rectToRectScale(.{ .x = 16, .y = (h - icon_side) / 2, .w = icon_side, .h = icon_side });
        design.icon(icon_rect, glyph, color(if (selected) ink else c.on_surface_variant));
    }

    const x: f32 = if (item.icon == null) 16 else 16 + icon_side + 10;
    const right_inset: f32 = if (selected) 36 else 16;
    const title_w = @max(0, width - x - right_inset);
    const title_role: design.Typography = if (density == .compact and !selected) .body_medium else .label_large;
    if (item.supporting) |detail| {
        const top_y: f32 = if (density == .compact) 6 else 8;
        design.label(rs.rectToRectScale(.{ .x = x, .y = top_y, .w = title_w, .h = 20 }), title_role, item.label, ink, false);
        const sub_ink = if (selected) ink else c.on_surface_variant;
        design.label(rs.rectToRectScale(.{ .x = x, .y = top_y + 20, .w = title_w, .h = 18 }), .body_small, detail, sub_ink, false);
    } else {
        design.label(rs.rectToRectScale(.{ .x = x, .y = 0, .w = title_w, .h = h }), title_role, item.label, ink, false);
    }

    if (selected) {
        const check_rect = rs.rectToRectScale(.{ .x = width - 30, .y = (h - 14) / 2, .w = 14, .h = 14 });
        design.checkmark(check_rect, color(ink));
    }
}

pub const Dropdown = struct {
    pub const Style = enum { outlined, filled, tonal, subtle };
    pub const Density = Menu.Density;

    style: Style = .outlined,
    density: Density = .standard,
    disabled: bool = false,
    placeholder: []const u8 = "Select",
    leading: ?control.Icon = null,
    visual_height: ?f32 = null,
    radius: ?f32 = null,
};

pub fn dropdown(src: control.Source, items: []const MenuItem, selected: *usize, config: Dropdown, opts: dvui.Options) bool {
    const c = design.colors();
    const has_value = selected.* < items.len;
    const label = if (has_value) items[selected.*].label else config.placeholder;
    const disabled = config.disabled or items.len == 0;
    const min_h: f32 = if (config.density == .compact) 34 else 48;

    var input = design.Control.init(src, .{
        .label = label,
        .size = .{ .w = 160, .h = min_h },
        .disabled = disabled,
    }, opts);
    defer input.deinit();

    const open = dvui.dataGetPtrDefault(null, input.data.id, "open", bool, false);
    if (disabled) open.* = false;
    if (input.state.clicked) open.* = !open.*;
    for (dvui.events()) |*event| {
        if (disabled or !dvui.eventMatchSimple(event, &input.data) or event.evt != .key) continue;
        if (event.evt.key.code == .down and event.evt.key.action == .down) {
            event.handle(@src(), &input.data);
            open.* = true;
        }
    }

    const progress = design.motion.presence(
        input.data.id,
        "md3_dropdown_open",
        open.*,
        design.motion.enter_duration,
        design.motion.exit_duration,
    );

    const width = input.area.r.w / input.area.s;
    const default_vh: f32 = if (config.density == .compact) 34 else 40;
    const vh = @min(config.visual_height orelse default_vh, input.area.r.h / input.area.s);
    const rs = design.centered(input.area, width, vh);
    const default_radius: f32 = if (config.density == .compact) 8 else 12;
    const radius = @min(config.radius orelse default_radius, vh / 2);
    const active = open.* or input.state.focused;
    const hovered = input.state.state == .hovered;
    const muted = color(c.on_surface).opacity(design.layer.disabled_content);

    const fill_hex = switch (config.style) {
        .outlined => c.surface_container_lowest,
        .subtle => c.surface_container,
        .tonal => c.surface_container_high,
        .filled => c.surface_container_highest,
    };
    const fill_color = if (disabled) color(c.on_surface).opacity(0.04) else color(fill_hex);
    design.fill(rs, radius, fill_color);

    const border_color = if (disabled)
        color(c.on_surface).opacity(design.layer.disabled_container)
    else if (active)
        color(c.primary)
    else if (hovered)
        color(c.outline)
    else if (config.style == .tonal or config.style == .filled)
        color(c.outline_variant).opacity(0.6)
    else
        color(c.outline_variant);
    design.outline(rs, radius, if (active) 2 else 1, border_color);

    if (input.state.opacity > 0) design.fill(rs, radius, color(c.on_surface).opacity(input.state.opacity));
    if (input.state.focused and !open.*) design.focusRing(rs, radius);

    const alpha = if (disabled) dvui.alpha(design.layer.disabled_content) else null;
    defer if (alpha) |old| dvui.alphaSet(old);

    var text_x: f32 = 14;
    if (config.leading) |glyph| {
        const icon_rs = rs.rectToRectScale(.{ .x = 12, .y = (vh - 16) / 2, .w = 16, .h = 16 });
        design.icon(icon_rs, glyph, if (disabled) muted else color(c.on_surface_variant));
        text_x = 35;
    }

    const arrow = rs.rectToRectScale(.{ .x = width - 28, .y = (vh - 16) / 2, .w = 16, .h = 16 });
    const chevron_angle = std.math.pi * 0.5 - std.math.pi * progress;
    design.chevron(arrow, chevron_angle, if (disabled) muted else color(c.on_surface_variant));

    const text_ink = if (has_value) c.on_surface else c.on_surface_variant;
    const title = rs.rectToRectScale(.{ .x = text_x, .y = 0, .w = @max(0, width - text_x - 32), .h = vh });
    design.label(title, .label_large, label, text_ink, false);

    const popup = Menu{
        .anchor = rs.r,
        .min_width = width,
        .selected = selected.*,
        .density = config.density,
        .focus_first = true,
        .open = open.*,
    };
    switch (menu(@src(), items, popup, .{ .id_extra = @backingInt(input.data.id) })) {
        .none => {},
        .dismiss => open.* = false,
        .chosen => |index| {
            open.* = false;
            const changed = selected.* != index;
            selected.* = index;
            return changed;
        },
    }
    return false;
}

test "keyboard dropdown skips disabled entries and commits only on activation" {
    const Scene = struct {
        var selected: usize = 0;
        fn frame() !dvui.App.Result {
            const items = [_]MenuItem{
                .{ .label = "Mail", .tag = "mail" },
                .{ .label = "Calls", .disabled = true },
                .{ .label = "Chats", .tag = "chats" },
            };
            _ = dropdown(@src(), &items, &selected, .{}, .{ .tag = "dropdown" });
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.moveTo("dropdown");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("mail");
    try dvui.testing.pressKey(.down, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("chats");
    try std.testing.expectEqual(0, Scene.selected);
    try dvui.testing.pressKey(.space, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(2, Scene.selected);
    try dvui.testing.expectFocused("dropdown");
}
