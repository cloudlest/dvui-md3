const std = @import("std");
const md3 = @import("md3");
const dvui = md3.dvui;
const design = md3.design;
const Role = design.Typography;
const Showcase = @This();
const icons = dvui.entypo;
const color = design.color;
const Source = std.builtin.SourceLocation;

const canvas_size = dvui.Size{ .w = 1120, .h = 844 };
pub const size = dvui.Size{ .w = canvas_size.w, .h = canvas_size.h + 48 };
const seeds = [_]u24{ 0x6750a4, 0x00639b, 0x008675, 0xb34600, 0x9e275c };
const variants = [_]md3.DynamicScheme.Variant{ .tonal_spot, .expressive, .vibrant, .neutral };
const variant_items = [_]md3.MenuItem{
    .{ .label = "Tonal Spot" },
    .{ .label = "Expressive" },
    .{ .label = "Vibrant" },
    .{ .label = "Neutral" },
};

const pages = [_]md3.Destination{
    .{ .label = "Actions", .tag = "Actions", .icon = glyph("Actions", icons.mouse_pointer) },
    .{ .label = "Surfaces", .tag = "Surfaces", .icon = glyph("Surfaces", icons.layers) },
    .{ .label = "Selection", .tag = "Selection", .icon = glyph("Selection", icons.sound_mix) },
    .{ .label = "Fields & chips", .tag = "Fields", .icon = glyph("Fields", icons.pencil) },
    .{ .label = "Navigation", .tag = "Navigation", .icon = glyph("Navigation", icons.compass) },
    .{ .label = "Feedback", .tag = "Feedback", .icon = glyph("Feedback", icons.notification) },
    .{ .label = "Design tokens", .tag = "Tokens", .icon = glyph("Tokens", icons.palette) },
    .{ .label = "Pickers", .tag = "Pickers", .icon = glyph("Pickers", icons.calendar) },
};

const mail = glyph("Mail", icons.mail);
const star = glyph("Star", icons.star);
const plus = glyph("Add", icons.plus);
const pencil = glyph("Edit", icons.pencil);
const sound = glyph("Volume", icons.sound);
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
const split_items = [_]md3.MenuItem{
    .{ .label = "Publish immediately", .icon = plus },
    .{ .label = "Schedule release", .icon = star },
    .{ .label = "Save as draft", .icon = pencil },
};

const Appearance = struct {
    seed: u24 = seeds[0],
    variant: usize = 1,
    dark: bool = false,
    contrast: usize = 0,
};

appearance: Appearance = .{},
controls_left: bool = false,
rounded_corners: bool = true,
settings_open: bool = false,
applied: ?Appearance = null,
hex: [6]u8 = "6750A4".*,
page: usize = 0,
disabled: bool = false,
square_buttons: bool = false,
bookmarked: bool = true,
icons_selected: [4]bool = .{ true, false, true, false },
lowered: bool = false,
dragged: bool = false,
bottom_sheet_open: bool = false,
side_sheet_open: bool = false,
list_selected: usize = 1,
checks: [3]md3.CheckState = .{ .checked, .unchecked, .indeterminate },
invalid: md3.CheckState = .unchecked,
radio: usize = 0,
switches: [3]bool = .{ true, true, false },
slider: f32 = 65,
steps: f32 = 40,
single: usize = 0,
multiple: [3]bool = .{ true, false, true },
segment_style: usize = 0,
fields: [2][80]u8 = .{ @splat(0), buffer("avery@") },
search_buf: [80]u8 = buffer("expressive"),
multiline_buf: [240]u8 = multilineDefault(),
filters: [3]bool = .{ true, false, true },
recipients: [2]bool = .{ false, true },
drag_chip: bool = false,
removed: [2]bool = @splat(false),
folder: usize = 0,
menu_open: bool = false,
drawer_open: bool = false,
rail_expanded: bool = false,
destination: usize = 0,
labels: bool = true,
bar_style: usize = 0,
tab_style: usize = 0,
scrolled: bool = true,
dialog: enum { none, basic, full } = .none,
picked_date: ?md3.Date = .{ .year = 2026, .month = 12, .day = 18 },
deadline_date: ?md3.Date = .{ .year = 2026, .month = 12, .day = 25 },
picked_time: md3.Time = .{ .hour = 14, .minute = 35 },
use_24h: bool = false,
notice: ?[]const u8 = null,
notice_id: usize = 0,

fn buffer(comptime text: []const u8) [80]u8 {
    var bytes: [80]u8 = @splat(0);
    @memcpy(bytes[0..text.len], text);
    return bytes;
}

