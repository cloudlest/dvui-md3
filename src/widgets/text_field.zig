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

fn rightText(rs: dvui.RectScale, font: dvui.Font, text: []const u8, tint: dvui.Color) void {
    const clip = dvui.clip(rs.r);
    defer dvui.clipSet(clip);
    const w = font.textSize(text).w * rs.s;
    var line = rs;
    line.r.x = rs.r.x + @max(0, rs.r.w - w);
    line.r.w = w;
    control.text(line, font, text, tint);
}

fn outlinedBorder(rs: dvui.RectScale, ink: dvui.Color, width: f32, gap: f32) void {
    if (gap <= 0) return control.outline(rs, 4, width, ink);
    // Clip the top stroke on either side of the label so the notch works on any parent surface.
    const w = rs.r.w / rs.s;
    const h = rs.r.h / rs.s;
    const regions = [_]dvui.Rect{
        .{ .w = 12, .h = 6 },
        .{ .x = 12 + gap, .w = @max(0, w - gap - 12), .h = 6 },
        .{ .y = 6, .w = w, .h = @max(0, h - 6) },
    };
    for (regions) |region| {
        const clip = dvui.clip(rs.rectToPhysical(region));
        defer dvui.clipSet(clip);
        control.outline(rs, 4, width, ink);
    }
}

const FieldDecoration = struct {
    style: TextField.Style,
    label: []const u8,
    leading: ?control.Icon,
    trailing: ?control.Icon,
    supporting: ?[]const u8,
    error_text: ?[]const u8,
    max_chars: ?usize = null,
    char_count: usize = 0,
    disabled: bool,
    multiline: bool = false,
};

