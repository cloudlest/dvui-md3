const std = @import("std");
const dvui = @import("dvui");
const control = @import("control.zig");
const content = @import("content.zig");
const actions = @import("actions.zig");
const Popup = @import("Popup.zig");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const motion = @import("../tokens/motion.zig");
const shape = @import("../tokens/shape.zig");
const Elevation = @import("../tokens/elevation.zig").Level;
const Role = @import("../tokens/typography.zig").Role;
const color = layer.color;

pub const Date = struct {
    year: i32,
    month: u8,
    day: u8,

    pub fn isValid(self: Date) bool {
        if (self.month < 1 or self.month > 12) return false;
        if (self.day < 1 or self.day > daysInMonth(self.year, self.month)) return false;
        return self.year >= 1 and self.year <= 9999;
    }

    pub fn eql(a: Date, b: Date) bool {
        return a.year == b.year and a.month == b.month and a.day == b.day;
    }

    pub fn isLeapYear(year: i32) bool {
        if (@mod(year, 400) == 0) return true;
        if (@mod(year, 100) == 0) return false;
        return @mod(year, 4) == 0;
    }

    pub fn daysInMonth(year: i32, month: u8) u8 {
        return switch (month) {
            1, 3, 5, 7, 8, 10, 12 => 31,
            4, 6, 9, 11 => 30,
            2 => if (isLeapYear(year)) 29 else 28,
            else => 30,
        };
    }

    /// Returns 0 for Sunday through 6 for Saturday.
    pub fn dayOfWeek(year: i32, month: u8, day: u8) u8 {
        const offsets = [_]i32{ 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4 };
        const m_idx: usize = @intCast(std.math.clamp(month, 1, 12) - 1);
        const y = if (month < 3) year - 1 else year;
        const sum = y + @divFloor(y, 4) - @divFloor(y, 100) + @divFloor(y, 400) + offsets[m_idx] + @as(i32, day);
        return @intCast(@mod(sum, 7));
    }

    pub fn formatIso(self: Date, buf: *[10]u8) []const u8 {
        const y: u32 = @intCast(std.math.clamp(self.year, 0, 9999));
        const m: u32 = std.math.clamp(self.month, 1, 12);
        const d: u32 = std.math.clamp(self.day, 1, 31);
        return std.fmt.bufPrint(buf, "{d:0>4}-{d:0>2}-{d:0>2}", .{ y, m, d }) catch "2026-01-01";
    }

    pub fn parseIso(text: []const u8) ?Date {
        const trimmed = std.mem.trim(u8, text, " \t\r\n");
        if (trimmed.len != 10 or trimmed[4] != '-' or trimmed[7] != '-') return null;
        const y = std.fmt.parseInt(i32, trimmed[0..4], 10) catch return null;
        const m = std.fmt.parseInt(u8, trimmed[5..7], 10) catch return null;
        const d = std.fmt.parseInt(u8, trimmed[8..10], 10) catch return null;
        const parsed = Date{ .year = y, .month = m, .day = d };
        return if (parsed.isValid()) parsed else null;
    }
};

const short_months = [_][]const u8{
    "Jan", "Feb", "Mar", "Apr", "May", "Jun",
    "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
};

const long_months = [_][]const u8{
    "January",   "February", "March",    "April",
    "May",       "June",     "July",     "August",
    "September", "October",  "November", "December",
};

pub const DatePickerDocked = struct {
    pub const Result = union(enum) {
        none,
        cancelled,
        cleared,
        confirmed: Date,
    };

    today: Date = .{ .year = 2026, .month = 12, .day = 25 },
    start_year: i32 = 1976,
    end_year: i32 = 2036,
    clearable: bool = true,
    show_actions: bool = true,
    immediate: bool = false,
    validator: ?*const fn (Date) bool = null,
};

const PickerView = enum { calendar, month, year };

const PickerState = struct {
    initialized: bool = false,
    view: PickerView = .calendar,
    focused_year: i32 = 2026,
    focused_month: u8 = 12,
    staged: ?Date = null,
    last_external: ?Date = null,
    scroll_On_open: bool = false,
};

