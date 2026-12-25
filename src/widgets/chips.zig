const std = @import("std");
const dvui = @import("dvui");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const Role = @import("../tokens/typography.zig").Role;
const shape = @import("../tokens/shape.zig");
const control = @import("control.zig");
const color = layer.color;

pub const Chip = struct {
    pub const Style = enum { assist, filter, input, suggestion };
    pub const Action = enum { none, activate, remove };

    style: Style = .assist,
    selected: bool = false,
    elevated: bool = false,
    disabled: bool = false,
    dragged: bool = false,
    leading: ?control.Icon = null,
    avatar: bool = false,
    trailing: ?control.Icon = null,
    removable: bool = false,
    remove_tag: ?[]const u8 = null,
    remove_label: []const u8 = "Remove",

    fn selectable(self: Chip) bool {
        return self.style == .filter or self.style == .input;
    }

    fn checked(self: Chip) bool {
        return self.selectable() and self.selected;
    }

    fn appearance(self: Chip, state: control.Interaction) control.Paint {
        const c = theme.currentTheme().colors;
        const elevated = self.elevated and self.style != .input;
        var paint = control.Paint{ .ink = if (self.style == .assist) c.on_surface else c.on_surface_variant };
        if (self.checked()) {
            paint.fill_color = c.secondary_container;
            paint.ink = c.on_secondary_container;
            if (state.state == .hovered) paint.elevation = .one;
        } else if (elevated) {
            paint.fill_color = c.surface_container_low;
        } else {
            paint.border = if (state.focused) paint.ink else c.outline;
        }
        if (elevated) paint.elevation = if (state.state == .hovered) .two else .one;
        if (state.state == .dragged) {
            paint.elevation = .four;
            if (paint.fill_color == null) paint.fill_color = c.surface;
        }
        return paint;
    }
};

const Layout = struct {
    leading_size: f32,
    label_x: f32,
    width: f32,

    fn measure(config: Chip, label: []const u8, check_progress: f32) Layout {
        const check = config.style == .filter and check_progress > 0.01;
        const avatar = config.style == .input and config.avatar;
        const has_icon = config.leading != null;
        const size: f32 = if (avatar) 24 else 18;
        const inset: f32 = if (avatar) 4 else 8;
        const label_x: f32 = if (has_icon)
            inset + size + 8
        else if (check)
            std.math.lerp(@as(f32, 16), inset + size + 8, std.math.clamp(check_progress, 0, 1))
        else
            16;
        const trailing = config.removable or config.trailing != null;
        const end: f32 = if (trailing) 34 else 16;
        const text = Role.label_large.font().textSize(label);
        return .{ .leading_size = size, .label_x = label_x, .width = label_x + text.w + end };
    }

    fn draw(
        self: Layout,
        rs: dvui.RectScale,
        config: Chip,
        label: []const u8,
        ink: dvui.Color,
        check_progress: f32,
    ) void {
        const size = self.leading_size;
        const icon_rect = dvui.Rect{ .x = self.label_x - 8 - size, .y = (32 - size) / 2, .w = size, .h = size };
        const leading = rs.rectToRectScale(icon_rect);
        const c = theme.currentTheme().colors;
        if (config.style == .filter and check_progress > 0.05) {
            const scale = std.math.clamp(check_progress, 0, 1);
            control.checkmark(control.centered(leading, size * scale, size * scale), ink);
        } else if (config.leading) |glyph| {
            if (config.style == .input and config.avatar) {
                const avatar = if (config.disabled) color(c.on_surface).opacity(layer.disabled_container) else color(c.primary_container);
                control.fill(leading, 12, avatar);
                const tint = if (config.disabled) ink else color(c.on_primary_container);
                control.icon(control.centered(leading, 16, 16), glyph, tint);
            } else {
                const accent = config.style != .input and !config.disabled;
                control.icon(leading, glyph, if (accent) color(c.primary) else ink);
            }
        }
        const font = Role.label_large.font();
        const text = dvui.Rect{ .x = self.label_x - 2, .w = font.textSize(label).w + 4, .h = 32 };
        control.text(rs.rectToRectScale(text), font, label, ink);
    }
};

fn removeKey(wd: *dvui.WidgetData) bool {
    for (dvui.events()) |*e| {
        if (!dvui.eventMatchSimple(e, wd)) continue;
        if (e.evt != .key) continue;
        const key = e.evt.key;
        if (key.action != .down or (key.code != .delete and key.code != .backspace)) continue;
        e.handle(@src(), wd);
        return true;
    }
    return false;
}

