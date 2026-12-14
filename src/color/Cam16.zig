const std = @import("std");
const space = @import("space.zig");
const Vec = space.Vec;
const Cam16 = @This();

hue: f64,
chroma: f64,
j: f64,
q: f64,
m: f64,
s: f64,
j_star: f64,
a_star: f64,
b_star: f64,

// Material Color Utilities uses D65, a 50 L* background and average surround for both light and dark schemes.
const aw = 29.980997194447333;
const nbb = 1.0169191804458755;
const c = 0.69;
const z = 1.909169568483652;
const fl_root = 0.7894826179304937;
const n = 0.18418651851244416;
const chroma_factor = std.math.pow(f64, 1.64 - std.math.pow(f64, 0.29, n), 0.73);

fn adapt(x: f64) f64 {
    const p = std.math.pow(f64, @abs(x), 0.42);
    return std.math.copysign(400 * p / (p + 27.13), x);
}

fn inverseAdapt(x: f64) f64 {
    const base = 27.13 * @abs(x) / (400 - @abs(x));
    return std.math.copysign(std.math.pow(f64, @max(0, base), 1.0 / 0.42), x);
}

const Response = struct {
    radians: f64,
    magnitude: f64,
    u: f64,
    p2: f64,
};

fn response(linear: Vec) Response {
    // The solver's matrix combines XYZ conversion, cone responses and illuminant discounting before the nonlinear adaptation.
    const scaled = space.transform(.{
        .{ 0.001200833568784504, 0.002389694492170889, 0.0002795742885861124 },
        .{ 0.0005891086651375999, 0.0029785502573438758, 0.0003270666104008398 },
        .{ 0.00010146692491640572, 0.0005364214359186694, 0.0032979401770712076 },
    }, linear);
    const red = adapt(scaled[0]);
    const green = adapt(scaled[1]);
    const blue = adapt(scaled[2]);
    const a = (11 * red - 12 * green + blue) / 11;
    const b = (red + green - 2 * blue) / 9;

    return .{
        .radians = std.math.atan2(b, a),
        .magnitude = @sqrt(a * a + b * b),
        .u = red + green + 1.05 * blue,
        .p2 = 2 * red + green + 0.05 * blue,
    };
}

fn eccentricity(angle: f64) f64 {
    return 0.25 * (@cos(angle + 2) + 3.8) * (50000.0 / 13.0) * nbb;
}

pub fn hueRadians(linear: Vec) f64 {
    return response(linear).radians;
}

pub fn fromRgb(rgb: u24) Cam16 {
    return fromLinear(space.toLinear(rgb));
}

pub fn fromLinear(linear: Vec) Cam16 {
    const r = response(linear);
    const j = 100 * std.math.pow(f64, r.p2 * nbb / aw, c * z);
    const t = eccentricity(r.radians) * r.magnitude / (r.u + 0.305);
    const alpha = std.math.pow(f64, t, 0.9) * chroma_factor;
    const hue = @mod(std.math.radiansToDegrees(r.radians), 360);
    return fromJch(j, alpha * @sqrt(j / 100), hue);
}

pub fn fromJch(j: f64, chroma: f64, hue: f64) Cam16 {
    const angle = std.math.degreesToRadians(hue);
    const root = @sqrt(j / 100);
    const alpha = if (root == 0) 0 else chroma / root;
    const m = chroma * fl_root;
    const m_star = @log(1 + 0.0228 * m) / 0.0228;
    return .{
        .hue = hue,
        .chroma = chroma,
        .j = j,
        .q = (4.0 / c) * root * (aw + 4) * fl_root,
        .m = m,
        .s = 50 * @sqrt(alpha * c / (aw + 4)),
        .j_star = 1.7 * j / (1 + 0.007 * j),
        .a_star = m_star * @cos(angle),
        .b_star = m_star * @sin(angle),
    };
}

pub fn fromUcs(j: f64, a: f64, b: f64) Cam16 {
    const m = (@exp(0.0228 * @sqrt(a * a + b * b)) - 1) / 0.0228;
    const hue = @mod(std.math.radiansToDegrees(std.math.atan2(b, a)), 360);
    return fromJch(j / (1.7 - 0.007 * j), m / fl_root, hue);
}

pub fn distance(self: Cam16, other: Cam16) f64 {
    const delta = Vec{ self.j_star - other.j_star, self.a_star - other.a_star, self.b_star - other.b_star };
    return 1.41 * std.math.pow(f64, @sqrt(space.dot(delta, delta)), 0.63);
}

pub fn toRgb(self: Cam16) u24 {
    return space.fromLinear(linearFromJch(self.j, self.chroma, std.math.degreesToRadians(self.hue)));
}

pub fn linearFromJch(j: f64, chroma: f64, radians: f64) Vec {
    if (j == 0) return .{ 0, 0, 0 };

    const normalized = j / 100;
    const alpha = chroma / @sqrt(normalized);
    const t = std.math.pow(f64, alpha / chroma_factor, 1.0 / 0.9);
    const p1 = eccentricity(radians);
    const p2 = aw * std.math.pow(f64, normalized, 1.0 / c / z) / nbb;
    const cos = @cos(radians);
    const sin = @sin(radians);
    const gamma = 23 * (p2 + 0.305) * t / (23 * p1 + 11 * t * cos + 108 * t * sin);
    const a = gamma * cos;
    const b = gamma * sin;

    const scaled = Vec{
        inverseAdapt((460 * p2 + 451 * a + 288 * b) / 1403),
        inverseAdapt((460 * p2 - 891 * a - 261 * b) / 1403),
        inverseAdapt((460 * p2 - 220 * a - 6300 * b) / 1403),
    };
    return space.transform(.{
        .{ 1373.2198709594231, -1100.4251190754821, -7.278681089101213 },
        .{ -271.815969077903, 559.6580465940733, -32.46047482791194 },
        .{ 1.9622899599665666, -57.173814538844006, 308.7233197812385 },
    }, scaled);
}

test "MCU CAM16 primaries, white and black" {
    const cases = [_]struct { u24, [6]f64 }{
        .{ 0xff0000, .{ 27.408, 113.357, 46.445, 89.494, 91.889, 105.988 } },
        .{ 0x00ff00, .{ 142.139, 108.410, 79.331, 85.587, 78.604, 138.520 } },
        .{ 0x0000ff, .{ 282.788, 87.230, 25.465, 68.867, 93.674, 78.481 } },
        .{ 0xffffff, .{ 209.492, 2.869, 100, 2.265, 12.068, 155.521 } },
        .{ 0, .{ 0, 0, 0, 0, 0, 0 } },
    };
    for (cases) |case| {
        const rgb, const expected = case;
        const cam = fromRgb(rgb);
        const actual = [_]f64{ cam.hue, cam.chroma, cam.j, cam.m, cam.s, cam.q };
        for (expected, actual) |want, got| try std.testing.expectApproxEqAbs(want, got, 0.001);
        try std.testing.expectEqual(rgb, cam.toRgb());
        const restored = fromUcs(cam.j_star, cam.a_star, cam.b_star);
        try std.testing.expect(cam.distance(restored) < 1e-7);
    }
}
