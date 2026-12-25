const std = @import("std");
const dvui = @import("dvui");
const control = @import("control.zig");
const content = @import("content.zig");
const actions = @import("actions.zig");
const containers = @import("containers.zig");
const Popup = @import("Popup.zig");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const shape = @import("../tokens/shape.zig");
const Elevation = @import("../tokens/elevation.zig").Level;
const motion = @import("../tokens/motion.zig");
const color = layer.color;

pub const BottomSheet = struct {
    modal: bool = true,
    height: f32 = 360,
    max_width: f32 = 640,
    show_handle: bool = true,
    dismiss_on_outside: bool = true,
    title: ?[]const u8 = null,
};

pub const BottomSheetFrame = struct {
    open_ptr: *bool,
    modal: bool,
    dismiss_on_outside: bool,
    should_close: bool = false,
    popup: Popup = undefined,
    docked_box: *dvui.BoxWidget = undefined,
    scroll: *dvui.ScrollAreaWidget,
    body: *dvui.BoxWidget,

    pub fn end(self: *BottomSheetFrame) void {
        defer if (dvui.widgetIsAllocated(self)) dvui.widgetFree(self);
        self.body.deinit();
        self.scroll.deinit();

        if (self.modal) {
            const outside = self.popup.dismissed(self.dismiss_on_outside);
            const closing = self.should_close or outside;
            if (closing) self.open_ptr.* = false;
            self.popup.deinit(closing);
        } else {
            if (self.should_close) self.open_ptr.* = false;
            self.docked_box.deinit();
        }
    }
};

const DragState = struct {
    dragging: bool = false,
    start_y: f32 = 0,
    offset_dp: f32 = 0,
};

fn drawDragHandle(id: dvui.Id, sheet_h: f32) struct { offset_dp: f32, dismissed: bool } {
    const c = theme.currentTheme().colors;
    const state = dvui.dataGetPtrDefault(null, id, "drag_handle", DragState, .{});

    var wd = control.begin(@src(), .{ .w = 80, .h = 48 }, "Drag sheet handle", .{
        .expand = .horizontal,
        .tag = null,
    });
    defer control.end(&wd);

    const rs = wd.borderRectScale();
    var hovered = false;
    var dismissed = false;

    for (dvui.events()) |*e| {
        if (!dvui.eventMatchSimple(e, &wd)) continue;
        switch (e.evt) {
            .mouse => |me| {
                if (me.action == .position) {
                    hovered = true;
                    dvui.cursorSet(.hand);
                } else if (me.action == .press and me.button.pointer()) {
                    e.handle(@src(), &wd);
                    dvui.captureMouse(&wd, e.num);
                    state.dragging = true;
                    state.start_y = me.p.y;
                } else if (me.action == .motion and dvui.captured(wd.id)) {
                    e.handle(@src(), &wd);
                    const delta_dp = (me.p.y - state.start_y) / rs.s;
                    state.offset_dp = @max(0, delta_dp);
                    dvui.refresh(null, @src(), wd.id);
                } else if (me.action == .release and me.button.pointer() and dvui.captured(wd.id)) {
                    e.handle(@src(), &wd);
                    dvui.captureMouse(null, e.num);
                    state.dragging = false;
                    if (sheet_h - state.offset_dp < 96 or state.offset_dp > sheet_h * 0.45) {
                        dismissed = true;
                    }
                    state.offset_dp = 0;
                    dvui.refresh(null, @src(), wd.id);
                }
            },
            else => {},
        }
    }

    const alpha: f32 = if (state.dragging) 0.72 else if (hovered) 0.56 else 0.4;
    const pill = control.centered(rs, 32, 4);
    control.fill(pill, 2, color(c.on_surface_variant).opacity(alpha));
    return .{ .offset_dp = state.offset_dp, .dismissed = dismissed };
}

