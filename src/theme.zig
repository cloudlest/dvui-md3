const std = @import("std");
const dvui = @import("dvui");
const ColorScheme = @import("color/ColorScheme.zig");
const DynamicScheme = @import("color/DynamicScheme.zig");
const layer = @import("tokens/layer.zig");
const typography = @import("tokens/typography.zig");
const shape = @import("tokens/shape.zig");
const color = layer.color;

pub const Theme = struct {
    colors: ColorScheme,
    dark: bool,
    contrast: DynamicScheme.Level = .standard,
    variant: DynamicScheme.Variant = .tonal_spot,

    pub fn baseline(dark: bool) Theme {
        return .{ .colors = if (dark) ColorScheme.dark else ColorScheme.light, .dark = dark };
    }

    pub fn fromVariant(
        seed: u24,
        variant: DynamicScheme.Variant,
        dark: bool,
        contrast: DynamicScheme.Level,
    ) Theme {
        const scheme = DynamicScheme.init(seed, variant, dark, contrast);
        return .{
            .colors = scheme.colors(),
            .dark = dark,
            .contrast = contrast,
            .variant = variant,
        };
    }

    pub fn fromSeed(seed: u24, dark: bool, contrast: DynamicScheme.Level) Theme {
        return fromVariant(seed, .tonal_spot, dark, contrast);
    }

    pub fn toDvuiTheme(self: Theme) dvui.Theme {
        const c = self.colors;
        const content = style(c.surface, c.on_surface, c.outline);
        return .{
            .name = if (self.dark) "Material Dark" else "Material Light",
            .dark = self.dark,
            .focus = color(c.primary),
            .text_select = color(c.primary_container),
            .text = color(c.on_surface),
            .fill = color(c.surface),
            .fill_hover = content.fill_hover,
            .fill_press = content.fill_press,
            .border = color(c.outline),
            .window = content,
            .control = style(c.secondary_container, c.on_secondary_container, c.outline_variant),
            .highlight = style(c.primary, c.on_primary, c.primary),
            .err = style(c.@"error", c.on_error, c.@"error"),
            .app1 = style(c.primary_container, c.on_primary_container, c.primary),
            .app2 = style(c.secondary_container, c.on_secondary_container, c.secondary),
            .app3 = style(c.tertiary_container, c.on_tertiary_container, c.tertiary),
            .corner = .round(shape.small),
            .font_body = typography.Role.body_medium.font(),
            .font_heading = typography.Role.title_medium.font(),
            .font_title = typography.Role.title_large.font(),
            .font_mono = dvui.Theme.builtin.adwaita_light.font_mono,
            .embedded_fonts = &(typography.sources ++ dvui.Theme.builtin.adwaita_light.embedded_fonts[0..].*),
        };
    }
};

fn style(fill: u24, text: u24, border: u24) dvui.Theme.Style {
    return .{
        .fill = color(fill),
        .fill_hover = color(layer.blend(fill, text, layer.State.hovered.opacity())),
        .fill_press = color(layer.blend(fill, text, layer.State.pressed.opacity())),
        .text = color(text),
        .border = color(border),
    };
}

const key = "md3_theme";

pub fn setTheme(theme: Theme) void {
    dvui.dataSet(null, .zero, key, theme);
    // Keep the selection through frames containing only stock DVUI controls.
    dvui.data.retain(null, .widget(.zero, key));
    dvui.themeSet(theme.toDvuiTheme());
}

pub fn currentTheme() Theme {
    if (dvui.dataGet(null, .zero, key, Theme)) |theme| return theme;
    const fallback = Theme.baseline(dvui.themeGet().dark);
    setTheme(fallback);
    return fallback;
}

test "theme persists across frames and leaves the next window independent" {
    const frame = struct {
        fn draw() !dvui.App.Result {
            _ = dvui.button(@src(), "Action", .{}, .{});
            return .ok;
        }
    }.draw;
    {
        var t = try dvui.testing.init(.{});
        defer t.deinit();
        const theme = Theme.fromVariant(0x008675, .expressive, true, .high);
        setTheme(theme);
        for (0..4) |_| _ = try dvui.testing.step(frame);
        try std.testing.expectEqual(theme.colors.primary, currentTheme().colors.primary);
        try std.testing.expectEqual(DynamicScheme.Variant.expressive, currentTheme().variant);
        try std.testing.expectEqual(color(theme.colors.primary), dvui.themeGet().focus);
        try std.testing.expectEqual(color(theme.colors.secondary_container), dvui.themeGet().control.fill.?);
    }
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try std.testing.expectEqual(ColorScheme.light.primary, currentTheme().colors.primary);
    try std.testing.expect(!dvui.themeGet().dark);
}