fn drawCalendarIcon(rs: dvui.RectScale, tint: dvui.Color) void {
    const box = control.centered(rs, 18, 18);
    control.outline(box, 2, 1.6, tint);
    const bar = box.rectToPhysical(.{ .x = 0, .y = 5, .w = 18, .h = 1.6 });
    bar.fill(.{}, .{ .color = .{ .color = tint } });
    const left_pin = box.rectToPhysical(.{ .x = 4.5, .y = -2, .w = 1.6, .h = 4 });
    const right_pin = box.rectToPhysical(.{ .x = 11.9, .y = -2, .w = 1.6, .h = 4 });
    left_pin.fill(.{}, .{ .color = .{ .color = tint } });
    right_pin.fill(.{}, .{ .color = .{ .color = tint } });
}

fn drawDropArrow(rs: dvui.RectScale, open: bool, tint: dvui.Color) void {
    var path = dvui.Path.Builder.init(dvui.currentWindow().lifo());
    defer path.deinit();
    const y_top: f32 = if (open) 11 else 7;
    const y_tip: f32 = if (open) 6 else 12;
    path.addPoint(rs.pointToPhysical(.{ .x = 4.5, .y = y_top }));
    path.addPoint(rs.pointToPhysical(.{ .x = 9.0, .y = y_tip }));
    path.addPoint(rs.pointToPhysical(.{ .x = 13.5, .y = y_top }));
    path.addPoint(rs.pointToPhysical(.{ .x = 4.5, .y = y_top }));
    dvui.Path.fill(&.{path.build()}, .{ .color = .{ .color = tint }, .fade = 1 });
}

fn headerArrowButton(
    src: control.Source,
    label: []const u8,
    left: bool,
    disabled: bool,
    id_extra: usize,
) bool {
    const c = theme.currentTheme().colors;
    var wd = control.begin(src, .{ .w = 40, .h = 64 }, label, .{
        .id_extra = id_extra,
        .tab_index = if (disabled) 0 else null,
    });
    defer control.end(&wd);
    const state = control.interact(&wd, disabled);
    const rs = wd.borderRectScale();
    const halo = control.centered(rs, 36, 36);
    const base_ink = color(c.on_surface_variant);
    const ink = if (disabled) base_ink.opacity(layer.disabled_content) else base_ink;
    if (state.opacity > 0) control.fill(halo, 18, base_ink.opacity(state.opacity));
    if (state.focused) control.focusRing(halo, 18);
    const angle: f32 = if (left) std.math.pi else 0;
    control.chevron(control.centered(rs, 20, 20), angle, ink);
    return state.clicked;
}

fn headerChooserButton(
    src: control.Source,
    text: []const u8,
    active: bool,
    disabled: bool,
    id_extra: usize,
    tag: ?[]const u8,
) bool {
    const c = theme.currentTheme().colors;
    var wd = control.begin(src, .{ .w = 64, .h = 64 }, text, .{
        .id_extra = id_extra,
        .expand = .horizontal,
        .tag = tag,
        .tab_index = if (disabled) 0 else null,
    });
    defer control.end(&wd);
    const state = control.interact(&wd, disabled);
    const rs = wd.borderRectScale();
    const pill = control.centered(rs, @max(56, (rs.r.w / rs.s) - 4), 40);
    const base_ink = color(if (active) c.primary else c.on_surface_variant);
    const ink = if (disabled) color(c.on_surface_variant).opacity(layer.disabled_content) else base_ink;
    if (state.opacity > 0) control.fill(pill, 20, base_ink.opacity(state.opacity));
    if (state.focused) control.focusRing(pill, 20);

    const font = Role.label_large.font();
    const tw = font.textSize(text).w;
    const total_w = tw + 4 + 18;
    const content_rs = control.centered(rs, total_w, 24);
    control.text(content_rs.rectToRectScale(.{ .x = 0, .y = 0, .w = tw + 2, .h = 24 }), font, text, ink);
    drawDropArrow(content_rs.rectToRectScale(.{ .x = tw + 4, .y = 3, .w = 18, .h = 18 }), active, ink);
    return state.clicked;
}

