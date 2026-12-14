const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");
pub const count = 4;

pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
    const icon = md3.Icon{ .name = "Info", .tvg = dvui.entypo.info_with_circle };
    const config = md3.Dialog{
        .title = "Save draft?",
        .body = "Find this message in Drafts on any of your devices.",
        .confirm = .{ .label_text = "Save", .tag = "target", .disabled = disabled },
        .cancel = switch (index) {
            0, 1 => .{ .label_text = "Cancel" },
            2 => .{ .label_text = "Discard this message" },
            else => null,
        },
        .icon = if (index == 1) icon else null,
        .full_screen = index == 3,
        .width = 280,
    };
    var options = opts;
    options.tag = null;
    const screen = dvui.windowRect();
    options.rect = .{ .x = screen.w / 2 - 164, .y = screen.h / 2 - 148, .w = 328, .h = 296 };
    _ = md3.dialog(@src(), config, options);
}

pub fn render() !void {
    try Sheet.grid("dialogs", @This(), 328, 296);
}
