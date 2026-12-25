const std = @import("std");
const dvui = @import("dvui");
const control = @import("control.zig");
const content = @import("content.zig");
const containers = @import("containers.zig");
const theme = @import("../theme.zig");
const layer = @import("../tokens/layer.zig");
const shape = @import("../tokens/shape.zig");
const shapes = @import("../tokens/shapes.zig");
const Role = @import("../tokens/typography.zig").Role;
const color = layer.color;

pub const ListItem = struct {
    pub const Leading = union(enum) {
        none,
        icon: control.Icon,
        avatar_text: []const u8,
        avatar_icon: control.Icon,
        shape_badge: struct {
            kind: shapes.Kind = .nine_sided_cookie,
            icon: ?control.Icon = null,
            text: ?[]const u8 = null,
        },

        fn extent(self: Leading) f32 {
            return switch (self) {
                .none => 0,
                .icon => 24,
                .avatar_text, .avatar_icon, .shape_badge => 40,
            };
        }
    };

    pub const Trailing = union(enum) {
        none,
        text: []const u8,
        icon: control.Icon,

        fn width(self: Trailing) f32 {
            return switch (self) {
                .none => 0,
                .icon => 24,
                .text => |label| @ceil(Role.label_small.font().textSize(label).w),
            };
        }
    };

    overline: ?[]const u8 = null,
    headline: []const u8,
    supporting: ?[]const u8 = null,
    leading: Leading = .none,
    trailing: Trailing = .none,
    lines: ?u8 = null,
    clickable: bool = false,
    selected: bool = false,
    disabled: bool = false,
    divider_below: bool = false,
    radius: f32 = shape.none,

    pub fn resolvedLines(self: ListItem) u8 {
        if (self.lines) |explicit| return std.math.clamp(explicit, 1, 3);
        const has_over = if (self.overline) |s| s.len > 0 else false;
        const has_supp = if (self.supporting) |s| s.len > 0 else false;
        if (has_over and has_supp) return 3;
        if (has_over or has_supp) return 2;
        return 1;
    }

    pub fn minHeight(self: ListItem) f32 {
        return switch (self.resolvedLines()) {
            1 => 56,
            2 => 72,
            else => 88,
        };
    }
};

pub const ListItemFrame = struct {
    outer: *dvui.BoxWidget,
    row: *dvui.BoxWidget,
    trailing_slot: *dvui.BoxWidget,
    clicked: bool,
    divider_below: bool,
    previous_alpha: ?f32,

    pub fn deinit(self: ListItemFrame) void {
        self.trailing_slot.deinit();
        if (self.previous_alpha) |alpha| dvui.alphaSet(alpha);
        self.row.deinit();
        if (self.divider_below) {
            containers.divider(@src(), .{}, .{});
        }
        self.outer.deinit();
    }
};

fn drawLeading(rs: dvui.RectScale, leading: ListItem.Leading, top_align: bool, selected: bool) void {
    const c = theme.currentTheme().colors;
    const ext = leading.extent();
    if (ext == 0) return;

    const h_dp = rs.r.h / rs.s;
    const y_dp = if (top_align) 12 else (h_dp - ext) * 0.5;
    const slot = rs.rectToRectScale(.{ .x = 16, .y = y_dp, .w = ext, .h = ext });

    switch (leading) {
        .none => {},
        .icon => |glyph| {
            const ink = if (selected) c.on_secondary_container else c.on_surface_variant;
            control.icon(slot, glyph, color(ink));
        },
        .avatar_text => |initials| {
            const bg = if (selected) c.primary else c.primary_container;
            const fg = if (selected) c.on_primary else c.on_primary_container;
            control.fill(slot, 20, color(bg));
            control.text(slot, Role.title_medium.font(), initials, color(fg));
        },
        .avatar_icon => |glyph| {
            const bg = if (selected) c.primary else c.primary_container;
            const fg = if (selected) c.on_primary else c.on_primary_container;
            control.fill(slot, 20, color(bg));
            control.icon(control.centered(slot, 22, 22), glyph, color(fg));
        },
        .shape_badge => |badge_cfg| {
            const bg = if (selected) c.primary else c.tertiary_container_subtle;
            const fg = if (selected) c.on_primary else c.on_tertiary_container_subtle;
            shapes.draw(slot, badge_cfg.kind, 0, color(bg));
            if (badge_cfg.icon) |glyph| {
                control.icon(control.centered(slot, 20, 20), glyph, color(fg));
            } else if (badge_cfg.text) |txt| {
                control.text(slot, Role.label_large.font(), txt, color(fg));
            }
        },
    }
}

