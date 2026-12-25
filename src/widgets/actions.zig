const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const control = @import("control.zig");
const Control = @import("../design.zig").Control;
const Role = @import("../tokens/typography.zig").Role;
const Elevation = @import("../tokens/elevation.zig").Level;
const motion = @import("../tokens/motion.zig");
const shape = @import("../tokens/shape.zig");
const Icon = control.Icon;
const Paint = control.Paint;
const Source = control.Source;

pub const ButtonMetrics = struct {
    height: f32,
    pad_x: f32,
    gap: f32,
    icon_size: f32,
    pill_radius: f32,
    square_radius: f32,
    pressed_radius: f32,
    outline_width: f32,
    role: Role,
};

pub const Button = struct {
    pub const Style = enum { filled, tonal, elevated, outlined, text };
    pub const Size = enum {
        xs,
        s,
        m,
        l,
        xl,

        pub fn metrics(self: Size) ButtonMetrics {
            return switch (self) {
                .xs => .{
                    .height = 32,
                    .pad_x = 12,
                    .gap = 8,
                    .icon_size = 20,
                    .pill_radius = 16,
                    .square_radius = shape.medium,
                    .pressed_radius = shape.small,
                    .outline_width = 1,
                    .role = .label_large,
                },
                .s => .{
                    .height = 40,
                    .pad_x = 16,
                    .gap = 8,
                    .icon_size = 20,
                    .pill_radius = 20,
                    .square_radius = shape.medium,
                    .pressed_radius = shape.small,
                    .outline_width = 1,
                    .role = .label_large,
                },
                .m => .{
                    .height = 56,
                    .pad_x = 24,
                    .gap = 8,
                    .icon_size = 24,
                    .pill_radius = 28,
                    .square_radius = shape.large,
                    .pressed_radius = shape.medium,
                    .outline_width = 1,
                    .role = .title_medium,
                },
                .l => .{
                    .height = 96,
                    .pad_x = 48,
                    .gap = 12,
                    .icon_size = 32,
                    .pill_radius = 48,
                    .square_radius = shape.extra_large,
                    .pressed_radius = shape.large,
                    .outline_width = 2,
                    .role = .headline_small,
                },
                .xl => .{
                    .height = 136,
                    .pad_x = 64,
                    .gap = 16,
                    .icon_size = 40,
                    .pill_radius = 68,
                    .square_radius = shape.extra_large,
                    .pressed_radius = shape.large,
                    .outline_width = 3,
                    .role = .headline_large,
                },
            };
        }
    };

    style: Style = .filled,
    size: Size = .s,
    square: bool = false,
    selected: ?bool = null,
    icon: ?Icon = null,
    trailing: bool = false,
    disabled: bool = false,

    pub fn targetRadius(self: Button, state: control.Interaction) f32 {
        const m = self.size.metrics();
        if (!self.disabled and state.state == .pressed) return m.pressed_radius;
        const checked = self.selected orelse false;
        const use_square = self.square != checked;
        return if (use_square) m.square_radius else m.pill_radius;
    }

    pub fn paint(self: Button, state: control.Interaction) Paint {
        const c = theme.currentTheme().colors;
        const m = self.size.metrics();
        const hover = state.state == .hovered;
        const hover_elev: Elevation = if (hover and self.selected == null) .one else .zero;
        const checked = self.selected orelse false;
        const unselected = self.selected != null and !checked;

        return switch (self.style) {
            .filled => if (unselected)
                .{ .fill_color = c.surface_container, .ink = c.on_surface_variant }
            else
                .{ .fill_color = c.primary, .ink = c.on_primary, .elevation = hover_elev },
            .tonal => if (checked)
                .{ .fill_color = c.secondary, .ink = c.on_secondary, .elevation = hover_elev }
            else
                .{ .fill_color = c.secondary_container, .ink = c.on_secondary_container, .elevation = hover_elev },
            .elevated => if (checked)
                .{ .fill_color = c.primary, .ink = c.on_primary, .elevation = if (hover) .two else .one }
            else
                .{ .fill_color = c.surface_container_low, .ink = c.primary, .elevation = if (hover) .two else .one },
            .outlined => if (checked)
                .{
                    .fill_color = c.inverse_surface,
                    .ink = c.inverse_on_surface,
                    .border = c.inverse_surface,
                    .border_width = m.outline_width,
                }
            else
                .{
                    .ink = c.on_surface_variant,
                    .border = if (state.focused) c.primary else c.outline_variant,
                    .border_width = m.outline_width,
                },
            .text => .{ .ink = c.primary },
        };
    }
};

