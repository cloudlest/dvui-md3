const std = @import("std");
const dvui = @import("dvui");
const design = @import("../design.zig");
const control = @import("control.zig");
const layer = design.layer;
const color = design.color;

pub const TitleBar = struct {
    pub const Action = enum { none, minimize, maximize, restore, close };
    pub const Motion = struct { point: dvui.Point.Physical, delta: dvui.Point.Physical };
    pub const Gesture = union(enum) {
        none,
        drag_start: Motion,
        drag_move: Motion,
        drag_end: Motion,
        double_click: dvui.Point.Physical,
    };

    pub const DragRegions = struct {
        // Four reserved columns leave up to five gaps, plus the space above and below short buttons.
        rects: [7]dvui.Rect.Physical = @splat(.{}),
        len: usize = 0,

        fn add(self: *DragRegions, rect: dvui.Rect.Physical) void {
            if (rect.w <= 0 or rect.h <= 0) return;
            self.rects[self.len] = rect;
            self.len += 1;
        }

        fn init(bounds: dvui.Rect.Physical, reserved: [4]dvui.Rect.Physical, controls_index: usize) DragRegions {
            var regions = DragRegions{};
            var x = bounds.x;
            for (reserved, 0..) |rect, i| {
                const cut = bounds.intersect(rect);
                if (cut.empty()) continue;
                regions.add(.{ .x = x, .y = bounds.y, .w = cut.x - x, .h = bounds.h });
                if (i == controls_index) {
                    regions.add(.{ .x = cut.x, .y = bounds.y, .w = cut.w, .h = cut.y - bounds.y });
                    const bottom = cut.y + cut.h;
                    regions.add(.{ .x = cut.x, .y = bottom, .w = cut.w, .h = bounds.y + bounds.h - bottom });
                }
                x = cut.x + cut.w;
            }
            regions.add(.{ .x = x, .y = bounds.y, .w = bounds.x + bounds.w - x, .h = bounds.h });
            return regions;
        }
    };

    pub const Result = struct {
        action: Action = .none,
        bounds: dvui.Rect.Physical,
        drag_regions: DragRegions = .{},
        gesture: Gesture = .none,

        pub fn draggableAt(self: Result, point: dvui.Point.Physical) bool {
            for (self.drag_regions.rects[0..self.drag_regions.len]) |rect| {
                if (point.x >= rect.x and point.x < rect.x + rect.w and
                    point.y >= rect.y and point.y < rect.y + rect.h) return true;
            }
            return false;
        }
    };

    pub const Caption = struct {
        visible: bool = true,
        disabled: bool = false,
        glyph: ?control.Icon = null,
        label: ?[]const u8 = null,
        tag: ?[]const u8 = null,
    };

    leading_width: f32 = 0,
    center_width: f32 = 0,
    trailing_width: f32 = 0,
    height: f32 = 48,
    title_alignment: enum { start, center, end } = .start,
    typography: design.Typography = .title_medium,
    background: ?u24 = null,
    divider: bool = false,
    icon: ?control.Icon = null,
    show_title: bool = true,
    gestures: bool = false,
    active: bool = true,
    maximized: bool = false,
    controls: enum { left, right } = .right,
    minimize: Caption = .{},
    maximize: Caption = .{},
    restore: Caption = .{},
    close: Caption = .{},
};

const Pointer = struct {
    button: ?dvui.enums.Button = null,
    dragging: bool = false,
    click: ?struct { point: dvui.Point.Physical, time: i128, button: dvui.enums.Button } = null,

    fn release(self: *Pointer, mouse: dvui.Event.Mouse, resize: Button, result: *TitleBar.Result) void {
        self.button = null;
        if (self.dragging or !result.draggableAt(mouse.p)) {
            self.click = null;
            return;
        }
        const now = dvui.currentWindow().frame_time_ns;
        if (self.click) |prev| {
            const elapsed = now - prev.time;
            const distance = mouse.p.diff(prev.point).toNatural().length();
            if (mouse.button == prev.button and elapsed <= 500 * std.time.ns_per_ms and distance <= dvui.Dragging.threshold) {
                self.click = null;
                result.gesture = .{ .double_click = mouse.p };
                if (resize.caption.visible and !resize.caption.disabled) result.action = resize.action;
                return;
            }
        }
        self.click = .{ .time = now, .point = mouse.p, .button = mouse.button };
    }
};

