const std = @import("std");
const dvui = @import("dvui");
const control = @import("control.zig");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const Role = @import("../tokens/typography.zig").Role;
const color = layer.color;

pub const TextField = struct {
    pub const Style = enum { filled, outlined };
    pub const Result = struct { changed: bool, submitted: bool };

    style: Style = .filled,
    label: []const u8,
    leading: ?control.Icon = null,
    trailing: ?control.Icon = null,
    supporting: ?[]const u8 = null,
    error_text: ?[]const u8 = null,
    disabled: bool = false,
    password_char: ?[]const u8 = null,

    fn start(self: TextField) f32 {
        return if (self.leading == null) 16 else 52;
    }

    fn end(self: TextField) f32 {
        return if (self.trailing == null) 16 else 52;
    }
};

fn leftText(rs: dvui.RectScale, font: dvui.Font, text: []const u8, tint: dvui.Color) void {
    const clip = dvui.clip(rs.r);
    defer dvui.clipSet(clip);
    var line = rs;
    line.r.w = font.textSize(text).w * rs.s;
    control.text(line, font, text, tint);
}

fn outlinedBorder(rs: dvui.RectScale, ink: dvui.Color, width: f32, gap: f32) void {
    if (gap <= 0) return control.outline(rs, 4, width, ink);
    // Clip the top stroke on either side of the label so the notch works on any parent surface.
    const w = rs.r.w / rs.s;
    const regions = [_]dvui.Rect{
        .{ .w = 12, .h = 6 },
        .{ .x = 12 + gap, .w = @max(0, w - gap - 12), .h = 6 },
        .{ .y = 6, .w = w, .h = 50 },
    };
    for (regions) |region| {
        const clip = dvui.clip(rs.rectToPhysical(region));
        defer dvui.clipSet(clip);
        control.outline(rs, 4, width, ink);
    }
}

fn decorate(rs: dvui.RectScale, entry: *dvui.TextEntryWidget, config: TextField, hovered: bool) void {
    const c = theme.currentTheme().colors;
    const wd = entry.data();
    const width = rs.r.w / rs.s;
    const focused = wd.id == dvui.focusedWidgetId() and !config.disabled;
    const lifted = focused or entry.len > 0;
    const invalid = config.error_text != null;
    const outlined = config.style == .outlined;
    const lift = motion.transition(wd.id, "lift", if (lifted) 1 else 0, motion.medium);
    const focus = motion.transition(wd.id, "active", if (focused) 1 else 0, motion.short);
    const muted = color(c.on_surface);
    const disabled = muted.opacity(layer.disabled_content);
    const variant = color(c.on_surface_variant);
    const accent = color(if (invalid) c.@"error" else c.primary);
    var label_ink = if (hovered and outlined) muted else variant;
    if (focused or invalid) label_ink = accent;
    if (config.disabled) label_ink = disabled;
    var line = if (outlined) color(c.outline) else variant;
    if (hovered) line = muted;
    if (focused or invalid) line = accent;
    if (config.disabled) line = muted.opacity(layer.disabled_container);

    var style = Role.body_large.style();
    style.size -= 4 * lift;
    style.line_height -= 8 * lift;
    style.tracking -= 0.1 * lift;
    const label_font = style.font();
    const weight = 1 + 2 * focus;
    if (outlined) {
        const label_width = @min(label_font.textSize(config.label).w, @max(0, width - 32));
        const notch = if (config.label.len == 0) 0 else (label_width + 8) * lift;
        outlinedBorder(rs, line, weight, notch);
    } else {
        const corners = dvui.CornerRect.Physical{ .tl = .round(4 * rs.s), .tr = .round(4 * rs.s) };
        const hover = motion.transition(wd.id, "hover", if (hovered and !focused) 0.08 else 0, motion.short);
        const base = layer.blend(c.surface_container_highest, c.on_surface, hover);
        const fill = if (config.disabled) muted.opacity(0.04) else color(base);
        rs.r.fill(corners, .{ .color = .{ .color = fill }, .fade = 1 });
        const bar = rs.rectToPhysical(.{ .y = 56 - weight, .w = width, .h = weight });
        bar.fill(.{}, .{ .color = .{ .color = line } });
    }
    if (config.label.len > 0) {
        const label_x = if (outlined) std.math.lerp(config.start(), 16, lift) else config.start();
        const end = if (outlined) std.math.lerp(config.end(), 16, lift) else config.end();
        const center = std.math.lerp(@as(f32, 28), @as(f32, if (outlined) 0 else 16), lift);
        const rect = dvui.Rect{ .x = label_x, .y = center - 12, .w = @max(0, width - label_x - end), .h = 24 };
        leftText(rs.rectToRectScale(rect), label_font, config.label, label_ink);
    }
    const icon_tint = if (config.disabled) disabled else variant;
    if (config.leading) |glyph| {
        const rect = dvui.Rect{ .x = 12, .y = 16, .w = 24, .h = 24 };
        control.icon(rs.rectToRectScale(rect), glyph, icon_tint);
    }
    if (config.trailing) |glyph| {
        const rect = dvui.Rect{ .x = width - 36, .y = 16, .w = 24, .h = 24 };
        const tint = if (invalid and !config.disabled) accent else icon_tint;
        control.icon(rs.rectToRectScale(rect), glyph, tint);
    }
    if (config.error_text orelse config.supporting) |text| {
        const rect = dvui.Rect{ .x = 16, .y = 60, .w = @max(0, width - 32), .h = 16 };
        const tint = if (invalid and !config.disabled) accent else icon_tint;
        leftText(rs.rectToRectScale(rect), Role.body_small.font(), text, tint);
    }
}