pub fn chip(src: control.Source, label: []const u8, config: Chip, opts: dvui.Options) Chip.Action {
    _ = theme.currentTheme();
    const anim_id = dvui.parentGet().extendId(src, opts.idExtra());
    const check_target: f32 = if (config.checked() and config.style == .filter) 1 else 0;
    const check_progress = if (config.style == .filter)
        std.math.clamp(motion.transitionFastSpatial(anim_id, "chip_check", check_target), 0, 1.08)
    else
        0;

    const layout = Layout.measure(config, label, check_progress);
    var options = opts;
    options.tag = null;
    options.min_size_content = .{ .w = layout.width, .h = 48 };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, options);
    defer box.deinit();

    const rs = box.data().contentRectScale();
    const width = rs.r.w / rs.s;
    const height = rs.r.h / rs.s;
    const target_width = width - @as(f32, if (config.removable) 34 else 0);
    var main = control.begin(@src(), .{}, label, .{
        .rect = .{ .w = @max(1, target_width), .h = height },
        .tag = opts.tag,
        .tab_index = opts.tab_index,
        .role = if (config.selectable()) .check_box else .button,
    });
    defer control.end(&main);

    var state = control.interact(&main, config.disabled);
    if (config.selectable()) control.toggleNode(&main, config.selected, config.disabled);
    if (config.dragged and !config.disabled) {
        state.state = .dragged;
        state.opacity = state.state.opacity();
    }

    const body = control.centered(rs, width, 32);
    const ink = config.appearance(state).draw(body, shape.small, state, config.disabled);
    layout.draw(control.centered(body, layout.width, 32), config, label, ink, check_progress);

    const trailing_rect = dvui.Rect{ .x = width - 26, .y = 7, .w = 18, .h = 18 };
    const trailing = body.rectToRectScale(trailing_rect);
    if (config.removable) {
        var remove = control.begin(@src(), .{}, config.remove_label, .{
            .rect = .{ .x = target_width, .w = 34, .h = height },
            .tag = config.remove_tag,
        });
        defer control.end(&remove);
        const action = control.interact(&remove, config.disabled);
        const halo = control.centered(trailing, 24, 24);
        if (action.opacity > 0) control.fill(halo, 12, ink.opacity(action.opacity));
        if (action.focused) control.focusRing(trailing, 9);
        const close = config.trailing orelse control.Icon{ .name = "Remove", .tvg = dvui.entypo.cross };
        control.icon(trailing, close, ink);
        if (!config.disabled and (action.clicked or removeKey(&main) or removeKey(&remove))) return .remove;
    } else if (config.trailing) |glyph| {
        control.icon(trailing, glyph, ink);
    }
    return if (state.clicked and !config.dragged) .activate else .none;
}

pub const ChipOption = struct {
    label: []const u8,
    icon: ?control.Icon = null,
    disabled: bool = false,
    tag: ?[]const u8 = null,
};

pub const ChipChooser = struct {
    elevated: bool = false,
    disabled: bool = false,
    gap: f32 = 8,
};

pub fn chipChooser(
    src: control.Source,
    items: []const ChipOption,
    selected: []bool,
    config: ChipChooser,
    opts: dvui.Options,
) ?usize {
    const row = dvui.box(src, .{ .dir = .horizontal }, (dvui.Options{ .name = "Chip chooser" }).override(opts));
    defer row.deinit();

    var toggled: ?usize = null;
    const n = @min(items.len, selected.len);
    for (items[0..n], 0..) |item, i| {
        if (i > 0 and config.gap > 0) {
            _ = dvui.spacer(@src(), .{ .id_extra = i, .min_size_content = .{ .w = config.gap } });
        }
        const action = chip(@src(), item.label, .{
            .style = .filter,
            .selected = selected[i],
            .elevated = config.elevated,
            .disabled = config.disabled or item.disabled,
            .leading = item.icon,
        }, .{
            .id_extra = i,
            .tag = item.tag,
        });
        if (action == .activate) {
            selected[i] = !selected[i];
            toggled = i;
        }
    }
    return toggled;
}

test "input chip separates activation and removal for pointer and keyboard" {
    const Scene = struct {
        var action: Chip.Action = .none;
        var disabled = false;
        fn frame() !dvui.App.Result {
            const config = Chip{ .style = .input, .removable = true, .remove_tag = "close", .disabled = disabled };
            const result = chip(@src(), "Recipe", config, .{ .tag = "chip" });
            if (result != .none) action = result;
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.moveTo("chip");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(Chip.Action.activate, Scene.action);
    try dvui.testing.pressKey(.backspace, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(Chip.Action.remove, Scene.action);
    Scene.action = .none;
    try dvui.testing.moveTo("close");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(Chip.Action.remove, Scene.action);
    Scene.disabled = true;
    Scene.action = .none;
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(Chip.Action.none, Scene.action);
}