fn multilineDefault() [240]u8 {
    const initial = "Material 3 Expressive\nGoogle Sans Flex + spatial springs.";
    var bytes: [240]u8 = @splat(0);
    @memcpy(bytes[0..initial.len], initial);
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
    const v = variants[@min(a.variant, variants.len - 1)];
    md3.setTheme(.fromVariant(a.seed, v, a.dark, levels[a.contrast]));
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

pub const WindowState = struct {
    active: bool = true,
    maximized: bool = false,
    can_round: bool = true,
};

fn windowBar(self: *Showcase, state: WindowState) md3.TitleBar.Result {
    const bar = md3.titleBarBegin(@src(), "Material 3 Expressive for DVUI", .{
        .icon = glyph("Material", icons.flower),
        .divider = true,
        .active = state.active,
        .maximized = state.maximized,
        .controls = if (self.controls_left) .left else .right,
        .minimize = .{ .tag = "window-minimize" },
        .maximize = .{ .tag = "window-maximize" },
        .restore = .{ .tag = "window-restore" },
        .close = .{ .tag = "window-close" },
        .trailing_width = 48,
    }, .{ .tag = "title-bar" });
    if (bar.slots.trailing.w > 0) {
        const slot = bar.trailing();
        defer slot.deinit();
        const settings = glyph("Window settings", icons.cog);
        if (md3.iconButton(@src(), settings, .{}, .{ .tag = "window-settings" })) self.settings_open = true;
    }
    const result = bar.end();
    if (self.settings_open) {
        const anchor = dvui.tagGet("window-settings") orelse return result;
        const rounding = if (self.rounded_corners) "On" else "Off";
        const choices = [_]md3.MenuItem{
            .{ .label = "Controls on the right", .tag = "controls-right" },
            .{ .label = "Controls on the left", .tag = "controls-left" },
            .{
                .label = "Rounded corners",
                .supporting = if (state.can_round) rounding else "Unavailable",
                .disabled = !state.can_round,
                .tag = "rounded-corners",
            },
        };
        const menu = md3.Menu{ .anchor = anchor.rect, .selected = @intFromBool(self.controls_left), .focus_first = true };
        switch (md3.menu(@src(), &choices, menu, .{})) {
            .dismiss => self.settings_open = false,
            .chosen => |index| {
                self.settings_open = false;
                if (index == 2) {
                    self.rounded_corners = !self.rounded_corners;
                } else {
                    self.controls_left = index == 1;
                }
            },
            .none => {},
        }
    }
    return result;
}

fn toolbar(self: *Showcase) void {
    const c = design.colors();
    design.icon(region(24, 32, 28, 28), glyph("Theme", icons.palette), color(c.primary));
    caption(62, 34, .title_medium, "Expressive", c.on_surface);
    for (seeds, 0..) |seed, i| {
        const x = 166 + 38 * @as(f32, @floatFromInt(i));
        const options = at(x, 28, 38, 40).override(.{ .id_extra = i, .tag = if (i == 2) "teal" else null });
        const selected = self.appearance.seed == seed;
        var swatch = design.Control.init(@src(), .{ .label = "Seed color", .size = .{ .w = 38, .h = 40 }, .selected = selected }, options);
        defer swatch.deinit();
        const circle = design.centered(swatch.area, 28, 28);
        design.fill(circle, 14, color(seed));
        if (selected) design.checkmark(design.centered(circle, 20, 20), .white);
        if (swatch.state.focused or swatch.state.state == .hovered) design.focusRing(circle, 14);
        if (swatch.state.clicked) self.setSeed(seed);
    }

    const field = md3.TextField{
        .style = .outlined,
        .label = "Seed hex",
        .error_text = if (parseSeed(self.hex) == null) "Use six digits" else null,
    };
    const edit = md3.textField(@src(), &self.hex, field, tagged("seed", at(364, 20, 112, 76)));
    if (edit.changed) {
        if (parseSeed(self.hex)) |seed| self.appearance.seed = seed;
        dvui.refresh(null, @src(), null);
    }

    _ = md3.dropdown(
        @src(),
        &variant_items,
        &self.appearance.variant,
        .{ .style = .tonal },
        tagged("variant-dropdown", at(488, 24, 152, 48)),
    );

    const levels = [_]md3.ConnectedItem{
        .{ .label = "Standard", .tag = "standard" },
        .{ .label = "Medium", .tag = "medium" },
        .{ .label = "High", .tag = "high" },
    };
    const config = md3.ConnectedButtons{
        .size = .s,
        .selection = .{ .single = &self.appearance.contrast },
        .show_check = false,
    };
    _ = md3.connectedButtons(@src(), &levels, config, at(652, 24, 316, 48));

    caption(984, 38, .label_large, "Dark", c.on_surface);
    const moon = md3.Switch{ .icons = .checked, .on_icon = glyph("Dark", icons.moon) };
    _ = md3.switchButton(@src(), &self.appearance.dark, moon, tagged("dark", at(1036, 24, 52, 48)));
    md3.divider(@src(), .{}, at(24, 100, 1072, 1).override(.{ .expand = .none }));
    if (!std.meta.eql(self.applied.?, self.appearance)) dvui.refresh(null, @src(), null);
}

pub fn draw(self: *Showcase, state: ?WindowState) ?md3.TitleBar.Result {
    self.applyTheme();
    const c = design.colors();
    design.fill(dvui.windowRectScale(), 0, color(c.surface));
    const result = if (state) |window| self.windowBar(window) else null;
    const scroll = dvui.scrollArea(@src(), .{ .horizontal = .auto }, .{ .expand = .both, .background = false });
    defer scroll.deinit();
    const canvas = dvui.box(@src(), .{}, .{ .min_size_content = canvas_size, .gravity_x = 0.5 });
    defer canvas.deinit();
    self.toolbar();

    const nav = md3.Navigation{ .headline = "Components" };
    if (md3.navigationDrawer(@src(), &pages, &self.page, nav, at(4, 116, 220, 528))) self.notice = null;
    md3.divider(@src(), .{}, at(28, 658, 168, 1).override(.{ .expand = .none }));
    caption(32, 678, .title_small, "Preview states", c.on_surface_variant);
    _ = md3.switchButton(@src(), &self.disabled, .{ .icons = .both }, tagged("disabled", at(32, 708, 52, 48)));
    caption(98, 722, .label_large, "Disabled", c.on_surface);
    caption(32, 782, .label_medium, "Google Sans Flex  /  2025 Spec", c.primary);

    const panel = at(240, 120, 856, 696);
    design.fill(dvui.parentGet().screenRectScale(panel.rect.?), 28, color(c.surface_container_low));
    const page = dvui.box(@src(), .{}, at(276, 148, 784, 644).override(.{ .id_extra = self.page }));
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
        7 => self.pickers(),
        else => unreachable,
    }
    if (self.notice) |message| {
        const config = md3.Snackbar{ .close = true, .action = .{ .label_text = "Got it" } };
        const options = at(194, 588, 396, 48).override(.{ .id_extra = self.notice_id });
        if (md3.snackbar(@src(), message, config, options) != .none) self.notice = null;
    }
    return result;
}