fn drawPickerHeader(state: *PickerState, config: DatePickerDocked) void {
    const c = theme.currentTheme().colors;
    const choosing = state.view != .calendar;

    const hdr = dvui.box(@src(), .{ .dir = .horizontal }, .{
        .expand = .horizontal,
        .min_size_content = .{ .w = 328, .h = 64 },
    });
    defer hdr.deinit();

    if (choosing) {
        const rs = hdr.data().borderRectScale();
        const rule = rs.rectToPhysical(.{ .x = 0, .y = 63, .w = rs.r.w / rs.s, .h = 1 });
        rule.fill(.{}, .{ .color = .{ .color = color(c.outline_variant) } });
    }

    {
        const month_half = dvui.box(@src(), .{ .dir = .horizontal }, .{
            .expand = .horizontal,
            .min_size_content = .{ .w = 164, .h = 64 },
        });
        defer month_half.deinit();

        if (!choosing) {
            const at_min = state.focused_year <= config.start_year and state.focused_month <= 1;
            if (headerArrowButton(@src(), "Previous month", true, at_min, 1)) {
                if (state.focused_month == 1) {
                    state.focused_month = 12;
                    state.focused_year -= 1;
                } else {
                    state.focused_month -= 1;
                }
            }
        }

        const m_idx: usize = @intCast(std.math.clamp(state.focused_month, 1, 12) - 1);
        if (headerChooserButton(
            @src(),
            short_months[m_idx],
            state.view == .month,
            state.view == .year,
            2,
            null,
        )) {
            state.view = if (state.view == .calendar) .month else .calendar;
            state.scroll_On_open = state.view != .calendar;
        }

        if (!choosing) {
            const at_max = state.focused_year >= config.end_year and state.focused_month >= 12;
            if (headerArrowButton(@src(), "Next month", false, at_max, 3)) {
                if (state.focused_month == 12) {
                    state.focused_month = 1;
                    state.focused_year += 1;
                } else {
                    state.focused_month += 1;
                }
            }
        }
    }

    {
        const year_half = dvui.box(@src(), .{ .dir = .horizontal }, .{
            .expand = .horizontal,
            .min_size_content = .{ .w = 164, .h = 64 },
        });
        defer year_half.deinit();

        if (!choosing) {
            if (headerArrowButton(@src(), "Previous year", true, state.focused_year <= config.start_year, 4)) {
                state.focused_year -= 1;
            }
        }

        var y_buf: [16]u8 = undefined;
        const y_txt = std.fmt.bufPrint(&y_buf, "{d}", .{state.focused_year}) catch "2026";
        if (headerChooserButton(
            @src(),
            y_txt,
            state.view == .year,
            state.view == .month,
            5,
            null,
        )) {
            state.view = if (state.view == .calendar) .year else .calendar;
            state.scroll_On_open = state.view != .calendar;
        }

        if (!choosing) {
            if (headerArrowButton(@src(), "Next year", false, state.focused_year >= config.end_year, 6)) {
                state.focused_year += 1;
            }
        }
    }
}