pub const Content = struct {
    label: []const u8,
    role: Role,
    icon: ?Icon,
    icon_size: f32,
    gap: f32,
    inset: f32,
    opposite: f32,
    trailing: bool = false,
    optical_offset_x: f32 = 0,

    pub fn width(self: Content) f32 {
        const label_width = if (self.label.len == 0) 0 else self.role.font().textSize(self.label).w;
        const extra = if (self.icon == null)
            0
        else if (self.label.len == 0)
            self.icon_size
        else
            self.icon_size + self.gap;
        return label_width + extra + self.inset + self.opposite;
    }

    pub fn draw(self: Content, rs: dvui.RectScale, tint: dvui.Color) void {
        const font = self.role.font();
        const shifted = rs.rectToRectScale(.{
            .x = self.optical_offset_x,
            .y = 0,
            .w = rs.r.w / rs.s,
            .h = rs.r.h / rs.s,
        });
        const glyph = self.icon orelse return control.text(shifted, font, self.label, tint);
        const size = self.icon_size;
        if (self.label.len == 0) {
            control.icon(control.centered(shifted, size, size), glyph, tint);
            return;
        }

        const height = shifted.r.h / shifted.s;
        const width_dp = shifted.r.w / shifted.s;
        const start = (width_dp - self.width()) / 2 + self.inset;
        const x = if (self.trailing) width_dp - start - size else start;
        const icon_rect = dvui.Rect{ .x = x, .y = (height - size) / 2, .w = size, .h = size };
        control.icon(shifted.rectToRectScale(icon_rect), glyph, tint);

        const label_width = font.textSize(self.label).w;
        const label_x = if (self.trailing) x - self.gap - label_width else x + size + self.gap;
        const label_rect = dvui.Rect{ .x = label_x - 2, .w = label_width + 4, .h = height };
        control.text(shifted.rectToRectScale(label_rect), font, self.label, tint);
    }
};

pub fn button(src: Source, label: []const u8, config: Button, opts: dvui.Options) bool {
    _ = theme.currentTheme();
    const m = config.size.metrics();
    const plain = config.style == .text and config.size == .s;
    const pad_start = if (plain) 12 else m.pad_x;
    const pad_end = if (plain) (if (config.icon == null) @as(f32, 12) else 16) else m.pad_x;
    const content = Content{
        .label = label,
        .role = m.role,
        .icon = config.icon,
        .icon_size = m.icon_size,
        .gap = m.gap,
        .inset = pad_start,
        .opposite = pad_end,
        .trailing = config.trailing,
    };

    const min_w: f32 = if (config.size == .xs) 48 else 64;
    var item = Control.init(src, .{
        .size = .{ .w = @max(min_w, @ceil(content.width())), .h = @max(48, m.height) },
        .label = label,
        .selected = config.selected,
        .disabled = config.disabled,
    }, opts);
    defer item.deinit();

    const target_r = config.targetRadius(item.state);
    const radius = std.math.clamp(
        motion.transitionFastSpatial(item.data.id, "md3_btn_radius", target_r),
        2,
        m.pill_radius,
    );
    const rs = control.centered(item.area, item.area.r.w / item.area.s, m.height);
    const tint = config.paint(item.state).draw(rs, radius, item.state, config.disabled);
    content.draw(rs, tint);
    return item.state.clicked;
}

