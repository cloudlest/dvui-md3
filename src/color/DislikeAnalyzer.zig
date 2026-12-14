const std = @import("std");
const Hct = @import("Hct.zig");

pub fn isDisliked(color: Hct) bool {
    const hue = @round(color.hue);
    return hue >= 90 and hue <= 111 and @round(color.chroma) > 16 and @round(color.tone) < 65;
}

pub fn fixIfDisliked(color: Hct) Hct {
    if (!isDisliked(color)) return color;
    var adjusted = color;
    adjusted.tone = 70;
    return adjusted.realized();
}

test "MCU dark yellow greens and Monk skin tone scale" {
    const greens = [_]u24{ 0x95884b, 0x716b40, 0xb08e00, 0x4c4308, 0x464521 };
    for (greens) |rgb| {
        const color = Hct.fromRgb(rgb);
        try std.testing.expect(isDisliked(color));
        try std.testing.expect(!isDisliked(fixIfDisliked(color)));
    }

    const scale = [_]u24{ 0xf6ede4, 0xf3e7db, 0xf7ead0, 0xeadaba, 0xd7bd96, 0xa07e56, 0x825c43, 0x604134, 0x3a312a, 0x292420 };
    for (scale) |rgb| try std.testing.expectEqual(rgb, fixIfDisliked(Hct.fromRgb(rgb)).toRgb());
}
