const std = @import("std");
const md3 = @import("md3");
const dvui = md3.dvui;
const design = md3.design;
const Role = design.Typography;
const Showcase = @This();
const icons = dvui.entypo;
const color = design.color;
const Source = std.builtin.SourceLocation;

const canvas_size = dvui.Size{ .w = 1120, .h = 804 };
pub const size = dvui.Size{ .w = canvas_size.w, .h = canvas_size.h + 48 };
const seeds = [_]u24{ 0x6750a4, 0x00639b, 0x008675, 0xb34600, 0x9e275c };
const pages = [_]md3.Destination{
    .{ .label = "Actions", .tag = "Actions", .icon = glyph("Actions", icons.mouse_pointer) },
    .{ .label = "Surfaces", .tag = "Surfaces", .icon = glyph("Surfaces", icons.layers) },
    .{ .label = "Selection", .tag = "Selection", .icon = glyph("Selection", icons.sound_mix) },
    .{ .label = "Fields & chips", .tag = "Fields", .icon = glyph("Fields", icons.pencil) },
    .{ .label = "Navigation", .tag = "Navigation", .icon = glyph("Navigation", icons.compass) },
    .{ .label = "Feedback", .tag = "Feedback", .icon = glyph("Feedback", icons.notification) },
    .{ .label = "Design tokens", .tag = "Tokens", .icon = glyph("Tokens", icons.palette) },
};
const mail = glyph("Mail", icons.mail);
const star = glyph("Star", icons.star);
const plus = glyph("Add", icons.plus);
const pencil = glyph("Edit", icons.pencil);
const check = glyph("Check", icons.check);
const cross = glyph("Close", icons.cross);
const destinations = [_]md3.Destination{
    .{ .label = "Mail", .icon = mail },
    .{ .label = "Chat", .icon = glyph("Chat", icons.chat) },
    .{ .label = "Saved", .icon = star },
};
const folders = [_]md3.MenuItem{
    .{ .label = "Inbox", .icon = mail },
    .{ .label = "Starred", .icon = star },
    .{ .label = "Drafts", .icon = pencil, .supporting = "Saved on this device" },
};

const Appearance = struct {
    seed: u24 = seeds[0],
    dark: bool = false,
    contrast: usize = 0,
};

appearance: Appearance = .{},
maximized: bool = false,
controls_left: bool = false,
settings_open: bool = false,
window_action: md3.TitleBar.Action = .none,
draggable: bool = false,
applied: ?Appearance = null,
hex: [6]u8 = "6750A4".*,
page: usize = 0,
disabled: bool = false,
bookmarked: bool = true,
icons_selected: [4]bool = .{ true, false, true, false },
lowered: bool = false,
dragged: bool = false,
checks: [3]md3.CheckState = .{ .checked, .unchecked, .indeterminate },
invalid: md3.CheckState = .unchecked,
radio: usize = 0,
switches: [2]bool = .{ true, false },
slider: f32 = 65,
steps: f32 = 40,
single: usize = 0,
multiple: [3]bool = .{ true, false, true },
segment_style: usize = 0,
fields: [4][80]u8 = .{ @splat(0), buffer("avery@"), buffer("Málaga"), buffer("Coral") },
filters: [2]bool = .{ true, false },
recipients: [2]bool = .{ false, true },
drag_chip: bool = false,
removed: [2]bool = @splat(false),
folder: usize = 0,
menu_open: bool = false,
drawer_open: bool = false,
destination: usize = 0,
labels: bool = true,
bar_style: usize = 0,
tab_style: usize = 0,
scrolled: bool = true,
dialog: enum { none, basic, full } = .none,
notice: ?[]const u8 = null,
notice_id: usize = 0,

fn buffer(comptime text: []const u8) [80]u8 {
    var bytes: [80]u8 = @splat(0);
    @memcpy(bytes[0..text.len], text);
    return bytes;
}

fn glyph(name: []const u8, tvg: []const u8) md3.Icon {
    return .{ .name = name, .tvg = tvg };
}

fn at(x: f32, y: f32, w: f32, h: f32) dvui.Options {
    return .{ .rect = .{ .x = x, .y = y, .w = w, .h = h } };
}