fn handleGestures(wd: *dvui.WidgetData, enabled: bool, resize: Button, result: *TitleBar.Result) void {
    const key = "md3_title_pointer";
    if (!enabled) {
        if (dvui.dataGet(null, wd.id, key, Pointer)) |state| {
            if (state.button) |button| {
                if (dvui.captured(wd.id)) {
                    dvui.captureMouseCustom(null, 0, button);
                    dvui.dragEnd(button);
                }
            }
            dvui.dataRemove(null, wd.id, key);
        }
        return;
    }
    const state = dvui.dataGetPtrDefault(null, wd.id, key, Pointer, .{});
    if (state.button != null and !dvui.captured(wd.id)) state.* = .{};
    var delta = dvui.Point.Physical{};
    for (dvui.events()) |*event| {
        if (event.evt != .mouse) continue;
        const mouse = event.evt.mouse;
        if (mouse.action == .press and mouse.button.pointer() and !result.draggableAt(mouse.p)) state.click = null;
        if (!dvui.eventMatchSimple(event, wd)) continue;
        if (mouse.action == .press and mouse.button.pointer()) {
            if (state.button != null or !result.draggableAt(mouse.p)) continue;
            event.handle(@src(), wd);
            dvui.captureMouse(wd, event.num);
            dvui.dragPreStart(mouse.button, mouse.p, .{});
            state.button = mouse.button;
            state.dragging = false;
            continue;
        }

        const button = state.button orelse continue;
        if (mouse.action != .motion and mouse.action != .release) continue;
        if (mouse.button != button and !(mouse.action == .motion and mouse.button == .none and button == .left)) continue;
        event.handle(@src(), wd);
        if (dvui.dragging(mouse, null)) |movement| {
            // A backend can deliver several motions and the release in a single frame.
            delta = delta.plus(movement);
            const motion = TitleBar.Motion{ .point = mouse.p, .delta = delta };
            if (mouse.action == .release) {
                result.gesture = .{ .drag_end = motion };
            } else if (!state.dragging or result.gesture == .drag_start) {
                result.gesture = .{ .drag_start = motion };
            } else {
                result.gesture = .{ .drag_move = motion };
            }
            state.dragging = true;
        }
        if (mouse.action == .release) {
            dvui.captureMouse(null, event.num);
            dvui.dragEnd(button);
            state.release(mouse, resize, result);
            dvui.refresh(null, @src(), wd.id);
        }
    }
}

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

fn ellipsize(font: dvui.Font, title: []const u8, width: f32) []const u8 {
    const line = std.mem.sliceTo(title, '\n');
    var end: usize = 0;
    _ = font.textSizeEx(line, .{ .max_width = width, .end_idx = &end });
    if (end == title.len) return title;

    const remaining = width - font.textSize("…").w;
    if (remaining < 0) return "";
    _ = font.textSizeEx(line, .{ .max_width = remaining, .end_idx = &end });
    const prefix = std.mem.trimEnd(u8, line[0..end], " \r");
    return std.fmt.allocPrint(dvui.currentWindow().arena(), "{s}…", .{prefix}) catch "…";
}

fn drawTitle(rs: dvui.RectScale, config: TitleBar, title: []const u8, ink: u24) void {
    if (!config.show_title or rs.r.empty()) return;
    const font = config.typography.font();
    const visible = ellipsize(font, title, rs.r.w / rs.s);
    if (visible.len == 0) return;
    var line = rs;
    if (config.title_alignment == .end) {
        const offset = @max(0, rs.r.w - font.textSize(visible).w * rs.s);
        line.r.x += offset;
        line.r.w -= offset;
    }
    design.label(line, config.typography, visible, ink, config.title_alignment == .center);
}

