const std = @import("std");

pub const Vec = [3]f64;
pub const Matrix = [3]Vec;
pub const luminance = Vec{ 0.2126, 0.7152, 0.0722 };

pub fn dot(a: Vec, b: Vec) f64 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}

pub fn transform(matrix: Matrix, v: Vec) Vec {
    return .{ dot(matrix[0], v), dot(matrix[1], v), dot(matrix[2], v) };
}

pub fn linearize(channel: f64) f64 {
    const x = channel / 255;
    if (x <= 0.040449936) return x / 12.92 * 100;
    return std.math.pow(f64, (x + 0.055) / 1.055, 2.4) * 100;
}

pub fn delinearize(channel: f64) f64 {
    const x = channel / 100;
    if (x <= 0.0031308) return x * 12.92 * 255;
    return (1.055 * std.math.pow(f64, x, 1.0 / 2.4) - 0.055) * 255;
}

pub fn toLinear(rgb: u24) Vec {
    return .{
        linearize(@floatFromInt(rgb >> 16)),
        linearize(@floatFromInt((rgb >> 8) & 255)),
        linearize(@floatFromInt(rgb & 255)),
    };
}

pub fn fromLinear(linear: Vec) u24 {
    var rgb: u24 = 0;
    for (linear) |channel| {
        const byte = std.math.clamp(@round(delinearize(channel)), 0, 255);
        rgb = (rgb << 8) | @as(u24, @intFromFloat(byte));
    }
    return rgb;
}

pub fn xyzFromLinear(linear: Vec) Vec {
    return transform(.{
        .{ 0.41233895, 0.35762064, 0.18051042 },
        luminance,
        .{ 0.01932141, 0.11916382, 0.95034478 },
    }, linear);
}

pub fn linearFromXyz(xyz: Vec) Vec {
    return transform(.{
        .{ 3.2413774792388685, -1.5376652402851851, -0.49885366846268053 },
        .{ -0.9691452513005321, 1.8758853451067872, 0.04156585616912061 },
        .{ 0.05562093689691305, -0.20395524564742123, 1.0571799111220335 },
    }, xyz);
}

const kappa = 24389.0 / 27.0;

pub fn yFromTone(tone: f64) f64 {
    if (tone <= 8) return 100 * tone / kappa;
    const f = (tone + 16) / 116;
    return 100 * f * f * f;
}

pub fn toneFromY(y: f64) f64 {
    const t = y / 100;
    if (t <= 216.0 / 24389.0) return t * kappa;
    return 116 * std.math.cbrt(t) - 16;
}

test "CIE lightness is continuous at the linear threshold" {
    for ([_]f64{ 0, 1, 7.99, 8, 8.01, 50, 99, 100 }) |tone| {
        try std.testing.expectApproxEqAbs(tone, toneFromY(yFromTone(tone)), 1e-10);
    }
    try std.testing.expectApproxEqAbs(18.41865185, yFromTone(50), 1e-8);
}