fn tagged(tag: []const u8, opts: dvui.Options) dvui.Options {
    return opts.override(.{ .tag = tag });
}

fn region(x: f32, y: f32, w: f32, h: f32) dvui.RectScale {
    return dvui.parentGet().screenRectScale(.{ .x = x, .y = y, .w = w, .h = h });
}

fn caption(x: f32, y: f32, role: Role, value: []const u8, ink: u24) void {
    design.label(region(x, y, 780, role.style().line_height), role, value, ink, false);
}

fn section(y: f32, title: []const u8) void {
    const c = design.colors();
    caption(0, y, .title_medium, title, c.primary);
    const start = Role.title_medium.font().textSize(title).w + 20;
    design.fill(region(start, y + 12, 784 - start, 1), 0, color(c.outline_variant));
}

fn note(self: *Showcase, message: []const u8) void {
    self.notice = message;
    self.notice_id +%= 1;
    dvui.refresh(null, @src(), null);
}

fn applyTheme(self: *Showcase) void {
    const a = self.appearance;
    if (self.applied) |previous| {
        if (std.meta.eql(a, previous)) return;
    }
    const levels = [_]md3.DynamicScheme.Level{ .standard, .medium, .high };
    md3.setTheme(.fromSeed(a.seed, a.dark, levels[a.contrast]));
    self.applied = a;
    dvui.refresh(null, @src(), null);
}

fn setSeed(self: *Showcase, seed: u24) void {
    self.appearance.seed = seed;
    _ = std.fmt.bufPrint(&self.hex, "{X:0>6}", .{seed}) catch unreachable;
}

fn parseSeed(hex: [6]u8) ?u24 {
    for (hex) |digit| {
        if (!std.ascii.isHex(digit)) return null;
    }
    return std.fmt.parseInt(u24, &hex, 16) catch unreachable;
}

fn windowBar(self: *Showcase) void {
    const message = if (self.draggable) "Draggable area" else switch (self.window_action) {
        .none => "Window controls preview",
        .minimize => "Minimize simulated",
        .maximize => "Maximize simulated",
        .restore => "Restore simulated",
        .close => "Close simulated",
    };
    const show_center = dvui.windowRect().w >= 720;
    const title = if (show_center or self.window_action == .none) "Material 3 for DVUI" else message;
    const bar = md3.titleBarBegin(@src(), title, .{
        .icon = glyph("Material", icons.flower),
        .divider = true,
        .maximized = self.maximized,
        .controls = if (self.controls_left) .left else .right,
        .gestures = true,
        .minimize = .{ .tag = "window-minimize" },
        .maximize = .{ .tag = "window-maximize" },
        .restore = .{ .tag = "window-restore" },
        .close = .{ .tag = "window-close" },
        .center_width = if (show_center) 208 else 0,
        .trailing_width = 48,
    }, .{ .tag = "title-bar" });
    if (show_center) {
        const slot = bar.center();
        defer slot.deinit();
        const c = design.colors();
        const ink = if (self.draggable) c.primary else c.on_surface_variant;
        design.label(dvui.parentGet().data().contentRectScale(), .label_medium, message, ink, true);
    }
    if (bar.slots.trailing.w > 0) {
        const slot = bar.trailing();
        defer slot.deinit();
        const settings = glyph("Window settings", icons.cog);
        if (md3.iconButton(@src(), settings, .{}, .{ .tag = "window-settings" })) self.settings_open = true;
    }
    const result = bar.end();
    const draggable = result.draggableAt(dvui.currentWindow().mouse_pt);
    if (draggable != self.draggable or result.action != .none) dvui.refresh(null, @src(), null);
    self.draggable = draggable;
    if (result.action != .none) self.window_action = result.action;
    switch (result.action) {
        .maximize => self.maximized = true,
        .restore => self.maximized = false,
        else => {},
    }
    if (self.settings_open) {
        const anchor = dvui.tagGet("window-settings") orelse return;
        const choices = [_]md3.MenuItem{
            .{ .label = "Controls on the right", .tag = "controls-right" },
            .{ .label = "Controls on the left", .tag = "controls-left" },
        };
        const menu = md3.Menu{ .anchor = anchor.rect, .selected = @intFromBool(self.controls_left), .focus_first = true };
        switch (md3.menu(@src(), &choices, menu, .{})) {
            .dismiss => self.settings_open = false,
            .chosen => |index| {
                self.settings_open = false;
                self.controls_left = index == 1;
            },
            .none => {},
        }
    }
}