const Slots = struct {
    leading: dvui.Rect,
    center: dvui.Rect,
    trailing: dvui.Rect,

    fn layout(config: TitleBar, area: dvui.Rect, midpoint: f32) Slots {
        const first = @max(0, config.leading_width);
        const middle = @max(0, config.center_width);
        const last = @max(0, config.trailing_width);
        const total = first + middle + last;
        const scale = if (total > area.w) area.w / total else 1;
        const leading = dvui.Rect{ .x = area.x, .w = first * scale, .h = area.h };
        const low = area.x + leading.w;
        const high = @max(low, area.x + area.w - last * scale);
        const w = @min(high - low, middle * scale);
        const x = @max(low, @min(midpoint - w / 2, high - w));
        return .{
            .leading = leading,
            .center = .{ .x = x, .w = w, .h = area.h },
            .trailing = .{ .x = high, .w = @max(0, area.x + area.w - high), .h = area.h },
        };
    }
};

pub const Slot = struct {
    box: *dvui.BoxWidget,
    clip: dvui.Rect.Physical,

    pub fn deinit(self: Slot) void {
        dvui.clipSet(self.clip);
        self.box.deinit();
    }
};

pub const Bar = struct {
    box: *dvui.BoxWidget,
    clip: dvui.Rect.Physical,
    slots: Slots,
    result: TitleBar.Result,

    fn slot(self: Bar, rect: dvui.Rect, id: usize) Slot {
        std.debug.assert(dvui.parentGet().data().id == self.box.data().id);
        const box = dvui.box(@src(), .{ .dir = .horizontal }, .{ .rect = rect, .id_extra = id });
        // DVUI treats zero dimensions as a request for the previous minimum size.
        if (rect.empty()) box.data().rectSet(rect);
        return .{ .box = box, .clip = dvui.clip(box.data().contentRectScale().r) };
    }

    pub fn leading(self: Bar) Slot {
        return self.slot(self.slots.leading, 0);
    }

    pub fn center(self: Bar) Slot {
        return self.slot(self.slots.center, 1);
    }

    pub fn trailing(self: Bar) Slot {
        return self.slot(self.slots.trailing, 2);
    }

    pub fn end(self: Bar) TitleBar.Result {
        dvui.clipSet(self.clip);
        self.box.deinit();
        return self.result;
    }
};

pub fn titleBar(src: control.Source, title: []const u8, config: TitleBar, opts: dvui.Options) TitleBar.Result {
    return titleBarBegin(src, title, config, opts).end();
}

/// Close each slot with deinit before opening another. Call end once to restore the parent and obtain the result.
pub fn titleBarBegin(src: control.Source, title: []const u8, config: TitleBar, opts: dvui.Options) Bar {
    const c = design.colors();
    const defaults = dvui.Options{
        .name = "Title bar",
        .role = .toolbar,
        .label = .{ .text = title },
        .expand = if (opts.rect == null) .horizontal else .none,
        .min_size_content = .{ .h = @max(0, config.height) },
    };
    const box = dvui.box(src, .{}, defaults.override(opts));
    const rs = box.data().contentRectScale();
    const clip = dvui.clip(rs.r);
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
    const h = @min(48, height);
    const controls = rs.rectToPhysical(.{ .x = x, .y = (height - h) / 2, .w = group_width, .h = h });
    for (group, 0..) |button, i| {
        if (!button.caption.visible or target <= 0 or height <= 0) continue;
        const rect = dvui.Rect{ .x = x, .y = (height - h) / 2, .w = target, .h = h };
        if (button.draw(if (left) 2 - i else i, rect, ink)) result.action = button.action;
        x += target;
    }

    const start = if (left) x else inset;
    const end = width - inset - (if (left) 0 else group_width);
    const area = dvui.Rect{ .x = start, .w = @max(0, end - start), .h = height };
    const slots = Slots.layout(config, area, width / 2);
    const leading = rs.rectToPhysical(slots.leading);
    const center = rs.rectToPhysical(slots.center);
    const trailing = rs.rectToPhysical(slots.trailing);
    result.drag_regions = TitleBar.DragRegions.init(result.bounds, if (left)
        .{ controls, leading, center, trailing }
    else
        .{ leading, center, trailing, controls }, if (left) 0 else 3);
    handleGestures(box.data(), config.gestures, group[1], &result);

    var title_x = slots.leading.x + slots.leading.w;
    const limit = if (slots.center.w > 0) slots.center.x else slots.trailing.x;
    if (config.icon) |icon| {
        if (limit - title_x >= 24 and height >= 24) {
            const icon_area = rs.rectToRectScale(.{ .x = title_x, .w = 24, .h = height });
            design.icon(design.centered(icon_area, 24, 24), icon, color(layer.blend(ink, c.primary, active)));
            title_x += 36;
        }
    }
    const title_rect = dvui.Rect{ .x = title_x, .w = @max(0, limit - title_x), .h = height };
    drawTitle(rs.rectToRectScale(title_rect), config, title, ink);
    return .{ .box = box, .clip = clip, .slots = slots, .result = result };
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

test "one-line ellipsis preserves UTF-8 boundaries and fits the available width" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    _ = design.colors();
    const font = design.Typography.title_medium.font();
    const title = "Édition à Málaga • résumé";
    for (0..240) |i| {
        const w: f32 = @floatFromInt(i);
        const visible = ellipsize(font, title, w);
        try std.testing.expect(std.unicode.utf8ValidateSlice(visible));
        try std.testing.expect(font.textSize(visible).w <= w);
        if (visible.len > 0 and visible.len != title.len) try std.testing.expect(std.mem.endsWith(u8, visible, "…"));
    }
    try std.testing.expectEqualStrings("Title…", ellipsize(font, "Title\nSubtitle", 300));
}