fn row(src: Source, y: f32, height: f32) *dvui.BoxWidget {
    return dvui.box(src, .{ .dir = .horizontal }, at(0, y, 784, height));
}

const spaced = dvui.Options{ .gravity_y = 0.5, .margin = .{ .w = 12 } };

fn actions(self: *Showcase) void {
    const c = design.colors();
    section(58, "Morphing buttons & split button");
    {
        const buttons = row(@src(), 90, 56);
        defer buttons.deinit();
        const labels = [_][]const u8{ "Filled", "Tonal", "Elevated", "Outlined", "Text" };
        const styles = [_]md3.Button.Style{ .filled, .tonal, .elevated, .outlined, .text };
        for (styles, labels, 0..) |style, label, i| {
            const config = md3.Button{
                .style = style,
                .square = self.square_buttons,
                .icon = if (i == 0) plus else if (i == 2) pencil else null,
                .disabled = self.disabled,
            };
            const opts = spaced.override(.{ .id_extra = i, .tag = label });
            if (md3.button(@src(), label, config, opts)) self.note(label);
        }
        switch (md3.splitButton(@src(), "Publish", .{
            .style = .tonal,
            .menu_items = &split_items,
            .disabled = self.disabled,
        }, spaced)) {
            .primary => self.note("Published"),
            .chosen => |idx| self.note(split_items[idx].label),
            .toggle, .none => {},
        }
    }
    {
        const sizes_row = row(@src(), 152, 140);
        defer sizes_row.deinit();
        const sz_names = [_][]const u8{ "XS", "Small", "Medium", "Large", "XL" };
        const sz_vals = [_]md3.Button.Size{ .xs, .s, .m, .l, .xl };
        for (sz_vals, sz_names, 0..) |sz, lbl, i| {
            if (md3.button(@src(), lbl, .{
                .style = if (i % 2 == 0) .filled else .tonal,
                .size = sz,
                .square = self.square_buttons,
                .disabled = self.disabled,
            }, spaced.override(.{ .id_extra = 20 + i }))) self.note(lbl);
        }
    }
    section(306, "Expressive icon buttons (narrow / default / wide)");
    const styles = [_]md3.IconButton.Style{ .standard, .filled, .tonal, .outlined };
    const widths = [_]md3.IconButton.Width{ .narrow, .default, .wide, .default };
    for (styles, widths, 0..) |style, w_mode, i| {
        const x = 76 * @as(f32, @floatFromInt(i));
        const simple = md3.IconButton{ .style = style, .width = w_mode, .disabled = self.disabled };
        const opts = at(x, 338, 64, 48).override(.{ .id_extra = i });
        if (md3.iconButton(@src(), pencil, simple, opts)) self.note("Edit");
        const selected = self.icons_selected[i];
        const config = md3.IconButton{
            .style = style,
            .width = w_mode,
            .square = self.square_buttons,
            .disabled = self.disabled,
            .selected = selected,
        };
        const toggle = at(x + 416, 338, 64, 48).override(.{ .id_extra = i });
        const heart = glyph("Favorite", if (selected) icons.heart else icons.heart_outlined);
        if (md3.iconButton(@src(), heart, config, toggle)) self.icons_selected[i] = !selected;
    }
    section(404, "Floating action buttons (4 sizes, 7 colors)");
    {
        const buttons = row(@src(), 438, 104);
        defer buttons.deinit();
        const sizes = [_]md3.Fab.Size{ .small, .normal, .medium, .large };
        const colors_list = [_]md3.Fab.Style{ .primary_container, .secondary_container, .tertiary_container, .primary };
        for (sizes, colors_list, 0..) |fab_size, fab_col, i| {
            const config = md3.Fab{ .size = fab_size, .style = fab_col, .disabled = self.disabled, .lowered = self.lowered };
            if (md3.fab(@src(), plus, config, spaced.override(.{ .id_extra = i }))) self.note("Added");
        }
        const ext_cfg = md3.Fab{ .size = .medium, .style = .tertiary_container, .disabled = self.disabled, .lowered = self.lowered };
        if (md3.extendedFab(@src(), "Compose", pencil, ext_cfg, spaced)) self.note("New message");
    }
    _ = md3.switchButton(@src(), &self.lowered, .{ .icons = .checked }, at(0, 560, 52, 48));
    caption(68, 574, .label_large, "Lower elevation", c.on_surface);
    _ = md3.switchButton(@src(), &self.square_buttons, .{ .icons = .checked }, at(280, 560, 52, 48));
    caption(348, 574, .label_large, "Square resting shape", c.on_surface);
}