fn toolbar(self: *Showcase) void {
    const c = design.colors();
    design.icon(region(32, 32, 32, 32), glyph("Theme", icons.palette), color(c.primary));
    caption(76, 34, .title_large, "Appearance", c.on_surface);
    for (seeds, 0..) |seed, i| {
        const x = 238 + 40 * @as(f32, @floatFromInt(i));
        const options = at(x, 28, 40, 40).override(.{ .id_extra = i, .tag = if (i == 2) "teal" else null });
        const selected = self.appearance.seed == seed;
        var swatch = design.Control.init(@src(), .{ .label = "Seed color", .size = .all(40), .selected = selected }, options);
        defer swatch.deinit();
        const circle = design.centered(swatch.area, 30, 30);
        design.fill(circle, 15, color(seed));
        if (selected) design.checkmark(design.centered(circle, 22, 22), .white);
        if (swatch.state.focused or swatch.state.state == .hovered) design.focusRing(circle, 15);
        if (swatch.state.clicked) self.setSeed(seed);
    }
    const field = md3.TextField{
        .style = .outlined,
        .label = "Seed hex",
        .error_text = if (parseSeed(self.hex) == null) "Use six digits" else null,
    };
    const edit = md3.textField(@src(), &self.hex, field, tagged("seed", at(454, 20, 120, 76)));
    if (edit.changed) {
        if (parseSeed(self.hex)) |seed| self.appearance.seed = seed;
        dvui.refresh(null, @src(), null);
    }
    const levels = [_]md3.Segment{
        .{ .label = "Standard", .tag = "standard" },
        .{ .label = "Medium", .tag = "medium" },
        .{ .label = "High", .tag = "high" },
    };
    const config = md3.SegmentedButton{ .selection = .{ .single = &self.appearance.contrast } };
    _ = md3.segmentedButton(@src(), &levels, config, at(610, 24, 342, 48));
    caption(984, 38, .label_large, "Dark", c.on_surface);
    const moon = md3.Switch{ .on_icon = glyph("Dark", icons.moon) };
    _ = md3.switchButton(@src(), &self.appearance.dark, moon, tagged("dark", at(1036, 24, 52, 48)));
    md3.divider(@src(), .{}, at(24, 100, 1072, 1).override(.{ .expand = .none }));
    if (!std.meta.eql(self.applied.?, self.appearance)) dvui.refresh(null, @src(), null);
}

pub fn draw(self: *Showcase) void {
    self.applyTheme();
    const c = design.colors();
    design.fill(dvui.windowRectScale(), 0, color(c.surface));
    self.windowBar();
    const scroll = dvui.scrollArea(@src(), .{ .horizontal = .auto }, .{ .expand = .both, .background = false });
    defer scroll.deinit();
    const canvas = dvui.box(@src(), .{}, .{ .min_size_content = canvas_size, .gravity_x = 0.5 });
    defer canvas.deinit();
    self.toolbar();
    const nav = md3.Navigation{ .headline = "Components" };
    if (md3.navigationDrawer(@src(), &pages, &self.page, nav, at(4, 118, 220, 472))) self.notice = null;
    md3.divider(@src(), .{}, at(28, 612, 168, 1).override(.{ .expand = .none }));
    caption(32, 638, .title_small, "Preview states", c.on_surface_variant);
    _ = md3.switchButton(@src(), &self.disabled, .{}, tagged("disabled", at(32, 672, 52, 48)));
    caption(98, 686, .label_large, "Disabled", c.on_surface);
    caption(32, 748, .label_medium, "DVUI  /  Zig", c.primary);

    const panel = at(240, 124, 856, 656);
    design.fill(dvui.parentGet().screenRectScale(panel.rect.?), 28, color(c.surface_container_low));
    const page = dvui.box(@src(), .{}, at(276, 156, 784, 592).override(.{ .id_extra = self.page }));
    defer page.deinit();
    caption(0, 0, .headline_large, pages[self.page].label, c.on_surface);
    switch (self.page) {
        0 => self.actions(),
        1 => self.surfaces(),
        2 => self.selection(),
        3 => self.fieldsAndChips(),
        4 => self.navigation(),
        5 => self.feedback(),
        6 => self.tokens(),
        else => unreachable,
    }
    if (self.notice) |message| {
        const config = md3.Snackbar{ .close = true, .action = .{ .label_text = "Got it" } };
        const options = at(194, 550, 396, 48).override(.{ .id_extra = self.notice_id });
        if (md3.snackbar(@src(), message, config, options) != .none) self.notice = null;
    }
}

