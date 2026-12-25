//! Custom controls use logical dp for sizes and offsets. RectScale carries the physical origin and scale into each drawing operation.
//! Keep one Control per widget per frame and defer its deinit so DVUI receives the final minimum size even on early return.
const std = @import("std");
const dvui = @import("dvui");
const theme = @import("theme.zig");
const control = @import("widgets/control.zig");
const content = @import("widgets/content.zig");
const ColorScheme = @import("color/ColorScheme.zig");

pub const shape = @import("tokens/shape.zig");
pub const shapes = @import("tokens/shapes.zig");
pub const layer = @import("tokens/layer.zig");
pub const motion = @import("tokens/motion.zig");
pub const Reveal = @import("widgets/Reveal.zig");
pub const Popup = @import("widgets/Popup.zig");
pub const Elevation = @import("tokens/elevation.zig").Level;
pub const Typography = @import("tokens/typography.zig").Role;
pub const Interaction = control.Interaction;
pub const Paint = control.Paint;
pub const Paragraph = content.Paragraph;

pub const interact = control.interact;
pub const fill = control.fill;
pub const outline = control.outline;
pub const focusRing = control.focusRing;
pub const centered = control.centered;
pub const icon = control.icon;
pub const text = control.text;
pub const label = content.label;
pub const checkmark = control.checkmark;
pub const chevron = control.chevron;
pub const color = layer.color;

pub fn colors() ColorScheme {
    return theme.currentTheme().colors;
}

pub const Treatment = enum {
    primary,
    secondary,
    tertiary,
    primary_container,
    secondary_container,
    tertiary_container,
    primary_container_subtle,
    secondary_container_subtle,
    tertiary_container_subtle,
    danger,
    error_container,
    error_container_subtle,
    surface,
    inverse,
    outlined,
    transparent,

    pub fn resolve(self: Treatment, c: ColorScheme, level: Elevation) Paint {
        var result: Paint = switch (self) {
            .primary => .{ .fill_color = c.primary, .ink = c.on_primary },
            .secondary => .{ .fill_color = c.secondary, .ink = c.on_secondary },
            .tertiary => .{ .fill_color = c.tertiary, .ink = c.on_tertiary },
            .primary_container => .{ .fill_color = c.primary_container, .ink = c.on_primary_container },
            .secondary_container => .{ .fill_color = c.secondary_container, .ink = c.on_secondary_container },
            .tertiary_container => .{ .fill_color = c.tertiary_container, .ink = c.on_tertiary_container },
            .primary_container_subtle => .{ .fill_color = c.primary_container_subtle, .ink = c.on_primary_container_subtle },
            .secondary_container_subtle => .{ .fill_color = c.secondary_container_subtle, .ink = c.on_secondary_container_subtle },
            .tertiary_container_subtle => .{ .fill_color = c.tertiary_container_subtle, .ink = c.on_tertiary_container_subtle },
            .danger => .{ .fill_color = c.@"error", .ink = c.on_error },
            .error_container => .{ .fill_color = c.error_container, .ink = c.on_error_container },
            .error_container_subtle => .{ .fill_color = c.error_container_subtle, .ink = c.on_error_container_subtle },
            .surface => .{ .fill_color = level.surface(c), .ink = c.on_surface },
            .inverse => .{ .fill_color = c.inverse_surface, .ink = c.inverse_on_surface },
            .outlined => .{ .ink = c.primary, .border = c.outline },
            .transparent => .{ .ink = c.primary },
        };
        if (result.fill_color != null) result.elevation = level;
        return result;
    }
};

pub const Style = struct {
    treatment: Treatment = .surface,
    radius: f32 = shape.medium,
    elevation: Elevation = .zero,
    hover_elevation: ?Elevation = null,
    drag_elevation: ?Elevation = null,
    border: ?u24 = null,

    pub fn draw(self: Style, area: dvui.RectScale, state: Interaction, disabled: bool) dvui.Color {
        const elevation = switch (state.state) {
            .hovered => self.hover_elevation orelse self.elevation,
            .dragged => self.drag_elevation orelse self.elevation,
            else => self.elevation,
        };
        var paint = self.treatment.resolve(colors(), elevation);
        if (self.border) |stroke| paint.border = stroke;
        const radius = @min(self.radius, @min(area.r.w, area.r.h) / (2 * area.s));
        return paint.draw(area, radius, state, disabled);
    }
};

pub const Control = struct {
    data: dvui.WidgetData,
    state: Interaction,
    area: dvui.RectScale,
    disabled: bool,

    pub const Options = struct {
        size: dvui.Size,
        label: []const u8,
        disabled: bool = false,
        selected: ?bool = null,
        dragged: bool = false,
    };

    pub fn init(src: control.Source, config: Options, opts: dvui.Options) Control {
        _ = theme.currentTheme();
        var wd = control.begin(src, config.size, config.label, opts);
        var state = interact(&wd, config.disabled);
        if (config.dragged and !config.disabled) {
            state.state = .dragged;
            state.opacity = state.state.opacity();
            state.clicked = false;
        }
        if (config.selected) |selected| {
            control.toggleNode(&wd, selected, config.disabled);
        } else if (wd.accesskit_node()) |node| {
            const ak = dvui.AccessKit;
            if (config.disabled) {
                ak.nodeSetDisabled(node);
            } else {
                ak.nodeAddAction(node, ak.Action.focus);
                ak.nodeAddAction(node, ak.Action.click);
            }
        }
        return .{ .data = wd, .state = state, .area = wd.contentRectScale(), .disabled = config.disabled };
    }

    pub fn deinit(self: *Control) void {
        control.end(&self.data);
    }

    pub fn draw(self: Control, style: Style) dvui.Color {
        return style.draw(self.area, self.state, self.disabled);
    }

    pub fn animate(self: Control, key: []const u8, target: f32, duration: i32) f32 {
        return motion.transition(self.data.id, key, target, duration);
    }
};

test "semantic treatments follow the active scheme and elevation" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    for ([_]bool{ false, true }) |dark| {
        theme.setTheme(.fromVariant(0x32815c, .expressive, dark, .high));
        const c = colors();
        const raised = Treatment.surface.resolve(c, .three);
        try std.testing.expectEqual(c.surface_container_high, raised.fill_color.?);
        try std.testing.expectEqual(c.on_surface, raised.ink);
        const accent = Treatment.tertiary_container.resolve(c, .zero);
        try std.testing.expectEqual(c.on_tertiary_container, accent.ink);
        try std.testing.expectEqual(c.tertiary_container, accent.fill_color.?);
        const subtle = Treatment.primary_container_subtle.resolve(c, .zero);
        try std.testing.expectEqual(c.on_primary_container_subtle, subtle.ink);
        try std.testing.expectEqual(c.primary_container_subtle, subtle.fill_color.?);
    }
}
