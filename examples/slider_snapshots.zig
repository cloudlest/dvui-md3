const std = @import("std");
const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

const positions = [_]f32{ 35, 0, 50, 100, 75 };
const width = 212;
const height = 120;
var sheet: Sheet = .{};
var config: md3.Slider = .{};
var value: f32 = 0;

fn sample() !dvui.App.Result {
    Sheet.background();
    _ = md3.slider(@src(), &value, config, .{ .tag = "target", .gravity_x = 0.5, .gravity_y = 0.5 });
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
    const size = dvui.Size{ .w = width * 6, .h = 32 + height * positions.len };
    var t = try dvui.testing.init(.{ .window_size = size });
    defer t.deinit();
    const rect = dvui.Rect.Physical{ .x = (size.w - width) / 2, .y = (size.h - height) / 2, .w = width, .h = height };
    inline for (Sheet.themes) |preset| {
        md3.setTheme(preset.theme());
        sheet = .{};
        defer sheet.deinit();
        for (positions, 0..) |start, i| {
            const y = 32 + @as(f32, @floatFromInt(i)) * height;
            config = .{ .intervals = if (i == 0) 0 else 8, .show_label = i != 4 };
            for (Sheet.states, 0..) |state, j| {
                value = start;
                config.disabled = state == .disabled;
                try sheet.record(sample, state, rect, @as(f32, @floatFromInt(j)) * width, y);
            }
            config.disabled = false;
            try Sheet.interact(sample, "target", .pressed);
            const destination = dvui.Point.Physical{ .x = size.w / 2 + 38, .y = size.h / 2 };
            _ = try t.window.addEventMouseMotion(.{ .pt = destination });
            try dvui.testing.settle(sample);
            try std.testing.expectApproxEqAbs(75, value, 0.01);
            try sheet.capture(sample, rect, 5 * width, y);
            _ = try t.window.addEventMouseButton(.left, .release);
            try dvui.testing.settle(sample);
        }
        try t.snapshot(@src(), draw, .{ .path = "slider-" ++ @tagName(preset) });
    }
}