fn row(src: Source, y: f32, height: f32) *dvui.BoxWidget {
    return dvui.box(src, .{ .dir = .horizontal }, at(0, y, 784, height));
}

const spaced = dvui.Options{ .gravity_y = 0.5, .margin = .{ .w = 16 } };

fn actions(self: *Showcase) void {
    section(68, "Buttons");
    {
        const buttons = row(@src(), 104, 56);
        defer buttons.deinit();
        const labels = [_][]const u8{ "Filled", "Tonal", "Elevated", "Outlined", "Text" };
        const styles = [_]md3.Button.Style{ .filled, .tonal, .elevated, .outlined, .text };
        for (styles, labels, 0..) |style, label, i| {
            const config = md3.Button{
                .style = style,
                .icon = switch (i) {
                    0 => plus,
                    2 => pencil,
                    3 => glyph("Next", icons.chevron_right),
                    else => null,
                },
                .trailing = i == 3,
                .disabled = self.disabled,
            };
            const opts = spaced.override(.{ .id_extra = i, .tag = label });
            if (md3.button(@src(), label, config, opts)) self.note(label);
        }
    }
    section(186, "Icon buttons");
    const styles = [_]md3.IconButton.Style{ .standard, .filled, .tonal, .outlined };
    for (styles, 0..) |style, i| {
        const x = 68 * @as(f32, @floatFromInt(i));
        const simple = md3.IconButton{ .style = style, .disabled = self.disabled };
        const opts = at(x, 228, 48, 48).override(.{ .id_extra = i });
        if (md3.iconButton(@src(), pencil, simple, opts)) self.note("Edit");
        const selected = self.icons_selected[i];
        const config = md3.IconButton{ .style = style, .disabled = self.disabled, .selected = selected };
        const toggle = at(x + 416, 228, 48, 48).override(.{ .id_extra = i });
        const heart = glyph("Favorite", if (selected) icons.heart else icons.heart_outlined);
        if (md3.iconButton(@src(), heart, config, toggle)) self.icons_selected[i] = !selected;
    }
    const c = design.colors();
    caption(0, 288, .body_small, "Standard, filled, tonal and outlined", c.on_surface_variant);
    caption(416, 288, .body_small, "Toggle a favorite", c.on_surface_variant);
    section(336, "Floating action buttons");
    {
        const buttons = row(@src(), 384, 108);
        defer buttons.deinit();
        const sizes = [_]md3.Fab.Size{ .small, .regular, .large, .regular };
        const fills = [_]md3.Fab.Style{ .primary, .secondary, .tertiary, .surface };
        for (sizes, fills, 0..) |fab_size, style, i| {
            const config = md3.Fab{ .size = fab_size, .style = style, .disabled = self.disabled, .lowered = self.lowered };
            if (md3.fab(@src(), plus, config, spaced.override(.{ .id_extra = i }))) self.note("Added");
        }
        const config = md3.Fab{ .disabled = self.disabled, .lowered = self.lowered };
        if (md3.extendedFab(@src(), "Compose", pencil, config, spaced)) self.note("New message");
        if (md3.extendedFab(@src(), "Create", null, config, spaced)) self.note("Created");
    }
    _ = md3.switchButton(@src(), &self.lowered, .{}, at(0, 524, 52, 48));
    caption(68, 538, .label_large, "Lower elevation", c.on_surface);
}

