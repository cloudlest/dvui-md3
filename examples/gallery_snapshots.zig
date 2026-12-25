const std = @import("std");
const md3 = @import("md3");
const dvui = md3.dvui;
const Showcase = @import("Showcase.zig");
var gallery: Showcase = .{};
var state: Showcase.WindowState = .{};
var last_action: md3.TitleBar.Action = .none;
var title_bar: md3.TitleBar.Result = undefined;

fn frame() !dvui.App.Result {
    dvui.cursorSet(.arrow);
    title_bar = gallery.draw(state).?;
    if (title_bar.action != .none) last_action = title_bar.action;
    switch (title_bar.action) {
        .maximize => state.maximized = true,
        .restore => state.maximized = false,
        else => {},
    }
    return .ok;
}

fn click(tag: []const u8) !void {
    try dvui.testing.moveTo(tag);
    try dvui.testing.click(.left);
    try dvui.testing.settle(frame);
}

pub fn render() !void {
    var t = try dvui.testing.init(.{ .window_size = Showcase.size });
    defer t.deinit();
    const previous = dvui.reduce_motion;
    defer dvui.reduce_motion = previous;
    dvui.reduce_motion = true;
    gallery = .{};
    state = .{};
    last_action = .none;
    try dvui.testing.settle(frame);
    inline for (.{ "Actions", "Surfaces", "Selection", "Fields", "Navigation", "Feedback", "Tokens", "Pickers" }, 0..) |name, i| {
        try click(name);
        try std.testing.expectEqual(i, gallery.page);
        if (i == 1) try click("teal");
        if (i == 2 or i == 4) try click("dark");
        if (i == 3) try click("high");
        if (i == 4) try click("medium");
        if (i == 5) try click("standard");
        try std.testing.expectEqual(i == 2 or i == 3, md3.currentTheme().dark);
        if (i == 2) try click("window-maximize");
        if (i == 4) try click("window-restore");
        try std.testing.expectEqual(i == 2 or i == 3, state.maximized);
        try t.snapshot(@src(), frame, .{ .path = "gallery-" ++ name });
    }
    try click("Tokens");
    try click("window-minimize");
    try std.testing.expectEqual(.minimize, last_action);
    try click("window-close");
    try std.testing.expectEqual(.close, last_action);
    try click("window-settings");
    try std.testing.expect(gallery.settings_open);
    try click("controls-left");
    try std.testing.expect(gallery.controls_left);
    try std.testing.expect(gallery.rounded_corners);
    try click("window-settings");
    try click("rounded-corners");
    try std.testing.expect(!gallery.rounded_corners);
    try std.testing.expect(gallery.controls_left);
    try click("window-settings");
    try click("rounded-corners");
    try std.testing.expect(gallery.rounded_corners);
    const close = try dvui.testing.tagGet("window-close");
    try std.testing.expect(close.rect.x < 48);
    try dvui.testing.moveTo("window-close");
    try dvui.testing.settle(frame);
    try std.testing.expect(!title_bar.draggableAt(t.window.mouse_pt));
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 380, .y = 24 } });
    try dvui.testing.settle(frame);
    try std.testing.expect(title_bar.draggableAt(t.window.mouse_pt));
    try std.testing.expectEqual(0x008675, gallery.appearance.seed);
    try click("Red");
    try std.testing.expect(gallery.appearance.seed > 0x00ffff);
    try std.testing.expectEqual(gallery.appearance.seed, gallery.applied.?.seed);
    try click("seed");
    try dvui.testing.pressKey(.a, .lcontrol);
    try dvui.testing.settle(frame);
    try dvui.testing.writeText("b34600");
    try dvui.testing.settle(frame);
    try std.testing.expectEqual(0xb34600, gallery.applied.?.seed);
    try click("bookmark");
    try std.testing.expect(!gallery.bookmarked);
    try click("disabled");
    try click("bookmark");
    try std.testing.expect(!gallery.bookmarked);
    try click("disabled");
    try click("Selection");
    try click("icons-only");
    try std.testing.expectEqual(2, gallery.segment_style);
    try click("Feedback");
    try click("dialog");
    try click("save");
    try std.testing.expectEqualStrings("Draft saved", gallery.notice.?);
    try click("Navigation");
    try click("text-only");
    try std.testing.expectEqual(1, gallery.tab_style);
    try click("drawer");
    try std.testing.expect(gallery.drawer_open);
    try dvui.testing.pressKey(.escape, .none);
    try dvui.testing.settle(frame);
    try std.testing.expect(!gallery.drawer_open);
}

test "gallery title stays fixed while the component canvas scrolls" {
    var t = try dvui.testing.init(.{ .window_size = .{ .w = 620, .h = 460 } });
    defer t.deinit();
    gallery = .{};
    state = .{};
    last_action = .none;
    try dvui.testing.settle(frame);
    const title = (try dvui.testing.tagGet("title-bar")).rect;
    const before = (try dvui.testing.tagGet("Actions")).rect;
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 250, .y = 260 } });
    _ = try t.window.addEventMouseWheel(-100, .vertical, null);
    try dvui.testing.settle(frame);
    try std.testing.expect((try dvui.testing.tagGet("Actions")).rect.y < before.y);
    try std.testing.expectEqual(title, (try dvui.testing.tagGet("title-bar")).rect);
    try click("window-minimize");
    try std.testing.expectEqual(.minimize, last_action);
}

test "gallery with system decorations omits custom window controls" {
    var t = try dvui.testing.init(.{ .window_size = Showcase.size });
    defer t.deinit();
    dvui.cursorSet(.arrow);
    gallery = .{};
    try std.testing.expect(gallery.draw(null) == null);
    try std.testing.expect(dvui.tagGet("title-bar") == null);
    try std.testing.expect(dvui.tagGet("window-close") == null);
}

test "gallery keeps its title bar when window shaping is unavailable" {
    var t = try dvui.testing.init(.{ .window_size = Showcase.size });
    defer t.deinit();
    gallery = .{};
    state = .{ .can_round = false };
    try dvui.testing.settle(frame);
    try click("window-settings");
    try click("rounded-corners");
    try std.testing.expect(gallery.settings_open);
    try click("controls-left");
    try std.testing.expect(gallery.controls_left);
    try click("window-maximize");
    try std.testing.expect(state.maximized);
}

test {
    _ = @import("gallery.zig");
}