fn drawTextColumn(
    rs: dvui.RectScale,
    config: ListItem,
    x_dp: f32,
    width_dp: f32,
) void {
    if (width_dp <= 1) return;
    const c = theme.currentTheme().colors;
    const h_dp = rs.r.h / rs.s;
    const lines = config.resolvedLines();
    const head_ink = if (config.selected) c.on_secondary_container else c.on_surface;
    const sub_ink = if (config.selected) c.on_secondary_container else c.on_surface_variant;

    const has_over = if (config.overline) |s| s.len > 0 else false;
    const has_supp = if (config.supporting) |s| s.len > 0 else false;

    if (lines == 1) {
        const area = rs.rectToRectScale(.{ .x = x_dp, .y = 0, .w = width_dp, .h = h_dp });
        content.label(area, .body_large, config.headline, head_ink, false);
        return;
    }

    if (lines == 2) {
        if (has_over) {
            const total_h: f32 = 16 + 24;
            const top = (h_dp - total_h) * 0.5;
            content.label(
                rs.rectToRectScale(.{ .x = x_dp, .y = top, .w = width_dp, .h = 16 }),
                .label_small,
                config.overline.?,
                sub_ink,
                false,
            );
            content.label(
                rs.rectToRectScale(.{ .x = x_dp, .y = top + 16, .w = width_dp, .h = 24 }),
                .body_large,
                config.headline,
                head_ink,
                false,
            );
        } else {
            const total_h: f32 = 24 + 20;
            const top = (h_dp - total_h) * 0.5;
            content.label(
                rs.rectToRectScale(.{ .x = x_dp, .y = top, .w = width_dp, .h = 24 }),
                .body_large,
                config.headline,
                head_ink,
                false,
            );
            if (has_supp) {
                content.label(
                    rs.rectToRectScale(.{ .x = x_dp, .y = top + 24, .w = width_dp, .h = 20 }),
                    .body_medium,
                    config.supporting.?,
                    sub_ink,
                    false,
                );
            }
        }
        return;
    }

    var cursor_y: f32 = 12;
    if (has_over) {
        content.label(
            rs.rectToRectScale(.{ .x = x_dp, .y = cursor_y, .w = width_dp, .h = 16 }),
            .label_small,
            config.overline.?,
            sub_ink,
            false,
        );
        cursor_y += 16;
    }
    content.label(
        rs.rectToRectScale(.{ .x = x_dp, .y = cursor_y, .w = width_dp, .h = 24 }),
        .body_large,
        config.headline,
        head_ink,
        false,
    );
    cursor_y += 24;
    if (has_supp) {
        const para = content.Paragraph{
            .value = config.supporting.?,
            .role = .body_medium,
            .width = width_dp,
        };
        const avail_h = @max(20, h_dp - cursor_y - 10);
        const clip = dvui.clip(rs.rectToPhysical(.{ .x = x_dp, .y = cursor_y, .w = width_dp, .h = avail_h }));
        defer dvui.clipSet(clip);
        para.draw(rs.rectToRectScale(.{ .x = x_dp, .y = cursor_y, .w = width_dp, .h = avail_h }), sub_ink);
    }
}

