const std = @import("std");
const dvui = @import("dvui");
const design = @import("../design.zig");
const control = @import("control.zig");
const layer = design.layer;
const color = design.color;

pub const TitleBar = struct {
    pub const Action = enum { none, minimize, maximize, restore, close };
    pub const Result = struct {
        action: Action = .none,
        bounds: dvui.Rect.Physical,
    };

    pub const Caption = struct {
        visible: bool = true,
        disabled: bool = false,
        glyph: ?control.Icon = null,
        label: ?[]const u8 = null,
        tag: ?[]const u8 = null,
    };

    height: f32 = 48,
    title_alignment: enum { start, center, end } = .start,
    typography: design.Typography = .title_medium,
    background: ?u24 = null,
    divider: bool = false,
    icon: ?control.Icon = null,
    show_title: bool = true,
    active: bool = true,
    maximized: bool = false,
    controls: enum { left, right } = .right,
    minimize: Caption = .{},
    maximize: Caption = .{},
    restore: Caption = .{},
    close: Caption = .{},
};

const Button = struct {
    action: TitleBar.Action,
    caption: TitleBar.Caption,
    label: []const u8,

    fn draw(self: Button, index: usize, rect: dvui.Rect, ink: u24) bool {
        const c = design.colors();
        const disabled = self.caption.disabled;
        var item = design.Control.init(@src(), .{
            .size = rect.size(),
            .label = self.caption.label orelse self.label,
            .disabled = disabled,
        }, .{ .rect = rect, .id_extra = index, .tag = self.caption.tag });
        defer item.deinit();

        const size = @min(40, rect.w, rect.h);
        const circle = design.centered(item.area, size, size);
        const paint = design.Paint{ .ink = if (self.action == .close) c.@"error" else ink };
        var state = item.state;
        state.focused = false;
        const state_tint = paint.draw(circle, size / 2, state, disabled);
        if (item.state.focused) {
            const diameter = @min(48, rect.w, rect.h);
            design.outline(design.centered(item.area, diameter, diameter), diameter / 2, 3, color(c.secondary));
        }
        const tint = if (disabled) state_tint else color(ink);
        const glyph = design.centered(item.area, 16, 16);
        const clip = dvui.clip(item.area.r);
        defer dvui.clipSet(clip);
        if (self.caption.glyph) |icon| {
            design.icon(glyph, icon, tint);
        } else {
            drawGlyph(self.action, glyph, tint);
        }
        return item.state.clicked;
    }
};

fn stroke(rs: dvui.RectScale, points: []const dvui.Point, tint: dvui.Color) void {
    var path = dvui.Path.Builder.init(dvui.currentWindow().lifo());
    defer path.deinit();
    for (points) |p| path.addPoint(rs.pointToPhysical(p));
    dvui.Path.stroke(&.{path.build()}, .{ .thickness = 1.5 * rs.s, .color = .{ .color = tint } });
}

fn drawGlyph(action: TitleBar.Action, rs: dvui.RectScale, tint: dvui.Color) void {
    switch (action) {
        .none => unreachable,
        .minimize => stroke(rs, &.{ .{ .x = 1, .y = 8 }, .{ .x = 15, .y = 8 } }, tint),
        .maximize => design.outline(rs, 0, 1.5, tint),
        .restore => {
            stroke(rs, &.{
                .{ .x = 5, .y = 3 },   .{ .x = 5, .y = 1 },
                .{ .x = 15, .y = 1 },  .{ .x = 15, .y = 11 },
                .{ .x = 13, .y = 11 },
            }, tint);
            design.outline(rs.rectToRectScale(.{ .y = 4, .w = 12, .h = 12 }), 0, 1.5, tint);
        },
        .close => {
            stroke(rs, &.{ .{ .x = 2, .y = 2 }, .{ .x = 14, .y = 14 } }, tint);
            stroke(rs, &.{ .{ .x = 2, .y = 14 }, .{ .x = 14, .y = 2 } }, tint);
        },
    }
}

fn buttons(config: TitleBar) [3]Button {
    const minimize = Button{ .action = .minimize, .caption = config.minimize, .label = "Minimize" };
    const resize = if (config.maximized)
        Button{ .action = .restore, .caption = config.restore, .label = "Restore" }
    else
        Button{ .action = .maximize, .caption = config.maximize, .label = "Maximize" };
    const close = Button{ .action = .close, .caption = config.close, .label = "Close" };
    return if (config.controls == .left) .{ close, resize, minimize } else .{ minimize, resize, close };
}

