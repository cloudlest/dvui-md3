pub const dvui = @import("dvui");

test "headless DVUI window" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try @import("std").testing.expect(t.window == dvui.currentWindow());
}
