const md3 = @import("md3");
const dvui = md3.dvui;
const design = md3.design;
const Source = @import("std").builtin.SourceLocation;

pub fn bookmark(src: Source, saved: *bool, disabled: bool, opts: dvui.Options) bool {
    var item = design.Control.init(src, .{
        .size = .{ .w = 176, .h = 64 },
        .label = "Save for later",
        .selected = saved.*,
        .disabled = disabled,
    }, opts);
    defer item.deinit();

    if (item.state.clicked) saved.* = !saved.*;
    const tint = item.draw(.{
        .treatment = if (saved.*) .tertiary_container else .surface,
        .elevation = .one,
        .hover_elevation = .two,
        .radius = design.shape.large,
    });
    const inset = item.animate("bookmark", if (saved.*) 14 else 18, design.motion.medium);
    const star = item.area.rectToRectScale(.{ .x = inset, .y = 20, .w = 24, .h = 24 });
    const title = item.area.rectToRectScale(.{ .x = 48, .w = 112, .h = 64 });
    const glyph = if (saved.*) dvui.entypo.star else dvui.entypo.star_outlined;
    design.icon(star, .{ .name = "Bookmark", .tvg = glyph }, tint);
    const caption = if (saved.*) "Saved" else "Save for later";
    design.text(title, design.Typography.title_small.font(), caption, tint);
    return item.state.clicked;
}
