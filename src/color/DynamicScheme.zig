const std = @import("std");
const Hct = @import("Hct.zig");
const Palette = @import("TonalPalette.zig");
const ColorScheme = @import("ColorScheme.zig");
const Contrast = @import("Contrast.zig");
const DynamicScheme = @This();

pub const Level = enum {
    standard,
    medium,
    high,

    fn curve(self: Level, standard: f64, medium: f64, high: f64) f64 {
        return switch (self) {
            .standard => standard,
            .medium => medium,
            .high => high,
        };
    }
};

dark: bool,
contrast: Level,
primary: Palette,
secondary: Palette,
tertiary: Palette,
neutral: Palette,
neutral_variant: Palette,
error_palette: Palette,

pub fn tonalSpot(seed: u24, dark: bool, contrast: Level) DynamicScheme {
    const hue = Hct.fromRgb(seed).hue;
    return .{
        .dark = dark,
        .contrast = contrast,
        .primary = .{ .hue = hue, .chroma = 36 },
        .secondary = .{ .hue = hue, .chroma = 16 },
        .tertiary = .{ .hue = @mod(hue + 60, 360), .chroma = 24 },
        .neutral = .{ .hue = hue, .chroma = 6 },
        .neutral_variant = .{ .hue = hue, .chroma = 8 },
        .error_palette = .{ .hue = 25, .chroma = 84 },
    };
}

fn adjusted(tone: f64, background: f64, ratio: f64) f64 {
    if (Contrast.ratioOfTones(tone, background) >= ratio) return tone;
    return Contrast.foregroundTone(background, ratio);
}

const Pair = struct {
    near: f64,
    far: f64,

    fn separate(self: Pair, dark: bool, stay_together: bool) Pair {
        const direction: f64 = if (dark) 1 else -1;
        const delta = 10 * direction;
        var near = self.near;
        var far = self.far;
        if ((far - near) * direction < 10) {
            far = std.math.clamp(near + delta, 0, 100);
            if ((far - near) * direction < 10) near = far - delta;
        }

        // MCU avoids background tones 50–59 because light foregrounds are preferred there but may fall below 4.5:1.
        const edge: f64 = if (dark) 60 else 49;
        const near_in_band = near >= 50 and near < 60;
        const far_in_band = far >= 50 and far < 60;
        if (near_in_band or (stay_together and far_in_band)) {
            near = edge;
            far = if (dark) @max(far, near + delta) else @min(far, near + delta);
        } else if (far_in_band) {
            far = edge;
        }
        return .{ .near = near, .far = far };
    }
};

const Fixed = struct {
    light: f64,
    dim: f64,

    fn foreground(self: Fixed, tone: f64, ratio: f64) f64 {
        const candidate = adjusted(tone, self.dim, ratio);
        if (Contrast.ratioOfTones(candidate, self.light) >= ratio and Contrast.ratioOfTones(candidate, self.dim) >= ratio) {
            return candidate;
        }
        const light = Contrast.lighter(self.light, ratio);
        if (@round(self.dim) < 60) return light orelse 100;
        if (Contrast.darker(self.dim, ratio)) |dark| return dark;
        return light orelse 0;
    }
};

fn fixedTones(self: DynamicScheme, surface: f64, ratio: f64) Fixed {
    const pair = Pair{
        .near = adjusted(if (self.dark) 80 else 90, surface, ratio),
        .far = adjusted(if (self.dark) 90 else 80, surface, ratio),
    };
    const tones = pair.separate(self.dark, true);
    return .{ .light = @max(tones.near, tones.far), .dim = @min(tones.near, tones.far) };
}

