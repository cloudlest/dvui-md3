const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const motion = @import("../tokens/motion.zig");
const shape = @import("../tokens/shape.zig");
const control = @import("control.zig");
const actions = @import("actions.zig");
const menus = @import("menu.zig");

pub const SplitButton = struct {
    pub const Style = enum { filled, tonal, elevated, outlined };
    pub const AlignX = enum { inner, right };
    pub const AlignY = enum { down, up };
    pub const Result = union(enum) {
        none,
        primary,
        toggle: bool,
        chosen: usize,
    };

    style: Style = .filled,
    size: actions.Button.Size = .s,
    icon: ?control.Icon = null,
    menu_items: []const menus.MenuItem = &.{},
    selected_menu_item: ?usize = null,
    open: ?*bool = null,
    align_x: AlignX = .inner,
    align_y: AlignY = .down,
    disabled: bool = false,
    trailing_tag: ?[]const u8 = null,
    trailing_label: []const u8 = "More options",

    fn toButtonStyle(self: SplitButton) actions.Button.Style {
        return switch (self.style) {
            .filled => .filled,
            .tonal => .tonal,
            .elevated => .elevated,
            .outlined => .outlined,
        };
    }

    fn trailingWidth(self: SplitButton) f32 {
        return switch (self.size) {
            .xs => 40,
            .s => 48,
            .m => 56,
            .l => 88,
            .xl => 120,
        };
    }

    fn chevronSize(self: SplitButton) f32 {
        return switch (self.size) {
            .xs, .s => 18,
            .m => 22,
            .l => 28,
            .xl => 34,
        };
    }
};

