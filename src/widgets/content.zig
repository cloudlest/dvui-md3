const dvui = @import("dvui");
const control = @import("control.zig");
const Role = @import("../tokens/typography.zig").Role;
const color = @import("../tokens/layer.zig").color;

pub fn label(area: dvui.RectScale, role: Role, value: []const u8, rgb: u24, centered: bool) void {
    if (area.r.w <= 0 or value.len == 0) return;
    const font = role.font();
    const max_w = area.r.w / area.s;
    var display = value;
    var text_w = font.textSize(value).w;
    if (text_w > max_w + 0.5) {
        const ellipsis_w = font.textSize("…").w;
        var end: usize = 0;
        _ = font.textSizeEx(value, .{ .max_width = @max(0, max_w - ellipsis_w), .end_idx = &end });
        display = std.fmt.allocPrint(dvui.currentWindow().arena(), "{s}…", .{value[0..end]}) catch value[0..end];
        text_w = font.textSize(display).w;
    }

    const clip = dvui.clip(area.r);
    defer dvui.clipSet(clip);
    var line = area;
    if (!centered) line.r.w = text_w * area.s;
    control.text(line, font, display, color(rgb));
}

pub const IconAction = struct {
    icon: control.Icon,
    disabled: bool = false,
    tag: ?[]const u8 = null,

    pub fn draw(self: IconAction, src: control.Source, i: usize, x: f32, y: f32, ink: u24) bool {
        const opts = dvui.Options{
            .rect = .{ .x = x, .y = y, .w = 48, .h = 48 },
            .id_extra = i,
            .tag = self.tag,
        };
        var wd = control.begin(src, .{}, self.icon.name, opts);
        defer control.end(&wd);
        const state = control.interact(&wd, self.disabled);
        const button = control.centered(wd.contentRectScale(), 40, 40);
        const paint = control.Paint{ .ink = ink };
        const tint = paint.draw(button, 20, state, self.disabled);
        control.icon(control.centered(button, 24, 24), self.icon, tint);
        return state.clicked;
    }
};

const std = @import("std");

pub const Paragraph = struct {
    value: []const u8,
    role: Role = .body_medium,
    width: f32,

    pub fn height(self: Paragraph) f32 {
        return self.layout(null, 0);
    }

    pub fn draw(self: Paragraph, area: dvui.RectScale, ink: u24) void {
        const old = dvui.clip(area.r);
        defer dvui.clipSet(old);
        _ = self.layout(area, ink);
    }

    fn layout(self: Paragraph, area: ?dvui.RectScale, ink: u24) f32 {
        const font = self.role.font();
        const line_height = self.role.style().line_height;
        var rest = self.value;
        var y: f32 = 0;
        while (rest.len > 0) {
            var end: usize = 0;
            _ = font.textSizeEx(rest, .{ .max_width = self.width, .end_idx = &end });
            if (end == 0) end = std.unicode.utf8ByteSequenceLength(rest[0]) catch 1;
            if (end < rest.len and rest[end - 1] != '\n' and rest[end] != ' ') {
                if (std.mem.lastIndexOfScalar(u8, rest[0..end], ' ')) |space| end = space + 1;
            }
            if (area) |rs| {
                const line = std.mem.trimEnd(u8, rest[0..end], " \n\r");
                const row = rs.rectToRectScale(.{ .y = y, .w = self.width, .h = line_height });
                label(row, self.role, line, ink, false);
            }
            rest = std.mem.trimStart(u8, rest[end..], " ");
            y += line_height;
        }
        return y;
    }
};

pub const TextAction = struct {
    label_text: []const u8,
    disabled: bool = false,
    tag: ?[]const u8 = null,

    pub fn width(self: TextAction) f32 {
        return @max(64, Role.label_large.font().textSize(self.label_text).w + 24);
    }

    pub fn draw(self: TextAction, src: control.Source, x: f32, y: f32) bool {
        const rect = dvui.Rect{ .x = x, .y = y, .w = self.width(), .h = 40 };
        const config = @import("actions.zig").Button{ .style = .text, .disabled = self.disabled };
        return @import("actions.zig").button(src, self.label_text, config, .{ .rect = rect, .tag = self.tag });
    }
};
