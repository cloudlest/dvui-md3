const std = @import("std");
const md3 = @import("md3");
const dvui = md3.dvui;
const sdl = dvui.backend.c;
const Showcase = @import("Showcase.zig");

pub const dvui_app: dvui.App = .{
    .config = .{ .options = .{
        .size = Showcase.size,
        .transparent = true,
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
var shape: WindowShape = .{};
var hit_test: HitTest = .{};

fn init(win: *dvui.Window) !void {
    const window = win.backend.impl.window;
    if (!sdl.SDL_SetWindowHitTest(window, hitTest, &hit_test) or !sdl.SDL_SetWindowBordered(window, false)) {
        std.log.warn("Using system window decorations because SDL could not enable the custom frame ({s})", .{sdl.SDL_GetError()});
        _ = sdl.SDL_SetWindowHitTest(window, null, null);
        return;
    }
    custom_frame = true;
    shape.available = sdl.SDL_GetWindowFlags(window) & sdl.SDL_WINDOW_TRANSPARENT != 0;
}

fn deinit(win: *dvui.Window) void {
    if (custom_frame) _ = sdl.SDL_SetWindowHitTest(win.backend.impl.window, null, null);
}

const WindowShape = struct {
    available: bool = false,
    applied: ?md3.WindowFrame.Geometry = null,

    fn update(self: *WindowShape, window: *sdl.SDL_Window, geometry: md3.WindowFrame.Geometry) void {
        if (!self.available or geometry.size.w <= 0 or geometry.size.h <= 0) return;
        if (self.applied) |previous| {
            if (previous.radius == geometry.radius and std.meta.eql(previous.size, geometry.size)) return;
        } else if (geometry.radius == 0) {
            return;
        }

        apply(window, geometry) catch {
            std.log.warn("Using square window corners ({s})", .{sdl.SDL_GetError()});
            // SDL can store the mask before the platform rejects the input region.
            _ = sdl.SDL_SetWindowShape(window, null);
            self.applied = null;
            self.available = false;
            return;
        };
        self.applied = if (geometry.radius > 0) geometry else null;
    }

    fn apply(window: *sdl.SDL_Window, geometry: md3.WindowFrame.Geometry) !void {
        const surface = if (geometry.radius > 0) try mask(geometry) else null;
        defer if (surface) |pixels| sdl.SDL_DestroySurface(pixels);
        if (!sdl.SDL_SetWindowShape(window, surface)) return error.WindowShapeFailed;
    }

    fn mask(geometry: md3.WindowFrame.Geometry) !*sdl.SDL_Surface {
        const width: c_int = @intFromFloat(geometry.size.w);
        const height: c_int = @intFromFloat(geometry.size.h);
        const surface = sdl.SDL_CreateSurface(width, height, sdl.SDL_PIXELFORMAT_ARGB32) orelse return error.CreateSurfaceFailed;
        errdefer sdl.SDL_DestroySurface(surface);
        if (!sdl.SDL_FillSurfaceRect(surface, null, 0xffffffff)) return error.FillSurfaceFailed;

        const extent: c_int = @intFromFloat(@ceil(geometry.radius));
        var y: c_int = 0;
        while (y < extent) : (y += 1) {
            var x: c_int = 0;
            while (x < extent) : (x += 1) {
                const alpha = geometry.alphaAt(.{ .x = @floatFromInt(x), .y = @floatFromInt(y) });
                if (alpha == 255) break;
                for ([_]c_int{ y, height - y - 1 }) |row| {
                    for ([_]c_int{ x, width - x - 1 }) |col| {
                        if (!sdl.SDL_WriteSurfacePixel(surface, col, row, 255, 255, 255, alpha)) return error.WritePixelFailed;
                    }
                }
            }
        }
        return surface;
    }
};

// SDL can call the hit test between DVUI frames. Keep only a copy of the last completed layout.
const HitTest = struct {
    bar: ?md3.TitleBar.Result = null,
    size: dvui.Size.Natural = .{},
    scale: f32 = 1,
    geometry: md3.WindowFrame.Geometry = .{ .size = .{}, .radius = 0, .resize_border = 0 },
    rotation: dvui.backend.Rotation = .none,

    fn at(self: *const HitTest, x: f32, y: f32) sdl.SDL_HitTestResult {
        const bar = self.bar orelse return sdl.SDL_HITTEST_NORMAL;

        // Resize directions follow the native window, while the title follows the rotated content.
        switch (self.geometry.hitTest(.{ .x = x * self.scale, .y = y * self.scale })) {
            .outside => return sdl.SDL_HITTEST_NORMAL,
            .top_left => return sdl.SDL_HITTEST_RESIZE_TOPLEFT,
            .top => return sdl.SDL_HITTEST_RESIZE_TOP,
            .top_right => return sdl.SDL_HITTEST_RESIZE_TOPRIGHT,
            .right => return sdl.SDL_HITTEST_RESIZE_RIGHT,
            .bottom_right => return sdl.SDL_HITTEST_RESIZE_BOTTOMRIGHT,
            .bottom => return sdl.SDL_HITTEST_RESIZE_BOTTOM,
            .bottom_left => return sdl.SDL_HITTEST_RESIZE_BOTTOMLEFT,
            .left => return sdl.SDL_HITTEST_RESIZE_LEFT,
            .client => {},
        }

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
        .can_round = shape.available,
        .active = flags & sdl.SDL_WINDOW_INPUT_FOCUS != 0,
        .maximized = flags & sdl.SDL_WINDOW_MAXIMIZED != 0,
    };
    const bar = gallery.draw(if (custom_frame) state else null) orelse return .ok;

    // SDL window coordinates ignore DVUI zoom. Match the backend's mouse-to-pixel conversion.
    const size = backend.nativeWindowSize();
    var pixels = win.rect_pixels.size();
    if (backend.rotation.swapsAxes()) std.mem.swap(f32, &pixels.w, &pixels.h);
    const scale = if (size.w > 0) pixels.w / size.w else 1;

    var mode: md3.WindowFrame.State = if (state.maximized) .maximized else .restored;
    if (flags & sdl.SDL_WINDOW_FULLSCREEN != 0) mode = .fullscreen;
    const config = md3.WindowFrame{ .radius = if (gallery.rounded_corners) md3.shape.medium else 0 };
    var geometry = config.resolve(pixels, scale * backend.contentScale(), mode);
    shape.update(window, geometry);
    if (!shape.available) geometry.radius = 0;

    const blocked = dvui.focusedSubwindowId() != win.data().id or dvui.captureMouseGet(.left) != null;
    hit_test = .{
        .bar = if (blocked or mode == .fullscreen) null else bar,
        .size = size,
        .scale = scale,
        .geometry = geometry,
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
        .geometry = (md3.WindowFrame{ .radius = 0 }).resolve(.{ .w = 1200, .h = 800 }, scale, .restored),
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
    layout.geometry = (md3.WindowFrame{}).resolve(layout.geometry.size, scale, .restored);
    try expect(sdl.SDL_HITTEST_NORMAL, layout.at(0, 0));
    try expect(sdl.SDL_HITTEST_RESIZE_TOPLEFT, layout.at(9, 1));
    try expect(sdl.SDL_HITTEST_RESIZE_BOTTOMRIGHT, layout.at(598, 390));
    layout.geometry = (md3.WindowFrame{}).resolve(layout.geometry.size, scale, .maximized);
    try expect(sdl.SDL_HITTEST_DRAGGABLE, layout.at(2, 2));
    try expect(sdl.SDL_HITTEST_NORMAL, layout.at(599, 399));
    layout.bar = null;
    try expect(sdl.SDL_HITTEST_NORMAL, layout.at(110, 24));
}

test "gallery SDL shape matches the frame across odd sizes and fractional scales" {
    const geometry = (md3.WindowFrame{}).resolve(.{ .w = 75, .h = 55 }, 1.3, .restored);
    const surface = try WindowShape.mask(geometry);
    defer sdl.SDL_DestroySurface(surface);
    for (0..55) |y| {
        for (0..75) |x| {
            var alpha: u8 = undefined;
            const read = sdl.SDL_ReadSurfacePixel(surface, @intCast(x), @intCast(y), null, null, null, &alpha);
            try std.testing.expect(read);
            const point = dvui.Point.Physical{ .x = @floatFromInt(x), .y = @floatFromInt(y) };
            try std.testing.expectEqual(geometry.alphaAt(point), alpha);
            try std.testing.expectEqual(alpha == 0, geometry.hitTest(point) == .outside);
        }
    }
}

test "gallery SDL reuses the window mask and removes it while maximized" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    const flags = sdl.SDL_WINDOW_HIDDEN | sdl.SDL_WINDOW_TRANSPARENT;
    const window = sdl.SDL_CreateWindow("Frame", 100, 80, flags) orelse return error.CreateWindowFailed;
    defer sdl.SDL_DestroyWindow(window);
    const props = sdl.SDL_GetWindowProperties(window);
    const key = sdl.SDL_PROP_WINDOW_SHAPE_POINTER;
    var cache = WindowShape{ .available = true };
    const config = md3.WindowFrame{};
    const geometry = config.resolve(.{ .w = 100, .h = 80 }, 1, .restored);
    cache.update(window, geometry);
    const first = sdl.SDL_GetPointerProperty(props, key, null) orelse return error.MissingMask;
    cache.update(window, geometry);
    try std.testing.expect(first == sdl.SDL_GetPointerProperty(props, key, null));
    cache.update(window, config.resolve(geometry.size, 2, .restored));
    const scaled = sdl.SDL_GetPointerProperty(props, key, null) orelse return error.MissingMask;
    try std.testing.expect(first != scaled);
    cache.update(window, config.resolve(.{ .w = 120, .h = 90 }, 2, .restored));
    const resized = sdl.SDL_GetPointerProperty(props, key, null) orelse return error.MissingMask;
    try std.testing.expect(resized != scaled);
    cache.update(window, config.resolve(geometry.size, 2, .maximized));
    try std.testing.expect(sdl.SDL_GetPointerProperty(props, key, null) == null);
    cache.update(window, geometry);
    try std.testing.expect(sdl.SDL_GetPointerProperty(props, key, null) != null);
}