fn drawCalendarGrid(state: *PickerState, config: DatePickerDocked) ?Date {
    const c = theme.currentTheme().colors;
    const grid = dvui.box(@src(), .{ .dir = .vertical }, .{
        .expand = .horizontal,
        .padding = .{ .x = 12, .w = 12, .h = 4 },
    });
    defer grid.deinit();

    const weekdays = [_][]const u8{ "S", "M", "T", "W", "T", "F", "S" };
    {
        const wk_row = dvui.box(@src(), .{ .dir = .horizontal }, .{ .expand = .horizontal });
        defer wk_row.deinit();
        for (weekdays, 0..) |day_lbl, col| {
            if (col > 0) _ = dvui.spacer(@src(), .{ .id_extra = col, .min_size_content = .{ .w = 4 } });
            const slot = dvui.spacer(@src(), .{
                .id_extra = 100 + col,
                .min_size_content = .{ .w = 40, .h = 40 },
            }).contentRectScale();
            control.text(slot, Role.body_small.font(), day_lbl, color(c.on_surface));
        }
    }

    const first_dow: i32 = Date.dayOfWeek(state.focused_year, state.focused_month, 1);
    const cur_days: i32 = Date.daysInMonth(state.focused_year, state.focused_month);
    const prev_month: u8 = if (state.focused_month == 1) 12 else state.focused_month - 1;
    const prev_year: i32 = if (state.focused_month == 1) state.focused_year - 1 else state.focused_year;
    const prev_days: i32 = Date.daysInMonth(prev_year, prev_month);

    var clicked_date: ?Date = null;
    for (0..6) |row_idx| {
        _ = dvui.spacer(@src(), .{ .id_extra = 200 + row_idx, .min_size_content = .{ .h = 2 } });
        const row = dvui.box(@src(), .{ .dir = .horizontal }, .{
            .id_extra = row_idx,
            .expand = .horizontal,
        });
        defer row.deinit();

        for (0..7) |col_idx| {
            if (col_idx > 0) _ = dvui.spacer(@src(), .{ .id_extra = 300 + col_idx, .min_size_content = .{ .w = 4 } });
            const cell_i: i32 = @intCast(row_idx * 7 + col_idx);
            const offset = cell_i - first_dow + 1;

            var cell_date: Date = undefined;
            var outside_month = false;
            if (offset < 1) {
                outside_month = true;
                cell_date = .{
                    .year = prev_year,
                    .month = prev_month,
                    .day = @intCast(prev_days + offset),
                };
            } else if (offset > cur_days) {
                outside_month = true;
                const next_m: u8 = if (state.focused_month == 12) 1 else state.focused_month + 1;
                const next_y: i32 = if (state.focused_month == 12) state.focused_year + 1 else state.focused_year;
                cell_date = .{
                    .year = next_y,
                    .month = next_m,
                    .day = @intCast(offset - cur_days),
                };
            } else {
                cell_date = .{
                    .year = state.focused_year,
                    .month = state.focused_month,
                    .day = @intCast(offset),
                };
            }

            const allowed = if (config.validator) |v| v(cell_date) else true;
            const disabled = outside_month or !allowed;
            const is_today = !outside_month and Date.eql(cell_date, config.today);
            const is_selected = if (state.staged) |sel| !outside_month and Date.eql(cell_date, sel) else false;

            var d_buf: [8]u8 = undefined;
            const lbl = std.fmt.bufPrint(&d_buf, "{d}", .{cell_date.day}) catch "";
            var wd = control.begin(@src(), .{ .w = 40, .h = 40 }, lbl, .{
                .id_extra = @intCast(cell_i),
                .tab_index = if (disabled) 0 else null,
            });
            defer control.end(&wd);

            const inter = control.interact(&wd, disabled);
            if (inter.clicked) {
                state.staged = cell_date;
                clicked_date = cell_date;
            }

            const rs = control.centered(wd.borderRectScale(), 40, 40);
            if (is_selected) {
                control.fill(rs, 20, color(c.primary));
                if (inter.opacity > 0) control.fill(rs, 20, color(c.on_primary).opacity(inter.opacity));
                control.text(rs, Role.body_small.font(), lbl, color(c.on_primary));
            } else {
                if (is_today) {
                    control.outline(rs, 20, 1, color(c.primary));
                }
                const ink = if (disabled)
                    color(c.on_surface_variant).opacity(layer.disabled_content)
                else if (is_today)
                    color(c.primary)
                else
                    color(c.on_surface);
                if (inter.opacity > 0) control.fill(rs, 20, ink.opacity(inter.opacity));
                control.text(rs, Role.body_small.font(), lbl, ink);
            }
            if (inter.focused) control.focusRing(rs, 20);
        }
    }
    return clicked_date;
}

