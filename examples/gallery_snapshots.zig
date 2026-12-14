const std = @import("std");
const md3 = @import("md3");
const dvui = md3.dvui;
const Showcase = @import("Showcase.zig");
var gallery: Showcase = .{};

fn frame() !dvui.App.Result {
    dvui.cursorSet(.arrow);
    gallery.draw();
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
    try dvui.testing.settle(frame);
    inline for (.{ "Actions", "Surfaces", "Selection", "Fields", "Navigation", "Feedback", "Tokens" }, 0..) |name, i| {
        try click(name);
        try std.testing.expectEqual(i, gallery.page);
        if (i == 1) try click("teal");
        if (i == 2 or i == 4) try click("dark");
        if (i == 3) try click("high");
        if (i == 4) try click("medium");
        if (i == 5) try click("standard");
        try std.testing.expectEqual(i == 2 or i == 3, md3.currentTheme().dark);
        try t.snapshot(@src(), frame, .{ .path = "gallery-" ++ name });
    }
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
