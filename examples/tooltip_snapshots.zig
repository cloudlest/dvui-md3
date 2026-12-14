const md3 = @import("md3");
const dvui = md3.dvui;
pub const count = 2;

pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
    const center = dvui.windowRectPixels().center();
    const config = md3.Tooltip{
        .anchor = .{ .x = center.x, .y = center.y + 88 },
        .title = if (index == 0) "Save drafts" else null,
        .action = .{ .label_text = "Learn more", .tag = "target", .disabled = disabled },
        .show = true,
    };
    const message = "You can edit a saved draft from any device.";
    _ = md3.tooltip(@src(), message, config, .{ .id_extra = opts.id_extra });
    _ = md3.tooltip(@src(), "Save draft", .{
        .anchor = .{ .x = center.x, .y = center.y - 62 },
        .show = true,
    }, .{ .id_extra = opts.id_extra });
}