test "reserved slots shrink together, clip their children and restore the parent" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    const clip = dvui.clipGet();
    const parent = dvui.parentGet().data().id;
    const scale = dvui.windowRectScale().s;
    for ([_]f32{ 600, 336, 256, 144, 71, 1 }, 0..) |width, i| {
        const bar = titleBarBegin(@src(), "Narrow", .{
            .leading_width = 40,
            .center_width = 80,
            .trailing_width = 40,
        }, .{ .id_extra = i, .rect = .{ .w = width, .h = 48 } });
        const slot_width = std.math.clamp((width - 176) / 4, 0, 40);
        var x: f32 = 0;
        inline for (.{ Bar.leading, Bar.center, Bar.trailing }, 0..) |open, j| {
            const slot = open(bar);
            defer slot.deinit();
            const rect = dvui.parentGet().data().rect;
            try std.testing.expectEqual(slot_width * (if (j == 1) @as(f32, 2) else 1), rect.w);
            try std.testing.expect(rect.x >= x);
            x = rect.x + rect.w;
            try std.testing.expect(x <= @max(0, width - 144));
            try std.testing.expectEqual(rect.w * scale, dvui.clipGet().w);
        }
        const result = bar.end();
        try std.testing.expectEqual(width * scale, result.bounds.w);
        try std.testing.expectEqual(clip, dvui.clipGet());
        try std.testing.expectEqual(parent, dvui.parentGet().data().id);
    }
}

test "physical regions exclude controls and reserved slots but allow unused background" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    const rs = dvui.windowRectScale();
    const config = TitleBar{
        .leading_width = 48,
        .center_width = 80,
        .trailing_width = 48,
        .minimize = .{ .disabled = true },
    };
    const result = titleBar(@src(), "Window", config, .{ .rect = .{ .x = 10, .y = 20, .w = 560, .h = 72 } });
    for ([_]f32{ 30, 250, 400, 410, 475, 535, 570 }) |x| {
        try std.testing.expect(!result.draggableAt(rs.pointToPhysical(.{ .x = x, .y = 56 })));
    }
    for ([_]f32{ 10, 74, 110, 335, 560 }) |x| {
        try std.testing.expect(result.draggableAt(rs.pointToPhysical(.{ .x = x, .y = 56 })));
    }
    try std.testing.expect(result.draggableAt(rs.pointToPhysical(.{ .x = 480, .y = 22 })));
    try std.testing.expect(!result.draggableAt(rs.pointToPhysical(.{ .x = 110, .y = 92 })));
    const left = titleBar(@src(), "Left", .{ .controls = .left, .close = .{ .visible = false } }, .{});
    try std.testing.expect(!left.draggableAt(rs.pointToPhysical(.{ .x = 30, .y = 24 })));
    try std.testing.expect(left.draggableAt(rs.pointToPhysical(.{ .x = 120, .y = 24 })));
}

