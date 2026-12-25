const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

pub const count = 14;

pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
    switch (index) {
        0...5 => {
            const values = [_]md3.CheckState{ .unchecked, .checked, .indeterminate };
            var value = values[index % 3];
            _ = md3.checkbox(@src(), &value, .{ .disabled = disabled, .invalid = index >= 3 }, opts);
        },
        6, 7 => _ = md3.radioButton(@src(), index == 7, .{ .disabled = disabled }, opts),
        8, 9 => {
            var value = index == 9;
            _ = md3.switchButton(@src(), &value, .{ .disabled = disabled }, opts);
        },
        10, 11 => {
            var value = index == 11;
            _ = md3.switchButton(@src(), &value, .{ .disabled = disabled, .icons = .checked }, opts);
        },
        else => {
            var value = index == 13;
            _ = md3.switchButton(@src(), &value, .{ .disabled = disabled, .icons = .both }, opts);
        },
    }
}

pub fn render() !void {
    try Sheet.grid("selection", @This(), 104, 60);
}
