const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const content = @import("content.zig");
const control = @import("control.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const Elevation = @import("../tokens/elevation.zig").Level;
const Role = @import("../tokens/typography.zig").Role;

pub const TopAppBar = struct {
    pub const Style = enum {
        small,
        centered,
        medium,
        large,

        pub fn height(self: Style) f32 {
            return switch (self) {
                .small, .centered => 64,
                .medium => 112,
                .large => 152,
            };
        }
    };
    pub const Result = union(enum) { none, leading, trailing: usize };

    style: Style = .small,
    leading: ?content.IconAction = null,
    trailing: []const content.IconAction = &.{},
    scrolled: bool = false,
};

pub fn topAppBar(src: control.Source, title: []const u8, config: TopAppBar, opts: dvui.Options) TopAppBar.Result {
    const c = theme.currentTheme().colors;
    const height = config.style.height();
    const defaults = dvui.Options{
        .name = "Top app bar",
        .role = .toolbar,
        .label = .{ .text = title },
        .expand = .horizontal,
        .min_size_content = .{ .w = 240, .h = height },
    };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(opts));
    defer box.deinit();

    const rs = box.data().contentRectScale();
    const width = rs.r.w / rs.s;
    const amount = std.math.clamp(motion.transitionFast(box.data().id, "scroll", if (config.scrolled) 1 else 0), 0, 1);
    if (config.scrolled) Elevation.two.shadow(rs, 0, c.shadow);
    control.fill(rs, 0, layer.color(layer.blend(c.surface, c.surface_container, amount)));

    var result: TopAppBar.Result = .none;
    if (config.leading) |action| {
        if (action.draw(@src(), 0, 4, 8, c.on_surface)) result = .leading;
    }
    const right = width - 4 - 48 * @as(f32, @floatFromInt(config.trailing.len));
    for (config.trailing, 0..) |action, i| {
        const x = right + 48 * @as(f32, @floatFromInt(i));
        if (action.draw(@src(), i, x, 8, c.on_surface_variant)) result = .{ .trailing = i };
    }

    const left: f32 = if (config.leading != null) 72 else 16;
    const inset = @max(left, width - right + 4);
    const title_rect: dvui.Rect = switch (config.style) {
        .small => .{ .x = left, .w = right - left - 4, .h = 64 },
        .centered => .{ .x = inset, .w = width - 2 * inset, .h = 64 },
        .medium => .{ .x = 16, .y = 56, .w = width - 32, .h = 32 },
        .large => .{ .x = 16, .y = 88, .w = width - 32, .h = 36 },
    };
    const role: Role = switch (config.style) {
        .small, .centered => .title_large,
        .medium => .headline_small,
        .large => .headline_medium,
    };
    content.label(rs.rectToRectScale(title_rect), role, title, c.on_surface, config.style == .centered);
    return result;
}

test "toolbar reports which action fired" {
    const Scene = struct {
        var last: TopAppBar.Result = .none;
        fn frame() !dvui.App.Result {
            const result = topAppBar(@src(), "Inbox", .{
                .leading = .{ .icon = .{ .name = "Menu", .tvg = dvui.entypo.menu }, .tag = "menu" },
                .trailing = &.{.{ .icon = .{ .name = "More", .tvg = dvui.entypo.dots_three_vertical }, .tag = "more" }},
            }, .{});
            if (result != .none) last = result;
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.moveTo("menu");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(Scene.last == .leading);
    try dvui.testing.moveTo("more");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(0, Scene.last.trailing);
}
