const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

var sheet: Sheet = .{};
const width = 164;
const size = dvui.Size{ .w = 5 * width, .h = 292 };

fn moving() !dvui.App.Result {
    Sheet.background();
    md3.linearProgress(@src(), null, .{ .rect = .{ .x = 18, .y = 12, .w = 128 } });
    md3.circularProgress(@src(), null, .{ .rect = .{ .x = 58, .y = 32 } });
    return .ok;
}

fn draw() !dvui.App.Result {
    try sheet.draw();
    const labels = [_]?[]const u8{ null, "1", "12", "99+", "New" };
    for (labels, 0..) |text, i| {
        const x = @as(f32, @floatFromInt(i)) * width;
        const fraction = @as(f32, @floatFromInt(i)) / 4;
        const center = dvui.LabelWidget.InitOptions{ .align_x = 0.5, .align_y = 0.5 };
        const label = dvui.Options{ .id_extra = i, .font = md3.typography.Role.label_medium.font(), .rect = .{ .x = x, .w = width, .h = 32 } };
        const captions = [_][]const u8{ "0%", "25%", "50%", "75%", "100%" };
        dvui.labelNoFmt(@src(), captions[i], center, label);
        md3.linearProgress(@src(), fraction, .{ .id_extra = i, .rect = .{ .x = x + 18, .y = 42, .w = 128 } });
        md3.circularProgress(@src(), fraction, .{ .id_extra = i, .rect = .{ .x = x + 58, .y = 62 } });
        md3.badge(@src(), text, .{ .id_extra = i, .rect = .{ .x = x, .y = 236, .w = width, .h = 44 } });
    }
    return .ok;
}

pub fn render() !void {
    inline for (Sheet.themes) |preset| {
        var t = try dvui.testing.init(.{ .window_size = size });
        defer t.deinit();
        md3.setTheme(preset.theme());
        sheet = .{};
        defer sheet.deinit();
        const cell = dvui.Rect.Physical{ .w = width, .h = 90 };
        _ = try dvui.testing.step(moving);
        for (0..5) |i| {
            for (0..2) |_| _ = try dvui.testing.step(moving);
            try sheet.capture(moving, cell, @as(f32, @floatFromInt(i)) * width, 132);
        }
        try dvui.testing.settle(draw);
        try t.snapshot(@src(), draw, .{ .path = "indicators-" ++ @tagName(preset) });
    }
}
