const dvui = @import("dvui");
const control = @import("control.zig");
const Role = @import("../tokens/typography.zig").Role;
const color = @import("../tokens/layer.zig").color;

pub fn label(area: dvui.RectScale, role: Role, value: []const u8, rgb: u24, centered: bool) void {
    if (area.r.w <= 0) return;
    const font = role.font();
    const clip = dvui.clip(area.r);
    defer dvui.clipSet(clip);
    var line = area;
    if (!centered) line.r.w = font.textSize(value).w * area.s;
    control.text(line, font, value, color(rgb));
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