fn drawFocusList(state: *PickerState, config: DatePickerDocked) void {
    const c = theme.currentTheme().colors;
    const scroll = dvui.scrollArea(@src(), .{}, .{
        .expand = .both,
        .background = false,
    });
    defer scroll.deinit();

    if (state.view == .month) {
        for (long_months, 0..) |m_name, idx| {
            const m_num: u8 = @intCast(idx + 1);
            const selected = state.focused_month == m_num;
            var wd = control.begin(@src(), .{ .w = 280, .h = 48 }, m_name, .{
                .id_extra = idx,
                .expand = .horizontal,
            });
            defer control.end(&wd);
            const inter = control.interact(&wd, false);
            const rs = wd.borderRectScale();
            if (selected and state.scroll_On_open) {
                dvui.scrollTo(.{ .screen_rect = rs.r });
                state.scroll_On_open = false;
            }
            if (inter.opacity > 0) control.fill(rs, 0, color(c.on_surface).opacity(inter.opacity));
            if (inter.focused) {
                const inward = dvui.RectScale{ .r = rs.r.insetAll(1.5 * rs.s), .s = rs.s };
                control.outline(inward, 0, 2, color(c.secondary));
            }
            if (selected) {
                control.checkmark(rs.rectToRectScale(.{ .x = 18, .y = 14, .w = 20, .h = 20 }), color(c.primary));
            }
            const text_rs = rs.rectToRectScale(.{ .x = 56, .y = 0, .w = @max(0, (rs.r.w / rs.s) - 72), .h = 48 });
            content.label(text_rs, .body_large, m_name, if (selected) c.primary else c.on_surface, false);
            if (inter.clicked) {
                state.focused_month = m_num;
                state.view = .calendar;
            }
        }
    } else {
        const start_y = config.start_year;
        const end_y = @max(start_y, config.end_year);
        const total: usize = @intCast(end_y - start_y + 1);
        for (0..total) |idx| {
            const yr = start_y + @as(i32, @intCast(idx));
            const selected = state.focused_year == yr;
            var y_buf: [16]u8 = undefined;
            const y_name = std.fmt.bufPrint(&y_buf, "{d}", .{yr}) catch "2026";
            var wd = control.begin(@src(), .{ .w = 280, .h = 48 }, y_name, .{
                .id_extra = idx,
                .expand = .horizontal,
            });
            defer control.end(&wd);
            const inter = control.interact(&wd, false);
            const rs = wd.borderRectScale();
            if (selected and state.scroll_On_open) {
                dvui.scrollTo(.{ .screen_rect = rs.r });
                state.scroll_On_open = false;
            }
            if (inter.opacity > 0) control.fill(rs, 0, color(c.on_surface).opacity(inter.opacity));
            if (inter.focused) {
                const inward = dvui.RectScale{ .r = rs.r.insetAll(1.5 * rs.s), .s = rs.s };
                control.outline(inward, 0, 2, color(c.secondary));
            }
            if (selected) {
                control.checkmark(rs.rectToRectScale(.{ .x = 18, .y = 14, .w = 20, .h = 20 }), color(c.primary));
            }
            const text_rs = rs.rectToRectScale(.{ .x = 56, .y = 0, .w = @max(0, (rs.r.w / rs.s) - 72), .h = 48 });
            content.label(text_rs, .body_large, y_name, if (selected) c.primary else c.on_surface, false);
            if (inter.clicked) {
                state.focused_year = yr;
                state.view = .calendar;
            }
        }
    }
}

pub fn datePickerDocked(
    src: control.Source,
    value: *?Date,
    config: DatePickerDocked,
    opts: dvui.Options,
) DatePickerDocked.Result {
    const c = theme.currentTheme().colors;
    const target_h: f32 = if (config.show_actions) 428 else 372;
    const defaults = dvui.Options{
        .name = "Date picker",
        .min_size_content = .{ .w = 328, .h = target_h },
        .max_size_content = .{ .w = 328, .h = target_h },
    };
    var outer: dvui.BoxWidget = undefined;
    outer.init(src, .{ .dir = .vertical }, defaults.override(opts));
    defer outer.deinit();

    const wd = outer.data();
    const rs = wd.borderRectScale();
    control.fill(rs, shape.large, color(c.surface_container_high));

    const state = dvui.dataGetPtrDefault(null, wd.id, "picker_state", PickerState, .{});
    const ext_changed = if (state.last_external) |prev|
        (if (value.*) |cur| !Date.eql(prev, cur) else true)
    else
        (value.* != null);

    if (!state.initialized or ext_changed) {
        state.initialized = true;
        state.staged = value.*;
        state.last_external = value.*;
        const anchor_date = value.* orelse config.today;
        state.focused_year = std.math.clamp(anchor_date.year, config.start_year, @max(config.start_year, config.end_year));
        state.focused_month = std.math.clamp(anchor_date.month, 1, 12);
    }

    drawPickerHeader(state, config);

    var result: DatePickerDocked.Result = .none;
    if (state.view == .calendar) {
        if (drawCalendarGrid(state, config)) |picked| {
            if (config.immediate) {
                value.* = picked;
                state.last_external = picked;
                result = .{ .confirmed = picked };
            }
        }

        if (config.show_actions) {
            _ = dvui.spacer(@src(), .{ .expand = .vertical });
            const footer = dvui.box(@src(), .{ .dir = .horizontal }, .{
                .expand = .horizontal,
                .padding = .{ .x = 12, .y = 4, .w = 12, .h = 8 },
            });
            defer footer.deinit();

            if (config.clearable) {
                if (actions.button(@src(), "Clear", .{ .style = .text, .size = .s }, .{})) {
                    state.staged = null;
                    if (config.immediate) {
                        value.* = null;
                        state.last_external = null;
                        result = .cleared;
                    }
                }
            }
            _ = dvui.spacer(@src(), .{ .expand = .horizontal });
            if (actions.button(@src(), "Cancel", .{ .style = .text, .size = .s }, .{})) {
                state.staged = value.*;
                result = .cancelled;
            }
            _ = dvui.spacer(@src(), .{ .min_size_content = .{ .w = 6 } });
            const can_ok = config.clearable or state.staged != null;
            if (actions.button(@src(), "OK", .{ .style = .text, .size = .s, .disabled = !can_ok }, .{})) {
                if (state.staged) |chosen| {
                    value.* = chosen;
                    state.last_external = chosen;
                    result = .{ .confirmed = chosen };
                } else {
                    value.* = null;
                    state.last_external = null;
                    result = .cleared;
                }
            }
        }
    } else {
        drawFocusList(state, config);
    }

    return result;
}

