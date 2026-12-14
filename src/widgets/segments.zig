const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const Role = @import("../tokens/typography.zig").Role;
const motion = @import("../tokens/motion.zig");
const control = @import("control.zig");
const color = layer.color;

pub const Segment = struct {
    label: []const u8,
    icon: ?control.Icon = null,
    icon_only: bool = false,
    disabled: bool = false,
    tag: ?[]const u8 = null,
};

pub const SegmentedButton = struct {
    selection: union(enum) {
        single: *usize,
        multiple: []bool,
    },
    show_check: bool = true,
    disabled: bool = false,

    fn selected(self: SegmentedButton, index: usize) bool {
        return switch (self.selection) {
            .single => |value| value.* == index,
            .multiple => |values| values[index],
        };
    }

    fn activate(self: SegmentedButton, index: usize) bool {
        switch (self.selection) {
            .single => |value| {
                if (value.* == index) return false;
                value.* = index;
            },
            .multiple => |values| values[index] = !values[index],
        }
        return true;
    }
};

const Ends = struct {
    first: bool,
    last: bool,

    fn corners(self: Ends, r: f32) dvui.CornerRect.Physical {
        const left: f32 = if (self.first) r else 0;
        const right: f32 = if (self.last) r else 0;
        return .{ .tl = .round(left), .tr = .round(right), .bl = .round(left), .br = .round(right) };
    }
};

fn content(segment: Segment, rs: dvui.RectScale, check: bool, ink: dvui.Color) void {
    const font = Role.label_large.font();
    const text_width = if (segment.icon_only) 0 else font.textSize(segment.label).w;
    const graphic = check or segment.icon != null;
    const extra: f32 = if (graphic and !segment.icon_only) 26 else 0;
    if (graphic) {
        var icon = control.centered(rs, 18, 18);
        if (!segment.icon_only) icon.r.x -= (text_width + 8) * rs.s / 2;
        if (check) {
            control.checkmark(icon, ink);
        } else if (segment.icon) |glyph| {
            control.icon(icon, glyph, ink);
        }
    }
    if (!segment.icon_only) {
        var label = rs;
        label.r.x += extra * rs.s;
        label.r.w -= extra * rs.s;
        control.text(label, font, segment.label, ink);
    }
}

fn navigate(wd: *dvui.WidgetData, items: []const Segment, index: usize, source: control.Source) ?usize {
    for (dvui.events()) |*e| {
        if (!dvui.eventMatchSimple(e, wd) or e.evt != .key) continue;
        const key = e.evt.key;
        if (key.action == .up) continue;
        const delta = switch (key.code) {
            .left, .up => items.len - 1,
            .right, .down => 1,
            else => continue,
        };
        var next = index;
        for (items) |_| {
            next = (next + delta) % items.len;
            if (!items[next].disabled) break;
        }
        e.handle(@src(), wd);
        const target = wd.parent.extendId(source, next);
        dvui.focusWidget(target, null, e.num);
        dvui.refresh(null, @src(), target);
        return next;
    }
    return null;
}

pub fn segmentedButton(src: control.Source, items: []const Segment, config: SegmentedButton, opts: dvui.Options) bool {
    if (items.len == 0) return false;
    if (config.selection == .multiple) std.debug.assert(config.selection.multiple.len == items.len);
    const c = theme.currentTheme().colors;
    const font = Role.label_large.font();
    var min_width: f32 = 48;
    for (items) |item| {
        if (item.icon_only) continue;
        const extra: f32 = if (item.icon != null or config.show_check) 26 else 0;
        min_width = @max(min_width, @ceil(font.textSize(item.label).w + 24 + extra));
    }
    const count: f32 = @floatFromInt(items.len);
    const defaults = dvui.Options{ .name = "Segmented button", .min_size_content = .{ .w = min_width * count, .h = 48 } };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(opts));
    defer box.deinit();
    const area = box.data().contentRectScale();
    const width = area.r.w / (area.s * count);
    const muted = color(c.on_surface);
    const outline = if (config.disabled) muted.opacity(layer.disabled_container) else color(c.outline);
    const body = control.centered(area, width * count, 40);
    var changed = false;
    var focus: ?dvui.RectScale = null;
    var focus_ends: Ends = undefined;
    const source = @src();
    for (items, 0..) |item, i| {
        const x = @as(f32, @floatFromInt(i)) * width;
        const rect = dvui.Rect{ .x = x, .w = width, .h = area.r.h / area.s };
        var wd = control.begin(source, .{}, item.label, .{
            .id_extra = i,
            .tag = item.tag,
            .rect = rect,
            .role = if (config.selection == .single) .radio_button else .check_box,
        });
        defer control.end(&wd);
        const disabled = item.disabled or config.disabled;
        const state = control.interact(&wd, disabled);
        if (state.clicked) changed = config.activate(i) or changed;
        if (!disabled) {
            if (navigate(&wd, items, i, source)) |next| {
                if (config.selection == .single) changed = config.activate(next) or changed;
            }
        }
        const selected = config.selected(i);
        control.toggleNode(&wd, selected, disabled);
        const ends = Ends{ .first = i == 0, .last = i + 1 == items.len };
        const rs = control.centered(wd.contentRectScale(), width, 40);
        const ink = if (selected) c.on_secondary_container else c.on_surface;
        const amount = motion.transition(wd.id, "selection", if (selected) 1 else 0, motion.medium);
        const fill = if (disabled) muted.opacity(layer.disabled_container) else color(c.secondary_container);
        const corners = ends.corners(20 * rs.s);
        if (amount > 0) rs.r.fill(corners, .{ .color = .{ .color = fill.opacity(amount) }, .fade = 1 });
        if (state.opacity > 0) {
            const overlay = color(ink).opacity(state.opacity);
            rs.r.fill(corners, .{ .color = .{ .color = overlay }, .fade = 1 });
        }
        if (state.focused) {
            focus = rs;
            focus_ends = ends;
        }
        const tint = if (disabled) muted.opacity(layer.disabled_content) else color(ink);
        content(item, rs, selected and config.show_check, tint);
    }
    control.outline(body, 20, 1, outline);
    for (1..items.len) |i| {
        const x = @round(body.r.x + @as(f32, @floatFromInt(i)) * width * area.s);
        const rule = dvui.Rect.Physical{ .x = x, .y = body.r.y, .w = area.s, .h = body.r.h };
        rule.fill(.{}, .{ .color = .{ .color = outline } });
    }
    if (focus) |rs| {
        const ring = rs.r.outsetAll(3.5 * rs.s);
        ring.stroke(focus_ends.corners(23.5 * rs.s), .{ .color = .{ .color = color(c.secondary) }, .thickness = 3 * rs.s });
    }
    return changed;
}

test "segmented button skips disabled choices and toggles independent selections" {
    const Scene = struct {
        var single: usize = 0;
        var multiple = [_]bool{ true, false, false };
        var multi = false;
        fn frame() !dvui.App.Result {
            const choices = [_]Segment{
                .{ .label = "Day", .tag = "day" },
                .{ .label = "Week", .disabled = true },
                .{ .label = "Month", .tag = "month" },
            };
            const config = SegmentedButton{ .selection = if (multi) .{ .multiple = &multiple } else .{ .single = &single } };
            _ = segmentedButton(@src(), &choices, config, .{});
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.pressKey(.tab, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("day");
    try dvui.testing.pressKey(.right, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("month");
    try std.testing.expectEqual(2, Scene.single);
    Scene.multi = true;
    try dvui.testing.moveTo("month");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqualSlices(bool, &.{ true, false, true }, &Scene.multiple);
}
