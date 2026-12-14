const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const control = @import("control.zig");
const Control = @import("../design.zig").Control;
const Role = @import("../tokens/typography.zig").Role;
const shape = @import("../tokens/shape.zig");
const Icon = control.Icon;
const Paint = control.Paint;
const Source = control.Source;

pub const Button = struct {
    pub const Style = enum { filled, tonal, elevated, outlined, text };
    style: Style = .filled,
    icon: ?Icon = null,
    trailing: bool = false,
    disabled: bool = false,

    fn paint(self: Button, state: control.Interaction) Paint {
        const c = theme.currentTheme().colors;
        const hover = state.state == .hovered;
        const elevation: @import("../tokens/elevation.zig").Level = if (hover) .one else .zero;
        return switch (self.style) {
            .filled => .{ .fill_color = c.primary, .ink = c.on_primary, .elevation = elevation },
            .tonal => .{ .fill_color = c.secondary_container, .ink = c.on_secondary_container, .elevation = elevation },
            .elevated => .{ .fill_color = c.surface_container_low, .ink = c.primary, .elevation = if (hover) .two else .one },
            .outlined => .{ .ink = c.primary, .border = if (state.focused) c.primary else c.outline },
            .text => .{ .ink = c.primary },
        };
    }
};

const Content = struct {
    label: []const u8,
    icon: ?Icon,
    icon_size: f32,
    gap: f32,
    inset: f32,
    opposite: f32,
    trailing: bool = false,

    fn width(self: Content) f32 {
        const label_width = Role.label_large.font().textSize(self.label).w;
        const extra = if (self.icon == null) 0 else self.icon_size + self.gap;
        return label_width + extra + self.inset + self.opposite;
    }

    fn draw(self: Content, rs: dvui.RectScale, tint: dvui.Color) void {
        const font = Role.label_large.font();
        const glyph = self.icon orelse return control.text(rs, font, self.label, tint);
        const size = self.icon_size;
        const height = rs.r.h / rs.s;
        const width_dp = rs.r.w / rs.s;
        const start = (width_dp - self.width()) / 2 + self.inset;
        const x = if (self.trailing) width_dp - start - size else start;
        const icon_rect = dvui.Rect{ .x = x, .y = (height - size) / 2, .w = size, .h = size };
        control.icon(rs.rectToRectScale(icon_rect), glyph, tint);
        if (self.label.len == 0) return;

        const label_width = font.textSize(self.label).w;
        const label_x = if (self.trailing) x - self.gap - label_width else x + size + self.gap;
        const label_rect = dvui.Rect{ .x = label_x - 2, .w = label_width + 4, .h = height };
        control.text(rs.rectToRectScale(label_rect), font, self.label, tint);
    }
};

pub fn button(src: Source, label: []const u8, config: Button, opts: dvui.Options) bool {
    _ = theme.currentTheme();
    const plain = config.style == .text;
    const content = Content{
        .label = label,
        .icon = config.icon,
        .icon_size = 18,
        .gap = 8,
        .inset = if (plain) 12 else if (config.icon == null) 24 else 16,
        .opposite = if (!plain) 24 else if (config.icon == null) 12 else 16,
        .trailing = config.trailing,
    };
    var item = Control.init(src, .{
        .size = .{ .w = @max(64, content.width()), .h = 48 },
        .label = label,
        .disabled = config.disabled,
    }, opts);
    defer item.deinit();
    const rs = control.centered(item.area, item.area.r.w / item.area.s, 40);
    const tint = config.paint(item.state).draw(rs, 20, item.state, config.disabled);
    content.draw(rs, tint);
    return item.state.clicked;
}

pub const IconButton = struct {
    pub const Style = enum { standard, filled, tonal, outlined };
    style: Style = .standard,
    selected: ?bool = null,
    disabled: bool = false,

    fn paint(self: IconButton) Paint {
        const c = theme.currentTheme().colors;
        const selected = self.selected orelse false;
        const unselected = self.selected != null and !selected;
        return switch (self.style) {
            .standard => .{ .ink = if (selected) c.primary else c.on_surface_variant },
            .filled => if (unselected)
                .{ .fill_color = c.surface_container_highest, .ink = c.primary }
            else
                .{ .fill_color = c.primary, .ink = c.on_primary },
            .tonal => if (unselected)
                .{ .fill_color = c.surface_container_highest, .ink = c.on_surface_variant }
            else
                .{ .fill_color = c.secondary_container, .ink = c.on_secondary_container },
            .outlined => if (selected)
                .{ .fill_color = c.inverse_surface, .ink = c.inverse_on_surface }
            else
                .{ .ink = c.on_surface_variant, .border = c.outline },
        };
    }
};