pub fn textField(src: control.Source, buffer: []u8, config: TextField, opts: dvui.Options) TextField.Result {
    const c = theme.currentTheme().colors;
    const font = Role.body_large.font();
    const supporting = config.supporting != null or config.error_text != null;
    var options = opts;
    options.tag = null;
    const defaults = dvui.Options{
        .name = "Text field",
        .min_size_content = .{ .w = 240, .h = if (supporting) 76 else 56 },
    };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(options));
    defer box.deinit();
    const width = box.data().contentRect().w;
    const top: f32 = if (config.style == .filled and config.label.len != 0) 36 else 28;
    const field = box.data().contentRectScale().rectToRectScale(.{ .w = width, .h = 56 });
    // TextEntry scrolls its padding with the text. Keep icon slots outside that viewport and leave room inside for the caret.
    const padding = dvui.Rect{ .x = 2, .w = 2, .y = top - font.textHeight() / 2 };
    const editor_width = @max(1, width - config.start() - config.end() + padding.x + padding.w);
    const ink = color(c.on_surface);
    // TextEntry uses the local focus color for its border and the window focus color for its caret.
    var editor_theme = dvui.themeGet();
    editor_theme.focus.a = 0;
    const editor_opts = dvui.Options{
        .rect = .{ .x = config.start() - padding.x, .w = editor_width, .h = 56 },
        .tag = opts.tag,
        .label = .{ .text = config.label },
        .tab_index = if (config.disabled) 0 else opts.tab_index,
        .theme = &editor_theme,
        .font = font,
        .background = false,
        .border = .{},
        .margin = .{},
        .padding = padding,
        .min_size_content = .{},
        .color_text = .{ .color = if (config.disabled) ink.opacity(layer.disabled_content) else ink },
    };
    var entry: dvui.TextEntryWidget = undefined;
    const init = dvui.TextEntryWidget.InitOptions{ .text = .{ .buffer = buffer }, .password_char = config.password_char };
    entry.init(@src(), init, editor_opts);
    defer entry.deinit();
    var hovered = false;
    if (config.disabled) {
        if (entry.data().id == dvui.focusedWidgetId()) dvui.focusWidget(null, null, null);
        entry.textLayout.selectionGet(entry.len).* = .{};
        if (dvui.captured(entry.textLayout.data().id)) dvui.captureMouse(null, 0);
        if (entry.data().accesskit_node()) |node| dvui.AccessKit.nodeSetDisabled(node);
    } else {
        dvui.clipSet(entry.prevClip);
        for (dvui.events()) |*event| {
            if (event.evt != .mouse) continue;
            if (!dvui.eventMatch(event, .{ .id = entry.data().id, .r = field.r })) continue;
            const mouse = event.evt.mouse;
            if (mouse.action == .position) hovered = true;
            if (mouse.action == .focus and !entry.data().rectScale().r.contains(mouse.p)) {
                event.handle(@src(), entry.data());
                dvui.focusWidget(entry.data().id, null, event.num);
            }
        }
        _ = dvui.clip(entry.data().rectScale().r);
        entry.processEvents();
    }
    dvui.clipSet(entry.prevClip);
    decorate(field, &entry, config, hovered);
    entry.draw();
    return .{ .changed = entry.text_changed, .submitted = entry.enter_pressed };
}

test "text fields accept UTF-8, report edits and stop taking input when disabled" {
    const Scene = struct {
        var buffer: [48]u8 = @splat(0);
        var disabled = false;
        var changed = false;
        var submitted = false;
        fn frame() !dvui.App.Result {
            const config = TextField{ .label = "City", .disabled = disabled };
            const result = textField(@src(), &buffer, config, .{ .tag = "city" });
            if (result.changed) changed = true;
            if (result.submitted) submitted = true;
            return .ok;
        }
    };
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.pressKey(.tab, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.expectFocused("city");
    try dvui.testing.writeText("Málaga");
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(Scene.changed);
    try dvui.testing.pressKey(.enter, .none);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(Scene.submitted);
    Scene.disabled = true;
    try dvui.testing.writeText("!");
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqualStrings("Málaga", std.mem.sliceTo(&Scene.buffer, 0));
}
