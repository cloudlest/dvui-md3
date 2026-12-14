const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

pub const count = 3;

pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
    const target = md3.TitleBar.Caption{ .tag = "target", .disabled = disabled };
    var config = md3.TitleBar{ .icon = .{ .name = "Editor", .tvg = dvui.entypo.layers } };
    switch (index) {
        0 => config.minimize = target,
        1 => {
            config.maximized = true;
            config.controls = .left;
            config.divider = true;
            config.close = target;
        },
        2 => {
            config.active = false;
            config.minimize.visible = false;
            config.maximize = target;
            config.title_alignment = .center;
        },
        else => unreachable,
    }
    var options = opts;
    options.tag = null;
    options.expand = .none;
    options.min_size_content = .{ .w = 320, .h = 48 };
    _ = md3.titleBar(@src(), "Editor", config, options);
}

pub fn render() !void {
    try Sheet.grid("title-bars", @This(), 336, 64);
}
