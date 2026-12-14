const md3 = @import("md3");
const dvui = md3.dvui;
pub const count = 3;

pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
    const message = if (index == 0) "Draft saved" else "Your draft is available on all your devices.";
    const action = md3.TextAction{ .label_text = "Undo", .tag = "target", .disabled = disabled };
    const config = md3.Snackbar{
        .action = if (index == 2) null else action,
        .close = index != 0,
        .close_tag = if (index == 2) "target" else null,
        .close_disabled = disabled,
        .timeout_us = null,
        .width = 288,
    };
    var options = opts;
    options.tag = null;
    _ = md3.snackbar(@src(), message, config, options);
}
