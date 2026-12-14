const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @import("Sheet.zig");

const items = [_]md3.Destination{
    .{ .label = "Mail", .tag = "target", .icon = .{ .name = "Mail", .tvg = dvui.entypo.mail } },
    .{ .label = "Chat", .icon = .{ .name = "Chat", .tvg = dvui.entypo.chat } },
    .{ .label = "Saved", .icon = .{ .name = "Saved", .tvg = dvui.entypo.star } },
};

const Bars = struct {
    pub const count = 5;
    pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
        var selected = index % 2;
        var options = opts;
        options.tag = null;
        var entries = items;
        if (index == 4) {
            for (&entries) |*entry| entry.icon = null;
        }
        const config = md3.Navigation{ .disabled = disabled, .show_labels = index < 2 };
        _ = md3.navigationBar(@src(), &entries, &selected, config, options);
    }
};

const Rails = struct {
    pub const count = 4;
    pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
        var selected = index % 2;
        var options = opts;
        options.tag = null;
        const config = md3.Navigation{ .disabled = disabled, .show_labels = index < 2 };
        _ = md3.navigationRail(@src(), &items, &selected, config, options);
    }
};

const Drawers = struct {
    pub const count = 2;
    pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
        var selected = index;
        var options = opts;
        options.tag = null;
        const config = md3.Navigation{ .disabled = disabled, .headline = if (index == 0) "Workspace" else null };
        _ = md3.navigationDrawer(@src(), &items, &selected, config, options);
    }
};

pub fn render() !void {
    try Sheet.grid("bars", Bars, 256, 96);
    try Sheet.grid("rails", Rails, 112, 224);
    try Sheet.grid("drawers", Drawers, 364, 240);
}

pub const Modal = struct {
    pub const count = 2;
    pub fn draw(index: usize, disabled: bool, opts: dvui.Options) void {
        var selected = index;
        var open = true;
        const config = md3.Navigation{ .disabled = disabled, .headline = "Workspace", .modal_open = &open };
        const center = dvui.windowRect().center();
        const rect = dvui.Rect{ .x = center.x - 156, .y = center.y - 128, .w = 312, .h = 256 };
        _ = md3.navigationDrawer(@src(), &items, &selected, config, .{ .id_extra = opts.id_extra, .rect = rect });
    }
};
