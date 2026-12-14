const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

pub const count = 12;

pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
    switch (index) {
        0...5 => {
            const values = [_]md3.CheckState{ .unchecked, .checked, .indeterminate };
            var value = values[index % 3];
            _ = md3.checkbox(@src(), &value, .{ .disabled = disabled, .invalid = index >= 3 }, opts);
        },
        6, 7 => _ = md3.radioButton(@src(), index == 7, .{ .disabled = disabled }, opts),
        else => {
            var value = index % 2 == 1;
            const with_icons = index >= 10;
            const config = md3.Switch{
                .disabled = disabled,
                .on_icon = if (with_icons) .{ .name = "On", .tvg = dvui.entypo.check } else null,
                .off_icon = if (with_icons) .{ .name = "Off", .tvg = dvui.entypo.cross } else null,
            };
            _ = md3.switchButton(@src(), &value, config, opts);
        },
    }
}

pub fn render() !void {
    try Sheet.grid("selection", @This(), 104, 60);
}
