const std = @import("std");
const Hct = @import("Hct.zig");
const Palette = @import("TonalPalette.zig");
const ColorScheme = @import("ColorScheme.zig");
const Contrast = @import("Contrast.zig");
const DynamicScheme = @This();

pub const Variant = enum {
    tonal_spot,
    expressive,
    vibrant,
    neutral,
};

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

    fn defaultCurve(self: Level, base: f64) f64 {
        if (base == 1.5) return self.curve(1.5, 3, 5.5);
        if (base == 3) return self.curve(3, 4.5, 7);
        if (base == 4.5) return self.curve(4.5, 7, 11);
        if (base == 6) return self.curve(6, 7, 11);
        if (base == 7) return self.curve(7, 11, 21);
        if (base == 9) return self.curve(9, 11, 21);
        if (base == 11) return self.curve(11, 21, 21);
        return self.curve(base, 7, 21);
    }
};

variant: Variant,
dark: bool,
contrast: Level,
primary_palette: Palette,
secondary_palette: Palette,
tertiary_palette: Palette,
neutral_palette: Palette,
neutral_variant_palette: Palette,
error_palette: Palette,

fn sanitizeDegrees(degrees: f64) f64 {
    const rem = @rem(degrees, 360);
    return if (rem < 0) rem + 360 else rem;
}

fn piecewiseHue(source_hue: f64, breakpoints: []const f64, hues: []const f64) f64 {
    const count = @min(breakpoints.len - 1, hues.len);
    for (0..count) |i| {
        if (source_hue >= breakpoints[i] and source_hue < breakpoints[i + 1]) {
            return sanitizeDegrees(hues[i]);
        }
    }
    return source_hue;
}

fn rotatedHue(source_hue: f64, breakpoints: []const f64, rotations: []const f64) f64 {
    const rotation = piecewiseHue(source_hue, breakpoints, rotations);
    return sanitizeDegrees(source_hue + rotation);
}