const GestureScene = struct {
    var config: TitleBar = .{};
    var result: TitleBar.Result = undefined;

    fn frame() !dvui.App.Result {
        result = titleBar(@src(), "Gesture test", config, .{ .tag = "bar" });
        return .ok;
    }

    fn click() !void {
        try dvui.testing.click(.left);
        _ = try dvui.testing.step(frame);
    }
};

test "gesture capture is opt-in and tracks movement outside the window title" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    const scene = GestureScene;
    scene.config = .{};
    try dvui.testing.settle(scene.frame);
    const id = (try dvui.testing.tagGet("bar")).id;
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 110, .y = 32 } });
    _ = try t.window.addEventMouseButton(.left, .press);
    _ = try dvui.testing.step(scene.frame);
    try std.testing.expect(!dvui.captured(id));
    _ = try t.window.addEventMouseButton(.left, .release);
    scene.config.gestures = true;
    _ = try t.window.addEventMouseButton(.left, .press);
    _ = try dvui.testing.step(scene.frame);
    try std.testing.expect(dvui.captured(id));
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 111, .y = 32 } });
    _ = try dvui.testing.step(scene.frame);
    try std.testing.expect(scene.result.gesture == .none);
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 140, .y = 112 } });
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 150, .y = 142 } });
    _ = try dvui.testing.step(scene.frame);
    try std.testing.expectEqual(dvui.Point.Physical{ .x = 40, .y = 110 }, scene.result.gesture.drag_start.delta);
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 130, .y = 160 } });
    _ = try dvui.testing.step(scene.frame);
    try std.testing.expectEqual(dvui.Point.Physical{ .x = -20, .y = 18 }, scene.result.gesture.drag_move.delta);
    _ = try t.window.addEventMouseButton(.left, .release);
    _ = try dvui.testing.step(scene.frame);
    try std.testing.expectEqual(dvui.Point.Physical{ .x = 130, .y = 160 }, scene.result.gesture.drag_end.point);
    try std.testing.expect(!dvui.captured(id));
}

test "only nearby consecutive clicks on draggable title space request an enabled resize" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    const scene = GestureScene;
    scene.config = .{ .gestures = true, .leading_width = 60 };
    try dvui.testing.settle(scene.frame);
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 80, .y = 32 } });
    try scene.click();
    try scene.click();
    try std.testing.expect(scene.result.gesture == .none);
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 200, .y = 32 } });
    try scene.click();
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 250, .y = 32 } });
    try scene.click();
    try std.testing.expect(scene.result.gesture == .none);
    for (0..6) |_| _ = try dvui.testing.step(scene.frame);
    try scene.click();
    try std.testing.expect(scene.result.gesture == .none);
    try scene.click();
    try std.testing.expect(scene.result.gesture == .double_click);
    try std.testing.expectEqual(.maximize, scene.result.action);
    scene.config.maximized = true;
    try scene.click();
    try scene.click();
    try std.testing.expectEqual(.restore, scene.result.action);
    scene.config.restore.disabled = true;
    try scene.click();
    try scene.click();
    try std.testing.expect(scene.result.gesture == .double_click);
    try std.testing.expectEqual(.none, scene.result.action);
}

test "turning off gestures releases only the title bar capture" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    const scene = GestureScene;
    scene.config = .{ .gestures = true };
    try dvui.testing.settle(scene.frame);
    const id = (try dvui.testing.tagGet("bar")).id;
    _ = try t.window.addEventMouseMotion(.{ .pt = .{ .x = 110, .y = 32 } });
    _ = try t.window.addEventMouseButton(.left, .press);
    _ = try dvui.testing.step(scene.frame);
    try std.testing.expect(dvui.captured(id));
    scene.config.gestures = false;
    _ = try dvui.testing.step(scene.frame);
    try std.testing.expect(!dvui.captured(id));
    try std.testing.expect(scene.result.draggableAt(.{ .x = 110, .y = 32 }));
}
