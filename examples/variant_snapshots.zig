const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");
const add = md3.Icon{ .name = "Add", .tvg = dvui.entypo.plus };
const next = md3.Icon{ .name = "Next", .tvg = dvui.entypo.chevron_right };

const Actions = struct {
    pub const count = 7;
    pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
        const styles = [_]md3.Fab.Style{ .primary, .secondary, .tertiary, .surface };
        switch (index) {
            0...3 => {
                const config = md3.Fab{ .style = styles[index], .lowered = true, .disabled = disabled };
                _ = md3.fab(@src(), add, config, opts);
            },
            4 => _ = md3.extendedFab(@src(), "Compose", null, .{ .lowered = true, .disabled = disabled }, opts),
            5, 6 => {
                const config = md3.Button{
                    .style = if (index == 5) .outlined else .text,
                    .icon = next,
                    .trailing = true,
                    .disabled = disabled,
                };
                _ = md3.button(@src(), "Continue", config, opts);
            },
            else => unreachable,
        }
    }
};

pub fn render() !void {
    try Sheet.grid("more-actions", Actions, 172, 88);
}