fn decorateCommon(
    rs: dvui.RectScale,
    id: dvui.Id,
    lifted: bool,
    focused: bool,
    hovered: bool,
    dec: FieldDecoration,
) void {
    const c = theme.currentTheme().colors;
    const width = rs.r.w / rs.s;
    const height = rs.r.h / rs.s;
    const invalid = dec.error_text != null or (dec.max_chars != null and dec.char_count > dec.max_chars.?);
    const outlined = dec.style == .outlined;

    const lift = std.math.clamp(motion.transitionFast(id, "lift", if (lifted) 1 else 0), 0, 1);
    const focus = std.math.clamp(motion.transitionFast(id, "active", if (focused) 1 else 0), 0, 1);

    const muted = color(c.on_surface);
    const disabled = muted.opacity(layer.disabled_content);
    const variant = color(c.on_surface_variant);
    const accent = color(if (invalid) c.@"error" else c.primary);

    var label_ink = if (hovered) muted else variant;
    if (focused or invalid) label_ink = accent;
    if (dec.disabled) label_ink = disabled;

    var line = if (outlined) color(c.outline) else variant;
    if (hovered) line = muted;
    if (focused or invalid) line = accent;
    if (dec.disabled) line = muted.opacity(layer.disabled_container);

    var style = Role.body_large.style();
    style.size -= 4 * lift;
    style.line_height -= 8 * lift;
    style.tracking += 0.4 * lift;
    const label_font = style.font();
    const weight = 1 + focus;

    if (outlined) {
        const label_width = @min(label_font.textSize(dec.label).w, @max(0, width - 32));
        const notch = if (dec.label.len == 0) 0 else (label_width + 8) * lift;
        outlinedBorder(rs, line, weight, notch);
    } else {
        const corners = dvui.CornerRect.Physical{ .tl = .round(4 * rs.s), .tr = .round(4 * rs.s) };
        const hover = std.math.clamp(motion.transitionFast(id, "hover", if (hovered and !focused) 0.08 else 0), 0, 0.2);
        const base = layer.blend(c.surface_container_highest, c.on_surface, hover);
        const fill = if (dec.disabled) muted.opacity(0.04) else color(base);
        rs.r.fill(corners, .{ .color = .{ .color = fill }, .fade = 1 });
        const bar = rs.rectToPhysical(.{ .y = height - weight, .w = width, .h = weight });
        bar.fill(.{}, .{ .color = .{ .color = line } });
    }

    const start_x: f32 = if (dec.leading == null) 16 else 52;
    const end_x: f32 = if (dec.trailing == null) 16 else 52;
    if (dec.label.len > 0) {
        const label_x = if (outlined) std.math.lerp(start_x, 16, lift) else start_x;
        const end = if (outlined) std.math.lerp(end_x, 16, lift) else end_x;
        const idle_center: f32 = 28;
        const lifted_center: f32 = if (outlined) 0 else 16;
        const center = std.math.lerp(idle_center, lifted_center, lift);
        const rect = dvui.Rect{ .x = label_x, .y = center - 12, .w = @max(0, width - label_x - end), .h = 24 };
        leftText(rs.rectToRectScale(rect), label_font, dec.label, label_ink);
    }

    const icon_tint = if (dec.disabled) disabled else variant;
    if (dec.leading) |glyph| {
        const rect = dvui.Rect{ .x = 12, .y = 16, .w = 24, .h = 24 };
        control.icon(rs.rectToRectScale(rect), glyph, icon_tint);
    }
    if (dec.trailing) |glyph| {
        const rect = dvui.Rect{ .x = width - 36, .y = 16, .w = 24, .h = 24 };
        const tint = if (invalid and !dec.disabled) accent else icon_tint;
        control.icon(rs.rectToRectScale(rect), glyph, tint);
    }

    var count_buf: [32]u8 = undefined;
    var count_width: f32 = 0;
    if (dec.max_chars) |limit| {
        const count_txt = std.fmt.bufPrint(&count_buf, "{d}/{d}", .{ dec.char_count, limit }) catch "";
        if (count_txt.len > 0) {
            count_width = Role.body_small.font().textSize(count_txt).w + 12;
            const rect = dvui.Rect{ .x = @max(16, width - 16 - count_width), .y = height + 4, .w = count_width, .h = 16 };
            const tint = if (invalid and !dec.disabled) accent else icon_tint;
            rightText(rs.rectToRectScale(rect), Role.body_small.font(), count_txt, tint);
        }
    }

    if (dec.error_text orelse dec.supporting) |text| {
        const rect = dvui.Rect{ .x = 16, .y = height + 4, .w = @max(0, width - 32 - count_width), .h = 16 };
        const tint = if (invalid and !dec.disabled) accent else icon_tint;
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
    const wd = entry.data();
    const focused = wd.id == dvui.focusedWidgetId() and !config.disabled;
    decorateCommon(field, wd.id, focused or entry.len > 0, focused, hovered, .{
        .style = config.style,
        .label = config.label,
        .leading = config.leading,
        .trailing = config.trailing,
        .supporting = config.supporting,
        .error_text = config.error_text,
        .disabled = config.disabled,
    });
    entry.draw();
    return .{ .changed = entry.text_changed, .submitted = entry.enter_pressed };
}

pub const TextFieldMultiline = struct {
    pub const Style = TextField.Style;
    pub const Result = struct { changed: bool, line_count: usize };

    style: Style = .filled,
    label: []const u8,
    leading: ?control.Icon = null,
    supporting: ?[]const u8 = null,
    error_text: ?[]const u8 = null,
    max_chars: ?usize = null,
    min_rows: u16 = 3,
    max_rows: u16 = 8,
    auto_grow: bool = true,
    disabled: bool = false,

    fn start(self: TextFieldMultiline) f32 {
        return if (self.leading == null) 16 else 52;
    }
};

fn estimateWrappedLines(font: dvui.Font, text: []const u8, max_width: f32) usize {
    if (text.len == 0) return 1;
    const width_cap = @max(24, max_width);
    var total_lines: usize = 0;
    var paragraphs = std.mem.splitScalar(u8, text, '\n');
    while (paragraphs.next()) |para| {
        if (para.len == 0) {
            total_lines += 1;
            continue;
        }
        var line_w: f32 = 0;
        var lines_in_para: usize = 1;
        const space_w = font.textSize(" ").w;
        var words = std.mem.tokenizeAny(u8, para, " \t");
        var first_word = true;
        while (words.next()) |word| {
            const word_w = font.textSize(word).w;
            if (first_word) {
                first_word = false;
                if (word_w > width_cap) {
                    const chunks = @as(usize, @intFromFloat(@ceil(word_w / width_cap)));
                    lines_in_para += chunks - 1;
                    line_w = @mod(word_w, width_cap);
                } else {
                    line_w = word_w;
                }
            } else if (line_w + space_w + word_w <= width_cap) {
                line_w += space_w + word_w;
            } else {
                lines_in_para += 1;
                if (word_w > width_cap) {
                    const chunks = @as(usize, @intFromFloat(@ceil(word_w / width_cap)));
                    lines_in_para += chunks - 1;
                    line_w = @mod(word_w, width_cap);
                } else {
                    line_w = word_w;
                }
            }
        }
        total_lines += lines_in_para;
    }
    return @max(1, total_lines);
}

pub fn textFieldMultiline(
    src: control.Source,
    buffer: []u8,
    config: TextFieldMultiline,
    opts: dvui.Options,
) TextFieldMultiline.Result {
    const c = theme.currentTheme().colors;
    const font = Role.body_large.font();
    const line_h = @max(20, @ceil(font.lineHeight()));
    const min_rows: usize = @max(2, config.min_rows);
    const max_rows: usize = @max(min_rows, config.max_rows);

    const text_slice = std.mem.sliceTo(buffer, 0);
    const est_width = if (opts.rect) |r|
        r.w
    else if (opts.min_size_content) |ms|
        @max(240, ms.w)
    else
        240;
    const inner_est_w = @max(40, est_width - config.start() - 16);
    const wrapped_lines = estimateWrappedLines(font, text_slice, inner_est_w);
    const visible_rows = if (config.auto_grow)
        std.math.clamp(wrapped_lines, min_rows, max_rows)
    else
        min_rows;

    const top_pad: f32 = if (config.style == .filled and config.label.len != 0) 26 else 16;
    const bottom_pad: f32 = 10;
    const field_h = @max(80, top_pad + @as(f32, @floatFromInt(visible_rows)) * line_h + bottom_pad);
    const has_footer = config.supporting != null or config.error_text != null or config.max_chars != null;
    const total_h = if (has_footer) field_h + 20 else field_h;

    var options = opts;
    options.tag = null;
    const defaults = dvui.Options{
        .name = "Multiline text field",
        .min_size_content = .{ .w = 240, .h = total_h },
    };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(options));
    defer box.deinit();

    const width = box.data().contentRect().w;
    const field = box.data().contentRectScale().rectToRectScale(.{ .w = width, .h = field_h });
    const padding = dvui.Rect{ .x = 2, .w = 2, .y = top_pad, .h = bottom_pad };
    const editor_width = @max(1, width - config.start() - 16 + padding.x + padding.w);
    const ink = color(c.on_surface);

    var editor_theme = dvui.themeGet();
    editor_theme.focus.a = 0;
    const editor_opts = dvui.Options{
        .rect = .{ .x = config.start() - padding.x, .w = editor_width, .h = field_h },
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
    const overflow = wrapped_lines > max_rows or !config.auto_grow;
    entry.init(@src(), .{
        .text = .{ .buffer = buffer },
        .multiline = true,
        .break_lines = true,
        .scroll_horizontal = false,
        .scroll_horizontal_bar = .hide,
        .scroll_vertical = true,
        .scroll_vertical_bar = if (overflow) .auto else .hide,
    }, editor_opts);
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
    const wd = entry.data();
    const focused = wd.id == dvui.focusedWidgetId() and !config.disabled;
    const utf8_count = std.unicode.utf8CountCodepoints(entry.text[0..entry.len]) catch entry.len;

    decorateCommon(field, wd.id, focused or entry.len > 0, focused, hovered, .{
        .style = config.style,
        .label = config.label,
        .leading = config.leading,
        .trailing = null,
        .supporting = config.supporting,
        .error_text = config.error_text,
        .max_chars = config.max_chars,
        .char_count = utf8_count,
        .disabled = config.disabled,
        .multiline = true,
    });
    entry.draw();
    return .{ .changed = entry.text_changed, .line_count = wrapped_lines };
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

test "multiline text fields insert newlines and auto-grow with additional lines" {
    const Scene = struct {
        var buffer: [256]u8 = @splat(0);
        var lines: usize = 0;

        fn frame() !dvui.App.Result {
            const res = textFieldMultiline(@src(), &buffer, .{
                .style = .outlined,
                .label = "Notes",
                .min_rows = 2,
                .max_rows = 6,
                .max_chars = 120,
            }, .{ .tag = "notes" });
            lines = res.line_count;
            return .ok;
        }
    };

    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    const initial_h = (try dvui.testing.tagGet("notes")).rect.h;

    try dvui.testing.pressKey(.tab, .none);
    try dvui.testing.settle(Scene.frame);
    try dvui.testing.writeText("Line one");
    try dvui.testing.pressKey(.enter, .none);
    try dvui.testing.writeText("Line two");
    try dvui.testing.pressKey(.enter, .none);
    try dvui.testing.writeText("Line three");
    try dvui.testing.settle(Scene.frame);

    try std.testing.expectEqual(@as(usize, 3), Scene.lines);
    const grown_h = (try dvui.testing.tagGet("notes")).rect.h;
    try std.testing.expect(grown_h > initial_h);
}
