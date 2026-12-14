const std = @import("std");
const Hct = @import("Hct.zig");
const Palette = @This();

hue: f64,
chroma: f64,

pub fn fromRgb(rgb: u24) Palette {
    const hct = Hct.fromRgb(rgb);
    return .{ .hue = hct.hue, .chroma = hct.chroma };
}

pub fn tone(self: Palette, value: f64) u24 {
    // MCU interpolates yellow at T99 to avoid a jump in hue just before white.
    if (value == 99 and self.hue >= 105 and self.hue < 125) {
        const rgb = self.tone(98);
        const r = ((rgb >> 16) + 256) / 2;
        const g = (((rgb >> 8) & 255) + 256) / 2;
        const b = ((rgb & 255) + 256) / 2;
        return (r << 16) | (g << 8) | b;
    }
    const hct = Hct{ .hue = self.hue, .chroma = self.chroma, .tone = value };
    return hct.toRgb();
}

fn maxChroma(self: Palette, value: f64) f64 {
    const limit = Hct{ .hue = self.hue, .chroma = 200, .tone = value };
    return limit.realized().chroma;
}

pub fn keyColor(self: Palette) Hct {
    var low: f64 = 0;
    var high: f64 = 100;
    while (low < high) {
        const mid = @floor((low + high) / 2);
        const available = self.maxChroma(mid);
        if (available >= self.chroma - 0.01) {
            // Among tones that can reach the requested chroma, prefer the one closest to T50.
            if (@abs(low - 50) < @abs(high - 50)) {
                high = mid;
            } else {
                if (low == mid) break;
                low = mid;
            }
        } else if (available < self.maxChroma(mid + 1)) {
            low = mid + 1;
        } else {
            high = mid;
        }
    }
    const key = Hct{ .hue = self.hue, .chroma = self.chroma, .tone = low };
    return key.realized();
}

test "MCU blue tonal palette" {
    const blue = fromRgb(0x0000ff);
    const tones = [_]f64{ 0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 95, 100 };
    const colors = [_]u24{
        0x000000, 0x00006e, 0x0001ac, 0x0000ef, 0x343dff, 0x5a64ff,
        0x7c84ff, 0x9da3ff, 0xbec2ff, 0xe0e0ff, 0xf1efff, 0xffffff,
    };
    for (tones, colors) |value, expected| try std.testing.expectEqual(expected, blue.tone(value));
}

test "key colors below and above the chroma limit" {
    const expected = [_]u24{ 0x797772, 0x7d7b00, 0xfefb00 };
    for ([_]f64{ 3, 48, 200 }, expected) |chroma, rgb| {
        const palette = Palette{ .hue = 110, .chroma = chroma };
        try std.testing.expectEqual(rgb, palette.keyColor().toRgb());
        try std.testing.expectEqual(if (chroma == 3) @as(u24, 0xfefcf9) else 0xfffee4, palette.tone(99));
    }
}
