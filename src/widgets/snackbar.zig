const std = @import("std");
const dvui = @import("dvui");
const design = @import("../design.zig");
const content = @import("content.zig");
const control = @import("control.zig");
const color = design.color;

pub const Snackbar = struct {
    pub const Result = enum { none, action, dismiss, timeout };
    action: ?content.TextAction = null,
    close: bool = false,
    close_tag: ?[]const u8 = null,
    close_disabled: bool = false,
    timeout_us: ?i32 = 4_000_000,
    width: f32 = 344,
};

pub fn snackbar(src: control.Source, message: []const u8, config: Snackbar, opts: dvui.Options) Snackbar.Result {
    const c = design.colors();
    const close_width: f32 = if (config.close) 48 else 0;
    const action_width = if (config.action) |action| action.width() + 8 else 0;
    const width = if (opts.rect) |rect| rect.w else @min(config.width, dvui.windowRect().w);
    var paragraph = content.Paragraph{ .value = message, .width = @max(1, width - 32 - action_width - close_width) };
    const stacked = config.action != null and paragraph.height() > 40;
    if (stacked) paragraph.width += action_width;
    const row = @max(48, paragraph.height() + 28);
    const height = if (stacked) row + 44 else row;
    const defaults = dvui.Options{
        .name = "Snackbar",
        .role = .status,
        .label = .{ .text = message },
        .min_size_content = .{ .w = width, .h = height },
    };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(opts));
    defer box.deinit();
    const wd = box.data();
    const progress = design.motion.enter(wd.id, "md3_snackbar_enter", design.motion.enter_duration);
    const prev_alpha = if (progress < 0.999) dvui.alpha(progress) else null;
    defer if (prev_alpha) |old| dvui.alphaSet(old);
    const rs = wd.contentRectScale();
    design.Elevation.three.shadow(rs, design.shape.extra_small, c.shadow);
    design.fill(rs, design.shape.extra_small, color(c.inverse_surface));
    const body = rs.rectToRectScale(.{ .x = 16, .y = 14, .w = paragraph.width, .h = height - 28 });
    paragraph.draw(body, c.inverse_on_surface);

    const right = rs.r.w / rs.s;
    var pause = rs.r.contains(dvui.currentWindow().mouse_pt);
    if (config.action) |action| {
        const x = right - action_width - (if (stacked) 0 else close_width);
        const y = if (stacked) row - 4 else (row - 40) / 2;
        const rect = dvui.Rect{ .x = x, .y = y, .w = action.width(), .h = 40 };
        var button = design.Control.init(@src(), .{
            .size = rect.size(),
            .label = action.label_text,
            .disabled = action.disabled,
        }, .{ .tag = action.tag, .rect = rect });
        defer button.deinit();
        const ink = color(c.inverse_primary);
        if (button.state.opacity > 0) design.fill(button.area, 20, ink.opacity(button.state.opacity));
        if (button.state.focused) {
            pause = true;
            design.outline(button.area, 20, 3, ink);
        }
        const tint = if (action.disabled) color(c.inverse_on_surface).opacity(design.layer.disabled_content) else ink;
        design.text(button.area, design.Typography.label_large.font(), action.label_text, tint);
        if (button.state.clicked) return .action;
    }
    if (config.close) {
        const rect = dvui.Rect{ .x = right - 48, .y = (row - 48) / 2, .w = 48, .h = 48 };
        var close = design.Control.init(@src(), .{
            .size = rect.size(),
            .label = "Close",
            .disabled = config.close_disabled,
        }, .{ .rect = rect, .tag = config.close_tag });
        defer close.deinit();
        const ink = color(c.inverse_on_surface);
        const circle = design.centered(close.area, 40, 40);
        if (close.state.opacity > 0) design.fill(circle, 20, ink.opacity(close.state.opacity));
        if (close.state.focused) {
            pause = true;
            design.outline(circle, 20, 3, ink);
        }
        const tint = if (config.close_disabled) ink.opacity(design.layer.disabled_content) else ink;
        design.icon(design.centered(circle, 24, 24), .{ .name = "Close", .tvg = dvui.entypo.cross }, tint);
        if (close.state.clicked) return .dismiss;
    }
    if (config.timeout_us) |timeout| {
        if (pause or dvui.firstFrame(wd.id)) {
            dvui.timer(wd.id, timeout);
        } else if (dvui.timerDoneOrNone(wd.id)) return .timeout;
    }
    return .none;
}

test "snackbar allows undo before the timeout" {
    const Scene = struct {
        var last: Snackbar.Result = .none;
        fn frame() !dvui.App.Result {
            const result = snackbar(@src(), "Archived", .{
                .timeout_us = 700_000,
                .action = .{ .label_text = "Undo", .tag = "undo" },
            }, .{});
            if (result != .none) last = result;
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.moveTo("undo");
    for (0..10) |_| _ = try dvui.testing.step(Scene.frame);
    try std.testing.expectEqual(Snackbar.Result.none, Scene.last);
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(Snackbar.Result.action, Scene.last);
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = -1, .y = -1 } });
    for (0..10) |_| _ = try dvui.testing.step(Scene.frame);
    try std.testing.expectEqual(Snackbar.Result.timeout, Scene.last);
}
