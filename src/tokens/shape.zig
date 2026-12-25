const std = @import("std");
const dvui = @import("dvui");

pub const none: f32 = 0;
pub const extra_small: f32 = 4;
pub const small: f32 = 8;
pub const medium: f32 = 12;
pub const large: f32 = 16;
pub const large_increased: f32 = 20;
pub const extra_large: f32 = 28;
pub const full: f32 = 9999;

pub const optical_centering: f32 = 0.11;

pub const Corners = struct {
    tl: f32 = 0,
    tr: f32 = 0,
    br: f32 = 0,
    bl: f32 = 0,

    pub fn all(radius: f32) Corners {
        return .{ .tl = radius, .tr = radius, .br = radius, .bl = radius };
    }

    pub fn horizontal(left: f32, right: f32) Corners {
        return .{ .tl = left, .tr = right, .br = right, .bl = left };
    }

    pub fn vertical(top: f32, bottom: f32) Corners {
        return .{ .tl = top, .tr = top, .br = bottom, .bl = bottom };
    }

    pub fn clamped(self: Corners, max_radius: f32) Corners {
        const limit = @max(0, max_radius);
        return .{
            .tl = std.math.clamp(self.tl, 0, limit),
            .tr = std.math.clamp(self.tr, 0, limit),
            .br = std.math.clamp(self.br, 0, limit),
            .bl = std.math.clamp(self.bl, 0, limit),
        };
    }

    pub fn inset(self: Corners, amount: f32) Corners {
        return .{
            .tl = @max(0, self.tl - amount),
            .tr = @max(0, self.tr - amount),
            .br = @max(0, self.br - amount),
            .bl = @max(0, self.bl - amount),
        };
    }

    pub fn outset(self: Corners, amount: f32) Corners {
        return .{
            .tl = @max(0, self.tl + amount),
            .tr = @max(0, self.tr + amount),
            .br = @max(0, self.br + amount),
            .bl = @max(0, self.bl + amount),
        };
    }

    pub fn lerp(self: Corners, target: Corners, amount: f32) Corners {
        return .{
            .tl = std.math.lerp(self.tl, target.tl, amount),
            .tr = std.math.lerp(self.tr, target.tr, amount),
            .br = std.math.lerp(self.br, target.br, amount),
            .bl = std.math.lerp(self.bl, target.bl, amount),
        };
    }

    pub fn maxRadius(self: Corners) f32 {
        return @max(@max(self.tl, self.tr), @max(self.br, self.bl));
    }

    pub fn opticalOffsetX(self: Corners) f32 {
        const left = (self.tl + self.bl) * 0.5;
        const right = (self.tr + self.br) * 0.5;
        return optical_centering * (left - right);
    }

    pub fn physical(self: Corners, scale: f32) dvui.CornerRect.Physical {
        return .{
            .tl = .round(@max(0, self.tl) * scale),
            .tr = .round(@max(0, self.tr) * scale),
            .br = .round(@max(0, self.br) * scale),
            .bl = .round(@max(0, self.bl) * scale),
        };
    }
};
