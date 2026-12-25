const dvui = @import("dvui");
const std = @import("std");

pub const sources = [_]dvui.Font.Source{
    .{ .family = dvui.Font.array("Google Sans Flex"), .bytes = @embedFile("../fonts/GoogleSansFlex-Regular.ttf") },
    .{ .family = dvui.Font.array("Google Sans Flex Medium"), .bytes = @embedFile("../fonts/GoogleSansFlex-Medium.ttf") },
};

pub const Style = struct {
    size: f32,
    line_height: f32,
    weight: u16,
    tracking: f32,

    fn init(size: f32, height: f32, weight: u16, tracking: f32) Style {
        return .{ .size = size, .line_height = height, .weight = weight, .tracking = tracking };
    }

    pub fn font(self: Style) dvui.Font {
        // DVUI measures the capital M. Google Sans Flex has 1432 cap units and 2504 ascent-to-descent units per 2000-unit em.
        const cap = @round(self.size * 1432 / 2000);
        const face = dvui.Font.find(.{
            .family = if (self.weight >= 500) "Google Sans Flex Medium" else "Google Sans Flex",
            .size = cap,
            .line_height_factor = self.line_height / (cap * 2504 / 1432),
        });
        return face.withLetterSpacing(self.tracking / cap);
    }
};

pub const Role = enum {
    display_large,
    display_medium,
    display_small,
    headline_large,
    headline_medium,
    headline_small,
    title_large,
    title_medium,
    title_small,
    body_large,
    body_medium,
    body_small,
    label_large,
    label_medium,
    label_small,

    pub fn style(self: Role) Style {
        return switch (self) {
            .display_large => .init(57, 64, 400, 0),
            .display_medium => .init(45, 52, 400, 0),
            .display_small => .init(36, 44, 400, 0),
            .headline_large => .init(32, 40, 400, 0),
            .headline_medium => .init(28, 36, 400, 0),
            .headline_small => .init(24, 32, 400, 0),
            .title_large => .init(22, 28, 400, 0),
            .title_medium => .init(16, 24, 500, 0),
            .title_small => .init(14, 20, 500, 0),
            .body_large => .init(16, 24, 400, 0),
            .body_medium => .init(14, 20, 400, 0),
            .body_small => .init(12, 16, 400, 0),
            .label_large => .init(14, 20, 500, 0),
            .label_medium => .init(12, 16, 500, 0),
            .label_small => .init(11, 16, 500, 0),
        };
    }

    pub fn font(self: Role) dvui.Font {
        return self.style().font();
    }
};

test "type scale" {
    try std.testing.expectEqual(15, @typeInfo(Role).@"enum".field_names.len);
    try std.testing.expectEqual(500, Role.label_large.style().weight);
    try std.testing.expectEqual(16, Role.body_large.style().size);
    try std.testing.expectEqual(64, Role.display_large.style().line_height);
}
