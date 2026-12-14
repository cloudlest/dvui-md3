const dvui = @import("md3").dvui;

pub const dvui_app: dvui.App = .{
    .config = .{ .options = .{
        .size = .{ .w = 1040, .h = 780 },
        .title = "Material 3",
        .app = "dvui-md3",
        .org = "dvui-md3",
    } },
    .frameFn = frame,
};
pub const main = dvui.App.main;
pub const panic = dvui.App.panic;

pub fn frame() !dvui.App.Result {
    dvui.windowRectPixels().fill(.{}, .{ .color = .{ .color = .fromHex("FFF7FF") } });
    dvui.labelNoFmt(@src(), "Material 3", .{}, .{ .gravity_x = 0.5, .gravity_y = 0.5 });
    return .ok;
}