pub fn init(seed: u24, variant: Variant, dark: bool, contrast: Level) DynamicScheme {
    const hue = Hct.fromRgb(seed).hue;
    const error_hue = piecewiseHue(
        hue,
        &.{ 0, 3, 13, 23, 33, 43, 153, 273, 360 },
        &.{ 12, 22, 32, 12, 22, 32, 22, 12 },
    );

    const primary_palette: Palette = switch (variant) {
        .neutral => .{ .hue = hue, .chroma = if (Hct.isBlue(hue)) 12 else 8 },
        .tonal_spot => .{ .hue = hue, .chroma = if (dark) 26 else 32 },
        .expressive => .{ .hue = hue, .chroma = if (dark) 36 else 48 },
        .vibrant => .{ .hue = hue, .chroma = 74 },
    };

    const secondary_palette: Palette = switch (variant) {
        .neutral => .{ .hue = hue, .chroma = if (Hct.isBlue(hue)) 6 else 4 },
        .tonal_spot => .{ .hue = hue, .chroma = 16 },
        .expressive => .{
            .hue = rotatedHue(
                hue,
                &.{ 0, 105, 140, 204, 253, 278, 300, 333, 360 },
                &.{ -160, 155, -100, 96, -96, -156, -165, -160 },
            ),
            .chroma = if (dark) 16 else 24,
        },
        .vibrant => .{
            .hue = rotatedHue(
                hue,
                &.{ 0, 38, 105, 140, 333, 360 },
                &.{ -14, 10, -14, 10, -14 },
            ),
            .chroma = 56,
        },
    };

    const tertiary_palette: Palette = switch (variant) {
        .neutral => .{
            .hue = rotatedHue(
                hue,
                &.{ 0, 38, 105, 161, 204, 278, 333, 360 },
                &.{ -32, 26, 10, -39, 24, -15, -32 },
            ),
            .chroma = 20,
        },
        .tonal_spot => .{
            .hue = rotatedHue(
                hue,
                &.{ 0, 20, 71, 161, 333, 360 },
                &.{ -40, 48, -32, 40, -32 },
            ),
            .chroma = 28,
        },
        .expressive => .{
            .hue = rotatedHue(
                hue,
                &.{ 0, 105, 140, 204, 253, 278, 300, 333, 360 },
                &.{ -165, 160, -105, 101, -101, -160, -170, -165 },
            ),
            .chroma = 48,
        },
        .vibrant => .{
            .hue = rotatedHue(
                hue,
                &.{ 0, 38, 71, 105, 140, 161, 253, 333, 360 },
                &.{ -72, 35, 24, -24, 62, 50, 62, -72 },
            ),
            .chroma = 56,
        },
    };

    const expressive_neutral_hue = rotatedHue(
        hue,
        &.{ 0, 71, 124, 253, 278, 300, 360 },
        &.{ 10, 0, 10, 0, 10, 0 },
    );
    const expressive_neutral_chroma: f64 = if (dark)
        (if (Hct.isYellow(expressive_neutral_hue)) 6 else 14)
    else
        18;
    const vibrant_neutral_hue = rotatedHue(
        hue,
        &.{ 0, 38, 105, 140, 333, 360 },
        &.{ -14, 10, -14, 10, -14 },
    );

    const neutral_palette: Palette = switch (variant) {
        .neutral => .{ .hue = hue, .chroma = 1.4 },
        .tonal_spot => .{ .hue = hue, .chroma = 5 },
        .expressive => .{ .hue = expressive_neutral_hue, .chroma = expressive_neutral_chroma },
        .vibrant => .{ .hue = vibrant_neutral_hue, .chroma = 28 },
    };

    const neutral_variant_palette: Palette = switch (variant) {
        .neutral => .{ .hue = hue, .chroma = 1.4 * 2.2 },
        .tonal_spot => .{ .hue = hue, .chroma = 5 * 1.7 },
        .expressive => .{
            .hue = expressive_neutral_hue,
            .chroma = expressive_neutral_chroma * (if (Hct.isYellow(expressive_neutral_hue)) @as(f64, 1.6) else 2.3),
        },
        .vibrant => .{ .hue = vibrant_neutral_hue, .chroma = 28 * 1.29 },
    };

    const error_chroma: f64 = switch (variant) {
        .neutral => 50,
        .tonal_spot => 60,
        .expressive => 64,
        .vibrant => 80,
    };

    return .{
        .variant = variant,
        .dark = dark,
        .contrast = contrast,
        .primary_palette = primary_palette,
        .secondary_palette = secondary_palette,
        .tertiary_palette = tertiary_palette,
        .neutral_palette = neutral_palette,
        .neutral_variant_palette = neutral_variant_palette,
        .error_palette = .{ .hue = error_hue, .chroma = error_chroma },
    };
}

pub fn tonalSpot(seed: u24, dark: bool, contrast: Level) DynamicScheme {
    return init(seed, .tonal_spot, dark, contrast);
}

pub fn expressive(seed: u24, dark: bool, contrast: Level) DynamicScheme {
    return init(seed, .expressive, dark, contrast);
}

pub fn vibrant(seed: u24, dark: bool, contrast: Level) DynamicScheme {
    return init(seed, .vibrant, dark, contrast);
}

pub fn neutral(seed: u24, dark: bool, contrast: Level) DynamicScheme {
    return init(seed, .neutral, dark, contrast);
}

fn findBestToneForChroma(hue: f64, chroma: f64, initial: f64, decreasing: bool) f64 {
    var tone = initial;
    var answer = tone;
    var best = (Hct{ .hue = hue, .chroma = chroma, .tone = answer }).realized().chroma;
    while (best < chroma) {
        if (tone < 0 or tone > 100) break;
        tone += if (decreasing) -1 else 1;
        const candidate = (Hct{ .hue = hue, .chroma = chroma, .tone = tone }).realized().chroma;
        if (best < candidate) {
            best = candidate;
            answer = tone;
        }
    }
    return answer;
}