pub fn splitButton(
    src: control.Source,
    label: []const u8,
    config: SplitButton,
    opts: dvui.Options,
) SplitButton.Result {
    _ = theme.currentTheme();
    const m = config.size.metrics();
    const gap: f32 = 2;
    const trailing_w = config.trailingWidth();

    const pad_start = m.pad_x;
    const pad_end = @max(10, m.pad_x - 4);
    var lead_content = actions.Content{
        .label = label,
        .role = m.role,
        .icon = config.icon,
        .icon_size = m.icon_size,
        .gap = m.gap,
        .inset = pad_start,
        .opposite = pad_end,
    };

    const min_lead_w = @max(m.height, @ceil(lead_content.width()));
    const hit_h = @max(48, m.height);
    var box_opts = opts;
    box_opts.tag = null;
    const defaults = dvui.Options{
        .name = "Split button",
        .min_size_content = .{ .w = min_lead_w + gap + trailing_w, .h = hit_h },
    };

    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(box_opts));
    defer box.deinit();

    const box_id = box.data().id;
    const internal_open = dvui.dataGetPtrDefault(null, box_id, "md3_split_open", bool, false);
    const open_ptr = config.open orelse internal_open;
    if (config.disabled) open_ptr.* = false;

    const area = box.data().contentRectScale();
    const total_w = area.r.w / area.s;
    const total_h = area.r.h / area.s;
    const lead_w = @max(1, total_w - gap - trailing_w);

    var lead_wd = control.begin(@src(), .{}, label, .{
        .rect = .{ .x = 0, .w = lead_w, .h = total_h },
        .tag = opts.tag,
    });
    defer control.end(&lead_wd);
    const lead_state = control.interact(&lead_wd, config.disabled);

    var trail_wd = control.begin(@src(), .{}, config.trailing_label, .{
        .rect = .{ .x = lead_w + gap, .w = trailing_w, .h = total_h },
        .tag = config.trailing_tag,
    });
    defer control.end(&trail_wd);
    var trail_state = control.interact(&trail_wd, config.disabled);
    control.toggleNode(&trail_wd, open_ptr.*, config.disabled);

    var result: SplitButton.Result = .none;
    if (lead_state.clicked) {
        open_ptr.* = false;
        result = .primary;
    }
    if (trail_state.clicked) {
        open_ptr.* = !open_ptr.*;
        result = .{ .toggle = open_ptr.* };
    }
    for (dvui.events()) |*event| {
        if (config.disabled or !dvui.eventMatchSimple(event, &trail_wd) or event.evt != .key) continue;
        if (event.evt.key.code == .down and event.evt.key.action == .down) {
            event.handle(@src(), &trail_wd);
            open_ptr.* = true;
            result = .{ .toggle = true };
        }
    }

    const inner_idle: f32 = shape.extra_small;
    const inner_hover: f32 = m.square_radius;

    const lead_active = !config.disabled and (lead_state.state == .hovered or lead_state.state == .pressed);
    const lead_inner_target = if (!config.disabled and lead_state.state == .pressed)
        @max(inner_idle, m.pressed_radius)
    else if (lead_active)
        inner_hover
    else
        inner_idle;
    const lead_inner = std.math.clamp(
        motion.transitionFast(lead_wd.id, "md3_sb_lead_in", lead_inner_target),
        2,
        m.pill_radius,
    );
    const lead_corners = shape.Corners.horizontal(m.pill_radius, lead_inner);
    lead_content.optical_offset_x = lead_corners.opticalOffsetX();

    const trail_active = !config.disabled and (trail_state.state == .hovered or trail_state.state == .pressed);
    const trail_inner_target = if (open_ptr.*)
        m.pill_radius
    else if (trail_active)
        inner_hover
    else
        inner_idle;
    const trail_inner = std.math.clamp(
        motion.transitionFastSpatial(trail_wd.id, "md3_sb_trail_in", trail_inner_target),
        2,
        m.pill_radius,
    );
    const trail_corners = shape.Corners.horizontal(trail_inner, m.pill_radius);

    if (open_ptr.* and !config.disabled) {
        trail_state.opacity = @max(trail_state.opacity, 0.08);
    }

    const base_btn = actions.Button{
        .style = config.toButtonStyle(),
        .size = config.size,
        .disabled = config.disabled,
    };

    const lead_rs = control.centered(lead_wd.contentRectScale(), lead_w, m.height);
    var lead_paint_state = lead_state;
    lead_paint_state.focused = false;
    const lead_tint = base_btn.paint(lead_state).drawCorners(lead_rs, lead_corners, lead_paint_state, config.disabled);
    lead_content.draw(lead_rs, lead_tint);

    const trail_rs = control.centered(trail_wd.contentRectScale(), trailing_w, m.height);
    var trail_paint_state = trail_state;
    trail_paint_state.focused = false;
    const trail_tint = base_btn.paint(trail_state).drawCorners(trail_rs, trail_corners, trail_paint_state, config.disabled);

    const open_progress = motion.transitionFast(trail_wd.id, "md3_sb_rot", if (open_ptr.*) 1 else 0);
    const chevron_side = config.chevronSize();
    var chevron_rs = control.centered(trail_rs, chevron_side, chevron_side);
    chevron_rs.r.x += trail_corners.opticalOffsetX() * trail_rs.s;
    const chevron_angle = std.math.pi * 0.5 - std.math.pi * open_progress;
    control.chevron(chevron_rs, chevron_angle, trail_tint);

    if (lead_state.focused) control.focusRingCorners(lead_rs, lead_corners);
    if (trail_state.focused and !open_ptr.*) control.focusRingCorners(trail_rs, trail_corners);

    if (config.menu_items.len > 0) {
        var anchor = if (config.align_x == .inner) trail_rs.r else lead_rs.r.unionWith(trail_rs.r);
        if (config.align_y == .up) {
            anchor.h = 0;
        }
        const popup = menus.Menu{
            .anchor = anchor,
            .selected = config.selected_menu_item,
            .focus_first = true,
            .open = open_ptr.*,
        };
        switch (menus.menu(@src(), config.menu_items, popup, .{ .id_extra = @backingInt(box_id) })) {
            .none => {},
            .dismiss => open_ptr.* = false,
            .chosen => |idx| {
                open_ptr.* = false;
                result = .{ .chosen = idx };
            },
        }
    }

    return result;
}

test "split button separates primary activation from menu trigger and popup choice" {
    const Scene = struct {
        var primary_clicks: usize = 0;
        var chosen: ?usize = null;
        fn frame() !dvui.App.Result {
            const items = [_]menus.MenuItem{
                .{ .label = "Schedule send", .tag = "schedule" },
                .{ .label = "Save draft", .tag = "draft" },
            };
            const res = splitButton(@src(), "Send", .{
                .menu_items = &items,
                .trailing_tag = "more",
            }, .{ .tag = "send" });
            switch (res) {
                .primary => primary_clicks += 1,
                .chosen => |idx| chosen = idx,
                else => {},
            }
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);

    try dvui.testing.moveTo("send");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(1, Scene.primary_clicks);

    try dvui.testing.moveTo("more");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("schedule");

    try dvui.testing.pressKey(.down, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("draft");
    try dvui.testing.pressKey(.space, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(@as(?usize, 1), Scene.chosen);
}
