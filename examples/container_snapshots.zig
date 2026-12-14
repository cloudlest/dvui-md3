const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

const width = 168;
const height = 112;
var sheet: Sheet = .{};
var config: md3.Card = .{};

fn sample() !dvui.App.Result {
    Sheet.background();
    const panel = md3.card(@src(), config, .{
        .tag = "target",
        .gravity_x = 0.5,
        .gravity_y = 0.5,
        .min_size_content = .{ .w = 100, .h = 48 },
    });
    defer panel.deinit();
    const title = switch (config.style) {
        .elevated => "Elevated",
        .filled => "Filled",
        .outlined => "Outlined",
    };
    dvui.labelNoFmt(@src(), title, .{}, .{ .padding = .{}, .font = md3.typography.Role.title_medium.font() });
    md3.divider(@src(), .{}, .{ .margin = .{ .y = 4, .h = 4 } });
    dvui.labelNoFmt(@src(), "Project notes", .{}, .{ .padding = .{}, .font = md3.typography.Role.body_small.font() });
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
    inline for (0..6) |i| {
        const level: md3.Elevation = @fromBackingInt(@intCast(i));
        const rect = dvui.Rect{ .x = 18 + i * width, .y = 394, .w = 132, .h = 72 };
        const panel = md3.surface(@src(), .{ .elevation = level, .radius = 12 }, .{ .rect = rect, .id_extra = i });
        defer panel.deinit();
        dvui.label(@src(), "Level {d}", .{i}, .{ .gravity_x = 0.5, .gravity_y = 0.5 });
    }
    md3.divider(@src(), .{ .start = 24, .end = 24 }, .{ .rect = .{ .y = 368 } });
    const vertical = md3.Divider{ .vertical = true, .start = 8, .end = 8 };
    md3.divider(@src(), vertical, .{ .expand = .none, .rect = .{ .x = 504, .y = 380, .w = 1, .h = 100 } });
    return .ok;
}

pub fn render() !void {
    const size = dvui.Size{ .w = width * (Sheet.states.len + 1), .h = 500 };
    var t = try dvui.testing.init(.{ .window_size = size });
    defer t.deinit();
    const rect = dvui.Rect.Physical{ .x = (size.w - width) / 2, .y = (size.h - height) / 2, .w = width, .h = height };
    inline for (Sheet.themes) |preset| {
        md3.setTheme(preset.theme());
        sheet = .{};
        defer sheet.deinit();
        const styles = [_]md3.Card.Style{ .elevated, .filled, .outlined };
        for (styles, 0..) |style, i| {
            const y = 32 + @as(f32, @floatFromInt(i)) * height;
            for (Sheet.states, 0..) |state, j| {
                config = .{ .style = style, .clickable = true, .disabled = state == .disabled };
                try sheet.record(sample, state, rect, @as(f32, @floatFromInt(j)) * width, y);
            }
            config = .{ .style = style, .clickable = true, .dragged = true };
            try Sheet.interact(sample, "target", .pressed);
            _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = size.w / 2 + 24, .y = size.h / 2 } });
            try dvui.testing.settle(sample);
            try sheet.capture(sample, rect, width * 5, y);
            _ = try t.window.addEventMouseButton(.left, .release);
            try dvui.testing.settle(sample);
        }
        try t.snapshot(@src(), draw, .{ .path = "containers-" ++ @tagName(preset) });
    }
}