fn tMaxC(palette: Palette, lower: f64, upper: f64, multiplier: f64) f64 {
    return std.math.clamp(findBestToneForChroma(palette.hue, palette.chroma * multiplier, 100, true), lower, upper);
}

fn tMinC(palette: Palette, lower: f64, upper: f64) f64 {
    return std.math.clamp(findBestToneForChroma(palette.hue, palette.chroma, 0, false), lower, upper);
}

fn resolveRgb(palette: Palette, tone: f64, multiplier: f64) u24 {
    return (Hct{
        .hue = palette.hue,
        .chroma = palette.chroma * multiplier,
        .tone = tone,
    }).toRgb();
}

fn adjusted(tone: f64, background: f64, ratio: f64) f64 {
    if (Contrast.ratioOfTones(background, tone) >= ratio) return tone;
    return Contrast.foregroundTone(background, ratio);
}

// MCU 2025 shifts non-dim background roles out of tones 50 through 64 so foregrounds maintain clear light or dark polarity.
fn clampBackgroundTone(tone: f64) f64 {
    if (tone >= 57) return std.math.clamp(tone, 65, 100);
    return std.math.clamp(tone, 0, 49);
}

fn resolveContainerTone(self: DynamicScheme, initial: f64, highest_surface: f64) f64 {
    if (self.contrast == .standard) return initial;
    const tone = adjusted(initial, highest_surface, self.contrast.defaultCurve(1.5));
    return clampBackgroundTone(tone);
}

fn resolveAccentTone(self: DynamicScheme, initial: f64, container_tone: f64, highest_surface: f64) f64 {
    const separated = if (self.dark)
        std.math.clamp(initial, container_tone + 5, 100)
    else
        std.math.clamp(initial, 0, container_tone - 5);
    const tone = adjusted(separated, highest_surface, self.contrast.defaultCurve(4.5));
    return clampBackgroundTone(tone);
}

fn primaryContainerInitial(variant: Variant, palette: Palette, dark: bool) f64 {
    return switch (variant) {
        .neutral => if (dark) 30 else 90,
        .tonal_spot => if (dark) tMinC(palette, 35, 93) else tMaxC(palette, 0, 90, 1),
        .expressive => if (dark)
            tMaxC(palette, 30, 93, 1)
        else
            tMaxC(palette, 78, if (Hct.isCyan(palette.hue)) 88 else 90, 1),
        .vibrant => if (dark)
            tMinC(palette, 66, 93)
        else
            tMaxC(palette, 66, if (Hct.isCyan(palette.hue)) 88 else 93, 1),
    };
}

fn secondaryContainerInitial(variant: Variant, palette: Palette, dark: bool) f64 {
    return switch (variant) {
        .vibrant => if (dark) tMinC(palette, 30, 40) else tMaxC(palette, 84, 90, 1),
        .expressive => if (dark) 15 else tMaxC(palette, 90, 95, 1),
        .tonal_spot, .neutral => if (dark) 25 else 90,
    };
}

fn tertiaryContainerInitial(variant: Variant, palette: Palette, dark: bool) f64 {
    return switch (variant) {
        .neutral => if (dark) tMaxC(palette, 0, 93, 1) else tMaxC(palette, 0, 96, 1),
        .tonal_spot => tMaxC(palette, 0, if (dark) 93 else 100, 1),
        .expressive => tMaxC(palette, 75, if (Hct.isCyan(palette.hue)) 88 else (if (dark) @as(f64, 93) else 100), 1),
        .vibrant => if (dark) tMaxC(palette, 0, 93, 1) else tMaxC(palette, 72, 100, 1),
    };
}

