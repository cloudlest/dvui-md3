const std = @import("std");
const space = @import("space.zig");

pub fn ratioOfYs(a: f64, b: f64) f64 {
    return (@max(a, b) + 5) / (@min(a, b) + 5);
}

pub fn ratioOfTones(a: f64, b: f64) f64 {
    const first = space.yFromTone(std.math.clamp(a, 0, 100));
    const second = space.yFromTone(std.math.clamp(b, 0, 100));
    return ratioOfYs(first, second);
}

fn candidate(y: f64, target: f64, ratio: f64, margin: f64) ?f64 {
    if (ratioOfYs(y, target) < ratio - 0.04) return null;
    const tone = space.toneFromY(target) + margin;
    if (tone < 0 or tone > 100) return null;
    return tone;
}

pub fn lighter(tone: f64, ratio: f64) ?f64 {
    if (tone < 0 or tone > 100) return null;
    const y = space.yFromTone(tone);
    return candidate(y, ratio * (y + 5) - 5, ratio, 0.4);
}

pub fn darker(tone: f64, ratio: f64) ?f64 {
    if (tone < 0 or tone > 100) return null;
    const y = space.yFromTone(tone);
    return candidate(y, (y + 5) / ratio - 5, ratio, -0.4);
}

pub fn foregroundTone(background: f64, ratio: f64) f64 {
    const light = lighter(background, ratio) orelse 100;
    const dark = darker(background, ratio) orelse 0;
    const light_ratio = ratioOfTones(light, background);
    const dark_ratio = ratioOfTones(dark, background);

    if (@round(background) < 60) {
        // Near the contrast crossover, tiny differences between two failing ratios would otherwise flip white text to black.
        const tie = @abs(light_ratio - dark_ratio) < 0.1 and light_ratio < ratio and dark_ratio < ratio;
        if (light_ratio >= ratio or light_ratio >= dark_ratio or tie) return light;
        return dark;
    }
    if (dark_ratio >= ratio or dark_ratio >= light_ratio) return dark;
    return light;
}

test "MCU contrast bounds and unreachable ratios" {
    try std.testing.expectApproxEqAbs(21, ratioOfTones(-10, 110), 0.001);
    try std.testing.expect(lighter(90, 10) == null);
    try std.testing.expect(darker(10, 20) == null);
    for ([_]f64{ -10, 110 }) |tone| {
        try std.testing.expect(lighter(tone, 2) == null);
        try std.testing.expect(darker(tone, 2) == null);
    }
    try std.testing.expect(ratioOfTones(lighter(30, 4.5).?, 30) >= 4.5);
    try std.testing.expect(ratioOfTones(darker(80, 4.5).?, 80) >= 4.5);
}
