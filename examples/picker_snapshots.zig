const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

var chosen_date: ?md3.Date = .{ .year = 2026, .month = 12, .day = 18 };
var field_filled: ?md3.Date = .{ .year = 2026, .month = 12, .day = 25 };
var field_outlined: ?md3.Date = null;
var time_12: md3.Time = .{ .hour = 14, .minute = 35 };
var time_24: md3.Time = .{ .hour = 21, .minute = 15 };

fn frame() !dvui.App.Result {
    Sheet.background();

    const root = dvui.box(@src(), .{ .dir = .horizontal }, .{
        .expand = .both,
        .padding = .all(20),
    });
    defer root.deinit();

    {
        const col1 = dvui.box(@src(), .{ .dir = .vertical }, .{});
        defer col1.deinit();

        _ = md3.dateField(@src(), &field_filled, .{
            .style = .filled,
            .label = "Launch date",
            .supporting = "YYYY-MM-DD",
        }, .{ .min_size_content = .{ .w = 328, .h = 76 } });

        _ = dvui.spacer(@src(), .{ .min_size_content = .{ .h = 12 } });

        _ = md3.dateField(@src(), &field_outlined, .{
            .style = .outlined,
            .label = "Milestone deadline",
        }, .{ .min_size_content = .{ .w = 328, .h = 56 } });

        _ = dvui.spacer(@src(), .{ .min_size_content = .{ .h = 16 } });

        _ = md3.datePickerDocked(@src(), &chosen_date, .{
            .today = .{ .year = 2026, .month = 12, .day = 25 },
            .clearable = true,
        }, .{});
    }

    _ = dvui.spacer(@src(), .{ .min_size_content = .{ .w = 20 } });

    _ = md3.timePickerDial(@src(), &time_12, .{
        .title = "Select time (12-hour)",
        .use_24h = false,
        .clearable = true,
    }, .{});

    _ = dvui.spacer(@src(), .{ .min_size_content = .{ .w = 20 } });

    _ = md3.timePickerDial(@src(), &time_24, .{
        .title = "Select time (24-hour)",
        .use_24h = true,
    }, .{});

    return .ok;
}

pub fn render() !void {
    const size = dvui.Size{ .w = 1064, .h = 628 };
    inline for (Sheet.themes) |preset| {
        var t = try dvui.testing.init(.{ .window_size = size });
        defer t.deinit();
        md3.setTheme(preset.theme());
        chosen_date = .{ .year = 2026, .month = 12, .day = 18 };
        field_filled = .{ .year = 2026, .month = 12, .day = 25 };
        field_outlined = null;
        time_12 = .{ .hour = 14, .minute = 35 };
        time_24 = .{ .hour = 21, .minute = 15 };
        try dvui.testing.settle(frame);
        try t.snapshot(@src(), frame, .{ .path = "pickers-" ++ @tagName(preset) });
    }
}
