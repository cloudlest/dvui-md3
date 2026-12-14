pub const dvui = @import("dvui");
pub const space = @import("color/space.zig");
pub const Cam16 = @import("color/Cam16.zig");
pub const Hct = @import("color/Hct.zig");
pub const TonalPalette = @import("color/TonalPalette.zig");
pub const DislikeAnalyzer = @import("color/DislikeAnalyzer.zig");
pub const Contrast = @import("color/Contrast.zig");

pub const ColorScheme = @import("color/ColorScheme.zig");
pub const DynamicScheme = @import("color/DynamicScheme.zig");

test {
    _ = DynamicScheme;
    _ = TonalPalette;
    _ = DislikeAnalyzer;
    _ = Contrast;
}

test "headless DVUI window" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try @import("std").testing.expect(t.window == dvui.currentWindow());
}
