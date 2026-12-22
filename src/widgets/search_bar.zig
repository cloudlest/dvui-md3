const std = @import("std");
const dvui = @import("dvui");
const design = @import("../design.zig");
const control = @import("control.zig");
const Role = design.Typography;
const color = design.color;

pub const SearchBar = struct {
    pub const Style = enum { outlined, filled };
    pub const Density = enum { standard, compact };
    pub const Result = struct {
        changed: bool = false,
        submitted: bool = false,
        cleared: bool = false,
    };

    style: Style = .outlined,
    density: Density = .standard,
    placeholder: []const u8 = "Search",
    leading: ?control.Icon = null,
    disabled: bool = false,
    clear_on_escape: bool = true,
    blur_on_submit: bool = false,
    visual_height: ?f32 = null,
    radius: ?f32 = null,
};

pub fn searchBar(src: control.Source, buffer: []u8, config: SearchBar, opts: dvui.Options) SearchBar.Result {
    const c = design.colors();
    const font = Role.body_medium.font();
    const min_h: f32 = if (config.density == .compact) 34 else 48;
    const min_w: f32 = if (config.density == .compact) 140 else 180;

    var options = opts;
    options.tag = null;
    const defaults = dvui.Options{
        .name = "Search bar",
        .min_size_content = .{ .w = min_w, .h = min_h },
    };

    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(options));
    defer box.deinit();

    const width = box.data().contentRect().w;
    const height = box.data().contentRect().h;
    const default_vh: f32 = if (config.density == .compact) 34 else 40;
    const vh = @min(config.visual_height orelse default_vh, height);
    const pill_y = (height - vh) / 2;
    const pill_rs = box.data().contentRectScale().rectToRectScale(.{ .x = 0, .y = pill_y, .w = width, .h = vh });
    const default_radius: f32 = if (config.density == .compact) 8 else vh / 2;
    const radius = @min(config.radius orelse default_radius, vh / 2);

    const has_text = std.mem.sliceTo(buffer, 0).len > 0;
    const lead_inset: f32 = if (config.density == .compact) 34 else 38;
    const trail_inset: f32 = if (has_text and !config.disabled) 36 else 14;

    // TextEntry scrolls its padding with the text. Keep icon slots outside that viewport and leave room inside for the caret.
    const padding = dvui.Rect{ .x = 2, .w = 2, .y = (vh - font.textHeight()) / 2 };
    const editor_w = @max(1, width - lead_inset - trail_inset + padding.x + padding.w);
    const ink = color(c.on_surface);
    var editor_theme = dvui.themeGet();
    editor_theme.focus.a = 0;

    const editor_opts = dvui.Options{
        .rect = .{ .x = lead_inset - padding.x, .y = pill_y, .w = editor_w, .h = vh },
        .tag = opts.tag,
        .label = .{ .text = config.placeholder },
        .tab_index = if (config.disabled) 0 else opts.tab_index,
        .theme = &editor_theme,
        .font = font,
        .background = false,
        .border = .{},
        .margin = .{},
        .padding = padding,
        .min_size_content = .{},
        .color_text = .{ .color = if (config.disabled) ink.opacity(design.layer.disabled_content) else ink },
    };

    var entry: dvui.TextEntryWidget = undefined;
    entry.init(@src(), .{ .text = .{ .buffer = buffer } }, editor_opts);
    defer entry.deinit();

    var hovered = false;
    var cleared = false;
    const clear_rect = pill_rs.rectToPhysical(.{ .x = width - 32, .y = (vh - 24) / 2, .w = 24, .h = 24 });

    if (config.disabled) {
        if (entry.data().id == dvui.focusedWidgetId()) dvui.focusWidget(null, null, null);
        entry.textLayout.selectionGet(entry.len).* = .{};
        if (dvui.captured(entry.textLayout.data().id)) dvui.captureMouse(null, 0);
        if (entry.data().accesskit_node()) |node| dvui.AccessKit.nodeSetDisabled(node);
    } else {
        dvui.clipSet(entry.prevClip);
        for (dvui.events()) |*event| {
            switch (event.evt) {
                .mouse => |mouse| {
                    if (!dvui.eventMatch(event, .{ .id = entry.data().id, .r = pill_rs.r })) continue;
                    if (mouse.action == .position) hovered = true;
                    if (has_text and mouse.action == .press and mouse.button.pointer() and clear_rect.contains(mouse.p)) {
                        event.handle(@src(), entry.data());
                        @memset(buffer, 0);
                        entry.len = 0;
                        cleared = true;
                        dvui.refresh(null, @src(), entry.data().id);
                        continue;
                    }
                    if (mouse.action == .focus and !entry.data().rectScale().r.contains(mouse.p)) {
                        event.handle(@src(), entry.data());
                        dvui.focusWidget(entry.data().id, null, event.num);
                    }
                },
                .key => |key| {
                    if (key.action != .down or key.code != .escape) continue;
                    if (dvui.focusedWidgetId() != entry.data().id) continue;
                    if (!dvui.eventMatchSimple(event, entry.data())) continue;
                    event.handle(@src(), entry.data());
                    if (config.clear_on_escape and entry.len > 0) {
                        @memset(buffer, 0);
                        entry.len = 0;
                        cleared = true;
                    }
                    dvui.focusWidget(null, null, event.num);
                },
                else => {},
            }
        }
        _ = dvui.clip(entry.data().rectScale().r);
        entry.processEvents();
        if (entry.enter_pressed and config.blur_on_submit) {
            dvui.focusWidget(null, null, null);
        }
    }

    dvui.clipSet(entry.prevClip);
    const focused = entry.data().id == dvui.focusedWidgetId() and !config.disabled;
    const fill_hex = if (config.style == .filled) c.surface_container_high else c.surface_container_lowest;
    const fill_color = if (config.disabled) ink.opacity(0.04) else color(fill_hex);
    design.fill(pill_rs, radius, fill_color);

    if (config.style == .outlined or focused or hovered) {
        const border_color = if (config.disabled)
            ink.opacity(design.layer.disabled_container)
        else if (focused)
            color(c.primary)
        else if (hovered)
            color(c.outline)
        else
            color(c.outline_variant);
        design.outline(pill_rs, radius, if (focused) 2 else 1, border_color);
    }

    const icon_ink = if (config.disabled)
        ink.opacity(design.layer.disabled_content)
    else if (focused)
        color(c.primary)
    else
        color(c.on_surface_variant);
    const glyph = config.leading orelse control.Icon{ .name = "Search", .tvg = dvui.entypo.magnifying_glass };
    const icon_x: f32 = if (config.density == .compact) 11 else 14;
    const search_rs = pill_rs.rectToRectScale(.{ .x = icon_x, .y = (vh - 16) / 2, .w = 16, .h = 16 });
    design.icon(search_rs, glyph, icon_ink);

    if (entry.len == 0 and !cleared) {
        const placeholder_rs = pill_rs.rectToRectScale(.{ .x = lead_inset, .y = 0, .w = @max(0, width - lead_inset - 14), .h = vh });
        design.label(placeholder_rs, .body_medium, config.placeholder, c.on_surface_variant, false);
    }

    if (has_text and !cleared and !config.disabled) {
        const cross_rs = pill_rs.rectToRectScale(.{ .x = width - 27, .y = (vh - 14) / 2, .w = 14, .h = 14 });
        design.icon(cross_rs, .{ .name = "Clear search", .tvg = dvui.entypo.cross }, color(c.on_surface_variant));
    }

    entry.draw();
    return .{
        .changed = entry.text_changed or cleared,
        .submitted = entry.enter_pressed,
        .cleared = cleared,
    };
}

test "search bar edits text, clears on escape, and ignores input when disabled" {
    const Scene = struct {
        var buffer: [64]u8 = @splat(0);
        var disabled = false;
        var last: SearchBar.Result = .{};

        fn frame() !dvui.App.Result {
            const res = searchBar(@src(), &buffer, .{ .placeholder = "Filter apps", .disabled = disabled }, .{ .tag = "search" });
            if (res.changed) last.changed = true;
            if (res.submitted) last.submitted = true;
            if (res.cleared) last.cleared = true;
            return .ok;
        }
    };

    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);

    try dvui.testing.pressKey(.tab, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("search");

    try dvui.testing.writeText("firefox");
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(Scene.last.changed);
    try std.testing.expectEqualStrings("firefox", std.mem.sliceTo(&Scene.buffer, 0));

    try dvui.testing.pressKey(.enter, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(Scene.last.submitted);

    try dvui.testing.pressKey(.escape, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(Scene.last.cleared);
    try std.testing.expectEqualStrings("", std.mem.sliceTo(&Scene.buffer, 0));

    Scene.disabled = true;
    try dvui.testing.writeText("blocked");
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqualStrings("", std.mem.sliceTo(&Scene.buffer, 0));
}
