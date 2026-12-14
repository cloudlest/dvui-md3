const std = @import("std");
const dvui = @import("dvui");
const design = @import("../design.zig");
const content = @import("content.zig");
const control = @import("control.zig");

pub const Tooltip = struct {
    pub const Result = enum { hidden, visible, action };
    anchor: dvui.Rect.Physical,
    anchor_id: ?dvui.Id = null,
    rich: bool = false,
    title: ?[]const u8 = null,
    action: ?content.TextAction = null,
    delay_us: i32 = 500_000,
    show: bool = false,
};

const State = struct {
    waiting: bool = false,
    visible: bool = false,
    dismissed: bool = false,
};

fn shouldShow(id: dvui.Id, state: *State, config: Tooltip, bounds: dvui.Rect) bool {
    const window = dvui.currentWindow();
    const mouse = window.mouse_pt;
    const owns_focus = config.anchor_id != null and dvui.focusedWidgetId() == config.anchor_id;
    const hovered = config.anchor.contains(mouse) and window.subwindows.windowFor(mouse) == dvui.subwindowCurrentId();
    const target = dvui.windowRectScale().rectToPhysical(bounds);
    const bridge = target.outsetAll(8 * dvui.windowNaturalScale());
    const interactive = config.action != null and state.visible and bridge.contains(mouse);
    if (!(config.show or owns_focus or hovered or interactive)) {
        state.* = .{};
        return false;
    }
    if (state.dismissed) return false;
    if (state.visible) {
        for (dvui.events()) |*event| {
            if (event.handled or event.evt != .key or event.evt.key.code != .escape) continue;
            event.handle(@src(), dvui.parentGet().data());
            state.dismissed = true;
            return false;
        }
    }
    if (config.show or owns_focus or config.delay_us <= 0) return true;
    if (!state.waiting) {
        state.waiting = true;
        dvui.timer(id, config.delay_us);
        return false;
    }
    return dvui.timerDoneOrNone(id);
}

pub fn tooltip(src: control.Source, message: []const u8, config: Tooltip, opts: dvui.Options) Tooltip.Result {
    const c = design.colors();
    const rich = config.rich or config.title != null or config.action != null;
    const role: design.Typography = if (rich) .body_medium else .body_small;
    const screen = dvui.windowRect();
    const anchor = dvui.windowRectScale().rectFromPhysical(config.anchor);
    const natural = @ceil(role.font().textSize(message).w) + 16;
    const preferred: f32 = if (rich) 256 else std.math.clamp(natural, 40, 200);
    const width = @max(1, @min(preferred, screen.w - 16));
    const inset: f32 = if (rich) 16 else 8;
    const paragraph = design.Paragraph{ .value = message, .role = role, .width = @max(1, width - 2 * inset) };
    const top: f32 = if (config.title != null) 36 else if (rich) 12 else 4;
    const bottom: f32 = if (config.action != null) 56 else if (rich) 12 else 4;
    const height = top + paragraph.height() + bottom;
    const above = anchor.y - 8 - height;
    const y = if (above < 8) anchor.y + anchor.h + 8 else above;
    const rect = dvui.Rect{
        .x = @max(8, @min(anchor.x + (anchor.w - width) / 2, screen.w - width - 8)),
        .y = @max(8, @min(y, screen.h - height - 8)),
        .w = width,
        .h = height,
    };
    const id = dvui.parentGet().extendId(src, opts.id_extra orelse 0);
    const state = dvui.dataGetPtrDefault(null, id, "tooltip", State, .{});
    state.visible = shouldShow(id, state, config, rect);
    if (!state.visible) {
        if (dvui.focusedSubwindowId() == id) dvui.focusSubwindow(null, null);
        return .hidden;
    }
    const options = opts.override(.{ .rect = rect, .role = .tooltip, .label = .{ .text = message } });
    var popup: dvui.FloatingWidget = undefined;
    popup.init(src, .{ .mouse_events = config.action != null }, options);
    defer popup.deinit();
    const rs = popup.data().contentRectScale();
    const ink = if (rich) c.on_surface_variant else c.inverse_on_surface;
    if (rich) {
        design.Elevation.two.shadow(rs, 12, c.shadow);
        design.fill(rs, 12, design.color(c.surface_container));
    } else design.fill(rs, 4, design.color(c.inverse_surface));
    if (config.title) |title| {
        const heading = rs.rectToRectScale(.{ .x = 16, .y = 12, .w = paragraph.width, .h = 20 });
        design.label(heading, .title_small, title, ink, false);
    }
    const area = rs.rectToRectScale(.{ .x = inset, .y = top, .w = paragraph.width, .h = height - top - bottom });
    paragraph.draw(area, ink);
    if (config.action) |action| {
        if (config.show and dvui.firstFrame(id)) dvui.focusSubwindow(id, null);
        if (action.draw(@src(), 8, height - 48)) {
            state.dismissed = true;
            dvui.focusSubwindow(popup.prev_windowInfo.id, null);
            return .action;
        }
    }
    return .visible;
}

test "plain tooltip waits on hover and disappears on exit" {
    const Scene = struct {
        var result: Tooltip.Result = .hidden;
        fn frame() !dvui.App.Result {
            const anchor = dvui.Rect.Physical{ .x = 80, .y = 60, .w = 40, .h = 40 };
            result = tooltip(@src(), "Help", .{ .anchor = anchor }, .{});
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 96, .y = 80 } });
    _ = try dvui.testing.step(Scene.frame);
    try std.testing.expectEqual(Tooltip.Result.hidden, Scene.result);
    for (0..7) |_| _ = try dvui.testing.step(Scene.frame);
    try std.testing.expectEqual(Tooltip.Result.visible, Scene.result);
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 4, .y = 4 } });
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(Tooltip.Result.hidden, Scene.result);
}
