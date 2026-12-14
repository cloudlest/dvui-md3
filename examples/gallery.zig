const std = @import("std");
const md3 = @import("md3");
const dvui = md3.dvui;
const sdl = dvui.backend.c;
const Showcase = @import("Showcase.zig");

pub const dvui_app: dvui.App = .{
    .config = .{ .options = .{
        .size = Showcase.size,
        .title = "Material 3 for DVUI",
        .app = "dvui-md3",
        .org = "dvui-md3",
    } },
    .initFn = init,
    .deinitFn = deinit,
    .frameFn = frame,
};
pub const main = dvui.App.main;
pub const panic = dvui.App.panic;

var gallery: Showcase = .{};
var custom_frame = false;
var hit_test: HitTest = .{};

fn init(win: *dvui.Window) !void {
    const window = win.backend.impl.window;
    if (!sdl.SDL_SetWindowHitTest(window, hitTest, &hit_test) or !sdl.SDL_SetWindowBordered(window, false)) {
        std.log.warn("Using system window decorations because SDL could not enable the custom frame ({s})", .{sdl.SDL_GetError()});
        _ = sdl.SDL_SetWindowHitTest(window, null, null);
        return;
    }
    custom_frame = true;
}

fn deinit(win: *dvui.Window) void {
    if (custom_frame) _ = sdl.SDL_SetWindowHitTest(win.backend.impl.window, null, null);
}

// SDL can call the hit test between DVUI frames. Keep only a copy of the last completed layout.
const HitTest = struct {
    bar: ?md3.TitleBar.Result = null,
    size: dvui.Size.Natural = .{},
    scale: f32 = 1,
    border: f32 = 0,
    rotation: dvui.backend.Rotation = .none,

    fn at(self: *const HitTest, x: f32, y: f32) sdl.SDL_HitTestResult {
        const bar = self.bar orelse return sdl.SDL_HITTEST_NORMAL;
        if (x < 0 or y < 0 or x >= self.size.w or y >= self.size.h) return sdl.SDL_HITTEST_NORMAL;
        const left = x < self.border;
        const right = x >= self.size.w - self.border;
        if (y < self.border) {
            if (left) return sdl.SDL_HITTEST_RESIZE_TOPLEFT;
            if (right) return sdl.SDL_HITTEST_RESIZE_TOPRIGHT;
            return sdl.SDL_HITTEST_RESIZE_TOP;
        }
        if (y >= self.size.h - self.border) {
            if (left) return sdl.SDL_HITTEST_RESIZE_BOTTOMLEFT;
            if (right) return sdl.SDL_HITTEST_RESIZE_BOTTOMRIGHT;
            return sdl.SDL_HITTEST_RESIZE_BOTTOM;
        }
        if (left) return sdl.SDL_HITTEST_RESIZE_LEFT;
        if (right) return sdl.SDL_HITTEST_RESIZE_RIGHT;

        const px, const py = self.rotation.mapPoint(x, y, self.size.w, self.size.h);
        const point = dvui.Point.Physical{ .x = px * self.scale, .y = py * self.scale };
        return if (bar.draggableAt(point)) sdl.SDL_HITTEST_DRAGGABLE else sdl.SDL_HITTEST_NORMAL;
    }
};

fn hitTest(_: ?*sdl.SDL_Window, point: [*c]const sdl.SDL_Point, data: ?*anyopaque) callconv(.c) sdl.SDL_HitTestResult {
    const layout: *const HitTest = @ptrCast(@alignCast(data.?));
    return layout.at(@floatFromInt(point.*.x), @floatFromInt(point.*.y));
}

pub fn frame() !dvui.App.Result {
    const win = dvui.currentWindow();
    const backend = win.backend.impl;
    const window = backend.window;
    const flags = sdl.SDL_GetWindowFlags(window);
    const state = Showcase.WindowState{
        .active = flags & sdl.SDL_WINDOW_INPUT_FOCUS != 0,
        .maximized = flags & sdl.SDL_WINDOW_MAXIMIZED != 0,
    };
    const bar = gallery.draw(if (custom_frame) state else null) orelse return .ok;

    // SDL window coordinates ignore DVUI zoom. Match the backend's mouse-to-pixel conversion.
    const size = backend.nativeWindowSize();
    const width = if (backend.rotation.swapsAxes()) size.h else size.w;
    const scale = if (width > 0) win.rect_pixels.w / width else 1;
    const blocked = dvui.focusedSubwindowId() != win.data().id or dvui.captureMouseGet(.left) != null;
    const fullscreen = flags & sdl.SDL_WINDOW_FULLSCREEN != 0;
    hit_test = .{
        .bar = if (blocked or fullscreen) null else bar,
        .size = size,
        .scale = scale,
        .border = if (state.maximized) 0 else 6 * backend.contentScale(),
        .rotation = backend.rotation,
    };

    const success = switch (bar.action) {
        .none => return .ok,
        .close => return .close,
        .minimize => sdl.SDL_MinimizeWindow(window),
        .maximize => sdl.SDL_MaximizeWindow(window),
        .restore => sdl.SDL_RestoreWindow(window),
    };
    if (!success) std.log.warn("Window {s} failed ({s})", .{ @tagName(bar.action), sdl.SDL_GetError() });
    return .ok;
}

test "gallery SDL hit testing converts window coordinates and prioritizes resize borders" {
    const expect = struct {
        fn hit(expected: sdl.SDL_HitTestResult, actual: sdl.SDL_HitTestResult) !void {
            try std.testing.expectEqual(expected, actual);
        }
    }.hit;
    const scale = 2;
    const bounds = dvui.Rect.Physical{ .w = 1200, .h = 96 };
    var bar = md3.TitleBar.Result{ .bounds = bounds };
    bar.drag_regions.rects[0] = .{ .w = 784, .h = bounds.h };
    bar.drag_regions.len = 1;
    var layout = HitTest{
        .size = .{ .w = 600, .h = 400 },
        .scale = scale,
        .border = 6,
        .bar = bar,
    };
    const point = sdl.SDL_Point{ .x = 391, .y = 24 };
    try expect(sdl.SDL_HITTEST_DRAGGABLE, hitTest(null, &point, &layout));
    try expect(sdl.SDL_HITTEST_NORMAL, layout.at(392, 24));
    try expect(sdl.SDL_HITTEST_NORMAL, layout.at(100, 48));
    try expect(sdl.SDL_HITTEST_NORMAL, layout.at(-1, 0));
    try expect(sdl.SDL_HITTEST_RESIZE_TOPLEFT, layout.at(2, 2));
    try expect(sdl.SDL_HITTEST_RESIZE_TOP, layout.at(160, 2));
    try expect(sdl.SDL_HITTEST_RESIZE_TOPRIGHT, layout.at(599, 2));
    try expect(sdl.SDL_HITTEST_RESIZE_RIGHT, layout.at(599, 180));
    try expect(sdl.SDL_HITTEST_RESIZE_BOTTOMRIGHT, layout.at(599, 399));
    try expect(sdl.SDL_HITTEST_RESIZE_BOTTOM, layout.at(160, 399));
    try expect(sdl.SDL_HITTEST_RESIZE_BOTTOMLEFT, layout.at(2, 399));
    try expect(sdl.SDL_HITTEST_RESIZE_LEFT, layout.at(2, 180));
    layout.border = 0;
    try expect(sdl.SDL_HITTEST_DRAGGABLE, layout.at(2, 2));
    try expect(sdl.SDL_HITTEST_NORMAL, layout.at(599, 399));
    layout.bar = null;
    try expect(sdl.SDL_HITTEST_NORMAL, layout.at(110, 24));
}
