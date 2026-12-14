const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

pub const count = 12;

pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
    const row = index % 6;
    var items = [_]md3.Destination{
        .{ .label = "Mail", .tag = "target" },
        .{ .label = "Chat" },
    };
    if (row > 1) {
        items[0].icon = .{ .name = "Mail", .tvg = dvui.entypo.mail };
        items[1].icon = .{ .name = "Chat", .tvg = dvui.entypo.chat };
    }
    const config = md3.Tabs{
        .disabled = disabled,
        .style = if (index < 6) .primary else .secondary,
        .icon_only = row >= 4,
    };
    var selected = index % 2;
    var options = opts;
    options.tag = null;
    options.min_size_content = .{ .w = 224, .h = if (index == 2 or index == 3) 64 else 48 };
    _ = md3.tabs(@src(), &items, &selected, config, options);
}

pub fn render() !void {
    try Sheet.grid("tabs", @This(), 248, 76);
}
