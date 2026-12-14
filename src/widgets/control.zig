const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const Elevation = @import("../tokens/elevation.zig").Level;
const color = layer.color;

pub const Source = std.builtin.SourceLocation;
pub const Icon = struct { name: []const u8, tvg: []const u8 };

pub const Interaction = struct {
    clicked: bool = false,
    focused: bool = false,
    state: layer.State = .idle,
    opacity: f32 = 0,
};

pub fn interact(wd: *dvui.WidgetData, disabled: bool) Interaction {
    if (disabled) {
        if (dvui.captured(wd.id)) dvui.captureMouse(null, 0);
        if (dvui.focusedWidgetId() == wd.id) dvui.focusWidget(null, null, null);
        return .{};
    }
    dvui.tabIndexSet(wd.id, wd.options.tab_index, wd.rectScale().r);

    // Mouse focus is retained for keyboard activation, but the focus ring appears only after keyboard navigation.
    const pointer_focus = dvui.dataGetPtrDefault(null, wd.id, "md3_pointer_focus", bool, false);
    if (dvui.focusedWidgetId() != wd.id) pointer_focus.* = false;
    for (dvui.events()) |*e| {
        if (!dvui.eventMatchSimple(e, wd)) continue;
        switch (e.evt) {
            .mouse => |mouse| if (mouse.action == .press) {
                pointer_focus.* = true;
            },
            .key => pointer_focus.* = false,
            else => {},
        }
    }
    var hovered = false;
    const clicked = dvui.clicked(wd, .{ .hovered = &hovered });
    const focused = dvui.focusedWidgetId() == wd.id and !pointer_focus.*;
    var state: layer.State = .idle;
    if (hovered) state = .hovered;
    if (focused) state = .focused;
    if (dvui.captured(wd.id)) state = .pressed;

    return .{
        .clicked = clicked,
        .focused = focused,
        .state = state,
        .opacity = motion.transition(wd.id, "md3_state", state.opacity(), motion.short),
    };
}

pub fn begin(src: Source, size: dvui.Size, label: []const u8, opts: dvui.Options) dvui.WidgetData {
    const defaults = dvui.Options{
        .name = "Material button",
        .role = .button,
        .label = .{ .text = label },
        .min_size_content = size,
    };
    var wd = dvui.WidgetData.init(src, .{}, defaults.override(opts));
    wd.register();
    return wd;
}

pub fn end(wd: *dvui.WidgetData) void {
    wd.minSizeSetAndRefresh();
    wd.minSizeReportToParent();
}

pub fn fill(rs: dvui.RectScale, radius: f32, tint: dvui.Color) void {
    rs.r.fill(.round(radius * rs.s), .{ .color = .{ .color = tint }, .fade = 1 });
}

pub fn outline(rs: dvui.RectScale, radius: f32, width: f32, tint: dvui.Color) void {
    const inset = width * rs.s / 2;
    const rect = rs.r.insetAll(inset);
    rect.stroke(.round(@max(0, radius * rs.s - inset)), .{
        .color = .{ .color = tint },
        .thickness = width * rs.s,
    });
}

pub fn focusRing(rs: dvui.RectScale, radius: f32) void {
    const rect = rs.r.outsetAll(3.5 * rs.s);
    const tint = color(theme.currentTheme().colors.secondary);
    rect.stroke(.round((radius + 3.5) * rs.s), .{
        .color = .{ .color = tint },
        .thickness = 3 * rs.s,
    });
}

pub const Paint = struct {
    fill_color: ?u24 = null,
    ink: u24,
    border: ?u24 = null,
    elevation: Elevation = .zero,

    pub fn draw(self: Paint, rs: dvui.RectScale, radius: f32, state: Interaction, disabled: bool) dvui.Color {
        const c = theme.currentTheme().colors;
        if (disabled) {
            const muted = color(c.on_surface);
            if (self.fill_color != null) fill(rs, radius, muted.opacity(layer.disabled_container));
            if (self.border != null) outline(rs, radius, 1, muted.opacity(layer.disabled_container));
            return muted.opacity(layer.disabled_content);
        }

        self.elevation.shadow(rs, radius, c.shadow);
        if (self.fill_color) |base| {
            fill(rs, radius, color(layer.blend(base, self.ink, state.opacity)));
        } else if (state.opacity > 0) {
            fill(rs, radius, color(self.ink).opacity(state.opacity));
        }
        if (self.border) |border| outline(rs, radius, 1, color(border));
        if (state.focused) focusRing(rs, radius);
        return color(self.ink);
    }
};

pub fn icon(rs: dvui.RectScale, glyph: Icon, tint: dvui.Color) void {
    dvui.renderIcon(glyph.name, glyph.tvg, rs, .{ .colormod = tint }, .{}) catch |err| {
        dvui.logError(@src(), err, "rendering Material icon {s}", .{glyph.name});
    };
}

pub fn text(rs: dvui.RectScale, font: dvui.Font, label: []const u8, tint: dvui.Color) void {
    const size = font.textSize(label);
    const center = rs.r.center();
    const x = center.x - size.w * rs.s / 2;
    const y = center.y - size.h * rs.s / 2;
    const old = dvui.clip(rs.r);
    defer dvui.clipSet(old);
    dvui.renderText(.{
        .font = font,
        .text = label,
        .rs = rs,
        .p = .{ .x = x, .y = y },
        .color = tint,
    }) catch |err| dvui.logError(@src(), err, "rendering Material label", .{});
}

pub fn centered(rs: dvui.RectScale, width: f32, height: f32) dvui.RectScale {
    const center = rs.r.center();
    const w = width * rs.s;
    const h = height * rs.s;
    return .{
        .s = rs.s,
        .r = .{ .x = center.x - w / 2, .y = center.y - h / 2, .w = w, .h = h },
    };
}

pub fn toggleNode(wd: *dvui.WidgetData, selected: ?bool, disabled: bool) void {
    const ak = dvui.AccessKit;
    if (wd.accesskit_node()) |node| {
        if (disabled) {
            ak.nodeSetDisabled(node);
        } else {
            ak.nodeAddAction(node, ak.Action.focus);
            ak.nodeAddAction(node, ak.Action.click);
        }
        if (selected) |value| {
            ak.nodeSetToggled(node, if (value) ak.Toggled.ak_true else ak.Toggled.ak_false);
        } else {
            ak.nodeSetToggled(node, ak.Toggled.mixed);
        }
    }
}

pub fn checkmark(rs: dvui.RectScale, tint: dvui.Color) void {
    const scale = rs.r.w / 18;
    const origin = dvui.RectScale{ .r = rs.r, .s = scale };
    var path = dvui.Path.Builder.init(dvui.currentWindow().lifo());
    defer path.deinit();
    path.addPoint(origin.pointToPhysical(.{ .x = 3.7, .y = 9.3 }));
    path.addPoint(origin.pointToPhysical(.{ .x = 7, .y = 12.6 }));
    path.addPoint(origin.pointToPhysical(.{ .x = 14.3, .y = 5.3 }));
    dvui.Path.stroke(&.{path.build()}, .{ .thickness = 2 * scale, .color = .{ .color = tint } });
}