fn surfaces(self: *Showcase) void {
    const c = design.colors();
    section(68, "Cards");
    const styles = [_]md3.Card.Style{ .elevated, .filled, .outlined };
    const names = [_][]const u8{ "Elevated", "Filled", "Outlined" };
    for (styles, names, 0..) |style, name, i| {
        const x = 268 * @as(f32, @floatFromInt(i));
        const options = at(x, 116, 244, 152).override(.{ .id_extra = i });
        const config = md3.Card{ .style = style, .clickable = true, .disabled = self.disabled, .dragged = self.dragged };
        const card = md3.card(@src(), config, options);
        defer card.deinit();
        if (card.clicked) self.note(name);
        design.icon(region(4, 4, 32, 32), pages[i + 1].icon.?, color(c.primary));
        caption(4, 56, .title_large, name, c.on_surface);
        caption(4, 90, .body_medium, "Select this card", c.on_surface_variant);
    }
    _ = md3.switchButton(@src(), &self.dragged, .{}, at(0, 288, 52, 48));
    caption(68, 302, .label_large, "Preview dragged state", c.on_surface);
    section(368, "Tonal surfaces and dividers");
    inline for (0..6) |i| {
        const level: md3.Elevation = @fromBackingInt(i);
        const surface = md3.surface(@src(), .{ .elevation = level, .radius = 16 }, at(i * 132, 430, 112, 100).override(.{ .id_extra = i }));
        defer surface.deinit();
        const name = std.fmt.comptimePrint("Level {d}", .{i});
        design.label(region(0, 0, 112, 100), .label_large, name, c.on_surface, true);
    }
    md3.divider(@src(), .{ .vertical = true }, at(385, 424, 1, 112).override(.{ .expand = .none }));
    md3.divider(@src(), .{ .start = 16, .end = 16 }, at(0, 566, 784, 1).override(.{ .expand = .none }));
}

fn contentPicker(src: Source, selected: *usize, y: f32) void {
    const modes = [_]md3.Segment{
        .{ .label = "Both" },
        .{ .label = "Text", .tag = "text-only" },
        .{ .label = "Icons", .tag = "icons-only" },
    };
    const config = md3.SegmentedButton{ .selection = .{ .single = selected }, .show_check = false };
    _ = md3.segmentedButton(src, &modes, config, at(476, y, 308, 48));
}

fn selection(self: *Showcase) void {
    const c = design.colors();
    section(68, "Checkboxes, radio buttons and switches");
    for (&self.checks, 0..) |*value, i| {
        const x = 52 * @as(f32, @floatFromInt(i));
        const options = at(x, 112, 48, 48).override(.{ .id_extra = i });
        _ = md3.checkbox(@src(), value, .{ .disabled = self.disabled }, options);
        const radio = at(x + 276, 112, 48, 48).override(.{ .id_extra = i });
        if (md3.radioButton(@src(), self.radio == i, .{ .disabled = self.disabled }, radio)) self.radio = i;
    }
    _ = md3.checkbox(@src(), &self.invalid, .{ .invalid = true, .disabled = self.disabled }, at(156, 112, 48, 48));
    _ = md3.switchButton(@src(), &self.switches[0], .{ .disabled = self.disabled }, at(548, 112, 52, 48));
    const decorated = md3.Switch{ .disabled = self.disabled, .on_icon = check, .off_icon = cross };
    _ = md3.switchButton(@src(), &self.switches[1], decorated, at(636, 112, 52, 48));
    section(192, "Sliders");
    _ = md3.slider(@src(), &self.slider, .{ .disabled = self.disabled }, at(0, 272, 360, 48));
    const steps = md3.Slider{ .intervals = 5, .disabled = self.disabled };
    _ = md3.slider(@src(), &self.steps, steps, at(408, 272, 360, 48));
    caption(24, 328, .body_small, "Continuous", c.on_surface_variant);
    caption(432, 328, .body_small, "Discrete", c.on_surface_variant);
    caption(0, 392, .title_medium, "Segmented buttons", c.primary);
    contentPicker(@src(), &self.segment_style, 380);
    var days = [_]md3.Segment{
        .{ .label = "Day", .icon = glyph("Day", icons.list) },
        .{ .label = "Week", .icon = glyph("Week", icons.grid) },
        .{ .label = "Month", .icon = glyph("Month", icons.calendar) },
    };
    for (&days) |*day| {
        if (self.segment_style == 1) day.icon = null;
        day.icon_only = self.segment_style == 2;
    }
    var config = md3.SegmentedButton{
        .selection = .{ .single = &self.single },
        .show_check = self.segment_style != 2,
        .disabled = self.disabled,
    };
    _ = md3.segmentedButton(@src(), &days, config, at(0, 446, 334, 48));
    config.selection = .{ .multiple = &self.multiple };
    _ = md3.segmentedButton(@src(), &days, config, at(410, 446, 334, 48));
    caption(0, 514, .body_small, "Single selection", c.on_surface_variant);
    caption(410, 514, .body_small, "Multiple selection", c.on_surface_variant);
}

