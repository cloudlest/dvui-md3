const std = @import("std");
const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

const plus = md3.Icon{ .name = "Add", .tvg = dvui.entypo.plus };
const heart = md3.Icon{ .name = "Favorite", .tvg = dvui.entypo.heart };
const outline_heart = md3.Icon{ .name = "Favorite", .tvg = dvui.entypo.heart_outlined };
const edit = md3.Icon{ .name = "Edit", .tvg = dvui.entypo.pencil };

const Row = union(enum) {
    button: md3.Button.Style,
    icon: md3.IconButton.Style,
    selected: md3.IconButton.Style,
    unselected: md3.IconButton.Style,
    fab: md3.Fab.Size,
    extended: md3.Fab.Style,

    fn height(self: Row) f32 {
        return switch (self) {
            .fab => |size| if (size == .large) 132 else 90,
            .extended => 90,
            else => 60,
        };
    }
};

const rows = [_]Row{
    .{ .button = .filled },
    .{ .button = .tonal },
    .{ .button = .elevated },
    .{ .button = .outlined },
    .{ .button = .text },
    .{ .icon = .standard },
    .{ .icon = .filled },
    .{ .icon = .tonal },
    .{ .icon = .outlined },
    .{ .unselected = .standard },
    .{ .unselected = .filled },
    .{ .unselected = .tonal },
    .{ .unselected = .outlined },
    .{ .selected = .standard },
    .{ .selected = .filled },
    .{ .selected = .tonal },
    .{ .selected = .outlined },
    .{ .fab = .small },
    .{ .fab = .regular },
    .{ .fab = .large },
    .{ .extended = .primary },
    .{ .extended = .secondary },
    .{ .extended = .tertiary },
    .{ .extended = .surface },
};
const width = 168;
var row: Row = undefined;
var disabled: bool = false;
var sheet: Sheet = .{};

fn sample() !dvui.App.Result {
    Sheet.background();
    const opts = dvui.Options{ .tag = "target", .gravity_x = 0.5, .gravity_y = 0.5 };
    switch (row) {
        .button => |style| {
            const button = md3.Button{
                .style = style,
                .disabled = disabled,
                .icon = if (style == .filled or style == .text) plus else null,
            };
            _ = md3.button(@src(), @tagName(style), button, opts);
        },
        .icon, .selected, .unselected => |style| {
            const config = md3.IconButton{
                .style = style,
                .disabled = disabled,
                .selected = if (row == .icon) null else row == .selected,
            };
            const glyph = if (row == .icon) plus else if (row == .selected) heart else outline_heart;
            _ = md3.iconButton(@src(), glyph, config, opts);
        },
        .fab => |size| _ = md3.fab(@src(), plus, .{ .size = size, .disabled = disabled }, opts),
        .extended => |style| _ = md3.extendedFab(@src(), "Compose", edit, .{ .style = style, .disabled = disabled }, opts),
    }
    return .ok;
}

fn draw() !dvui.App.Result {
    try sheet.draw();
    Sheet.header(width);
    return .ok;
}

pub fn render() !void {
    var height: f32 = 32;
    for (rows) |item| height += item.height();
    const size = dvui.Size{ .w = width * Sheet.states.len, .h = height };
    var t = try dvui.testing.init(.{ .window_size = size });
    defer t.deinit();
    inline for (Sheet.themes) |preset| {
        md3.setTheme(preset.theme());
        sheet = .{};
        defer sheet.deinit();
        var y: f32 = 32;
        for (rows) |item| {
            row = item;
            const h = item.height();
            const rect = dvui.Rect.Physical{ .x = (size.w - width) / 2, .y = (height - h) / 2, .w = width, .h = h };
            for (Sheet.states, 0..) |state, i| {
                disabled = state == .disabled;
                try sheet.record(sample, state, rect, @as(f32, @floatFromInt(i)) * width, y);
            }
            y += h;
        }
        try t.snapshot(@src(), draw, .{ .path = "actions-" ++ @tagName(preset) });
    }
}
