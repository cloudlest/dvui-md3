const std = @import("std");
const space = @import("space.zig");
const Cam16 = @import("Cam16.zig");
const Hct = @This();
const Vec = space.Vec;

hue: f64,
chroma: f64,
tone: f64,

pub fn isBlue(hue: f64) bool {
    return hue >= 250 and hue < 270;
}

pub fn isYellow(hue: f64) bool {
    return hue >= 105 and hue < 125;
}

pub fn isCyan(hue: f64) bool {
    return hue >= 170 and hue < 207;
}

pub fn fromRgb(rgb: u24) Hct {
    const linear = space.toLinear(rgb);
    const cam = Cam16.fromLinear(linear);
    return .{
        .hue = cam.hue,
        .chroma = cam.chroma,
        .tone = space.toneFromY(space.dot(linear, space.luminance)),
    };
}

pub fn toRgb(self: Hct) u24 {
    const y = space.yFromTone(std.math.clamp(self.tone, 0, 100));
    if (self.chroma < 0.0001 or self.tone < 0.0001 or self.tone > 99.9999) {
        return space.fromLinear(.{ y, y, y });
    }

    const radians = std.math.degreesToRadians(@mod(self.hue, 360));
    const linear = solveLightness(radians, self.chroma, y) orelse gamutBoundary(radians, y);
    return space.fromLinear(linear);
}

pub fn realized(self: Hct) Hct {
    return fromRgb(self.toRgb());
}

fn solveLightness(angle: f64, chroma: f64, y: f64) ?Vec {
    var j = @sqrt(y) * 11;
    for (0..5) |iteration| {
        const linear = Cam16.linearFromJch(j, chroma, angle);
        if (@min(linear[0], linear[1], linear[2]) < 0) return null;

        const actual = space.dot(linear, space.luminance);
        if (actual <= 0) return null;
        if (iteration == 4 or @abs(actual - y) < 0.002) {
            if (@max(linear[0], linear[1], linear[2]) > 100.01) return null;
            return linear;
        }

        // Y is approximately quadratic in J, so Newton's derivative can be estimated as 2Y/J without another conversion.
        j -= (actual - y) * j / (2 * actual);
    }
    unreachable;
}

fn between(start: f64, angle: f64, end: f64) bool {
    return @mod(angle - start, std.math.tau) < @mod(end - start, std.math.tau);
}

fn edgeIntersection(y: f64, edge: usize) ?Vec {
    const axis = edge / 4;
    var v: Vec = .{ 0, 0, 0 };
    if (edge & 2 != 0) v[(axis + 1) % 3] = 100;
    if (edge & 1 != 0) v[(axis + 2) % 3] = 100;
    v[axis] = (y - space.dot(v, space.luminance)) / space.luminance[axis];
    if (v[axis] < 0 or v[axis] > 100) return null;
    return v;
}

const Segment = struct {
    left: Vec,
    right: Vec,
    left_hue: f64,
    right_hue: f64,

    fn cut(self: *Segment, angle: f64, point: Vec, hue: f64) void {
        if (between(self.left_hue, angle, hue)) {
            self.right = point;
            self.right_hue = hue;
        } else {
            self.left = point;
            self.left_hue = hue;
        }
    }

    fn interpolate(self: Segment, t: f64) Vec {
        var result: Vec = undefined;
        for (&result, self.left, self.right) |*value, a, b| value.* = a + (b - a) * t;
        return result;
    }
};

fn bracketHue(angle: f64, y: f64) Segment {
    var segment: ?Segment = null;
    var uncut = true;
    for (0..12) |edge| {
        const point = edgeIntersection(y, edge) orelse continue;
        const hue = Cam16.hueRadians(point);
        if (segment) |*s| {
            if (uncut or between(s.left_hue, hue, s.right_hue)) {
                s.cut(angle, point, hue);
                uncut = false;
            }
        } else {
            segment = .{ .left = point, .right = point, .left_hue = hue, .right_hue = hue };
        }
    }
    return segment.?;
}

fn gamutBoundary(angle: f64, y: f64) Vec {
    var segment = bracketHue(angle, y);
    for (0..3) |axis| {
        const a = space.delinearize(segment.left[axis]) - 0.5;
        const b = space.delinearize(segment.right[axis]) - 0.5;
        if (a == b) continue;

        // Bisect at half-integer sRGB boundaries. Further refinement within one quantization cell cannot change the output byte.
        var left = if (a < b) @floor(a) else @ceil(a);
        var right = if (a < b) @ceil(b) else @floor(b);
        while (@abs(right - left) > 1) {
            const mid = @floor((left + right) / 2);
            const value = space.linearize(mid + 0.5);
            const t = (value - segment.left[axis]) / (segment.right[axis] - segment.left[axis]);
            const point = segment.interpolate(t);
            const hue = Cam16.hueRadians(point);
            if (between(segment.left_hue, angle, hue)) {
                right = mid;
            } else {
                left = mid;
            }
            segment.cut(angle, point, hue);
        }
    }
    return segment.interpolate(0.5);
}

test "MCU HCT solver round trips and RGB grid" {
    for ([_]u24{ 0xfe0315, 0x15fe03, 0x0315fe, 0, 0xffffff }) |rgb| {
        try std.testing.expectEqual(rgb, fromRgb(rgb).toRgb());
    }
    for (0..4096) |i| {
        const r = (i >> 8) * 17;
        const g = ((i >> 4) & 15) * 17;
        const b = (i & 15) * 17;
        const rgb: u24 = @intCast((r << 16) | (g << 8) | b);
        const xyz = space.xyzFromLinear(space.toLinear(rgb));
        try std.testing.expectEqual(rgb, space.fromLinear(space.linearFromXyz(xyz)));
        try std.testing.expectEqual(rgb, fromRgb(rgb).toRgb());
    }
}

test "out of gamut requests match MCU across the hue seam and at extreme tones" {
    const cases = [_]struct { f64, [5]u24 }{
        .{ 360, .{ 0x0f0004, 0x3e001d, 0xe7007d, 0xffd9e2, 0xfffbff } },
        .{ 42, .{ 0x0c0200, 0x360f00, 0xcc4f00, 0xffdbcd, 0xfffbff } },
        .{ 100, .{ 0x050400, 0x211b00, 0x897700, 0xffe245, 0xfffbff } },
        .{ 210, .{ 0x000506, 0x001f24, 0x008392, 0x99f0ff, 0xf6feff } },
        .{ -27, .{ 0x0c000d, 0x37003a, 0xd000d8, 0xffd6f7, 0xfffbff } },
    };
    for (cases) |case| {
        for ([_]f64{ 1, 10, 50, 90, 99 }, case[1]) |tone, rgb| {
            const hct = Hct{ .hue = case[0], .chroma = 200, .tone = tone };
            try std.testing.expectEqual(rgb, hct.toRgb());
        }
    }
}