fn fieldsAndChips(self: *Showcase) void {
    section(68, "Text fields");
    const labels = [_][]const u8{ "Name", "Email", "City", "Password" };
    for (&self.fields, labels, 0..) |*bytes, label, i| {
        const x: f32 = if (i % 2 == 0) 0 else 408;
        const y: f32 = if (i < 2) 112 else 216;
        const email = std.mem.sliceTo(bytes, 0);
        const invalid = i == 1 and !std.mem.containsAtLeast(u8, email, 1, ".");
        const config = md3.TextField{
            .style = if (i < 2) .filled else .outlined,
            .label = label,
            .disabled = self.disabled,
            .leading = if (i == 1) mail else null,
            .trailing = if (invalid) glyph("Invalid", icons.warning) else null,
            .error_text = if (invalid) "Enter a complete email address" else null,
            .supporting = if (i == 0) "Use your preferred name" else null,
            .password_char = if (i == 3) "•" else null,
        };
        _ = md3.textField(@src(), bytes, config, at(x, y, 360, 76).override(.{ .id_extra = i }));
    }
    section(314, "Chips");
    _ = md3.switchButton(@src(), &self.drag_chip, .{}, at(548, 364, 52, 48));
    caption(616, 378, .label_large, "Drag input chips", design.colors().on_surface);
    for (0..2) |i| {
        const y: f32 = if (i == 0) 364 else 428;
        const group = dvui.box(@src(), .{ .dir = .horizontal }, at(0, y, 784, 48).override(.{ .id_extra = i }));
        defer group.deinit();
        const elevated = i == 1;
        const assist = md3.Chip{ .leading = pencil, .disabled = self.disabled, .elevated = elevated };
        if (md3.chip(@src(), "Edit", assist, spaced) == .activate) self.note("Edit");
        const filter = md3.Chip{ .style = .filter, .selected = self.filters[i], .disabled = self.disabled, .elevated = elevated };
        if (md3.chip(@src(), "Unread", filter, spaced) == .activate) self.filters[i] = !self.filters[i];
        const suggestion = md3.Chip{ .style = .suggestion, .disabled = self.disabled, .elevated = elevated };
        if (md3.chip(@src(), "Reply later", suggestion, spaced) == .activate) self.note("Reply scheduled");
        const input = md3.Chip{
            .style = .input,
            .selected = self.recipients[i],
            .dragged = self.drag_chip,
            .removable = true,
            .avatar = elevated,
            .leading = glyph("Avery", icons.user),
            .disabled = self.disabled,
        };
        if (self.removed[i]) {
            if (md3.button(@src(), "Restore", .{ .style = .text }, spaced)) self.removed[i] = false;
        } else switch (md3.chip(@src(), "Avery", input, spaced)) {
            .activate => self.recipients[i] = !self.recipients[i],
            .remove => self.removed[i] = true,
            .none => {},
        }
    }
    const filled = md3.Dropdown{ .style = .filled, .disabled = self.disabled };
    _ = md3.dropdown(@src(), &folders, &self.folder, filled, at(0, 520, 280, 56));
    _ = md3.dropdown(@src(), &folders, &self.folder, .{ .disabled = self.disabled }, at(408, 520, 280, 56));
}

