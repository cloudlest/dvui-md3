const std = @import("std");
const dvui = @import("dvui");
const control = @import("control.zig");
const motion = @import("../tokens/motion.zig");

const Reveal = @This();

const RevealWidget = struct {
    wd: dvui.WidgetData,
    progress: f32,
    natural_h: f32 = 0,
    prev_clip: ?dvui.Rect.Physical = null,
    prev_alpha: ?f32 = null,
    layout: dvui.BasicLayout = .{},

    pub fn init(self: *RevealWidget, src: control.Source, id: dvui.Id, progress: f32, opts: dvui.Options) void {
        var init_opts = (dvui.Options{ .name = "Reveal", .expand = .horizontal }).override(opts);
        if (progress < 0.999) {
            if (dvui.dataGet(null, id, "md3_reveal_h", f32)) |natural_h| {
                const h = @round(natural_h * @max(progress, 0.0));
                const min_w = if (init_opts.min_size_content) |ms| ms.w else 0;
                init_opts.min_size_content = .{ .w = min_w, .h = h };
                init_opts.max_size_content = .{ .w = 10000, .h = h };
            }
        }
        self.* = .{
            .wd = dvui.WidgetData.init(src, .{}, init_opts),
            .progress = progress,
        };
        self.data().register();
        dvui.parentSet(self.widget());
        if (self.progress < 0.999) {
            self.prev_clip = dvui.clip(self.data().contentRectScale().r);
            const alpha = std.math.clamp(self.progress * 2.5, 0.0, 1.0);
            if (alpha < 0.999) {
                self.prev_alpha = dvui.alpha(alpha);
            }
        }
    }

    pub fn widget(self: *RevealWidget) dvui.Widget {
        return dvui.Widget.init(self, data, rectFor, screenRectScale, minSizeForChild);
    }

    pub fn data(self: *RevealWidget) *dvui.WidgetData {
        return self.wd.validate();
    }

    pub fn rectFor(self: *RevealWidget, id: dvui.Id, min_size: dvui.Size, e: dvui.Options.Expand, g: dvui.Options.Gravity) dvui.Rect {
        var avail = self.data().contentRect().justSize();
        // Give children their full natural height during reveal so they clip smoothly instead of squishing.
        if (self.progress < 0.999) {
            avail.h = @max(avail.h, min_size.h);
        }
        return self.layout.rectFor(avail, id, min_size, e, g);
    }

    pub fn screenRectScale(self: *RevealWidget, r: dvui.Rect) dvui.RectScale {
        return self.data().contentRectScale().rectToRectScale(r);
    }

    pub fn minSizeForChild(self: *RevealWidget, s: dvui.Size) void {
        const ms = self.layout.minSizeForChild(s);
        const padded = self.data().options.padSize(ms);
        self.natural_h = @max(self.natural_h, padded.h);
        self.data().minSizeMax(padded);
    }

    pub fn deinit(self: *RevealWidget) void {
        defer if (dvui.widgetIsAllocated(self)) dvui.widgetFree(self);
        defer self.* = undefined;
        if (self.prev_alpha) |a| dvui.alphaSet(a);
        if (self.prev_clip) |c| dvui.clipSet(c);
        if (self.natural_h > 0) {
            dvui.dataSet(null, self.data().id, "md3_reveal_h", self.natural_h);
        }
        if (self.progress < 0.999) {
            self.data().min_size.h = @round(self.natural_h * @max(self.progress, 0.0));
        }
        self.data().minSizeSetAndRefresh();
        self.data().minSizeReportToParent();
        dvui.parentReset(self.data().id, self.data().parent);
    }
};

container: *RevealWidget,
inner: *dvui.BoxWidget,
progress: f32,

pub fn begin(src: control.Source, open: bool, opts: dvui.Options) ?Reveal {
    const id = dvui.parentGet().extendId(src, opts.idExtra());
    const progress = motion.presence(id, "md3_reveal", open, motion.medium, motion.exit_duration);
    if (!open and progress <= 0.001) return null;

    const container = dvui.widgetAlloc(RevealWidget);
    container.init(src, id, progress, opts);
    const inner = dvui.box(@src(), .{}, .{ .expand = .horizontal });
    return .{
        .container = container,
        .inner = inner,
        .progress = progress,
    };
}

pub fn end(self: Reveal) void {
    self.inner.deinit();
    self.container.deinit();
}

test "reveal collapses cleanly and settles under reduced motion" {
    const Scene = struct {
        var open = false;
        var rendered = false;

        fn frame() !dvui.App.Result {
            rendered = false;
            if (Reveal.begin(@src(), open, .{})) |rev| {
                defer rev.end();
                rendered = true;
                _ = dvui.spacer(@src(), .{ .min_size_content = .{ .w = 100, .h = 60 } });
            }
            return .ok;
        }
    };

    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(!Scene.rendered);

    Scene.open = true;
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(Scene.rendered);

    Scene.open = false;
    try dvui.testing.settle(Scene.frame);
    try std.testing.expect(!Scene.rendered);
}
