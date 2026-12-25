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
        const rect = dvui.Rect{ .x = 18 + i * width, .y = 384, .w = 132, .h = 68 };
        const panel = md3.surface(@src(), .{ .elevation = level, .radius = 12 }, .{ .rect = rect, .id_extra = i });
        defer panel.deinit();
        dvui.label(@src(), "Level {d}", .{i}, .{ .gravity_x = 0.5, .gravity_y = 0.5 });
    }
    md3.divider(@src(), .{ .start = 24, .end = 24 }, .{ .rect = .{ .y = 368 } });

    const list_box = dvui.box(@src(), .{ .dir = .horizontal }, .{
        .rect = .{ .x = 18, .y = 468, .w = width * 6 - 36, .h = 224 },
    });
    defer list_box.deinit();

    {
        const list_col = md3.card(@src(), .{ .style = .outlined }, .{
            .expand = .vertical,
            .min_size_content = .{ .w = 340 },
            .padding = .{ .x = 0, .y = 8, .w = 0, .h = 8 },
        });
        defer list_col.deinit();

        _ = md3.listItem(@src(), .{
            .headline = "Design tokens",
            .leading = .{ .icon = .{ .name = "Palette", .tvg = dvui.entypo.palette } },
            .trailing = .{ .text = "v2025" },
            .divider_below = true,
        }, .{});
        _ = md3.listItem(@src(), .{
            .headline = "Spatial spring curves",
            .supporting = "Fast, default, and slow analytical springs",
            .leading = .{ .avatar_text = "MS" },
            .selected = true,
            .divider_below = true,
        }, .{});
        _ = md3.listItem(@src(), .{
            .overline = "EXPRESSIVE",
            .headline = "Decorative shapes",
            .supporting = "35 polar-aligned morphable polygons",
            .leading = .{ .shape_badge = .{ .kind = .sunny, .text = "35" } },
            .trailing = .{ .icon = .{ .name = "Next", .tvg = dvui.entypo.chevron_right } },
        }, .{});
    }

    _ = dvui.spacer(@src(), .{ .min_size_content = .{ .w = 16 } });

    var side_open = true;
    if (md3.sideSheetBegin(@src(), &side_open, .{
        .headline = "Inspector",
        .modal = false,
        .width = 280,
        .header_divider = true,
    }, .{})) |side| {
        defer side.end();
        _ = md3.listItem(@src(), .{
            .headline = "Contrast level",
            .supporting = "Standard (4.5:1)",
        }, .{});
    }

    _ = dvui.spacer(@src(), .{ .min_size_content = .{ .w = 16 } });

    var bottom_open = true;
    if (md3.bottomSheetBegin(@src(), &bottom_open, .{
        .modal = false,
        .height = 196,
        .max_width = 300,
        .title = "Quick share",
    }, .{})) |sheet_frame| {
        defer sheet_frame.end();
        _ = md3.listItem(@src(), .{
            .headline = "Copy prototype link",
            .leading = .{ .icon = .{ .name = "Link", .tvg = dvui.entypo.link } },
        }, .{});
    }

    return .ok;
}

pub fn render() !void {
    const size = dvui.Size{ .w = width * (Sheet.states.len + 1), .h = 708 };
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
        try dvui.testing.settle(draw);
        try t.snapshot(@src(), draw, .{ .path = "containers-" ++ @tagName(preset) });
    }
}
