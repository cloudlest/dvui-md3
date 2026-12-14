# Window title bar

Place `md3.titleBar` above the scroll area to keep it visible. Use `md3.topAppBar` separately for page navigation and actions. Both can appear in the same frame.

## Basic usage

Call the widget once per frame with the window's actual focus and maximize state. The application supplies the host functions and decides how to handle each request, including whether to prompt before closing.

```zig
const result = md3.titleBar(@src(), "My Application", .{
    .icon = .{ .name = "Application", .tvg = dvui.entypo.layers },
    .active = focused,
    .maximized = maximized,
    .divider = true,
}, .{});

switch (result.action) {
    .none => {},
    .minimize => minimizeWindow(),
    .maximize => maximizeWindow(),
    .restore => restoreWindow(),
    .close => requestClose(),
}
```

The default bar expands horizontally and uses 48 logical dp of height, 16 dp insets, a 24 dp application icon when supplied, and a start-aligned `.title_medium` title. The current theme supplies `surface_container`, text and state colors, and the optional `outline_variant` divider. Transitions respect `dvui.reduce_motion`.

| `md3.TitleBar` field | Effect |
| --- | --- |
| `.height`, `.background`, `.divider` | Set the height in dp, override the background with a `u24` RGB color, or draw the bottom rule. |
| `.title_alignment`, `.typography` | Choose `.start`, `.center`, or `.end` within the available title space and a Material typography role. |
| `.icon`, `.show_title` | Supply an `md3.Icon` or hide the title. The full title remains the toolbar's accessible name. |
| `.controls` | Choose `.right` or `.left`. The close button sits at the outer end. |
| `.minimize`, `.maximize`, `.restore`, `.close` | Each `md3.TitleBar.Caption` accepts `.visible`, `.disabled`, an optional `.glyph` icon, an accessible `.label` and a DVUI `.tag`. |

The middle control uses `.maximize` when restored and `.restore` when maximized. Configure both to hide or disable resizing in both states. Enabled controls participate in Tab navigation and respond to DVUI's activation binding. Set localized labels independently of the glyphs.

## Composing custom content

`md3.titleBarBegin` uses the same layout and returns a container. Reserve widths in logical dp. Open each slot at most once and close it before opening the next. Call `bar.end()` exactly once, after the last slot closes. It restores the parent and returns the same `md3.TitleBar.Result` as `md3.titleBar`.

```zig
const bar = md3.titleBarBegin(@src(), "Editor", .{
    .leading_width = 120,
    .center_width = 280,
    .trailing_width = 48,
    .minimize = .{ .visible = false },
    .close = .{ .label = "Close editor" },
}, .{});

if (bar.slots.leading.w >= 80) {
    const slot = bar.leading();
    defer slot.deinit();
    if (md3.button(@src(), "File", .{ .style = .text }, .{ .gravity_x = 0.5 })) {
        show_file_menu = true;
    }
}
if (bar.slots.center.w > 0) {
    const slot = bar.center();
    defer slot.deinit();
    dvui.labelNoFmt(@src(), "Draft", .{}, .{ .gravity_x = 0.5, .gravity_y = 0.5 });
}
if (bar.slots.trailing.w >= 48) {
    const slot = bar.trailing();
    defer slot.deinit();
    const save = md3.Icon{ .name = "Save", .tvg = dvui.entypo.save };
    if (md3.iconButton(@src(), save, .{}, .{})) saveDocument();
}
const result = bar.end();
```

Each slot is a clipped horizontal DVUI box. The leading slot precedes the application icon and title. The center slot stays as close to the bar midpoint as space permits, and the trailing slot follows it. To replace the title, set `.show_title = false` and draw your own content in a slot.

The bar reserves space for the caption controls first. They normally have 48 × 48 dp targets, 40 dp state circles and 16 dp glyphs. The title shortens at a UTF-8 code point boundary with an ellipsis. The slots shrink proportionally when their combined widths exceed the available space. Check `bar.slots` before creating widgets that need a minimum usable width. Set an unused reservation to zero to reclaim its space. At very small widths the insets collapse and the controls share the remaining width equally.

## Connecting a host window

The host owns native decorations, hit testing, resizing, movement and window lifecycle. The library draws in the client area and returns requests. For a custom frame, configure the host's decorations and resize borders as appropriate. Keep the window state in sync even when the operating system initiates a change.

### Native hit testing