pub fn colors(self: DynamicScheme) ColorScheme {
    const dark = self.dark;
    const level = self.contrast;
    const variant = self.variant;
    const primary_p = self.primary_palette;
    const secondary_p = self.secondary_palette;
    const tertiary_p = self.tertiary_palette;
    const neutral_p = self.neutral_palette;
    const error_p = self.error_palette;
    const yellow_neutral = Hct.isYellow(neutral_p.hue);

    const surface_tone: f64 = if (dark) 4 else if (yellow_neutral) 99 else if (variant == .vibrant) 97 else 98;
    const dim_tone: f64 = if (dark) 4 else if (yellow_neutral) 90 else if (variant == .vibrant) 85 else 87;
    const bright_tone: f64 = if (dark) 18 else surface_tone;
    const lowest_tone: f64 = if (dark) 0 else 100;
    const low_tone: f64 = if (dark) 6 else if (yellow_neutral) 98 else if (variant == .vibrant) 95 else 96;
    const container_tone: f64 = if (dark) 9 else if (yellow_neutral) 96 else if (variant == .vibrant) 92 else 94;
    const high_tone: f64 = if (dark) 12 else if (yellow_neutral) 94 else if (variant == .vibrant) 90 else 92;
    const highest_tone: f64 = if (dark) 15 else if (yellow_neutral) 92 else if (variant == .vibrant) 88 else 90;
    const highest_surface = if (dark) bright_tone else dim_tone;
    const inverse_tone: f64 = if (dark) 98 else 4;

    const extreme_surface_mult: f64 = switch (variant) {
        .neutral => 2.5,
        .tonal_spot => 1.7,
        .expressive => if (yellow_neutral) 2.7 else 1.75,
        .vibrant => 1.36,
    };
    const low_mult: f64 = switch (variant) {
        .neutral => 1.3,
        .tonal_spot => 1.25,
        .expressive => if (yellow_neutral) 1.3 else 1.15,
        .vibrant => 1.08,
    };
    const container_mult: f64 = switch (variant) {
        .neutral => 1.6,
        .tonal_spot => 1.4,
        .expressive => if (yellow_neutral) 1.6 else 1.3,
        .vibrant => 1.15,
    };
    const high_mult: f64 = switch (variant) {
        .neutral => 1.9,
        .tonal_spot => 1.5,
        .expressive => if (yellow_neutral) 1.95 else 1.45,
        .vibrant => 1.22,
    };
    const highest_mult: f64 = switch (variant) {
        .neutral => 2.2,
        .tonal_spot => 1.7,
        .expressive => if (yellow_neutral) 2.3 else 1.6,
        .vibrant => 1.29,
    };
    const neutral_fg_mult: f64 = switch (variant) {
        .neutral => 2.2,
        .tonal_spot => 1.7,
        .expressive => if (yellow_neutral) (if (dark) 3.0 else 2.3) else 1.6,
        .vibrant => 1,
    };

    const on_surface_initial = if (variant == .vibrant) tMaxC(neutral_p, 0, 100, 1.1) else highest_surface;
    const on_surface_tone = adjusted(on_surface_initial, highest_surface, level.defaultCurve(if (dark) 11 else 9));
    const on_surface_variant_tone = adjusted(highest_surface, highest_surface, level.defaultCurve(if (dark) 6 else 4.5));
    const outline_tone = adjusted(highest_surface, highest_surface, level.defaultCurve(3));
    const outline_variant_tone = adjusted(highest_surface, highest_surface, level.defaultCurve(1.5));
    const inverse_on_surface_tone = adjusted(inverse_tone, inverse_tone, level.defaultCurve(7));
    const inverse_primary_tone = adjusted(tMaxC(primary_p, 0, 100, 1), inverse_tone, level.defaultCurve(6));

    const primary_container_tone = self.resolveContainerTone(
        primaryContainerInitial(variant, primary_p, dark),
        highest_surface,
    );
    const primary_initial: f64 = switch (variant) {
        .neutral => if (dark) 80 else 40,
        .tonal_spot => if (dark) 80 else tMaxC(primary_p, 0, 100, 1),
        .expressive => tMaxC(
            primary_p,
            0,
            if (Hct.isYellow(primary_p.hue)) 25 else if (Hct.isCyan(primary_p.hue)) 88 else 98,
            1,
        ),
        .vibrant => tMaxC(primary_p, 0, if (Hct.isCyan(primary_p.hue)) 88 else 98, 1),
    };
    const primary_tone = self.resolveAccentTone(primary_initial, primary_container_tone, highest_surface);
    const on_primary_tone = adjusted(primary_tone, primary_tone, level.defaultCurve(6));
    const on_on_primary_tone = adjusted(on_primary_tone, on_primary_tone, level.defaultCurve(6));
    const on_primary_container_tone = adjusted(primary_container_tone, primary_container_tone, level.defaultCurve(6));
    const primary_fixed_tone = self.resolveContainerTone(
        primaryContainerInitial(variant, primary_p, false),
        highest_surface,
    );
    const primary_fixed_dim_tone = std.math.clamp(primary_fixed_tone - 5, 0, 100);
    const on_primary_fixed_tone = adjusted(primary_fixed_dim_tone, primary_fixed_dim_tone, level.defaultCurve(7));
    const on_primary_fixed_variant_tone = adjusted(primary_fixed_dim_tone, primary_fixed_dim_tone, level.defaultCurve(4.5));

    const secondary_container_tone = self.resolveContainerTone(
        secondaryContainerInitial(variant, secondary_p, dark),
        highest_surface,
    );
    const secondary_initial: f64 = switch (variant) {
        .neutral => if (dark) tMinC(secondary_p, 0, 98) else tMaxC(secondary_p, 0, 100, 1),
        .vibrant => tMaxC(secondary_p, 0, if (dark) 90 else 98, 1),
        .expressive, .tonal_spot => if (dark) 80 else tMaxC(secondary_p, 0, 100, 1),
    };
    const secondary_tone = self.resolveAccentTone(secondary_initial, secondary_container_tone, highest_surface);
    const on_secondary_tone = adjusted(secondary_tone, secondary_tone, level.defaultCurve(6));
    const on_secondary_container_tone = adjusted(secondary_container_tone, secondary_container_tone, level.defaultCurve(6));
    const secondary_fixed_tone = self.resolveContainerTone(
        secondaryContainerInitial(variant, secondary_p, false),
        highest_surface,
    );
    const secondary_fixed_dim_tone = std.math.clamp(secondary_fixed_tone - 5, 0, 100);
    const on_secondary_fixed_tone = adjusted(secondary_fixed_dim_tone, secondary_fixed_dim_tone, level.defaultCurve(7));
    const on_secondary_fixed_variant_tone = adjusted(secondary_fixed_dim_tone, secondary_fixed_dim_tone, level.defaultCurve(4.5));

    const tertiary_container_tone = self.resolveContainerTone(
        tertiaryContainerInitial(variant, tertiary_p, dark),
        highest_surface,
    );
    const tertiary_initial: f64 = switch (variant) {
        .expressive, .vibrant => tMaxC(
            tertiary_p,
            0,
            if (Hct.isCyan(tertiary_p.hue)) 88 else (if (dark) @as(f64, 98) else 100),
            1,
        ),
        .neutral, .tonal_spot => if (dark) tMaxC(tertiary_p, 0, 98, 1) else tMaxC(tertiary_p, 0, 100, 1),
    };
    const tertiary_tone = self.resolveAccentTone(tertiary_initial, tertiary_container_tone, highest_surface);
    const on_tertiary_tone = adjusted(tertiary_tone, tertiary_tone, level.defaultCurve(6));
    const on_tertiary_container_tone = adjusted(tertiary_container_tone, tertiary_container_tone, level.defaultCurve(6));
    const tertiary_fixed_tone = self.resolveContainerTone(
        tertiaryContainerInitial(variant, tertiary_p, false),
        highest_surface,
    );
    const tertiary_fixed_dim_tone = std.math.clamp(tertiary_fixed_tone - 5, 0, 100);
    const on_tertiary_fixed_tone = adjusted(tertiary_fixed_dim_tone, tertiary_fixed_dim_tone, level.defaultCurve(7));
    const on_tertiary_fixed_variant_tone = adjusted(tertiary_fixed_dim_tone, tertiary_fixed_dim_tone, level.defaultCurve(4.5));

    const error_container_initial = if (dark) tMinC(error_p, 30, 93) else tMaxC(error_p, 0, 90, 1);
    const error_container_tone = self.resolveContainerTone(error_container_initial, highest_surface);
    const error_initial = if (dark) tMinC(error_p, 0, 98) else tMaxC(error_p, 0, 100, 1);
    const error_tone = self.resolveAccentTone(error_initial, error_container_tone, highest_surface);
    const on_error_tone = adjusted(error_tone, error_tone, level.defaultCurve(6));
    const on_error_container_tone = adjusted(error_container_tone, error_container_tone, level.defaultCurve(4.5));

    const subtle_tone = highest_surface;
    const on_subtle_tone = adjusted(subtle_tone, subtle_tone, level.defaultCurve(6));

    const surface_rgb = resolveRgb(neutral_p, surface_tone, 1);
    const on_surface_rgb = resolveRgb(neutral_p, on_surface_tone, neutral_fg_mult);
    const surface_highest_rgb = resolveRgb(neutral_p, highest_tone, highest_mult);
    const primary_rgb = resolveRgb(primary_p, primary_tone, 1);

    return .{
        .primary = primary_rgb,
        .on_primary = resolveRgb(primary_p, on_primary_tone, 1),
        .on_on_primary = resolveRgb(primary_p, on_on_primary_tone, 1),
        .primary_container = resolveRgb(primary_p, primary_container_tone, 1),
        .on_primary_container = resolveRgb(primary_p, on_primary_container_tone, 1),
        .primary_container_subtle = resolveRgb(primary_p, subtle_tone, 1),
        .on_primary_container_subtle = resolveRgb(primary_p, on_subtle_tone, 1),
        .primary_fixed = resolveRgb(primary_p, primary_fixed_tone, 1),
        .primary_fixed_dim = resolveRgb(primary_p, primary_fixed_dim_tone, 1),
        .on_primary_fixed = resolveRgb(primary_p, on_primary_fixed_tone, 1),
        .on_primary_fixed_variant = resolveRgb(primary_p, on_primary_fixed_variant_tone, 1),
        .secondary = resolveRgb(secondary_p, secondary_tone, 1),
        .on_secondary = resolveRgb(secondary_p, on_secondary_tone, 1),
        .secondary_container = resolveRgb(secondary_p, secondary_container_tone, 1),
        .on_secondary_container = resolveRgb(secondary_p, on_secondary_container_tone, 1),
        .secondary_container_subtle = resolveRgb(secondary_p, subtle_tone, 1),
        .on_secondary_container_subtle = resolveRgb(secondary_p, on_subtle_tone, 1),
        .secondary_fixed = resolveRgb(secondary_p, secondary_fixed_tone, 1),
        .secondary_fixed_dim = resolveRgb(secondary_p, secondary_fixed_dim_tone, 1),
        .on_secondary_fixed = resolveRgb(secondary_p, on_secondary_fixed_tone, 1),
        .on_secondary_fixed_variant = resolveRgb(secondary_p, on_secondary_fixed_variant_tone, 1),
        .tertiary = resolveRgb(tertiary_p, tertiary_tone, 1),
        .on_tertiary = resolveRgb(tertiary_p, on_tertiary_tone, 1),
        .tertiary_container = resolveRgb(tertiary_p, tertiary_container_tone, 1),
        .on_tertiary_container = resolveRgb(tertiary_p, on_tertiary_container_tone, 1),
        .tertiary_container_subtle = resolveRgb(tertiary_p, subtle_tone, 1),
        .on_tertiary_container_subtle = resolveRgb(tertiary_p, on_subtle_tone, 1),
        .tertiary_fixed = resolveRgb(tertiary_p, tertiary_fixed_tone, 1),
        .tertiary_fixed_dim = resolveRgb(tertiary_p, tertiary_fixed_dim_tone, 1),
        .on_tertiary_fixed = resolveRgb(tertiary_p, on_tertiary_fixed_tone, 1),
        .on_tertiary_fixed_variant = resolveRgb(tertiary_p, on_tertiary_fixed_variant_tone, 1),
        .@"error" = resolveRgb(error_p, error_tone, 1),
        .on_error = resolveRgb(error_p, on_error_tone, 1),
        .error_container = resolveRgb(error_p, error_container_tone, 1),
        .on_error_container = resolveRgb(error_p, on_error_container_tone, 1),
        .error_container_subtle = resolveRgb(error_p, subtle_tone, 1),
        .on_error_container_subtle = resolveRgb(error_p, on_subtle_tone, 1),
        .background = surface_rgb,
        .on_background = on_surface_rgb,
        .surface = surface_rgb,
        .surface_dim = resolveRgb(neutral_p, dim_tone, if (dark) 1 else extreme_surface_mult),
        .surface_bright = resolveRgb(neutral_p, bright_tone, if (dark) extreme_surface_mult else 1),
        .surface_container_lowest = resolveRgb(neutral_p, lowest_tone, 1),
        .surface_container_low = resolveRgb(neutral_p, low_tone, low_mult),
        .surface_container = resolveRgb(neutral_p, container_tone, container_mult),
        .surface_container_high = resolveRgb(neutral_p, high_tone, high_mult),
        .surface_container_highest = surface_highest_rgb,
        .surface_variant = surface_highest_rgb,
        .surface_tint = primary_rgb,
        .on_surface = on_surface_rgb,
        .on_surface_variant = resolveRgb(neutral_p, on_surface_variant_tone, neutral_fg_mult),
        .outline = resolveRgb(neutral_p, outline_tone, neutral_fg_mult),
        .outline_variant = resolveRgb(neutral_p, outline_variant_tone, neutral_fg_mult),
        .inverse_surface = resolveRgb(neutral_p, inverse_tone, 1),
        .inverse_on_surface = resolveRgb(neutral_p, inverse_on_surface_tone, 1),
        .inverse_primary = resolveRgb(primary_p, inverse_primary_tone, 1),
        .shadow = 0,
        .scrim = 0,
    };
}

test "every 2025 variant and subtle role matches MCU across light, dark, and contrast levels" {
    const vectors = @import("vectors.zig");
    const variants = [_]Variant{ .tonal_spot, .expressive, .vibrant, .neutral };
    var column: usize = 0;
    for (variants) |variant| {
        for (vectors.seeds, 0..) |seed, i| {
            const level: Level = @fromBackingInt(@intCast(i % 3));
            for ([_]bool{ false, true }) |dark| {
                const actual = init(seed, variant, dark, level).colors();
                inline for (@typeInfo(ColorScheme).@"struct".field_names) |role| {
                    const expected = @field(vectors.expected, role)[column];
                    try std.testing.expectEqual(expected, @field(actual, role));
                }
                column += 1;
            }
        }
    }
    try std.testing.expectEqual(ColorScheme.light, tonalSpot(0x6750a4, false, .standard).colors());
    try std.testing.expectEqual(ColorScheme.dark, tonalSpot(0x6750a4, true, .standard).colors());
}