fn surfaces(self: *Showcase) void {
    const c = design.colors();
    section(58, "Cards & sheets");
    const styles = [_]md3.Card.Style{ .elevated, .filled, .outlined };
    const names = [_][]const u8{ "Elevated", "Filled", "Outlined" };
    for (styles, names, 0..) |style, name, i| {
        const x = 268 * @as(f32, @floatFromInt(i));
        const options = at(x, 96, 244, 128).override(.{ .id_extra = i });
        const config = md3.Card{ .style = style, .clickable = true, .disabled = self.disabled, .dragged = self.dragged };
        const card = md3.card(@src(), config, options);
        defer card.deinit();
        if (card.clicked) self.note(name);
        design.icon(region(4, 2, 28, 28), pages[i + 1].icon.?, color(c.primary));
        caption(4, 42, .title_large, name, c.on_surface);
        caption(4, 74, .body_medium, "Expressive surface card", c.on_surface_variant);
    }
    _ = md3.switchButton(@src(), &self.dragged, .{}, at(0, 236, 52, 48));
    caption(64, 250, .label_large, "Dragged cards", c.on_surface);
    if (md3.button(@src(), "Open bottom sheet", .{ .style = .tonal, .size = .s, .disabled = self.disabled }, at(268, 236, 180, 48))) {
        self.bottom_sheet_open = true;
    }
    if (md3.button(@src(), "Toggle side sheet", .{ .style = .outlined, .size = .s, .disabled = self.disabled }, at(464, 236, 176, 48))) {
        self.side_sheet_open = !self.side_sheet_open;
    }

    section(302, "List items (1-line, 2-line, 3-line)");
    {
        const list_wrap = md3.card(@src(), .{ .style = .outlined }, at(0, 338, if (self.side_sheet_open) 476 else 784, 244).override(.{
            .padding = .{ .x = 0, .y = 6, .w = 0, .h = 6 },
        }));
        defer list_wrap.deinit();

        if (md3.listItem(@src(), .{
            .headline = "MCU 2025 DynamicScheme",
            .leading = .{ .icon = glyph("Palette", icons.palette) },
            .trailing = .{ .text = "58 roles" },
            .clickable = true,
            .selected = self.list_selected == 0,
            .disabled = self.disabled,
            .divider_below = true,
        }, .{})) self.list_selected = 0;

        if (md3.listItem(@src(), .{
            .headline = "Spatial & effects springs",
            .supporting = "Analytical second-order damped harmonic curves",
            .leading = .{ .avatar_text = "SP" },
            .clickable = true,
            .selected = self.list_selected == 1,
            .disabled = self.disabled,
            .divider_below = true,
        }, .{})) self.list_selected = 1;

        if (md3.listItem(@src(), .{
            .overline = "POLYGONS",
            .headline = "35 decorative Material shapes",
            .supporting = "120-vertex polar meshes for zero-allocation morphing",
            .leading = .{ .shape_badge = .{ .kind = .sunny, .text = "35" } },
            .trailing = .{ .icon = glyph("Next", icons.chevron_right) },
            .clickable = true,
            .selected = self.list_selected == 2,
            .disabled = self.disabled,
        }, .{})) self.list_selected = 2;
    }

    if (md3.sideSheetBegin(@src(), &self.side_sheet_open, .{
        .headline = "Inspector",
        .modal = false,
        .width = 292,
        .header_divider = true,
    }, at(492, 338, 292, 244))) |side| {
        defer side.end();
        _ = md3.listItem(@src(), .{
            .headline = "Active variant",
            .supporting = variant_items[self.appearance.variant].label,
        }, .{});
    }

    if (md3.bottomSheetBegin(@src(), &self.bottom_sheet_open, .{
        .modal = true,
        .height = 280,
        .title = "Share prototype",
    }, .{})) |sheet| {
        defer sheet.end();
        if (md3.listItem(@src(), .{
            .headline = "Copy Expressive link",
            .supporting = "Includes seed hex & contrast preset",
            .leading = .{ .icon = glyph("Link", icons.link) },
            .clickable = true,
        }, .{})) {
            self.bottom_sheet_open = false;
            self.note("Link copied");
        }
    }
}

