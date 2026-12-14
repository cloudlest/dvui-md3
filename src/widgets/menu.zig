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

    fn height(self: MenuItem) f32 {
        return if (self.supporting == null) 56 else 72;
    }
};

pub const Menu = struct {
    pub const Result = union(enum) { none, dismiss, chosen: usize };
    anchor: dvui.Rect.Physical,
    selected: ?usize = null,
    min_width: f32 = 112,
    focus_first: bool = false,
};

fn menuRect(items: []const MenuItem, config: Menu) dvui.Rect {
    const anchor = dvui.windowRectScale().rectFromPhysical(config.anchor);
    const screen = dvui.windowRect();
    var width = config.min_width;
    var height: f32 = 16;
    for (items) |item| {
        const inset: f32 = if (item.icon == null) 32 else 72;
        const text = design.Typography.body_large.font().textSize(item.label);
        width = @max(width, text.w + inset);
        if (item.supporting) |detail| {
            width = @max(width, design.Typography.body_medium.font().textSize(detail).w + inset);
        }
        height += item.height();
    }
    const below = anchor.y + anchor.h;
    const flip = below + height > screen.h - 8 and anchor.y > screen.h - below;
    const room = if (flip) anchor.y else screen.h - below;
    height = @min(height, @max(1, room - 8));
    width = @min(@max(1, screen.w - 16), std.math.clamp(@ceil(width), 112, 280));
    return .{
        .x = @max(8, @min(anchor.x, screen.w - width - 8)),
        .y = if (flip) anchor.y - height else below,
        .w = width,
        .h = height,
    };
}

pub fn menu(src: control.Source, items: []const MenuItem, config: Menu, opts: dvui.Options) Menu.Result {
    if (items.len == 0) return .dismiss;
    const rect = menuRect(items, config);
    var popup: Popup = undefined;
    const defaults = dvui.Options{ .role = .menu, .name = "Menu" };
    popup.init(src, rect, false, defaults.override(opts));
    var result: Menu.Result = .none;
    defer popup.deinit(result != .none);
    if (popup.dismissed(true)) {
        result = .dismiss;
        return result;
    }
    const c = design.colors();
    const rs = popup.window.data().contentRectScale();
    design.Elevation.two.shadow(rs, 4, c.shadow);
    design.fill(rs, 4, color(c.surface_container));
    const scroll = dvui.scrollArea(@src(), .{ .vertical_bar = .hide }, .{ .expand = .both, .background = false });
    defer scroll.deinit();
    _ = dvui.spacer(@src(), .{ .min_size_content = .{ .h = 8 } });
    var focus = config.focus_first and dvui.firstFrame(popup.window.data().id);
    for (items, 0..) |item, i| {
        const selected = config.selected == i;
        const options = dvui.Options{ .id_extra = i, .tag = item.tag, .role = .menu_item, .expand = .horizontal };
        var wd = control.begin(@src(), .{ .h = item.height() }, item.label, options);
        defer control.end(&wd);
        if (focus and !item.disabled) {
            dvui.focusWidget(wd.id, null, null);
            focus = false;
        }
        const state = design.interact(&wd, item.disabled);
        if (state.clicked) result = .{ .chosen = i };
        if (state.focused) dvui.scrollTo(.{ .screen_rect = wd.rectScale().r });
        drawRow(wd.contentRectScale(), item, selected, state);
    }
    _ = dvui.spacer(@src(), .{ .min_size_content = .{ .h = 8 } });
    for (dvui.events()) |*event| {
        if (event.handled or event.evt != .key or event.evt.key.action == .up) continue;
        switch (event.evt.key.code) {
            .up => dvui.tabIndexPrev(event.num),
            .down => dvui.tabIndexNext(event.num),
            else => continue,
        }
        event.handle(@src(), popup.window.data());
    }
    return result;
}

