const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

const width = 312;
const height = 66;
var sheet: Sheet = .{};
var row: usize = 0;
var disabled = false;
const tags = [_][]const u8{ "day", "week", "month" };

fn sample() !dvui.App.Result {
    Sheet.background();
    var items = [_]md3.ConnectedItem{
        .{ .label = "Day", .tag = tags[0] },
        .{ .label = "Week", .tag = tags[1] },
        .{ .label = "Month", .tag = tags[2] },
    };
    if (row >= 3) {
        items[0].icon = .{ .name = "List", .tvg = dvui.entypo.list };
        items[1].icon = .{ .name = "Grid", .tvg = dvui.entypo.grid };
        items[2].icon = .{ .name = "Calendar", .tvg = dvui.entypo.calendar };
        for (&items) |*item| item.icon_only = row >= 4;
    }
    var single: usize = row % 3;
    var multiple = [_]bool{ true, false, true };
    const config = md3.ConnectedButtons{
        .selection = if (row < 3) .{ .single = &single } else .{ .multiple = &multiple },
        .show_check = row < 4,
        .disabled = disabled,
    };
    _ = md3.connectedButtons(@src(), &items, config, .{ .gravity_x = 0.5, .gravity_y = 0.5 });
    return .ok;
}

fn draw() !dvui.App.Result {
    try sheet.draw();
    Sheet.header(width);
    return .ok;
}

pub fn render() !void {
    const size = dvui.Size{ .w = width * 5, .h = 32 + height * 6 };
    var t = try dvui.testing.init(.{ .window_size = size });
    defer t.deinit();
    const rect = dvui.Rect.Physical{ .x = (size.w - width) / 2, .y = (size.h - height) / 2, .w = width, .h = height };
    inline for (Sheet.themes) |preset| {
        md3.setTheme(preset.theme());
        sheet = .{};
        defer sheet.deinit();
        for (0..6) |i| {
            row = i;
            const index = i % tags.len;
            const y = 32 + @as(f32, @floatFromInt(i)) * height;
            for (Sheet.states, 0..) |state, j| {
                disabled = state == .disabled;
                const target = if (state == .focused) tags[0] else tags[index];
                try Sheet.interact(sample, target, state);
                if (state == .focused) {
                    for (0..index) |_| {
                        try dvui.testing.pressKey(.tab, .none);
                        try dvui.testing.settle(sample);
                    }
                    try dvui.testing.expectFocused(tags[index]);
                }
                try sheet.capture(sample, rect, @as(f32, @floatFromInt(j)) * width, y);
                if (state == .pressed) {
                    _ = try t.window.addEventMouseButton(.left, .release);
                    try dvui.testing.settle(sample);
                }
            }
        }
        try t.snapshot(@src(), draw, .{ .path = "segments-" ++ @tagName(preset) });
    }
}