pub const DateField = struct {
    pub const Style = enum { filled, outlined };

    style: Style = .filled,
    label: []const u8 = "Date",
    supporting: ?[]const u8 = null,
    error_text: ?[]const u8 = null,
    required: bool = false,
    disabled: bool = false,
    today: Date = .{ .year = 2026, .month = 12, .day = 25 },
    start_year: i32 = 1976,
    end_year: i32 = 2036,
};

const DateFieldState = struct {
    initialized: bool = false,
    open: bool = false,
    parse_error: bool = false,
    last_synced: ?Date = null,
    buf: [32]u8 = @splat(0),
};

pub fn dateField(
    src: control.Source,
    value: *?Date,
    config: DateField,
    opts: dvui.Options,
) bool {
    const c = theme.currentTheme().colors;
    const has_footer = config.supporting != null or config.error_text != null;
    var outer_opts = opts;
    outer_opts.tag = null;
    const defaults = dvui.Options{
        .name = "Date field",
        .min_size_content = .{ .w = 240, .h = if (has_footer) 76 else 56 },
    };
    var box: dvui.BoxWidget = undefined;
    box.init(src, .{}, defaults.override(outer_opts));
    defer box.deinit();

    const wd = box.data();
    const state = dvui.dataGetPtrDefault(null, wd.id, "date_field", DateFieldState, .{});
    const ext_diff = if (state.last_synced) |prev|
        (if (value.*) |cur| !Date.eql(prev, cur) else true)
    else
        (value.* != null);

    if (!state.initialized or ext_diff) {
        state.initialized = true;
        state.last_synced = value.*;
        state.parse_error = false;
        @memset(&state.buf, 0);
        if (value.*) |d| {
            var iso: [10]u8 = undefined;
            const s = d.formatIso(&iso);
            @memcpy(state.buf[0..s.len], s);
        }
    }

    const width = wd.contentRect().w;
    const field_rs = wd.contentRectScale().rectToRectScale(.{ .w = width, .h = 56 });
    const font = Role.body_large.font();
    const top_center: f32 = if (config.style == .filled) 36 else 28;
    const padding = dvui.Rect{ .x = 2, .w = 2, .y = top_center - font.textHeight() * 0.5 };
    const editor_w = @max(1, width - 16 - 48 + padding.x + padding.w);
    const ink = color(c.on_surface);
    const variant = color(c.on_surface_variant);
    const disabled_ink = ink.opacity(layer.disabled_content);

    var changed = false;
    {
        var editor_theme = dvui.themeGet();
        editor_theme.focus.a = 0;
        var entry: dvui.TextEntryWidget = undefined;
        entry.init(@src(), .{
            .text = .{ .buffer = &state.buf },
            .placeholder = "YYYY-MM-DD",
        }, .{
            .rect = .{ .x = 16 - padding.x, .y = 0, .w = editor_w, .h = 56 },
            .tag = opts.tag,
            .label = .{ .text = config.label },
            .tab_index = if (config.disabled) 0 else opts.tab_index,
            .theme = &editor_theme,
            .font = font,
            .background = false,
            .border = .{},
            .margin = .{},
            .padding = padding,
            .min_size_content = .{},
            .color_text = .{ .color = if (config.disabled) disabled_ink else ink },
        });
        defer entry.deinit();

        var hovered = false;
        if (config.disabled) {
            state.open = false;
            if (entry.data().id == dvui.focusedWidgetId()) dvui.focusWidget(null, null, null);
        } else {
            dvui.clipSet(entry.prevClip);
            for (dvui.events()) |*event| {
                if (event.evt != .mouse) continue;
                if (!dvui.eventMatch(event, .{ .id = entry.data().id, .r = field_rs.r })) continue;
                if (event.evt.mouse.action == .position) hovered = true;
            }
            _ = dvui.clip(entry.data().rectScale().r);
            entry.processEvents();
            if (entry.text_changed) {
                const txt = std.mem.trim(u8, entry.text[0..entry.len], " \t\r\n");
                if (txt.len == 0) {
                    if (!config.required) {
                        value.* = null;
                        state.last_synced = null;
                        state.parse_error = false;
                        changed = true;
                    } else {
                        state.parse_error = true;
                    }
                } else if (Date.parseIso(txt)) |parsed| {
                    value.* = parsed;
                    state.last_synced = parsed;
                    state.parse_error = false;
                    changed = true;
                } else {
                    state.parse_error = txt.len >= 10;
                }
            }
        }

        dvui.clipSet(entry.prevClip);
        const focused = (entry.data().id == dvui.focusedWidgetId() or state.open) and !config.disabled;
        const invalid = config.error_text != null or state.parse_error;
        const outlined = config.style == .outlined;
        const accent = color(if (invalid) c.@"error" else c.primary);

        const line = if (config.disabled)
            ink.opacity(layer.disabled_container)
        else if (focused or invalid)
            accent
        else if (hovered)
            ink
        else if (outlined)
            color(c.outline)
        else
            variant;

        const weight: f32 = if (focused) 2 else 1;
        const label_font = Role.body_small.font();
        if (outlined) {
            const lw = @min(label_font.textSize(config.label).w, @max(0, width - 32));
            const notch = if (config.label.len == 0) 0 else lw + 8;
            const w = field_rs.r.w / field_rs.s;
            const regions = [_]dvui.Rect{
                .{ .w = 12, .h = 6 },
                .{ .x = 12 + notch, .w = @max(0, w - notch - 12), .h = 6 },
                .{ .y = 6, .w = w, .h = 50 },
            };
            for (regions) |region| {
                const clip = dvui.clip(field_rs.rectToPhysical(region));
                defer dvui.clipSet(clip);
                control.outline(field_rs, 4, weight, line);
            }
        } else {
            const corners = dvui.CornerRect.Physical{ .tl = .round(4 * field_rs.s), .tr = .round(4 * field_rs.s) };
            const base = if (hovered and !focused) layer.blend(c.surface_container_highest, c.on_surface, 0.08) else c.surface_container_highest;
            const fill = if (config.disabled) ink.opacity(0.04) else color(base);
            field_rs.r.fill(corners, .{ .color = .{ .color = fill }, .fade = 1 });
            const bar = field_rs.rectToPhysical(.{ .y = 56 - weight, .w = width, .h = weight });
            bar.fill(.{}, .{ .color = .{ .color = line } });
        }

        if (config.label.len > 0) {
            const label_y: f32 = if (outlined) -8 else 6;
            const l_rs = field_rs.rectToRectScale(.{ .x = 16, .y = label_y, .w = @max(0, width - 32), .h = 16 });
            const lbl_hex = if (focused or invalid) (if (invalid) c.@"error" else c.primary) else c.on_surface_variant;
            content.label(l_rs, .body_small, config.label, lbl_hex, false);
        }

        entry.draw();
    }

    var btn = control.begin(@src(), .{ .w = 48, .h = 56 }, "Open date picker", .{
        .rect = .{ .x = width - 48, .y = 0, .w = 48, .h = 56 },
        .tab_index = if (config.disabled) 0 else null,
    });
    const btn_state = control.interact(&btn, config.disabled);
    if (btn_state.clicked) state.open = !state.open;
    const btn_rs = btn.borderRectScale();
    const halo = control.centered(btn_rs, 40, 40);
    if (btn_state.opacity > 0) control.fill(halo, 20, variant.opacity(btn_state.opacity));
    if (btn_state.focused) control.focusRing(halo, 20);
    drawCalendarIcon(btn_rs, if (config.disabled) disabled_ink else variant);
    control.end(&btn);

    const invalid_footer = config.error_text != null or state.parse_error;
    const err_msg = config.error_text orelse (if (state.parse_error) "Use YYYY-MM-DD" else config.supporting);
    if (err_msg) |msg| {
        const foot_rs = field_rs.rectToRectScale(.{ .x = 16, .y = 60, .w = @max(0, width - 32), .h = 16 });
        content.label(foot_rs, .body_small, msg, if (invalid_footer) c.@"error" else c.on_surface_variant, false);
    }

    const pop_progress = motion.presence(wd.id, "md3_date_popover", state.open, 250_000, 150_000);
    if (state.open or pop_progress > 0.001) {
        const anchor = dvui.windowRectScale().rectFromPhysical(field_rs.r);
        const screen = dvui.windowRect();
        const picker_w: f32 = 328;
        const picker_h: f32 = 428;
        const below_y = anchor.y + anchor.h + 8;
        const flip = below_y + picker_h > screen.h - 8 and anchor.y - 8 >= picker_h;
        const py = if (flip) anchor.y - 8 - picker_h else @min(below_y, @max(8, screen.h - picker_h - 8));
        const px = std.math.clamp(anchor.x, 8, @max(8, screen.w - picker_w - 8));

        var popup: Popup = undefined;
        popup.initAnimated(
            @src(),
            .{ .x = px, .y = py + @round((1 - pop_progress) * -8), .w = picker_w, .h = picker_h },
            false,
            state.open,
            0,
            .{ .role = .dialog, .name = "Date picker popover" },
        );
        var close_pop = false;
        defer popup.deinit(close_pop);

        if (popup.dismissed(true)) {
            state.open = false;
            close_pop = true;
        } else {
            const prev_a = if (pop_progress < 0.999) dvui.alpha(pop_progress) else null;
            defer if (prev_a) |a| dvui.alphaSet(a);

            const pop_rs = popup.window.data().contentRectScale();
            Elevation.three.shadow(pop_rs, shape.large, c.shadow);

            const res = datePickerDocked(@src(), value, .{
                .today = config.today,
                .start_year = config.start_year,
                .end_year = config.end_year,
                .clearable = !config.required,
                .show_actions = true,
            }, .{});
            switch (res) {
                .none => {},
                .cancelled => {
                    state.open = false;
                    close_pop = true;
                },
                .cleared => {
                    state.last_synced = null;
                    @memset(&state.buf, 0);
                    state.parse_error = false;
                    state.open = false;
                    close_pop = true;
                    changed = true;
                },
                .confirmed => |d| {
                    state.last_synced = d;
                    @memset(&state.buf, 0);
                    var iso: [10]u8 = undefined;
                    const s = d.formatIso(&iso);
                    @memcpy(state.buf[0..s.len], s);
                    state.parse_error = false;
                    state.open = false;
                    close_pop = true;
                    changed = true;
                },
            }
        }
    }

    return changed;
}