pub const IconButton = struct {
    pub const Style = enum { standard, filled, tonal, outlined };
    pub const Size = Button.Size;
    pub const Width = enum { default, narrow, wide };

    style: Style = .standard,
    size: Size = .s,
    width: Width = .default,
    square: bool = false,
    selected: ?bool = null,
    disabled: bool = false,

    fn dimensions(self: IconButton) dvui.Size {
        const m = self.size.metrics();
        const w: f32 = switch (self.size) {
            .xs => switch (self.width) {
                .narrow => 28,
                .default => 32,
                .wide => 40,
            },
            .s => switch (self.width) {
                .narrow => 32,
                .default => 40,
                .wide => 52,
            },
            .m => switch (self.width) {
                .narrow => 48,
                .default => 56,
                .wide => 72,
            },
            .l => switch (self.width) {
                .narrow => 64,
                .default => 96,
                .wide => 128,
            },
            .xl => switch (self.width) {
                .narrow => 104,
                .default => 136,
                .wide => 184,
            },
        };
        return .{ .w = w, .h = m.height };
    }

    fn targetRadius(self: IconButton, state: control.Interaction) f32 {
        const m = self.size.metrics();
        if (!self.disabled and state.state == .pressed) return m.pressed_radius;
        const checked = self.selected orelse false;
        const use_square = self.square != checked;
        return if (use_square) m.square_radius else m.pill_radius;
    }

    fn paint(self: IconButton, state: control.Interaction) Paint {
        const c = theme.currentTheme().colors;
        const m = self.size.metrics();
        const selected = self.selected orelse false;
        const unselected = self.selected != null and !selected;

        return switch (self.style) {
            .standard => .{ .ink = if (selected) c.primary else c.on_surface_variant },
            .filled => if (unselected)
                .{ .fill_color = c.surface_container, .ink = c.on_surface_variant }
            else
                .{ .fill_color = c.primary, .ink = c.on_primary },
            .tonal => if (selected)
                .{ .fill_color = c.secondary, .ink = c.on_secondary }
            else if (unselected)
                .{ .fill_color = c.surface_container_highest, .ink = c.on_surface_variant }
            else
                .{ .fill_color = c.secondary_container, .ink = c.on_secondary_container },
            .outlined => if (selected)
                .{
                    .fill_color = c.inverse_surface,
                    .ink = c.inverse_on_surface,
                    .border = c.inverse_surface,
                    .border_width = m.outline_width,
                }
            else
                .{
                    .ink = c.on_surface_variant,
                    .border = if (state.focused) c.primary else c.outline_variant,
                    .border_width = m.outline_width,
                },
        };
    }
};

pub fn iconButton(src: Source, glyph: Icon, config: IconButton, opts: dvui.Options) bool {
    const m = config.size.metrics();
    const visual = config.dimensions();
    var item = Control.init(src, .{
        .size = .{ .w = @max(48, visual.w), .h = @max(48, visual.h) },
        .label = glyph.name,
        .selected = config.selected,
        .disabled = config.disabled,
    }, opts);
    defer item.deinit();

    const target_r = config.targetRadius(item.state);
    const max_r = @min(visual.w, visual.h) * 0.5;
    const radius = std.math.clamp(
        motion.transitionFastSpatial(item.data.id, "md3_ib_radius", target_r),
        2,
        max_r,
    );
    const rs = control.centered(item.area, visual.w, visual.h);
    const tint = config.paint(item.state).draw(rs, radius, item.state, config.disabled);
    control.icon(control.centered(rs, m.icon_size, m.icon_size), glyph, tint);
    return item.state.clicked;
}

