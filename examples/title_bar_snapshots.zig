const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

pub const count = 6;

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
        3 => {
            config.icon = null;
            config.minimize = target;
        },
        4 => {
            config.show_title = false;
            config.icon = null;
            config.minimize.visible = false;
            config.maximize.visible = false;
            config.close.visible = false;
            config.leading_width = 80;
            config.center_width = 88;
            config.trailing_width = 48;
        },
        5 => {
            config.minimize = target;
            config.minimize.glyph = .{ .name = "Down", .tvg = dvui.entypo.chevron_down };
        },
        else => unreachable,
    }
    var options = opts;
    options.tag = null;
    options.expand = .none;
    options.min_size_content = .{ .w = 320, .h = 48 };
    if (index == 5) options.min_size_content.?.w = 120;
    const title = if (index == 3) "Édition à Málaga • résumé de voyage" else "Editor";
    const bar = md3.titleBarBegin(@src(), title, config, options);
    if (index == 4) {
        {
            const slot = bar.leading();
            defer slot.deinit();
            _ = md3.button(@src(), "File", .{ .style = .text, .disabled = disabled }, .{ .tag = "target", .gravity_x = 0.5 });
        }
        {
            const slot = bar.center();
            defer slot.deinit();
            dvui.labelNoFmt(@src(), "Untitled", .{}, .{ .gravity_x = 0.5, .gravity_y = 0.5 });
        }
        {
            const slot = bar.trailing();
            defer slot.deinit();
            _ = md3.iconButton(@src(), .{ .name = "Save", .tvg = dvui.entypo.save }, .{}, .{});
        }
    }
    _ = bar.end();
}

pub fn render() !void {
    try Sheet.grid("title-bars", @This(), 336, 64);
}