fn drawTitle(rs: dvui.RectScale, config: TitleBar, title: []const u8, ink: u24) void {
    if (!config.show_title or rs.r.empty()) return;
    var line = rs;
    const width = config.typography.font().textSize(title).w * rs.s;
    if (config.title_alignment == .end) line.r.x += @max(0, line.r.w - width);
    design.label(line, config.typography, title, ink, config.title_alignment == .center);
}

pub fn titleBar(src: control.Source, title: []const u8, config: TitleBar, opts: dvui.Options) TitleBar.Result {
    const c = design.colors();
    const defaults = dvui.Options{
        .name = "Title bar",
        .role = .toolbar,
        .label = .{ .text = title },
        .expand = if (opts.rect == null) .horizontal else .none,
        .min_size_content = .{ .h = @max(0, config.height) },
    };
    const box = dvui.box(src, .{}, defaults.override(opts));
    defer box.deinit();
    const rs = box.data().contentRectScale();
    const clip = dvui.clip(rs.r);
    defer dvui.clipSet(clip);
    var result = TitleBar.Result{ .bounds = dvui.clipGet() };
    const active = design.motion.transition(box.data().id, "active", if (config.active) 1 else 0, design.motion.medium);
    const ink = layer.blend(c.on_surface_variant, c.on_surface, active);
    const background = config.background orelse layer.blend(c.surface, c.surface_container, active);
    design.fill(rs, 0, color(background));
    const width = rs.r.w / rs.s;
    const height = rs.r.h / rs.s;
    if (config.divider and height >= 1) {
        const line = rs.rectToRectScale(.{ .y = height - 1, .w = width, .h = 1 });
        design.fill(line, 0, color(c.outline_variant));
    }

    const group = buttons(config);
    var count: f32 = 0;
    for (group) |button| {
        if (button.caption.visible) count += 1;
    }
    const target = @min(48, width / @max(1, count));
    const group_width = target * count;
    const inset = @min(16, @max(0, width - group_width) / 2);
    const left = config.controls == .left;
    var x = if (left) inset else width - inset - group_width;
    for (group, 0..) |button, i| {
        if (!button.caption.visible or target <= 0 or height <= 0) continue;
        const h = @min(48, height);
        const rect = dvui.Rect{ .x = x, .y = (height - h) / 2, .w = target, .h = h };
        if (button.draw(if (left) 2 - i else i, rect, ink)) result.action = button.action;
        x += target;
    }

    var start = if (left) x else inset;
    const end = width - inset - (if (left) 0 else group_width);
    if (config.icon) |icon| {
        if (end - start >= 24) {
            const area = rs.rectToRectScale(.{ .x = start, .w = 24, .h = height });
            design.icon(design.centered(area, 24, 24), icon, color(layer.blend(ink, c.primary, active)));
            start += 36;
        }
    }
    drawTitle(rs.rectToRectScale(.{ .x = start, .w = @max(0, end - start), .h = height }), config, title, ink);
    return result;
}

test "caption buttons report requests and skip disabled controls in keyboard traversal" {
    const Scene = struct {
        var config = TitleBar{
            .minimize = .{ .tag = "minimize", .disabled = true },
            .maximize = .{ .tag = "maximize" },
            .restore = .{ .tag = "restore" },
            .close = .{ .tag = "close" },
        };
        var last: TitleBar.Action = .none;

        fn frame() !dvui.App.Result {
            const result = titleBar(@src(), "Example", config, .{});
            if (result.action != .none) last = result.action;
            return .ok;
        }

        fn click(tag: []const u8, expected: TitleBar.Action) !void {
            last = .none;
            try dvui.testing.moveTo(tag);
            try dvui.testing.click(.left);
            try dvui.testing.settle(frame);
            try std.testing.expectEqual(expected, last);
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.pressKey(.tab, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("maximize");
    try dvui.testing.pressKey(.space, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(.maximize, Scene.last);
    try Scene.click("minimize", .none);
    Scene.config.maximized = true;
    Scene.config.minimize.disabled = false;
    Scene.config.controls = .left;
    try dvui.testing.settle(Scene.frame);
    try Scene.click("restore", .restore);
    try Scene.click("minimize", .minimize);
    try Scene.click("close", .close);
}