pub fn iconButton(src: Source, glyph: Icon, config: IconButton, opts: dvui.Options) bool {
    var item = Control.init(src, .{
        .size = .all(48),
        .label = glyph.name,
        .selected = config.selected,
        .disabled = config.disabled,
    }, opts);
    defer item.deinit();
    const rs = control.centered(item.area, 40, 40);
    const tint = config.paint().draw(rs, 20, item.state, config.disabled);
    control.icon(control.centered(rs, 24, 24), glyph, tint);
    return item.state.clicked;
}

pub const Fab = struct {
    pub const Size = enum { small, regular, large };
    pub const Style = enum { primary, secondary, tertiary, surface };
    size: Size = .regular,
    style: Style = .primary,
    lowered: bool = false,
    disabled: bool = false,

    fn paint(self: Fab, state: control.Interaction) Paint {
        const c = theme.currentTheme().colors;
        var result: Paint = switch (self.style) {
            .primary => .{ .fill_color = c.primary_container, .ink = c.on_primary_container },
            .secondary => .{ .fill_color = c.secondary_container, .ink = c.on_secondary_container },
            .tertiary => .{ .fill_color = c.tertiary_container, .ink = c.on_tertiary_container },
            .surface => .{ .fill_color = c.surface_container_high, .ink = c.primary },
        };
        const hover = state.state == .hovered;
        if (self.lowered) {
            result.elevation = if (hover) .two else .one;
        } else {
            result.elevation = if (hover) .four else .three;
        }
        return result;
    }
};

pub fn fab(src: Source, glyph: Icon, config: Fab, opts: dvui.Options) bool {
    const size: f32 = switch (config.size) {
        .small => 40,
        .regular => 56,
        .large => 96,
    };
    const radius: f32 = switch (config.size) {
        .small => shape.medium,
        .regular => shape.large,
        .large => shape.extra_large,
    };
    var item = Control.init(src, .{
        .size = .all(@max(48, size)),
        .label = glyph.name,
        .disabled = config.disabled,
    }, opts);
    defer item.deinit();
    const rs = control.centered(item.area, size, size);
    const tint = config.paint(item.state).draw(rs, radius, item.state, config.disabled);
    const side: f32 = if (config.size == .large) 36 else 24;
    control.icon(control.centered(rs, side, side), glyph, tint);
    return item.state.clicked;
}

pub fn extendedFab(src: Source, label: []const u8, glyph: ?Icon, config: Fab, opts: dvui.Options) bool {
    _ = theme.currentTheme();
    const content = Content{
        .label = label,
        .icon = glyph,
        .icon_size = 24,
        .gap = 12,
        .inset = if (glyph == null) 20 else 16,
        .opposite = 20,
    };
    var item = Control.init(src, .{
        .size = .{ .w = @max(80, content.width()), .h = 56 },
        .label = label,
        .disabled = config.disabled,
    }, opts);
    defer item.deinit();
    const rs = control.centered(item.area, item.area.r.w / item.area.s, 56);
    const tint = config.paint(item.state).draw(rs, shape.large, item.state, config.disabled);
    content.draw(rs, tint);
    return item.state.clicked;
}

test "pointer capture, tab focus and keyboard activation skip disabled buttons" {
    const Scene = struct {
        var clicks: usize = 0;
        fn frame() !dvui.App.Result {
            const disabled = Button{ .style = .tonal, .disabled = true };
            if (button(@src(), "Skip", disabled, .{ .tag = "skip" })) return error.DisabledClicked;
            if (button(@src(), "Save", .{}, .{ .tag = "save" })) clicks += 1;
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(48 * dvui.windowNaturalScale(), (try dvui.testing.tagGet("save")).rect.h);
    try dvui.testing.pressKey(.tab, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("save");
    try dvui.testing.pressKey(.space, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(1, Scene.clicks);
    try dvui.testing.moveTo("save");
    _ = try t.window.addEventMouseButton(.left, .press);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(dvui.captured((try dvui.testing.tagGet("save")).id));
    _ = try t.window.addEventMouseButton(.left, .release);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(2, Scene.clicks);
    try dvui.testing.moveTo("skip");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
}