Leave `.gestures` off, its default. Save the latest result by value for each window. It contains no borrowed geometry. Replace it every frame and clear it when the bar disappears. Convert the host pointer to **window-relative physical pixels** with the same origin and scale as DVUI. For a point already in DVUI logical window coordinates, use `dvui.windowRectScale().pointToPhysical(point)` during the frame.

Call `result.draggableAt(pixel_point)` in your hit test. Return the host's draggable response for a match and let DVUI receive input on the controls and slots. Give modal overlays and native resize borders precedence. The returned geometry represents the clipped bar and cannot account for windows drawn on top of it later.

`result.bounds` and `result.drag_regions.rects[0..result.drag_regions.len]` use physical pixels. Rectangles include their top and left edges and exclude the bottom and right edges. The icon, title and unused background are draggable. All visible controls, including disabled ones, and every reserved slot are excluded even if a slot is empty.

### DVUI gestures

Set `.gestures = true` when the host wants to receive drag events through DVUI. Let DVUI receive pointer events over the bar and avoid starting a second native drag for the same input. The bar captures a primary press in a draggable region. Small movements below DVUI's drag threshold remain eligible for a click.

```zig
switch (result.gesture) {
    .none => {},
    .drag_start => |motion| beginMove(motion.point, motion.delta),
    .drag_move => |motion| continueMove(motion.point, motion.delta),
    .drag_end => |motion| finishMove(motion.point, motion.delta),
    .double_click => |point| recordDoubleClick(point),
}
```

Points and deltas are physical pixels. The first delta includes movement from the press. Later deltas accumulate movement within the frame. A release takes precedence over motion in the same frame, so handle a final delta even for a drag completed in one frame. Capture continues outside the bar until release. Turning gestures off cancels capture.

Two nearby clicks from the same pointer within 500 ms produce `.double_click`. A visible, enabled resize control also yields `.maximize` or `.restore` in `result.action`. Dispatch that action once. The gesture is available for observation even when resizing is disabled.

## Optional window frame

Use `md3.WindowFrame` with any title bar or on its own. It computes the four outer corners and resize targets without drawing a widget, changing layout or calling a window system. Existing `md3.titleBar` and `md3.titleBarBegin` calls work independently.

```zig
const frame = md3.WindowFrame{ .radius = md3.shape.medium, .resize_border = 6 };
const geometry = frame.resolve(drawable_size, pixels_per_dp, window_state);
const alpha = geometry.alphaAt(pixel);
const hit = geometry.hitTest(pixel);
```

Pass the native drawable size in `dvui.Size.Physical` and the display's physical pixels per dp, excluding application zoom. Both queries take a window-relative `dvui.Point.Physical` in that same orientation. Keep a copy of the resolved geometry for host callbacks between frames.

- `.restored` uses the configured radius and resize border, defaulting to 12 dp and 6 dp. Set either to zero independently. Both clamp to half the shorter dimension.
- `.maximized` and `.fullscreen` resolve to square corners with resizing disabled. Remove the native mask in these states and restore it when the window returns to `.restored`.
- `alphaAt` returns 0–255 coverage at the pixel center for the host's alpha mask. Apply it to the whole window so scrolling content and overlays follow the same curve.
- `hitTest` returns `.outside` for transparent pixels, one of eight resize directions along the visible edge, or `.client`. Only test `draggableAt` for client hits. The host controls click-through and native resizing.

## SDL3 gallery

Run `zig build gallery` to try the native integration. Drag the title or the empty space beside it to move the window. Drag an edge or corner to resize. The gear menu changes which side holds the controls and toggles **Rounded corners** independently. The gallery starts with rounding enabled. **Close exits the gallery.**

The gallery requests a transparent window at startup and uses `SDL_SetWindowShape` to mask the finished frame. It rebuilds the mask only when the drawable size or resolved radius changes. If SDL rejects shaping, the gallery keeps square custom decorations and disables the rounding option. Visible transparency depends on desktop compositing.

[gallery.zig](../examples/gallery.zig) registers an SDL3 hit test before removing the system decorations. If either operation fails, the gallery keeps the system frame and omits the custom bar. The callback uses the last frame's geometry and converts SDL window coordinates to physical pixels independently of DVUI zoom. An open modal or a captured pointer suspends native hit testing. Maximized windows have no resize border. The desktop handles title area gestures, including double-click behavior where supported.

[Showcase.zig](../examples/Showcase.zig) draws the bar from the host's focus and maximize flags. The SDL3 host dispatches the requested action and reads the updated flags on subsequent frames. Only the headless gallery tests simulate the window state.
