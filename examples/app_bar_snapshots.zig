const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

const styles = [_]md3.TopAppBar.Style{ .small, .centered, .medium, .large };
pub const count = styles.len * 2;

pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
    const style = styles[index % styles.len];
    const scrolled = index >= styles.len;
    const menu = md3.Icon{ .name = "Navigation", .tvg = dvui.entypo.menu };
    const more = md3.Icon{ .name = "More", .tvg = dvui.entypo.dots_three_vertical };
    const trailing = [_]md3.IconAction{.{ .icon = more, .tag = if (scrolled) "target" else null, .disabled = disabled }};
    const config = md3.TopAppBar{
        .style = style,
        .scrolled = scrolled,
        .leading = if (scrolled) null else .{ .icon = menu, .tag = "target", .disabled = disabled },
        .trailing = &trailing,
    };
    var options = opts;
    options.tag = null;
    options.expand = .none;
    options.min_size_content = .{ .w = 248, .h = style.height() };
    _ = md3.topAppBar(@src(), "Inbox", config, options);
}

pub fn render() !void {
    try Sheet.grid("app-bars", @This(), 272, 172);
}
