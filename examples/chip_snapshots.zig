const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

const calendar = md3.Icon{ .name = "Calendar", .tvg = dvui.entypo.calendar };
const person = md3.Icon{ .name = "Person", .tvg = dvui.entypo.user };
const star = md3.Icon{ .name = "Star", .tvg = dvui.entypo.star };
const expand = md3.Icon{ .name = "Expand", .tvg = dvui.entypo.chevron_down };
const Row = struct { label: []const u8, config: md3.Chip };
const rows = [_]Row{
    .{ .label = "Schedule", .config = .{ .leading = calendar } },
    .{ .label = "Schedule", .config = .{ .elevated = true } },
    .{ .label = "Nearby", .config = .{ .style = .filter } },
    .{ .label = "Nearby", .config = .{ .style = .filter, .selected = true } },
    .{ .label = "Rating", .config = .{ .style = .filter, .elevated = true, .leading = star, .trailing = expand } },
    .{ .label = "Rating", .config = .{ .style = .filter, .elevated = true, .selected = true, .trailing = expand } },
    .{ .label = "Avery", .config = .{ .style = .input, .leading = person } },
    .{ .label = "Avery", .config = .{ .style = .input, .selected = true, .leading = person } },
    .{ .label = "Avery", .config = .{ .style = .input, .removable = true, .leading = person, .avatar = true } },
    .{ .label = "Avery", .config = .{ .style = .input, .removable = true, .selected = true } },
    .{ .label = "Try again", .config = .{ .style = .suggestion } },
    .{ .label = "Favorites", .config = .{ .style = .suggestion, .leading = star, .elevated = true } },
};
const width = 156;
const height = 64;
var sheet: Sheet = .{};
var row: Row = undefined;
var close = false;

fn sample() !dvui.App.Result {
    Sheet.background();
    const opts = dvui.Options{
        .gravity_x = 0.5,
        .gravity_y = 0.5,
        .tag = if (close) "body" else "target",
    };
    row.config.remove_tag = if (close) "target" else "close";
    _ = md3.chip(@src(), row.label, row.config, opts);
    return .ok;
}

fn draw() !dvui.App.Result {
    try sheet.draw();
    Sheet.header(width);
    const centered = dvui.LabelWidget.InitOptions{ .align_x = 0.5, .align_y = 0.5 };
    dvui.labelNoFmt(@src(), "dragged", centered, .{
        .font = md3.typography.Role.label_medium.font(),
        .rect = .{ .x = width * 5, .w = width, .h = 32 },
    });
    return .ok;
}

pub fn render() !void {
    const size = dvui.Size{ .w = width * 6, .h = 32 + height * (rows.len + 1) };
    var t = try dvui.testing.init(.{ .window_size = size });
    defer t.deinit();
    const rect = dvui.Rect.Physical{ .x = (size.w - width) / 2, .y = (size.h - height) / 2, .w = width, .h = height };
    inline for (Sheet.themes) |preset| {
        md3.setTheme(preset.theme());
        sheet = .{};
        defer sheet.deinit();
        for (0..rows.len + 1) |i| {
            close = i == rows.len;
            row = rows[if (close) 8 else i];
            const y = 32 + @as(f32, @floatFromInt(i)) * height;
            for (Sheet.states, 0..) |state, j| {
                row.config.disabled = state == .disabled;
                const x = @as(f32, @floatFromInt(j)) * width;
                if (close and state == .focused) {
                    try Sheet.interact(sample, "body", .focused);
                    try dvui.testing.pressKey(.tab, .none);
                    try dvui.testing.settle(sample);
                    try dvui.testing.expectFocused("target");
                    try sheet.capture(sample, rect, x, y);
                } else {
                    try sheet.record(sample, state, rect, x, y);
                }
            }
            if (close) continue;
            row.config.disabled = false;
            try Sheet.interact(sample, "target", .pressed);
            row.config.dragged = true;
            _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = size.w / 2 + 24, .y = size.h / 2 } });
            try dvui.testing.settle(sample);
            try sheet.capture(sample, rect, width * 5, y);
            _ = try t.window.addEventMouseButton(.left, .release);
            try dvui.testing.settle(sample);
        }
        try t.snapshot(@src(), draw, .{ .path = "chips-" ++ @tagName(preset) });
    }
}
