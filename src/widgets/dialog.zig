const std = @import("std");
const dvui = @import("dvui");
const control = @import("control.zig");
const content = @import("content.zig");
const Popup = @import("Popup.zig");
const theme = @import("../theme.zig");
const color = @import("../tokens/layer.zig").color;
const Elevation = @import("../tokens/elevation.zig").Level;

pub const Dialog = struct {
    pub const Result = enum { none, confirm, dismiss };
    title: []const u8,
    body: []const u8,
    confirm: content.TextAction,
    cancel: ?content.TextAction = null,
    icon: ?control.Icon = null,
    full_screen: bool = false,
    width: f32 = 360,
    dismiss_on_outside: bool = true,
};

pub fn dialog(src: control.Source, config: Dialog, opts: dvui.Options) Dialog.Result {
    const screen = Popup.viewport(opts);
    const available = @max(1, screen.w - 48);
    const width = if (config.full_screen) screen.w else @min(available, std.math.clamp(config.width, 280, 560));
    const inset: f32 = if (config.full_screen) 16 else 24;
    const body = content.Paragraph{ .value = config.body, .width = @max(1, width - 2 * inset) };
    const title_y: f32 = if (config.icon == null) 24 else 64;
    const body_y = if (config.full_screen) 72 else title_y + 48;
    const cancel_width = if (config.cancel) |action| action.width() + 8 else 0;
    const stacked = cancel_width + config.confirm.width() > body.width;
    const footer: f32 = if (stacked) 136 else 88;
    const height = if (config.full_screen) screen.h else @min(screen.h - 48, body_y + body.height() + footer);
    const rect = dvui.Rect{
        .x = screen.x + (screen.w - width) / 2,
        .y = screen.y + (screen.h - height) / 2,
        .w = width,
        .h = height,
    };
    const defaults = dvui.Options{ .role = .dialog, .label = .{ .text = config.title } };
    var popup: Popup = undefined;
    popup.init(src, rect, !config.full_screen, defaults.override(opts));
    var result: Dialog.Result = .none;
    defer popup.deinit(result != .none);
    const rs = popup.window.data().contentRectScale();
    const c = theme.currentTheme().colors;
    if (config.full_screen) {
        control.fill(rs, 0, color(c.surface));
        const title = rs.rectToRectScale(.{ .x = 56, .w = width - config.confirm.width() - 72, .h = 56 });
        content.label(title, .title_large, config.title, c.on_surface, false);
        if (config.confirm.draw(@src(), width - config.confirm.width() - 12, 8)) result = .confirm;
        const close = content.IconAction{ .icon = .{ .name = "Close", .tvg = dvui.entypo.cross } };
        if (close.draw(@src(), 0, 4, 4, c.on_surface)) result = .dismiss;
    } else {
        Elevation.three.shadow(rs, 28, c.shadow);
        control.fill(rs, 28, color(c.surface_container_high));
        if (config.icon) |glyph| {
            const icon = rs.rectToRectScale(.{ .x = width / 2 - 12, .y = 24, .w = 24, .h = 24 });
            control.icon(icon, glyph, color(c.secondary));
        }
        const title = rs.rectToRectScale(.{ .x = inset, .y = title_y, .w = body.width, .h = 32 });
        content.label(title, .headline_small, config.title, c.on_surface, config.icon != null);
        const x = width - inset - config.confirm.width();
        const y = height - 64;
        if (config.confirm.draw(@src(), x, y)) result = .confirm;
        if (config.cancel) |cancel| {
            const left = if (stacked) width - inset - cancel.width() else x - cancel_width;
            if (cancel.draw(@src(), left, if (stacked) y - 48 else y)) result = .dismiss;
        }
    }
    const room = height - body_y - (if (config.full_screen) @as(f32, 16) else footer);
    const body_rect = dvui.Rect{ .x = inset, .y = body_y, .w = body.width, .h = @max(0, room) };
    if (room < body.height()) {
        const scroll = dvui.scrollArea(@src(), .{}, .{ .rect = body_rect, .background = false });
        defer scroll.deinit();
        const narrow = content.Paragraph{ .value = config.body, .width = @max(1, body.width - 16) };
        const bounds = dvui.Rect{ .w = narrow.width, .h = narrow.height() };
        narrow.draw(dvui.parentGet().screenRectScale(bounds), c.on_surface_variant);
        _ = dvui.spacer(@src(), .{ .min_size_content = bounds.size() });
    } else body.draw(rs.rectToRectScale(body_rect), c.on_surface_variant);
    if (popup.dismissed(config.dismiss_on_outside)) result = .dismiss;
    return result;
}

test "dialogs keep focus inside and restore the opener on dismissal" {
    const Scene = struct {
        var open = false;
        var dismiss_on_outside = true;
        var last: Dialog.Result = .none;
        fn frame() !dvui.App.Result {
            if (@import("actions.zig").button(@src(), "Open", .{}, .{ .tag = "open" })) open = true;
            if (open) {
                last = dialog(@src(), .{
                    .title = "Save?",
                    .dismiss_on_outside = dismiss_on_outside,
                    .body = "Save changes to this file?",
                    .confirm = .{ .label_text = "Save", .tag = "save" },
                }, .{});
                open = last == .none;
            }
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    for (0..3) |i| {
        Scene.dismiss_on_outside = i != 0;
        try dvui.testing.settle(Scene.frame);
        try dvui.testing.moveTo("open");
        try dvui.testing.click(.left);
        try dvui.testing.settle(Scene.frame);
        try std.testing.expect(Scene.open);
        try dvui.testing.pressKey(.tab, .none);
        try dvui.testing.settle(Scene.frame);
        try dvui.testing.expectFocused("save");
        switch (i) {
            0 => {
                try dvui.testing.click(.left);
                try dvui.testing.settle(Scene.frame);
                try std.testing.expect(Scene.open);
                try dvui.testing.pressKey(.escape, .none);
            },
            1 => try dvui.testing.click(.left),
            else => try dvui.testing.pressKey(.space, .none),
        }
        try dvui.testing.settle(Scene.frame);
        try std.testing.expectEqual(if (i == 2) Dialog.Result.confirm else Dialog.Result.dismiss, Scene.last);
        try dvui.testing.expectFocused("open");
    }
}