pub fn colors(self: DynamicScheme) ColorScheme {
    const dark = self.dark;
    const level = self.contrast;
    const neutral = self.neutral;
    const variant = self.neutral_variant;
    const surface: f64 = if (dark) 6 else 98;
    const dim = if (dark) 6 else level.curve(87, 80, 75);
    const bright = if (dark) level.curve(24, 29, 34) else 98;
    const highest = if (dark) bright else dim;
    const inverse: f64 = if (dark) 90 else 20;

    const strong = level.curve(7, 11, 21);
    const normal = level.curve(4.5, 7, 11);
    const accent = level.curve(4.5, 7, 7);
    const container = level.curve(1, 3, 4.5);
    const on_surface: f64 = if (dark) 90 else 10;
    const pair = Pair{
        .near = adjusted(if (dark) 30 else 90, highest, container),
        .far = adjusted(if (dark) 80 else 40, highest, accent),
    };
    const tones = pair.separate(dark, false);
    const fixed = self.fixedTones(highest, container);
    const on_accent = adjusted(if (dark) 20 else 100, tones.far, strong);
    const on_container = adjusted(if (dark) 90 else 30, tones.near, normal);
    const on_fixed = fixed.foreground(10, strong);
    const on_fixed_variant = fixed.foreground(30, normal);

    var result: ColorScheme = undefined;
    inline for (.{ "primary", "secondary", "tertiary" }) |name| {
        const palette = @field(self, name);
        @field(result, name) = palette.tone(tones.far);
        @field(result, "on_" ++ name) = palette.tone(on_accent);
        @field(result, name ++ "_container") = palette.tone(tones.near);
        @field(result, "on_" ++ name ++ "_container") = palette.tone(on_container);
        @field(result, name ++ "_fixed") = palette.tone(fixed.light);
        @field(result, name ++ "_fixed_dim") = palette.tone(fixed.dim);
        @field(result, "on_" ++ name ++ "_fixed") = palette.tone(on_fixed);
        @field(result, "on_" ++ name ++ "_fixed_variant") = palette.tone(on_fixed_variant);
    }

    result.@"error" = self.error_palette.tone(tones.far);
    result.on_error = self.error_palette.tone(on_accent);
    result.error_container = self.error_palette.tone(tones.near);
    result.on_error_container = self.error_palette.tone(on_container);

    result.background = neutral.tone(surface);
    result.on_background = neutral.tone(adjusted(on_surface, surface, level.curve(3, 4.5, 7)));
    result.surface = result.background;
    result.surface_dim = neutral.tone(dim);
    result.surface_bright = neutral.tone(bright);
    result.surface_container_lowest = neutral.tone(if (dark) level.curve(4, 2, 0) else 100);
    result.surface_container_low = neutral.tone(if (dark) level.curve(10, 11, 12) else level.curve(96, 96, 95));
    result.surface_container = neutral.tone(if (dark) level.curve(12, 16, 20) else level.curve(94, 92, 90));
    result.surface_container_high = neutral.tone(if (dark) level.curve(17, 21, 25) else level.curve(92, 88, 85));
    result.surface_container_highest = neutral.tone(if (dark) level.curve(22, 26, 30) else level.curve(90, 84, 80));
    result.surface_variant = variant.tone(if (dark) 30 else 90);
    result.surface_tint = self.primary.tone(if (dark) 80 else 40);
    result.on_surface = neutral.tone(adjusted(on_surface, highest, strong));
    result.on_surface_variant = variant.tone(adjusted(if (dark) 80 else 30, highest, normal));
    result.outline = variant.tone(adjusted(if (dark) 60 else 50, highest, level.curve(3, 4.5, 7)));
    result.outline_variant = variant.tone(adjusted(if (dark) 30 else 80, highest, container));
    result.inverse_surface = neutral.tone(inverse);
    result.inverse_on_surface = neutral.tone(adjusted(if (dark) 20 else 95, inverse, strong));
    result.inverse_primary = self.primary.tone(adjusted(if (dark) 40 else 80, inverse, accent));
    result.shadow = 0;
    result.scrim = 0;
    return result;
}

test "every Tonal Spot role matches the default MCU spec at contrast 0, 0.5 and 1" {
    const vectors = @import("vectors.zig");
    for (vectors.seeds, 0..) |seed, i| {
        const scheme = tonalSpot(seed, i >= 3, @fromBackingInt(@intCast(i % 3)));
        const actual = scheme.colors();
        inline for (@typeInfo(ColorScheme).@"struct".field_names) |role| {
            const expected = @field(vectors.expected, role)[i];
            try std.testing.expectEqual(expected, @field(actual, role));
        }
    }
}