pub fn listItem(src: control.Source, config: ListItem, opts: dvui.Options) bool {
    const c = theme.currentTheme().colors;
    const min_h = config.minHeight();
    const outer_opts = (dvui.Options{ .name = "List item", .expand = .horizontal }).override(opts);
    var outer_clean = outer_opts;
    outer_clean.tag = null;

    var outer: dvui.BoxWidget = undefined;
    outer.init(src, .{ .dir = .vertical }, outer_clean);
    defer outer.deinit();

    var wd = control.begin(@src(), .{ .w = 180, .h = min_h }, config.headline, .{
        .expand = .horizontal,
        .tag = opts.tag,
        .tab_index = if (config.clickable and !config.disabled) opts.tab_index else 0,
        .role = if (config.clickable) .button else .list_item,
    });
    const state = if (config.clickable) control.interact(&wd, config.disabled) else control.Interaction{};
    if (config.clickable and config.selected) {
        control.toggleNode(&wd, config.selected, config.disabled);
    }

    const rs = wd.borderRectScale();
    const ink_hex = if (config.selected) c.on_secondary_container else c.on_surface;
    if (config.selected) {
        const fill_tint = if (config.disabled)
            color(c.on_surface).opacity(layer.disabled_container)
        else
            color(c.secondary_container);
        control.fill(rs, config.radius, fill_tint);
    }
    if (config.clickable and state.opacity > 0) {
        control.fill(rs, config.radius, color(ink_hex).opacity(state.opacity));
    }
    if (config.clickable and state.focused) {
        const inward = dvui.RectScale{ .r = rs.r.insetAll(1.5 * rs.s), .s = rs.s };
        control.outline(inward, @max(0, config.radius - 1.5), 2, color(c.secondary));
    }

    const prev_alpha = if (config.disabled) dvui.alpha(layer.disabled_content) else null;
    {
        defer if (prev_alpha) |a| dvui.alphaSet(a);
        const top_align = config.resolvedLines() == 3;
        drawLeading(rs, config.leading, top_align, config.selected);

        const lead_ext = config.leading.extent();
        const text_x: f32 = if (lead_ext > 0) 16 + lead_ext + 16 else 16;
        const trail_w = config.trailing.width();
        const right_pad: f32 = if (trail_w > 0) 24 + trail_w + 16 else 24;
        const width_dp = rs.r.w / rs.s;
        const h_dp = rs.r.h / rs.s;

        drawTextColumn(rs, config, text_x, @max(0, width_dp - text_x - right_pad));

        const trail_ink = if (config.selected) c.on_secondary_container else c.on_surface_variant;
        switch (config.trailing) {
            .none => {},
            .text => |txt| {
                const ty: f32 = if (top_align) 12 else (h_dp - 16) * 0.5;
                const slot = rs.rectToRectScale(.{
                    .x = @max(text_x, width_dp - 24 - trail_w),
                    .y = ty,
                    .w = trail_w + 2,
                    .h = 16,
                });
                content.label(slot, .label_small, txt, trail_ink, false);
            },
            .icon => |glyph| {
                const ty: f32 = if (top_align) 12 else (h_dp - 24) * 0.5;
                const slot = rs.rectToRectScale(.{
                    .x = @max(text_x, width_dp - 24 - 24),
                    .y = ty,
                    .w = 24,
                    .h = 24,
                });
                control.icon(slot, glyph, color(trail_ink));
            },
        }
    }
    control.end(&wd);

    if (config.divider_below) {
        containers.divider(@src(), .{}, .{});
    }
    return state.clicked;
}