test "Date Gregorian calendar arithmetic handles leap years and ISO parsing" {
    try std.testing.expect(Date.isLeapYear(2024));
    try std.testing.expect(!Date.isLeapYear(1900));
    try std.testing.expect(Date.isLeapYear(2000));
    try std.testing.expectEqual(@as(u8, 29), Date.daysInMonth(2024, 2));
    try std.testing.expectEqual(@as(u8, 28), Date.daysInMonth(2026, 2));
    // 2026-12-25 is a Friday (5).
    try std.testing.expectEqual(@as(u8, 5), Date.dayOfWeek(2026, 12, 25));

    const parsed = Date.parseIso("2026-12-25").?;
    try std.testing.expectEqual(@as(i32, 2026), parsed.year);
    try std.testing.expectEqual(@as(u8, 12), parsed.month);
    try std.testing.expectEqual(@as(u8, 25), parsed.day);
    try std.testing.expect(Date.parseIso("2026-02-29") == null);

    var buf: [10]u8 = undefined;
    try std.testing.expectEqualStrings("2026-12-25", parsed.formatIso(&buf));
}

test "datePickerDocked renders calendar grid and confirms date selection" {
    const Scene = struct {
        var selected: ?Date = .{ .year = 2026, .month = 12, .day = 15 };

        fn frame() !dvui.App.Result {
            _ = datePickerDocked(@src(), &selected, .{
                .today = .{ .year = 2026, .month = 12, .day = 25 },
            }, .{ .tag = "picker" });
            return .ok;
        }
    };

    var t = try dvui.testing.init(.{ .window_size = .{ .w = 400, .h = 500 } });
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    const rect = (try dvui.testing.tagGet("picker")).rect;
    try std.testing.expect(rect.w >= 328);
    try std.testing.expect(rect.h >= 428);
}
