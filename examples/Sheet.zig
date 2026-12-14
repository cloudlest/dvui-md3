const std = @import("std");
const md3 = @import("md3");
const dvui = md3.dvui;
const Sheet = @This();

pub const ThemeCase = enum {
    light,
    dark,
    teal,
    high,

    pub fn theme(self: ThemeCase) md3.Theme {
        return switch (self) {
            .light => .baseline(false),
            .dark => .baseline(true),
            .teal => .fromSeed(0x008675, false, .standard),
            .high => .fromSeed(0x9e275c, true, .high),
        };
    }
};

pub const themes = [_]ThemeCase{ .light, .dark, .teal, .high };
pub const State = enum { idle, hovered, pressed, focused, disabled };
pub const states = [_]State{ .idle, .hovered, .pressed, .focused, .disabled };
pub const Cell = struct {
    texture: dvui.Texture,
    x: f32,
    y: f32,
};

cells: std.ArrayList(Cell) = .empty,

pub fn deinit(self: *Sheet) void {
    for (self.cells.items) |cell| dvui.textureDestroyLater(cell.texture);
    self.cells.deinit(std.testing.allocator);
}

pub fn background() void {
    // SDL offscreen has no system cursors. Reserve the default before controls request one.
    dvui.cursorSet(.arrow);
    const tint = md3.layer.color(md3.currentTheme().colors.surface);
    dvui.windowRectPixels().fill(.{}, .{ .color = .{ .color = tint } });
}

fn empty() !dvui.App.Result {
    return .ok;
}

pub fn interact(frame: dvui.App.frameFunction, tag: []const u8, state: State) !void {
    const window = dvui.currentWindow();
    dvui.focusWidget(null, null, null);
    // DVUI normally resumes tab navigation near the last click. Each sample starts a fresh traversal.
    if (window.subwindows.focused()) |sw| sw.kb_restart_widget_id = null;
    _ = try window.addEventMouseMotion(.{ .pt = .{ .x = -10, .y = -10 } });
    try dvui.testing.settle(frame);
    switch (state) {
        .idle, .disabled => {},
        .focused => try dvui.testing.pressKey(.tab, .none),
        .hovered, .pressed => {
            try dvui.testing.moveTo(tag);
            if (state == .pressed) _ = try window.addEventMouseButton(.left, .press);
        },
    }
    try dvui.testing.settle(frame);
    if (state == .focused) try dvui.testing.expectFocused(tag);
    if (state == .pressed) {
        const target = try dvui.testing.tagGet(tag);
        if (!dvui.captured(target.id)) {
            // TextEntry keeps focus while its nested TextLayout captures the pointer for selection.
            try dvui.testing.expectFocused(tag);
            const captured_pointer = dvui.captureMouseGet(.left) orelse return error.MissingCapture;
            try std.testing.expect(captured_pointer.rect.contains(target.rect.center()));
        }
    }
}

pub fn capture(self: *Sheet, frame: dvui.App.frameFunction, rect: dvui.Rect.Physical, x: f32, y: f32) !void {
    // Each cell records a real frame with its own focus and capture. Retain the texture across frames until snapshot renders the whole sheet.
    var picture = dvui.Picture.start(rect) orelse return error.NoTarget;
    _ = try frame();
    dvui.currentWindow().endRendering(.{});
    picture.stop();
    const texture = try dvui.textureFromTarget(picture.texture);
    try self.cells.append(std.testing.allocator, .{ .texture = texture, .x = x, .y = y });
    _ = try dvui.testing.step(empty);
}

pub fn record(self: *Sheet, frame: dvui.App.frameFunction, state: State, rect: dvui.Rect.Physical, x: f32, y: f32) !void {
    try interact(frame, "target", state);
    try self.capture(frame, rect, x, y);
    if (state == .pressed) {
        const before = dvui.focusedSubwindowId();
        _ = try dvui.currentWindow().addEventMouseButton(.left, .release);
        try dvui.testing.settle(frame);
        if (dvui.focusedSubwindowId() != before) {
            try dvui.testing.pressKey(.escape, .none);
            try dvui.testing.settle(frame);
        }
    }
}

pub fn draw(self: *Sheet) !void {
    background();
    for (self.cells.items) |cell| {
        const rect = dvui.Rect.Physical{
            .x = cell.x,
            .y = cell.y,
            .w = @floatFromInt(cell.texture.width),
            .h = @floatFromInt(cell.texture.height),
        };
        try dvui.renderTexture(cell.texture, .{ .r = rect }, .{});
    }
}

pub fn header(width: f32) void {
    for (states, 0..) |state, i| {
        const x = @as(f32, @floatFromInt(i)) * width;
        const centered = dvui.LabelWidget.InitOptions{ .align_x = 0.5, .align_y = 0.5 };
        dvui.labelNoFmt(@src(), @tagName(state), centered, .{
            .id_extra = i,
            .font = md3.typography.Role.label_medium.font(),
            .rect = .{ .x = x, .w = width, .h = 32 },
        });
    }
}

pub fn grid(comptime name: []const u8, comptime Sample: type, width: f32, height: f32) !void {
    const Grid = struct {
        var sheet: Sheet = .{};
        var index: usize = 0;
        var cell_id: usize = 0;
        var disabled: bool = false;
        var column_width: f32 = 0;

        fn sample() !dvui.App.Result {
            background();
            const opts = dvui.Options{ .tag = "target", .id_extra = cell_id, .gravity_x = 0.5, .gravity_y = 0.5 };
            Sample.draw(index, disabled, opts);
            return .ok;
        }

        fn compose() !dvui.App.Result {
            try sheet.draw();
            header(column_width);
            return .ok;
        }
    };
    Grid.column_width = width;
    const size = dvui.Size{ .w = width * states.len, .h = 32 + height * Sample.count };
    var t = try dvui.testing.init(.{ .window_size = size });
    defer t.deinit();
    const rect = dvui.Rect.Physical{ .x = (size.w - width) / 2, .y = (size.h - height) / 2, .w = width, .h = height };
    inline for (themes) |preset| {
        md3.setTheme(preset.theme());
        Grid.sheet = .{};
        defer Grid.sheet.deinit();
        for (0..Sample.count) |i| {
            Grid.index = i;
            const y = 32 + @as(f32, @floatFromInt(i)) * height;
            for (states, 0..) |state, j| {
                Grid.disabled = state == .disabled;
                Grid.cell_id += 1;
                const x = @as(f32, @floatFromInt(j)) * width;
                try Grid.sheet.record(Grid.sample, state, rect, x, y);
            }
        }
        try t.snapshot(@src(), Grid.compose, .{ .path = name ++ "-" ++ @tagName(preset) });
    }
}