fn contentPicker(src: Source, selected: *usize, y: f32) void {
    const modes = [_]md3.ConnectedItem{
        .{ .label = "Both" },
        .{ .label = "Text", .tag = "text-only" },
        .{ .label = "Icons", .tag = "icons-only" },
    };
    const config = md3.ConnectedButtons{ .size = .s, .selection = .{ .single = selected }, .show_check = false };
    _ = md3.connectedButtons(src, &modes, config, at(476, y, 308, 48));
}

fn selection(self: *Showcase) void {
    const c = design.colors();
    section(58, "Checkboxes, radio buttons and Expressive switches");
    for (&self.checks, 0..) |*value, i| {
        const x = 52 * @as(f32, @floatFromInt(i));
        const options = at(x, 96, 48, 48).override(.{ .id_extra = i });
        _ = md3.checkbox(@src(), value, .{ .disabled = self.disabled }, options);
        const radio = at(x + 252, 96, 48, 48).override(.{ .id_extra = i });
        if (md3.radioButton(@src(), self.radio == i, .{ .disabled = self.disabled }, radio)) self.radio = i;
    }
    _ = md3.checkbox(@src(), &self.invalid, .{ .invalid = true, .disabled = self.disabled }, at(156, 96, 48, 48));
    _ = md3.switchButton(@src(), &self.switches[0], .{ .disabled = self.disabled, .icons = .none }, at(500, 96, 52, 48));
    _ = md3.switchButton(@src(), &self.switches[1], .{ .disabled = self.disabled, .icons = .checked }, at(576, 96, 52, 48));
    _ = md3.switchButton(@src(), &self.switches[2], .{ .disabled = self.disabled, .icons = .both }, at(652, 96, 52, 48));

    section(168, "Split-track sliders (XS, M with pop-over icon, L)");
    _ = md3.slider(@src(), &self.slider, .{ .size = .xs, .disabled = self.disabled }, at(0, 212, 236, 56));
    _ = md3.slider(@src(), &self.steps, .{
        .size = .m,
        .intervals = 5,
        .leading_icon = sound,
        .disabled = self.disabled,
    }, at(264, 206, 244, 68));
    _ = md3.slider(@src(), &self.slider, .{
        .size = .l,
        .leading_icon = sound,
        .disabled = self.disabled,
    }, at(532, 198, 252, 84));
    caption(8, 286, .body_small, "XS continuous", c.on_surface_variant);
    caption(272, 286, .body_small, "Medium discrete", c.on_surface_variant);
    caption(540, 286, .body_small, "Large thick track", c.on_surface_variant);

    caption(0, 344, .title_medium, "Connected buttons", c.primary);
    contentPicker(@src(), &self.segment_style, 332);
    var days = [_]md3.ConnectedItem{
        .{ .label = "Day", .icon = glyph("Day", icons.list) },
        .{ .label = "Week", .icon = glyph("Week", icons.grid) },
        .{ .label = "Month", .icon = glyph("Month", icons.calendar) },
    };
    for (&days) |*day| {
        if (self.segment_style == 1) day.icon = null;
        day.icon_only = self.segment_style == 2;
    }
    var config = md3.ConnectedButtons{
        .selection = .{ .single = &self.single },
        .show_check = self.segment_style != 2,
        .disabled = self.disabled,
    };
    _ = md3.connectedButtons(@src(), &days, config, at(0, 402, 356, 48));
    config.selection = .{ .multiple = &self.multiple };
    _ = md3.connectedButtons(@src(), &days, config, at(412, 402, 356, 48));
    caption(0, 464, .body_small, "Single selection (morphs to pill)", c.on_surface_variant);
    caption(412, 464, .body_small, "Multiple selection", c.on_surface_variant);
}