fn navigation(self: *Showcase) void {
    const c = design.colors();
    const styles = [_]md3.TopAppBar.Style{ .small, .centered, .medium, .large };
    const variants = [_]md3.Segment{
        .{ .label = "Small" }, .{ .label = "Centered" }, .{ .label = "Medium" }, .{ .label = "Large" },
    };
    const choice = md3.SegmentedButton{ .selection = .{ .single = &self.bar_style }, .show_check = false };
    _ = md3.segmentedButton(@src(), &variants, choice, at(0, 58, 416, 48));
    _ = md3.switchButton(@src(), &self.scrolled, .{}, at(468, 58, 52, 48));
    caption(532, 72, .label_large, "Scrolled", c.on_surface);
    _ = md3.switchButton(@src(), &self.labels, .{}, at(648, 58, 52, 48));
    caption(712, 72, .label_large, "Labels", c.on_surface);
    const more = glyph("More", icons.dots_three_vertical);
    const trailing = [_]md3.IconAction{.{ .icon = more, .tag = "more", .disabled = self.disabled }};
    const config = md3.TopAppBar{
        .style = styles[self.bar_style],
        .scrolled = self.scrolled,
        .leading = .{ .icon = glyph("Open drawer", icons.menu), .disabled = self.disabled, .tag = "drawer" },
        .trailing = &trailing,
    };
    const title = destinations[self.destination].label;
    switch (md3.topAppBar(@src(), title, config, at(0, 124, 784, config.style.height()))) {
        .leading => self.drawer_open = true,
        .trailing => self.menu_open = true,
        .none => {},
    }
    const nav = md3.Navigation{ .disabled = self.disabled, .show_labels = self.labels };
    _ = md3.navigationRail(@src(), &destinations, &self.destination, nav, at(0, 316, 80, 260));
    caption(312, 10, .label_large, "Tab content", c.on_surface_variant);
    contentPicker(@src(), &self.tab_style, -4);
    var items = destinations;
    if (self.tab_style == 1) {
        for (&items) |*item| item.icon = null;
    }
    var tabs = md3.Tabs{ .disabled = self.disabled, .icon_only = self.tab_style == 2 };
    const height: f32 = if (self.tab_style == 0) 64 else 48;
    _ = md3.tabs(@src(), &items, &self.destination, tabs, at(112, 316, 672, height));
    tabs.style = .secondary;
    _ = md3.tabs(@src(), &items, &self.destination, tabs, at(112, 400, 672, 48));
    _ = md3.navigationBar(@src(), &destinations, &self.destination, nav, at(112, 496, 672, 80));
    const drawer = md3.Navigation{ .headline = "Workspace", .modal_open = &self.drawer_open };
    _ = md3.navigationDrawer(@src(), &destinations, &self.destination, drawer, .{});
    if (self.menu_open) self.showMenu("more");
}

fn showMenu(self: *Showcase, tag: []const u8) void {
    const anchor = dvui.tagGet(tag) orelse return;
    const menu = md3.Menu{ .anchor = anchor.rect, .selected = self.folder, .focus_first = true };
    switch (md3.menu(@src(), &folders, menu, .{})) {
        .none => {},
        .dismiss => self.menu_open = false,
        .chosen => |choice| {
            self.menu_open = false;
            self.folder = choice;
            self.note(folders[choice].label);
        },
    }
}