fn drawRow(rs: dvui.RectScale, item: MenuItem, selected: bool, state: design.Interaction) void {
    const c = design.colors();
    const width = rs.r.w / rs.s;
    const ink = if (selected) c.on_secondary_container else c.on_surface;
    if (selected) design.fill(rs, 0, color(c.secondary_container));
    if (state.opacity > 0) design.fill(rs, 0, color(ink).opacity(state.opacity));
    if (state.focused) {
        const inner = dvui.RectScale{ .r = rs.r.insetAll(2 * rs.s), .s = rs.s };
        design.outline(inner, 8, 3, color(c.secondary));
    }
    const previous = if (item.disabled) dvui.alpha(design.layer.disabled_content) else null;
    defer if (previous) |alpha| dvui.alphaSet(alpha);
    if (item.icon) |glyph| {
        const icon = rs.rectToRectScale(.{ .x = 16, .y = (item.height() - 24) / 2, .w = 24, .h = 24 });
        design.icon(icon, glyph, color(if (selected) ink else c.on_surface_variant));
    }
    const x: f32 = if (item.icon == null) 16 else 56;
    const title = dvui.Rect{ .x = x, .y = if (item.supporting == null) 16 else 14, .w = width - x - 16, .h = 24 };
    design.label(rs.rectToRectScale(title), .body_large, item.label, ink, false);
    if (item.supporting) |detail| {
        const body = rs.rectToRectScale(.{ .x = x, .y = 38, .w = title.w, .h = 20 });
        design.label(body, .body_medium, detail, if (selected) ink else c.on_surface_variant, false);
    }
}

pub const Dropdown = struct {
    style: enum { filled, outlined } = .outlined,
    disabled: bool = false,
    placeholder: []const u8 = "Select",
};

pub fn dropdown(src: control.Source, items: []const MenuItem, selected: *usize, config: Dropdown, opts: dvui.Options) bool {
    const c = design.colors();
    const label = if (selected.* < items.len) items[selected.*].label else config.placeholder;
    const disabled = config.disabled or items.len == 0;
    var input = design.Control.init(src, .{ .label = label, .size = .{ .w = 200, .h = 56 }, .disabled = disabled }, opts);
    defer input.deinit();
    const open = dvui.dataGetPtrDefault(null, input.data.id, "open", bool, false);
    if (disabled) open.* = false;
    if (input.state.clicked) open.* = true;
    for (dvui.events()) |*event| {
        if (disabled or !dvui.eventMatchSimple(event, &input.data) or event.evt != .key) continue;
        if (event.evt.key.code == .down and event.evt.key.action == .down) {
            event.handle(@src(), &input.data);
            open.* = true;
        }
    }
    const rs = input.area;
    const width = rs.r.w / rs.s;
    const active = open.* or input.state.focused;
    const muted = color(c.on_surface).opacity(design.layer.disabled_content);
    const border = if (disabled) muted else color(if (active) c.primary else c.outline);
    const thickness: f32 = if (active) 2 else 1;
    if (config.style == .filled) {
        const corners = dvui.CornerRect.Physical{ .tl = .round(4 * rs.s), .tr = .round(4 * rs.s) };
        const fill = if (disabled) color(c.on_surface).opacity(0.04) else color(c.surface_container_highest);
        rs.r.fill(corners, .{ .color = .{ .color = fill } });
        const baseline = rs.rectToRectScale(.{ .y = 56 - thickness, .h = thickness, .w = width });
        design.fill(baseline, 0, border);
    } else design.outline(rs, 4, thickness, border);
    if (input.state.opacity > 0) design.fill(rs, 4, color(c.on_surface).opacity(input.state.opacity));
    const glyph = control.Icon{ .name = "Expand", .tvg = if (open.*) dvui.entypo.triangle_up else dvui.entypo.triangle_down };
    const arrow = rs.rectToRectScale(.{ .x = width - 36, .y = 16, .w = 24, .h = 24 });
    design.icon(arrow, glyph, if (disabled) muted else color(c.on_surface_variant));
    const title = rs.rectToRectScale(.{ .x = 16, .w = width - 64, .h = 56 });
    const alpha = if (disabled) dvui.alpha(design.layer.disabled_content) else null;
    design.label(title, .body_large, label, c.on_surface, false);
    if (alpha) |old| dvui.alphaSet(old);
    if (!open.*) return false;
    const popup = Menu{ .anchor = rs.r, .min_width = width, .selected = selected.*, .focus_first = true };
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