fn fieldsAndChips(self: *Showcase) void {
    section(58, "Single-line, search, and auto-growing multiline fields");
    _ = md3.textField(@src(), &self.fields[0], .{
        .style = .filled,
        .label = "Name",
        .supporting = "Preferred display name",
        .disabled = self.disabled,
    }, at(0, 96, 368, 76).override(.{ .id_extra = 0 }));

    const email = std.mem.sliceTo(&self.fields[1], 0);
    const invalid = !std.mem.containsAtLeast(u8, email, 1, ".");
    _ = md3.textField(@src(), &self.fields[1], .{
        .style = .outlined,
        .label = "Email",
        .leading = mail,
        .trailing = if (invalid) glyph("Invalid", icons.warning) else null,
        .error_text = if (invalid) "Enter a complete email address" else null,
        .disabled = self.disabled,
    }, at(408, 96, 376, 76).override(.{ .id_extra = 1 }));

    _ = md3.textFieldMultiline(@src(), &self.multiline_buf, .{
        .style = .outlined,
        .label = "Release notes",
        .leading = pencil,
        .supporting = "Auto-grows with wrapped lines",
        .max_chars = 180,
        .min_rows = 2,
        .max_rows = 4,
        .disabled = self.disabled,
    }, at(0, 192, 368, 128));

    _ = md3.searchBar(@src(), &self.search_buf, .{
        .style = .filled,
        .placeholder = "Search Expressive widgets",
        .disabled = self.disabled,
    }, at(408, 192, 376, 48));

    _ = md3.dropdown(@src(), &folders, &self.folder, .{ .style = .filled, .disabled = self.disabled }, at(408, 258, 180, 48));
    _ = md3.dropdown(@src(), &folders, &self.folder, .{ .disabled = self.disabled }, at(604, 258, 180, 48));

    section(346, "Chips & ChipChooser");
    _ = md3.switchButton(@src(), &self.drag_chip, .{}, at(548, 382, 52, 48));
    caption(616, 396, .label_large, "Drag input chips", design.colors().on_surface);

    const chooser_opts = [_]md3.ChipOption{
        .{ .label = "Spring motion", .icon = star },
        .{ .label = "2025 Palette" },
        .{ .label = "Google Sans Flex" },
    };
    _ = md3.chipChooser(@src(), &chooser_opts, &self.filters, .{ .disabled = self.disabled }, at(0, 382, 520, 48));

    {
        const group = dvui.box(@src(), .{ .dir = .horizontal }, at(0, 444, 784, 48));
        defer group.deinit();
        const assist = md3.Chip{ .leading = pencil, .disabled = self.disabled, .elevated = true };
        if (md3.chip(@src(), "Edit", assist, spaced) == .activate) self.note("Edit");
        const suggestion = md3.Chip{ .style = .suggestion, .disabled = self.disabled, .elevated = true };
        if (md3.chip(@src(), "Reply later", suggestion, spaced) == .activate) self.note("Reply scheduled");
        for (0..2) |i| {
            const input = md3.Chip{
                .style = .input,
                .selected = self.recipients[i],
                .dragged = self.drag_chip,
                .removable = true,
                .avatar = i == 1,
                .leading = glyph("Avery", icons.user),
                .disabled = self.disabled,
            };
            if (self.removed[i]) {
                if (md3.button(@src(), "Restore", .{ .style = .text }, spaced.override(.{ .id_extra = i }))) self.removed[i] = false;
            } else switch (md3.chip(@src(), if (i == 0) "Avery" else "Jordan", input, spaced.override(.{ .id_extra = i }))) {
                .activate => self.recipients[i] = !self.recipients[i],
                .remove => self.removed[i] = true,
                .none => {},
            }
        }
    }
}

