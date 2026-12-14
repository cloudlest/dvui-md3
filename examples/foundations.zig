const md3 = @import("md3");
const dvui = md3.dvui;
const color = md3.layer.color;
const Role = md3.typography.Role;
const centered = dvui.LabelWidget.InitOptions{ .align_x = 0.5, .align_y = 0.5 };

pub fn frame() !dvui.App.Result {
    const c = md3.currentTheme().colors;
    dvui.windowRectPixels().fill(.{}, .{ .color = .{ .color = color(c.surface) } });
    var y: f32 = 20;
    inline for (@typeInfo(Role).@"enum".field_names, 0..) |_, i| {
        const role: Role = @fromBackingInt(@intCast(i));
        const text = switch (role) {
            .display_large => "Display large",
            .display_medium => "Display medium",
            .display_small => "Display small",
            .headline_large => "Headline large",
            .headline_medium => "Headline medium",
            .headline_small => "Headline small",
            .title_large => "Title large",
            .title_medium => "Title medium",
            .title_small => "Title small",
            .body_large => "Body large",
            .body_medium => "Body medium",
            .body_small => "Body small",
            .label_large => "Label large",
            .label_medium => "Label medium",
            .label_small => "Label small",
        };
        const height = role.style().line_height;
        const rect = dvui.Rect{ .x = 24, .y = y, .w = 380, .h = height };
        dvui.labelNoFmt(@src(), text, .{}, .{ .id_extra = i, .rect = rect, .font = role.font(), .padding = .{} });
        y += height + 3;
    }

    inline for (@typeInfo(md3.Elevation).@"enum".field_names, 0..) |_, i| {
        const level: md3.Elevation = @fromBackingInt(@intCast(i));
        const x = 424 + 120 * (i % 3);
        const top = 32 + (i / 3) * 120;
        const rect = dvui.Rect{ .x = x, .y = top, .w = 96, .h = 84 };
        const rs = dvui.parentGet().screenRectScale(rect);
        level.shadow(rs, 16, c.shadow);
        rs.r.fill(.round(16 * rs.s), .{ .color = .{ .color = color(level.surface(c)) }, .fade = 1 });
        const label = @import("std").fmt.comptimePrint("Level {d}", .{i});
        dvui.labelNoFmt(@src(), label, centered, .{ .id_extra = i, .rect = rect });
    }

    inline for (.{ "primary", "secondary", "tertiary", "error" }, 0..) |name, i| {
        const fill = @field(c, name);
        const ink = @field(c, "on_" ++ name);
        const states = [_]md3.layer.State{ .idle, .hovered, .pressed, .dragged };
        for (states, 0..) |state, j| {
            const x = 424 + 86 * @as(f32, @floatFromInt(j));
            const rect = dvui.Rect{ .x = x, .y = 286 + 50 * i, .w = 80, .h = 44 };
            const rs = dvui.parentGet().screenRectScale(rect);
            const tint = md3.layer.blend(fill, ink, state.opacity());
            rs.r.fill(.round(8 * rs.s), .{ .color = .{ .color = color(tint) }, .fade = 1 });
            dvui.labelNoFmt(@src(), @tagName(state), centered, .{
                .id_extra = 4 * i + j,
                .rect = rect,
                .color_text = .{ .color = color(ink) },
            });
        }
    }
    return .ok;
}