pub const Fab = struct {
    pub const Size = enum {
        small,
        normal,
        medium,
        large,

        fn extent(self: Size) f32 {
            return switch (self) {
                .small => 40,
                .normal => 56,
                .medium => 80,
                .large => 96,
            };
        }

        fn radius(self: Size) f32 {
            return switch (self) {
                .small => shape.small,
                .normal => shape.large,
                .medium => shape.large_increased,
                .large => shape.extra_large,
            };
        }

        fn iconSize(self: Size) f32 {
            return switch (self) {
                .small, .normal => 24,
                .medium => 28,
                .large => 36,
            };
        }

        fn padX(self: Size) f32 {
            return switch (self) {
                .small => 8,
                .normal => 16,
                .medium => 26,
                .large => 28,
            };
        }

        fn gap(self: Size) f32 {
            return switch (self) {
                .small, .normal => 8,
                .medium => 12,
                .large => 16,
            };
        }

        fn role(self: Size) Role {
            return switch (self) {
                .small => .label_large,
                .normal => .title_medium,
                .medium => .title_large,
                .large => .headline_small,
            };
        }
    };

    pub const Style = enum {
        primary,
        secondary,
        tertiary,
        primary_container,
        secondary_container,
        tertiary_container,
        surface,
    };

    pub const ElevationMode = enum { normal, lowered, none };

    size: Size = .normal,
    style: Style = .primary_container,
    elevation: ElevationMode = .normal,
    lowered: bool = false,
    disabled: bool = false,

    fn paint(self: Fab, state: control.Interaction) Paint {
        const c = theme.currentTheme().colors;
        var result: Paint = switch (self.style) {
            .primary => .{ .fill_color = c.primary, .ink = c.on_primary },
            .secondary => .{ .fill_color = c.secondary, .ink = c.on_secondary },
            .tertiary => .{ .fill_color = c.tertiary, .ink = c.on_tertiary },
            .primary_container => .{ .fill_color = c.primary_container, .ink = c.on_primary_container },
            .secondary_container => .{ .fill_color = c.secondary_container, .ink = c.on_secondary_container },
            .tertiary_container => .{ .fill_color = c.tertiary_container, .ink = c.on_tertiary_container },
            .surface => .{ .fill_color = c.surface_container_high, .ink = c.primary },
        };
        const hover = state.state == .hovered;
        const mode: ElevationMode = if (self.lowered) .lowered else self.elevation;
        result.elevation = switch (mode) {
            .none => .zero,
            .lowered => if (hover) .two else .one,
            .normal => if (hover) .four else .three,
        };
        return result;
    }
};

pub fn fab(src: Source, glyph: Icon, config: Fab, opts: dvui.Options) bool {
    const extent = config.size.extent();
    const radius = config.size.radius();
    var item = Control.init(src, .{
        .size = .all(@max(48, extent)),
        .label = glyph.name,
        .disabled = config.disabled,
    }, opts);
    defer item.deinit();

    const rs = control.centered(item.area, extent, extent);
    const tint = config.paint(item.state).draw(rs, radius, item.state, config.disabled);
    const side = config.size.iconSize();
    control.icon(control.centered(rs, side, side), glyph, tint);
    return item.state.clicked;
}

pub fn extendedFab(src: Source, label: []const u8, glyph: ?Icon, config: Fab, opts: dvui.Options) bool {
    _ = theme.currentTheme();
    const extent = config.size.extent();
    const pad_x = config.size.padX();
    const content = Content{
        .label = label,
        .role = config.size.role(),
        .icon = glyph,
        .icon_size = config.size.iconSize(),
        .gap = config.size.gap(),
        .inset = pad_x,
        .opposite = if (glyph == null) pad_x else pad_x + 4,
    };
    var item = Control.init(src, .{
        .size = .{ .w = @max(80, @ceil(content.width())), .h = @max(48, extent) },
        .label = label,
        .disabled = config.disabled,
    }, opts);
    defer item.deinit();

    const rs = control.centered(item.area, item.area.r.w / item.area.s, extent);
    const tint = config.paint(item.state).draw(rs, config.size.radius(), item.state, config.disabled);
    content.draw(rs, tint);
    return item.state.clicked;
}

test "pointer capture, tab focus, morphing toggles and keyboard activation work across Expressive sizes" {
    const Scene = struct {
        var clicks: usize = 0;
        var toggled = false;
        fn frame() !dvui.App.Result {
            const disabled = Button{ .style = .tonal, .disabled = true };
            if (button(@src(), "Skip", disabled, .{ .tag = "skip" })) return error.DisabledClicked;
            if (button(@src(), "Save", .{}, .{ .tag = "save" })) clicks += 1;
            if (button(@src(), "Pin", .{ .size = .m, .selected = toggled }, .{ .tag = "pin" })) toggled = !toggled;
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(48 * dvui.windowNaturalScale(), (try dvui.testing.tagGet("save")).rect.h);
    try std.testing.expectEqual(56 * dvui.windowNaturalScale(), (try dvui.testing.tagGet("pin")).rect.h);
    try dvui.testing.pressKey(.tab, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("save");
    try dvui.testing.pressKey(.space, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(1, Scene.clicks);
    try dvui.testing.moveTo("pin");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(Scene.toggled);
    try dvui.testing.moveTo("skip");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
}