fn navigation(self: *Showcase) void {
    const c = design.colors();
    const styles = [_]md3.TopAppBar.Style{ .small, .centered, .medium, .large };
    const bar_variants = [_]md3.ConnectedItem{
        .{ .label = "Small" }, .{ .label = "Centered" }, .{ .label = "Medium" }, .{ .label = "Large" },
    };
    const choice = md3.ConnectedButtons{ .size = .s, .selection = .{ .single = &self.bar_style }, .show_check = false };
    _ = md3.connectedButtons(@src(), &bar_variants, choice, at(0, 58, 416, 48));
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
    switch (md3.topAppBar(@src(), title, config, at(0, 118, 784, config.style.height()))) {
        .leading => self.drawer_open = true,
        .trailing => self.menu_open = true,
        .none => {},
    }

    var fab_hit = false;
    _ = md3.navigationRail(@src(), &destinations, &self.destination, .{
        .disabled = self.disabled,
        .show_labels = self.labels,
        .collapsible = true,
        .expanded = &self.rail_expanded,
        .fab_icon = plus,
        .fab_label = "Compose",
        .fab_clicked = &fab_hit,
    }, at(0, 282, if (self.rail_expanded) 220 else 96, 332));
    if (fab_hit) self.note("Compose");

    const right_x: f32 = if (self.rail_expanded) 236 else 112;
    const right_w: f32 = 784 - right_x;

    caption(312, 10, .label_large, "Tab content", c.on_surface_variant);
    contentPicker(@src(), &self.tab_style, -4);
    var items = destinations;
    if (self.tab_style == 1) {
        for (&items) |*item| item.icon = null;
    }

    _ = md3.variableTabs(@src(), &items, &self.destination, .{
        .style = .primary,
        .disabled = self.disabled,
    }, at(right_x, 282, right_w, if (self.tab_style == 0) 64 else 48));

    _ = md3.tabs(@src(), &items, &self.destination, .{
        .style = .pill,
        .disabled = self.disabled,
    }, at(right_x, 362, right_w, 48));

    _ = md3.navCmlx(@src(), &destinations, &self.destination, .{
        .variant = .medium,
        .disabled = self.disabled,
    }, at(right_x, 428, right_w, 64));

    _ = md3.navigationBar(@src(), &destinations, &self.destination, .{
        .disabled = self.disabled,
        .show_labels = self.labels,
    }, at(right_x, 512, right_w, 80));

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
    section(58, "Dialogs, menus and snackbars");
    {
        const buttons = row(@src(), 96, 56);
        defer buttons.deinit();
        const config = md3.Button{ .style = .tonal, .disabled = self.disabled };
        if (md3.button(@src(), "Dialog", config, tagged("dialog", spaced))) self.dialog = .basic;
        if (md3.button(@src(), "Full screen", config, spaced)) self.dialog = .full;
        if (md3.button(@src(), "Menu", config, tagged("popup", spaced))) self.menu_open = true;
        if (md3.button(@src(), "Snackbar", config, spaced)) self.note("Message archived");
    }
    section(180, "Tooltips and badges");
    const hint = md3.IconButton{ .style = .tonal, .disabled = self.disabled };
    _ = md3.iconButton(@src(), pencil, hint, tagged("plain", at(0, 220, 48, 48)));
    _ = md3.iconButton(@src(), mail, hint, tagged("rich", at(72, 220, 48, 48)));
    caption(136, 234, .body_medium, "Hover or focus these icons", c.on_surface_variant);
    for ([_]?[]const u8{ null, "3", "99+" }, 0..) |label, i| {
        const x = 520 + @as(f32, @floatFromInt(i)) * 88;
        design.icon(region(x, 232, 24, 24), mail, color(c.on_surface));
        md3.badge(@src(), label, at(x + 6, 224, 36, 16).override(.{ .id_extra = i }));
    }

    section(300, "Detached & wavy progress + morphing loading polygons");
    _ = md3.slider(@src(), &self.slider, .{ .size = .s, .disabled = self.disabled }, at(0, 344, 334, 48));
    const fraction = self.slider / 100;
    md3.linearProgress(@src(), fraction, at(12, 416, 300, 4));
    md3.wavyLinearProgress(@src(), fraction, .{}, at(12, 438, 300, 10));
    md3.circularProgress(@src(), fraction, at(332, 408, 48, 48));

    md3.linearProgress(@src(), null, at(424, 416, 212, 4));
    md3.wavyLinearProgress(@src(), null, .{}, at(424, 438, 212, 10));
    md3.circularProgress(@src(), null, at(652, 408, 48, 48));
    md3.loadingIndicator(@src(), .{ .contained = true }, at(716, 408, 48, 48));

    caption(12, 476, .body_small, "Determinate (detached + wavy)", c.on_surface_variant);
    caption(424, 476, .body_small, "Indeterminate & 7-shape loader", c.on_surface_variant);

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
    section(58, "Seed color & MCU 2025 roles");
    const channels = [_][]const u8{ "Red", "Green", "Blue" };
    inline for (channels, 0..) |name, i| {
        const shift = 16 - 8 * i;
        var value: f32 = @floatFromInt((self.appearance.seed >> shift) & 255);
        const config = md3.Slider{ .max = 255 };
        const options = at(i * 264, 100, 244, 48).override(.{ .id_extra = i, .tag = name });
        if (md3.slider(@src(), &value, config, options)) {
            const base = self.appearance.seed & ~(@as(u24, 255) << shift);
            self.setSeed(base | (@as(u24, @intFromFloat(@round(value))) << shift));
        }
        caption(i * 264 + 12, 152, .label_large, name, c.on_surface);
    }

    inline for (.{ "primary", "secondary", "tertiary", "error" }, 0..) |name, i| {
        const x = i * 196;
        const rgb = @field(c, name);
        const ink = @field(c, "on_" ++ name);
        const area = region(x, 188, 184, 44);
        design.fill(area, 12, color(rgb));
        design.label(area, .label_large, name, ink, true);

        const container = region(x, 238, 184, 44);
        design.fill(container, 12, color(@field(c, name ++ "_container")));
        design.label(container, .label_medium, name ++ " container", @field(c, "on_" ++ name ++ "_container"), true);

        const subtle = region(x, 288, 184, 44);
        design.fill(subtle, 12, color(@field(c, name ++ "_container_subtle")));
        design.label(subtle, .label_medium, name ++ " subtle", @field(c, "on_" ++ name ++ "_container_subtle"), true);
    }

    section(354, "Decorative Expressive shapes (35 built-in)");
    const showcase_shapes = [_]md3.shapes.Kind{
        .soft_burst,        .nine_sided_cookie, .sunny,     .four_leaf_clover,
        .eight_leaf_clover, .heart,             .flower,    .puffy_diamond,
        .ghostish,          .arch,              .clamshell, .pixel_circle,
    };
    for (showcase_shapes, 0..) |kind, i| {
        const x = @as(f32, @floatFromInt(i)) * 64;
        const fill_role = switch (i % 3) {
            0 => c.primary_container,
            1 => c.secondary_container,
            else => c.tertiary_container,
        };
        md3.decorativeShape(@src(), kind, .{ .size = 48, .fill_color = fill_role }, at(x, 392, 52, 52).override(.{ .id_extra = i }));
    }

    section(466, "Custom widget");
    _ = @import("custom.zig").bookmark(@src(), &self.bookmarked, self.disabled, tagged("bookmark", at(0, 504, 176, 64)));
    caption(204, 512, .title_medium, "Built with md3.design", c.on_surface);
    caption(204, 540, .body_medium, "Switch between Tonal Spot, Expressive, Vibrant, and Neutral above.", c.on_surface_variant);
}

fn pickers(self: *Showcase) void {
    const c = design.colors();
    section(58, "Date fields, docked calendar, and analog time dial");

    _ = md3.dateField(@src(), &self.deadline_date, .{
        .style = .filled,
        .label = "Release date",
        .supporting = "Click calendar icon for popover",
        .disabled = self.disabled,
    }, at(0, 96, 328, 76));

    _ = md3.switchButton(@src(), &self.use_24h, .{ .icons = .checked, .disabled = self.disabled }, at(368, 96, 52, 48));
    caption(432, 110, .label_large, "24-hour dual-ring dial", c.on_surface);

    _ = md3.datePickerDocked(@src(), &self.picked_date, .{
        .today = .{ .year = 2026, .month = 12, .day = 25 },
        .clearable = true,
        .immediate = true,
    }, at(0, 184, 328, 428));

    _ = md3.timePickerDial(@src(), &self.picked_time, .{
        .use_24h = self.use_24h,
        .clearable = true,
        .immediate = true,
    }, at(368, 152, 328, 488));
}
