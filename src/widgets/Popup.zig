const dvui = @import("dvui");
const control = @import("control.zig");
const theme = @import("../theme.zig");
const color = @import("../tokens/layer.zig").color;
const Popup = @This();

window: dvui.FloatingWidget = undefined,
parent: dvui.Id,
interactive: bool = true,

pub fn init(self: *Popup, src: control.Source, bounds: dvui.Rect, scrim: bool, opts: dvui.Options) void {
    self.initAnimated(src, bounds, scrim, true, 1, opts);
}

pub fn initAnimated(
    self: *Popup,
    src: control.Source,
    bounds: dvui.Rect,
    scrim: bool,
    interactive: bool,
    scrim_alpha: f32,
    opts: dvui.Options,
) void {
    self.* = .{
        .parent = dvui.subwindowCurrentId(),
        .interactive = interactive,
    };
    self.window.init(src, .{ .mouse_events = interactive }, opts.override(.{ .rect = bounds }));
    const wd = self.window.data();
    if (interactive) {
        // FloatingWidget normally lets outside clicks pass through. The modal must own the press before underlying widgets process events.
        const windows = &dvui.currentWindow().subwindows;
        if (windows.current()) |current| current.modal = true;
        if (dvui.firstFrame(wd.id)) dvui.focusSubwindow(wd.id, null);
    }
    if (scrim and scrim_alpha > 0.001) {
        const tint = color(theme.currentTheme().colors.scrim).opacity(0.32 * scrim_alpha);
        control.fill(dvui.windowRectScale(), 0, tint);
    }
}

pub fn dismissed(self: *Popup, dismiss_on_outside: bool) bool {
    if (!self.interactive) return false;
    const wd = self.window.data();
    if (dvui.focusedSubwindowId() != wd.id) return false;
    for (dvui.events()) |*event| {
        if (event.handled) continue;
        switch (event.evt) {
            .key => |key| {
                if (key.code != .escape or key.action != .down) continue;
            },
            .mouse => |mouse| {
                if (!dismiss_on_outside) continue;
                if (mouse.action != .press or !mouse.button.pointer()) continue;
                if (wd.rectScale().r.contains(mouse.p) or dvui.firstFrame(wd.id)) continue;
            },
            else => continue,
        }
        event.handle(@src(), wd);
        return true;
    }
    return false;
}

pub fn deinit(self: *Popup, closing: bool) void {
    if (closing) dvui.focusSubwindow(self.parent, null);
    self.window.deinit();
}

pub fn viewport(opts: dvui.Options) dvui.Rect {
    return opts.rect orelse dvui.Rect.cast(dvui.windowRect());
}