fn feedback(self: *Showcase) void {
    const c = design.colors();
    section(68, "Dialogs, menus and snackbars");
    {
        const buttons = row(@src(), 112, 56);
        defer buttons.deinit();
        const config = md3.Button{ .style = .tonal, .disabled = self.disabled };
        if (md3.button(@src(), "Dialog", config, tagged("dialog", spaced))) self.dialog = .basic;
        if (md3.button(@src(), "Full screen", config, spaced)) self.dialog = .full;
        if (md3.button(@src(), "Menu", config, tagged("popup", spaced))) self.menu_open = true;
        if (md3.button(@src(), "Snackbar", config, spaced)) self.note("Message archived");
    }
    section(204, "Tooltips and badges");
    const hint = md3.IconButton{ .style = .tonal, .disabled = self.disabled };
    _ = md3.iconButton(@src(), pencil, hint, tagged("plain", at(0, 252, 48, 48)));
    _ = md3.iconButton(@src(), mail, hint, tagged("rich", at(72, 252, 48, 48)));
    caption(136, 266, .body_medium, "Hover or focus these icons", c.on_surface_variant);
    for ([_]?[]const u8{ null, "3", "99+" }, 0..) |label, i| {
        const x = 520 + @as(f32, @floatFromInt(i)) * 88;
        design.icon(region(x, 264, 24, 24), mail, color(c.on_surface));
        md3.badge(@src(), label, at(x + 6, 256, 36, 16).override(.{ .id_extra = i }));
    }
    section(336, "Progress indicators");
    _ = md3.slider(@src(), &self.slider, .{ .disabled = self.disabled }, at(0, 416, 334, 48));
    const fraction = self.slider / 100;
    md3.linearProgress(@src(), fraction, at(24, 492, 286, 4));
    md3.circularProgress(@src(), fraction, at(340, 470, 48, 48));
    md3.linearProgress(@src(), null, at(436, 492, 252, 4));
    md3.circularProgress(@src(), null, at(720, 470, 48, 48));
    caption(24, 526, .body_small, "Determinate", c.on_surface_variant);
    caption(436, 526, .body_small, "Indeterminate", c.on_surface_variant);
    if (self.dialog != .none) {
        const config = md3.Dialog{
            .title = "Save draft?",
            .body = "Find this message in Drafts on any of your devices.",
            .icon = mail,
            .confirm = .{ .label_text = "Save", .tag = "save" },
            .cancel = .{ .label_text = "Cancel" },
            .full_screen = self.dialog == .full,
        };
        const result = md3.dialog(@src(), config, .{});
        if (result != .none) self.dialog = .none;
        if (result == .confirm) self.note("Draft saved");
    } else if (self.menu_open) {
        self.showMenu("popup");
    } else if (!self.disabled) {
        if (dvui.tagGet("plain")) |tag| {
            _ = md3.tooltip(@src(), "Edit message", .{ .anchor = tag.rect, .anchor_id = tag.id }, .{});
        }
        if (dvui.tagGet("rich")) |tag| {
            const config = md3.Tooltip{
                .anchor = tag.rect,
                .anchor_id = tag.id,
                .title = "Drafts",
                .action = .{ .label_text = "Learn more" },
            };
            const result = md3.tooltip(@src(), "Continue writing from any device.", config, .{});
            if (result == .action) self.note("Drafts sync automatically");
        }
    }
}

fn tokens(self: *Showcase) void {
    const c = design.colors();
    section(68, "Seed color");
    const channels = [_][]const u8{ "Red", "Green", "Blue" };
    inline for (channels, 0..) |name, i| {
        const shift = 16 - 8 * i;
        var value: f32 = @floatFromInt((self.appearance.seed >> shift) & 255);
        const config = md3.Slider{ .max = 255 };
        const options = at(i * 264, 154, 244, 48).override(.{ .id_extra = i, .tag = name });
        if (md3.slider(@src(), &value, config, options)) {
            const base = self.appearance.seed & ~(@as(u24, 255) << shift);
            self.setSeed(base | (@as(u24, @intFromFloat(@round(value))) << shift));
        }
        caption(i * 264 + 24, 208, .label_large, name, c.on_surface);
    }
    section(258, "Color roles");
    inline for (.{ "primary", "secondary", "tertiary", "error" }, 0..) |name, i| {
        const x = i * 196;
        const rgb = @field(c, name);
        const ink = @field(c, "on_" ++ name);
        const area = region(x, 306, 180, 56);
        design.fill(area, 12, color(rgb));
        design.label(area, .label_large, name, ink, true);
        const container = region(x, 370, 180, 56);
        design.fill(container, 12, color(@field(c, name ++ "_container")));
        design.label(container, .label_medium, name ++ " container", @field(c, "on_" ++ name ++ "_container"), true);
    }
    section(458, "Custom widget");
    _ = @import("custom.zig").bookmark(@src(), &self.bookmarked, self.disabled, tagged("bookmark", at(0, 510, 176, 64)));
    caption(212, 516, .title_medium, "Built with md3.design", c.on_surface);
    caption(212, 546, .body_medium, "Try the bookmark, then change the seed or contrast.", c.on_surface_variant);
}
