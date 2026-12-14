const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const control = @import("control.zig");
const Elevation = @import("../tokens/elevation.zig").Level;
const shape = @import("../tokens/shape.zig");
const layer = @import("../tokens/layer.zig");
const Source = control.Source;

pub const Surface = struct {
    elevation: Elevation = .zero,
    radius: f32 = shape.none,
    fill: ?u24 = null,
    layout: dvui.BoxWidget.InitOptions = .{},
};

pub fn surface(src: Source, config: Surface, opts: dvui.Options) *dvui.BoxWidget {
    const c = theme.currentTheme().colors;
    const defaults = dvui.Options{ .name = "Surface" };
    const box = dvui.widgetAlloc(dvui.BoxWidget);
    box.init(src, config.layout, defaults.override(opts));
    const rs = box.data().borderRectScale();
    config.elevation.shadow(rs, config.radius, c.shadow);
    const fill = config.fill orelse config.elevation.surface(c);
    control.fill(rs, config.radius, layer.color(fill));
    return box;
}

pub const Card = struct {
    pub const Style = enum { elevated, filled, outlined };
    style: Style = .elevated,
    clickable: bool = false,
    disabled: bool = false,
    dragged: bool = false,
    layout: dvui.BoxWidget.InitOptions = .{},

    fn elevation(self: Card, state: layer.State) Elevation {
        const raised = self.style == .elevated;
        return switch (state) {
            .hovered => if (raised) .two else .one,
            .dragged => if (raised) .four else .three,
            else => if (raised) .one else .zero,
        };
    }
};

pub const CardWidget = struct {
    box: *dvui.BoxWidget,
    clicked: bool,
    previous_alpha: ?f32,

    pub fn deinit(self: CardWidget) void {
        if (self.previous_alpha) |alpha| dvui.alphaSet(alpha);
        self.box.deinit();
    }
};

pub fn card(src: Source, config: Card, opts: dvui.Options) CardWidget {
    const c = theme.currentTheme().colors;
    const defaults = dvui.Options{
        .name = "Card",
        .role = if (config.clickable) .button else null,
        .padding = .all(16),
    };
    const box = dvui.widgetAlloc(dvui.BoxWidget);
    box.init(src, config.layout, defaults.override(opts));
    const wd = box.data();
    const rs = wd.borderRectScale();
    var state = control.Interaction{};
    if (config.clickable) state = control.interact(wd, config.disabled);
    if (config.dragged and !config.disabled) {
        state.state = .dragged;
        state.opacity = state.state.opacity();
    }

    const base = switch (config.style) {
        .filled => c.surface_container_highest,
        .outlined => c.surface,
        .elevated => c.surface_container_low,
    };
    config.elevation(state.state).shadow(rs, shape.medium, c.shadow);
    const fill = layer.blend(base, c.on_surface, state.opacity);
    const muted = if (config.style == .filled) c.surface_variant else c.surface;
    // Resolve the translucent disabled fill against the surface so the shadow cannot darken the card interior.
    const disabled_fill = layer.blend(c.surface, muted, 0.38);
    const tint = layer.color(if (config.disabled) disabled_fill else fill);
    control.fill(rs, shape.medium, tint);
    if (config.style == .outlined) {
        const outline = if (state.focused) c.on_surface else c.outline_variant;
        const border = if (config.disabled) layer.color(c.outline).opacity(0.12) else layer.color(outline);
        control.outline(rs, shape.medium, 1, border);
    }
    if (state.focused) control.focusRing(rs, shape.medium);
    return .{
        .box = box,
        .clicked = state.clicked and !config.dragged,
        .previous_alpha = if (config.disabled) dvui.alpha(layer.disabled_content) else null,
    };
}

pub const Divider = struct {
    vertical: bool = false,
    start: f32 = 0,
    end: f32 = 0,
};

pub fn divider(src: Source, config: Divider, opts: dvui.Options) void {
    const length = config.start + config.end + 1;
    const defaults = dvui.Options{
        .name = "Divider",
        .expand = if (config.vertical) .vertical else .horizontal,
        .min_size_content = if (config.vertical) .{ .w = 1, .h = length } else .{ .w = length, .h = 1 },
    };
    var wd = dvui.WidgetData.init(src, .{}, defaults.override(opts));
    wd.register();
    defer control.end(&wd);
    const rs = wd.contentRectScale();
    const inset: dvui.Rect = if (config.vertical)
        .{ .y = config.start, .h = config.end }
    else
        .{ .x = config.start, .w = config.end };
    const r = rs.r.inset(inset.scale(rs.s, dvui.Rect.Physical));
    const tint = layer.color(theme.currentTheme().colors.outline_variant);
    r.fill(.{}, .{ .color = .{ .color = tint } });
}

test "card contents reserve padding, restore the parent and activate on release" {
    const Scene = struct {
        var activated = false;
        fn frame() !dvui.App.Result {
            const parent = dvui.parentGet().data().id;
            {
                const panel = card(@src(), .{ .clickable = true }, .{ .tag = "card" });
                defer panel.deinit();
                if (panel.clicked) activated = true;
                dvui.labelNoFmt(@src(), "Activity", .{}, .{ .tag = "child" });
                divider(@src(), .{}, .{ .tag = "line" });
            }
            try std.testing.expectEqual(parent, dvui.parentGet().data().id);
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    const outer = (try dvui.testing.tagGet("card")).rect;
    const child = (try dvui.testing.tagGet("child")).rect;
    const line = (try dvui.testing.tagGet("line")).rect;
    try std.testing.expectEqual(16 * line.h, child.x - outer.x);
    try std.testing.expectEqual(child.w, line.w);
    try dvui.testing.moveTo("card");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(Scene.activated);
}