pub fn listItemBegin(
    src: control.Source,
    config: ListItem,
    trailing_reserve_dp: f32,
    opts: dvui.Options,
) ListItemFrame {
    const c = theme.currentTheme().colors;
    const min_h = config.minHeight();
    var outer_opts = (dvui.Options{ .name = "List item", .expand = .horizontal }).override(opts);
    outer_opts.tag = null;

    const outer = dvui.widgetAlloc(dvui.BoxWidget);
    outer.init(src, .{ .dir = .vertical }, outer_opts);

    const row = dvui.widgetAlloc(dvui.BoxWidget);
    row.init(@src(), .{ .dir = .horizontal }, .{
        .expand = .horizontal,
        .min_size_content = .{ .w = 200, .h = min_h },
        .tag = opts.tag,
        .role = if (config.clickable) .button else .list_item,
    });

    const wd = row.data();
    const state = if (config.clickable) control.interact(wd, config.disabled) else control.Interaction{};
    const rs = wd.borderRectScale();
    const ink_hex = if (config.selected) c.on_secondary_container else c.on_surface;

    if (config.selected) {
        const fill_tint = if (config.disabled)
            color(c.on_surface).opacity(layer.disabled_container)
        else
            color(c.secondary_container);
        control.fill(rs, config.radius, fill_tint);
    }
    if (config.clickable and state.opacity > 0) {
        control.fill(rs, config.radius, color(ink_hex).opacity(state.opacity));
    }
    if (config.clickable and state.focused) {
        const inward = dvui.RectScale{ .r = rs.r.insetAll(1.5 * rs.s), .s = rs.s };
        control.outline(inward, @max(0, config.radius - 1.5), 2, color(c.secondary));
    }

    const prev_alpha = if (config.disabled) dvui.alpha(layer.disabled_content) else null;
    const top_align = config.resolvedLines() == 3;
    drawLeading(rs, config.leading, top_align, config.selected);

    const lead_ext = config.leading.extent();
    const text_x: f32 = if (lead_ext > 0) 16 + lead_ext + 16 else 16;
    const reserve = @max(24, trailing_reserve_dp + 24);
    const width_dp = rs.r.w / rs.s;
    drawTextColumn(rs, config, text_x, @max(0, width_dp - text_x - reserve));

    _ = dvui.spacer(@src(), .{ .expand = .horizontal });
    const trailing_slot = dvui.widgetAlloc(dvui.BoxWidget);
    trailing_slot.init(@src(), .{ .dir = .horizontal }, .{
        .gravity_y = if (top_align) 0 else 0.5,
        .padding = .{ .x = 8, .w = 16, .y = if (top_align) 8 else 0 },
    });

    return .{
        .outer = outer,
        .row = row,
        .trailing_slot = trailing_slot,
        .clicked = state.clicked,
        .divider_below = config.divider_below,
        .previous_alpha = prev_alpha,
    };
}

test "listItem auto-derives 1, 2, and 3 line heights and handles clicks" {
    const Scene = struct {
        var clicks: usize = 0;

        fn frame() !dvui.App.Result {
            if (listItem(@src(), .{
                .headline = "Single line",
                .clickable = true,
            }, .{ .tag = "one" })) clicks += 1;

            _ = listItem(@src(), .{
                .headline = "Two line item",
                .supporting = "Secondary description",
                .leading = .{ .avatar_text = "AB" },
            }, .{ .tag = "two" });

            _ = listItem(@src(), .{
                .overline = "WORKSPACE",
                .headline = "Three line item",
                .supporting = "Includes both overline and supporting copy",
                .leading = .{ .shape_badge = .{ .kind = .sunny, .text = "3" } },
                .trailing = .{ .text = "Now" },
            }, .{ .tag = "three" });
            return .ok;
        }
    };

    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);

    const one = (try dvui.testing.tagGet("one")).rect;
    const two = (try dvui.testing.tagGet("two")).rect;
    const three = (try dvui.testing.tagGet("three")).rect;
    try std.testing.expectEqual(56 * two.h, 72 * one.h);
    try std.testing.expectEqual(56 * three.h, 88 * one.h);

    try dvui.testing.moveTo("one");
    try dvui.testing.click(.left);
    try dvui.testing.settle(Scene.frame);
    try std.testing.expectEqual(@as(usize, 1), Scene.clicks);
}
