pub const dvui = @import("dvui");

test "headless DVUI window" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try @import("std").testing.expect(t.window == dvui.currentWindow());
}

pub const space = @import("color/space.zig");
pub const Cam16 = @import("color/Cam16.zig");
pub const Hct = @import("color/Hct.zig");

test {
    _ = Hct;
}
