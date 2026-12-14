const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

const Menus = struct {
    pub const count = 3;
    pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
        const icon = md3.Icon{ .name = "Mail", .tvg = dvui.entypo.mail };
        const items = [_]md3.MenuItem{
            .{
                .label = "Inbox",
                .supporting = if (index == 2) "Unread messages" else null,
                .icon = if (index == 0) null else icon,
                .tag = "target",
                .disabled = disabled,
            },
            .{ .label = "Starred", .icon = if (index == 0) null else .{ .name = "Saved", .tvg = dvui.entypo.star } },
        };
        const center = dvui.windowRectPixels().center();
        const config = md3.Menu{
            .anchor = .{ .x = center.x - 104, .y = center.y - 72 },
            .selected = if (index == 0) null else index % 2,
            .min_width = 208,
        };
        _ = md3.menu(@src(), &items, config, .{ .id_extra = opts.id_extra });
    }
};

const Dropdowns = struct {
    pub const count = 4;
    pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
        var selected = index % 2;
        const config = md3.Dropdown{ .style = if (index < 2) .filled else .outlined, .disabled = disabled };
        _ = md3.dropdown(@src(), &.{.{ .label = "Inbox" }}, &selected, config, opts);
    }
};

pub fn render() !void {
    try Sheet.grid("menus", Menus, 236, 176);
    try Sheet.grid("dropdowns", Dropdowns, 224, 76);
}
