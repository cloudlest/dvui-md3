const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

pub const count = 12;
const mail = md3.Icon{ .name = "Mail", .tvg = dvui.entypo.mail };
const warning = md3.Icon{ .name = "Warning", .tvg = dvui.entypo.warning };
const eye = md3.Icon{ .name = "Reveal", .tvg = dvui.entypo.eye };

pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
    const row = index % 6;
    const contents = [_][]const u8{ "", "Málaga", "avery@example.org", "avery@", "example", "avery+material-design@example.org" };
    var buffer: [80]u8 = @splat(0);
    const text = contents[row];
    @memcpy(buffer[0..text.len], text);
    const labels = [_][]const u8{ "City", "City", "Email", "Email", "Password", "Email" };
    const config = md3.TextField{
        .style = if (index < 6) .filled else .outlined,
        .label = labels[row],
        .disabled = disabled,
        .supporting = if (row == 2) "Use your work address" else null,
        .error_text = if (row == 3) "Enter a valid address" else null,
        .leading = if (row == 2 or row == 3 or row == 5) mail else null,
        .trailing = switch (row) {
            3 => warning,
            4 => eye,
            5 => .{ .name = "Clear", .tvg = dvui.entypo.cross },
            else => null,
        },
        .password_char = if (row == 4) "•" else null,
    };
    _ = md3.textField(@src(), &buffer, config, opts);
}

pub fn render() !void {
    try Sheet.grid("fields", @This(), 264, 104);
}