pub fn bottomSheetBegin(
    src: control.Source,
    open: *bool,
    config: BottomSheet,
    opts: dvui.Options,
) ?*BottomSheetFrame {
    const anim_id = dvui.parentGet().extendId(src, opts.idExtra());
    const progress = motion.presence(anim_id, "md3_bottom_sheet", open.*, 350_000, 220_000);
    if (!open.* and progress <= 0.001) return null;

    const drag_preview = dvui.dataGet(null, anim_id, "drag_offset", f32) orelse 0;
    const c = theme.currentTheme().colors;
    const corners = shape.Corners.vertical(shape.extra_large, 0);

    const frame = dvui.widgetAlloc(BottomSheetFrame);
    frame.* = .{
        .open_ptr = open,
        .modal = config.modal,
        .dismiss_on_outside = config.dismiss_on_outside,
        .scroll = undefined,
        .body = undefined,
    };

    const target_h = @max(120, config.height);
    if (config.modal) {
        const screen = Popup.viewport(opts);
        const width = @min(config.max_width, @max(1, screen.w));
        const clamped_h = @min(target_h, @max(120, screen.h - 24));
        const slide_y = (1.0 - progress) * clamped_h + drag_preview;
        const rect = dvui.Rect{
            .x = screen.x + (screen.w - width) * 0.5,
            .y = screen.y + screen.h - clamped_h + @round(slide_y),
            .w = width,
            .h = clamped_h,
        };
        const defaults = dvui.Options{
            .role = .dialog,
            .label = .{ .text = config.title orelse "Bottom sheet" },
        };
        frame.popup.initAnimated(src, rect, true, open.*, progress, defaults.override(opts));
        const rs = frame.popup.window.data().contentRectScale();
        Elevation.three.shadowCorners(rs, corners, c.shadow);
        control.fillCorners(rs, corners, color(c.surface_container_low));
    } else {
        const parent_w = dvui.parentGet().data().contentRect().w;
        const sheet_w = if (parent_w > 0) @min(config.max_width, parent_w) else config.max_width;
        const visible_h = @max(1, @round(target_h * progress - drag_preview));
        const defaults = dvui.Options{
            .name = "Bottom sheet",
            .gravity_y = 1.0,
            .min_size_content = .{ .w = sheet_w, .h = visible_h },
            .max_size_content = .{ .w = sheet_w, .h = visible_h },
        };
        frame.docked_box = dvui.widgetAlloc(dvui.BoxWidget);
        frame.docked_box.init(src, .{ .dir = .vertical }, defaults.override(opts));
        const rs = frame.docked_box.data().borderRectScale();
        Elevation.one.shadowCorners(rs, corners, c.shadow);
        control.fillCorners(rs, corners, color(c.surface_container_low));
    }

    if (config.show_handle) {
        const drag = drawDragHandle(anim_id, target_h);
        dvui.dataSet(null, anim_id, "drag_offset", drag.offset_dp);
        if (drag.dismissed) frame.should_close = true;
    } else {
        _ = dvui.spacer(@src(), .{ .min_size_content = .{ .h = 16 } });
    }

    if (config.title) |headline| {
        const hdr = dvui.box(@src(), .{ .dir = .horizontal }, .{
            .expand = .horizontal,
            .padding = .{ .x = 24, .w = 24, .h = 12 },
        });
        defer hdr.deinit();
        const label_w = dvui.spacer(@src(), .{
            .expand = .horizontal,
            .min_size_content = .{ .w = 80, .h = 28 },
        }).contentRectScale();
        content.label(label_w, .title_large, headline, c.on_surface, false);
    }

    frame.scroll = dvui.scrollArea(@src(), .{}, .{
        .expand = .both,
        .background = false,
    });
    frame.body = dvui.box(@src(), .{ .dir = .vertical }, .{
        .expand = .horizontal,
        .padding = .{ .x = 16, .w = 16, .h = 16 },
    });
    return frame;
}

pub const SideSheet = struct {
    pub const Edge = enum { trailing, leading };

    headline: []const u8,
    modal: bool = false,
    edge: Edge = .trailing,
    width: f32 = 320,
    show_close: bool = true,
    close_tag: ?[]const u8 = null,
    header_divider: bool = false,
    dismiss_on_outside: bool = true,
};

pub const SideSheetFrame = struct {
    open_ptr: *bool,
    modal: bool,
    dismiss_on_outside: bool,
    should_close: bool = false,
    popup: Popup = undefined,
    docked_outer: *dvui.BoxWidget = undefined,
    prev_clip: ?dvui.Rect.Physical = null,
    scroll: *dvui.ScrollAreaWidget,
    body: *dvui.BoxWidget,

    pub fn end(self: *SideSheetFrame) void {
        defer if (dvui.widgetIsAllocated(self)) dvui.widgetFree(self);
        self.body.deinit();
        self.scroll.deinit();

        if (self.modal) {
            const outside = self.popup.dismissed(self.dismiss_on_outside);
            const closing = self.should_close or outside;
            if (closing) self.open_ptr.* = false;
            self.popup.deinit(closing);
        } else {
            if (self.prev_clip) |old| dvui.clipSet(old);
            if (self.should_close) self.open_ptr.* = false;
            self.docked_outer.deinit();
        }
    }
};

