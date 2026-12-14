const dvui = @import("md3").dvui;
const Showcase = @import("Showcase.zig");

pub const dvui_app: dvui.App = .{
    .config = .{ .options = .{
        .size = Showcase.size,
        .title = "Material 3 for DVUI",
        .app = "dvui-md3",
        .org = "dvui-md3",
    } },
    .frameFn = frame,
};
pub const main = dvui.App.main;
pub const panic = dvui.App.panic;

var gallery: Showcase = .{};

pub fn frame() !dvui.App.Result {
    gallery.draw();
    return .ok;
}
