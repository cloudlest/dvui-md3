const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

var sheet: Sheet = .{};
const width = 164;
const size = dvui.Size{ .w = 5 * width, .h = 420 };

fn moving() !dvui.App.Result {
    Sheet.background();
    md3.linearProgress(@src(), null, .{ .rect = .{ .x = 18, .y = 8, .w = 128 } });
    md3.wavyLinearProgress(@src(), 0.65, .{}, .{ .rect = .{ .x = 18, .y = 22, .w = 128 } });
    md3.circularProgress(@src(), null, .{ .rect = .{ .x = 24, .y = 44 } });
    md3.loadingIndicator(@src(), .{ .contained = true }, .{ .rect = .{ .x = 88, .y = 44 } });
    md3.loadingIndicator(@src(), .{ .size = 38, .contained = false }, .{ .rect = .{ .x = 63, .y = 98 } });
    return .ok;
}

fn draw() !dvui.App.Result {
    try sheet.draw();
    const labels = [_]?[]const u8{ null, "1", "12", "99+", "New" };
    const sample_shapes = [_]md3.shapes.Kind{
        .nine_sided_cookie,
        .sunny,
        .four_leaf_clover,
        .soft_burst,
        .heart,
    };
    for (labels, 0..) |text, i| {
        const x = @as(f32, @floatFromInt(i)) * width;
        const fraction = @as(f32, @floatFromInt(i)) / 4;
        const center = dvui.LabelWidget.InitOptions{ .align_x = 0.5, .align_y = 0.5 };
        const label = dvui.Options{ .id_extra = i, .font = md3.typography.Role.label_medium.font(), .rect = .{ .x = x, .w = width, .h = 32 } };
        const captions = [_][]const u8{ "0%", "25%", "50%", "75%", "100%" };
        dvui.labelNoFmt(@src(), captions[i], center, label);
        md3.linearProgress(@src(), fraction, .{ .id_extra = i, .rect = .{ .x = x + 18, .y = 38, .w = 128 } });
        md3.wavyLinearProgress(@src(), fraction, .{ .animate = false }, .{ .id_extra = i, .rect = .{ .x = x + 18, .y = 52, .w = 128 } });
        md3.circularProgress(@src(), fraction, .{ .id_extra = i, .rect = .{ .x = x + 58, .y = 70 } });
        md3.decorativeShape(@src(), sample_shapes[i], .{ .size = 44 }, .{ .id_extra = i, .rect = .{ .x = x + 60, .y = 304 } });
        md3.badge(@src(), text, .{ .id_extra = i, .rect = .{ .x = x, .y = 360, .w = width, .h = 44 } });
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
        const cell = dvui.Rect.Physical{ .w = width, .h = 144 };
        _ = try dvui.testing.step(moving);
        for (0..5) |i| {
            for (0..8) |_| _ = try dvui.testing.step(moving);
            try sheet.capture(moving, cell, @as(f32, @floatFromInt(i)) * width, 136);
        }
        try dvui.testing.settle(draw);
        try t.snapshot(@src(), draw, .{ .path = "indicators-" ++ @tagName(preset) });
    }
}