pub fn sideSheetBegin(
    src: control.Source,
    open: *bool,
    config: SideSheet,
    opts: dvui.Options,
) ?*SideSheetFrame {
    const anim_id = dvui.parentGet().extendId(src, opts.idExtra());
    const progress = motion.presence(anim_id, "md3_side_sheet", open.*, 320_000, 200_000);
    if (!open.* and progress <= 0.001) return null;

    const c = theme.currentTheme().colors;
    const frame = dvui.widgetAlloc(SideSheetFrame);
    frame.* = .{
        .open_ptr = open,
        .modal = config.modal,
        .dismiss_on_outside = config.dismiss_on_outside,
        .scroll = undefined,
        .body = undefined,
    };

    const target_w = std.math.clamp(config.width, 240, 420);
    if (config.modal) {
        const screen = Popup.viewport(opts);
        const w = @min(target_w, @max(1, screen.w - 24));
        const slide = (1.0 - progress) * w;
        const x = if (config.edge == .trailing)
            screen.x + screen.w - w + @round(slide)
        else
            screen.x - @round(slide);
        const rect = dvui.Rect{ .x = x, .y = screen.y, .w = w, .h = screen.h };
        const defaults = dvui.Options{ .role = .dialog, .label = .{ .text = config.headline } };
        frame.popup.initAnimated(src, rect, true, open.*, progress, defaults.override(opts));

        const rs = frame.popup.window.data().contentRectScale();
        const corners = if (config.edge == .trailing)
            shape.Corners.horizontal(shape.large, 0)
        else
            shape.Corners.horizontal(0, shape.large);
        Elevation.one.shadowCorners(rs, corners, c.shadow);
        control.fillCorners(rs, corners, color(c.surface_container_low));
    } else {
        const cur_w = @max(1, @round(target_w * progress));
        const defaults = dvui.Options{
            .name = "Side sheet",
            .expand = .vertical,
            .min_size_content = .{ .w = cur_w, .h = 120 },
            .max_size_content = .{ .w = cur_w, .h = 10000 },
        };
        frame.docked_outer = dvui.widgetAlloc(dvui.BoxWidget);
        frame.docked_outer.init(src, .{ .dir = .vertical }, defaults.override(opts));
        const rs = frame.docked_outer.data().borderRectScale();
        control.fill(rs, 0, color(c.surface));

        const border_x: f32 = if (config.edge == .trailing) 0 else (rs.r.w / rs.s) - 1;
        const rule = rs.rectToPhysical(.{ .x = border_x, .y = 0, .w = 1, .h = rs.r.h / rs.s });
        rule.fill(.{}, .{ .color = .{ .color = color(c.outline_variant) } });
        frame.prev_clip = dvui.clip(rs.r);
    }

    {
        const header = dvui.box(@src(), .{ .dir = .horizontal }, .{
            .expand = .horizontal,
            .min_size_content = .{ .w = target_w, .h = 72 },
            .padding = .{ .x = 24, .y = 16, .w = 16, .h = 16 },
        });
        defer header.deinit();

        const title_slot = dvui.spacer(@src(), .{
            .expand = .horizontal,
            .gravity_y = 0.5,
            .min_size_content = .{ .w = 80, .h = 28 },
        }).contentRectScale();
        content.label(title_slot, .title_large, config.headline, c.on_surface, false);

        if (config.show_close) {
            if (actions.iconButton(
                @src(),
                .{ .name = "Close", .tvg = dvui.entypo.cross },
                .{ .style = .standard, .size = .s },
                .{ .gravity_y = 0.5, .tag = config.close_tag },
            )) {
                frame.should_close = true;
            }
        }
    }

    if (config.header_divider) {
        containers.divider(@src(), .{}, .{});
    }

    frame.scroll = dvui.scrollArea(@src(), .{}, .{
        .expand = .both,
        .background = false,
    });
    frame.body = dvui.box(@src(), .{ .dir = .vertical }, .{
        .expand = .horizontal,
        .min_size_content = .{ .w = target_w - 48 },
        .padding = .{ .x = 24, .w = 24, .h = 24 },
    });
    return frame;
}

test "modal bottomSheet and docked sideSheet open and dismiss cleanly" {
    const Scene = struct {
        var bottom_open = true;
        var side_open = true;

        fn frame() !dvui.App.Result {
            if (sideSheetBegin(@src(), &side_open, .{
                .headline = "Filters",
                .modal = false,
                .close_tag = "close_side",
            }, .{ .tag = "side_sheet" })) |side| {
                defer side.end();
                dvui.labelNoFmt(@src(), "Sort order", .{}, .{});
            }

            if (bottomSheetBegin(@src(), &bottom_open, .{
                .title = "Share",
                .modal = true,
                .height = 240,
            }, .{})) |sheet| {
                defer sheet.end();
                dvui.labelNoFmt(@src(), "Copy link", .{}, .{});
            }
            return .ok;
        }
    };

    var t = try dvui.testing.init(.{ .window_size = .{ .w = 800, .h = 600 } });
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(Scene.bottom_open);
    try std.testing.expect(Scene.side_open);

    try dvui.testing.pressKey(.escape, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(!Scene.bottom_open);

    try dvui.testing.moveTo("close_side");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(!Scene.side_open);
}
