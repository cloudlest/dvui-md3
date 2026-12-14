# Zig style for dvui-md3

Apply these conventions to the library, build scripts, tests, and examples.

## Make each step easy to read

- Separate logical steps with blank lines. In a widget, give setup, input handling, and drawing their own space.
- Give calculations and option structs meaningful names. Prefer `const` for values that stay fixed and `var` for values that change.
- Split nested `if`, `orelse`, and `catch` chains into explicit decisions. Extract a helper when the operation has a useful name.
- Spread complex struct literals across lines. Keep short, familiar values like a size together.

The [bookmark example](../examples/custom.zig) keeps the control lifetime visible and uses the updated selection to choose its Material treatment.

```zig
var item = design.Control.init(src, .{
    .size = .{ .w = 176, .h = 64 },
    .label = "Save for later",
    .selected = saved.*,
    .disabled = disabled,
}, opts);
defer item.deinit();

if (item.state.clicked) saved.* = !saved.*;

const tint = item.draw(.{
    .treatment = if (saved.*) .tertiary_container else .surface,
    .elevation = .one,
    .hover_elevation = .two,
    .radius = design.shape.large,
});
```

## Decide whether a comment helps

Default to no comment. Ask **what would a future reader miss if this comment disappeared?** If the code already gives the answer, omit the comment. If the code is hard to follow, try a clearer name, a smaller function, or a more precise type first.

Keep comments that explain a constraint, a trade-off, or a consequence elsewhere in the library. Useful subjects include DVUI event ordering, widget ID and data lifetimes, shared token dependencies, numerical stability, and performance choices. Cite a specific Material token or upstream algorithm when a reader needs that context to understand the decision.

In the [text field](../src/widgets/text_field.zig), the reason for the editor bounds depends on how DVUI scrolls its contents.

```zig
// TextEntry scrolls its padding with the text. Keep icon slots outside that viewport and leave room inside for the caret.
```

In the [HCT solver](../src/color/Hct.zig), the precision of the output explains when the search can stop.

```zig
// Bisect at half-integer sRGB boundaries. Further refinement within one quantization cell cannot change the output byte.
```

## Keep comments useful over time

- State cause and effect in plain technical language. Match the comment density of the surrounding file and preserve accurate comments during refactors.
- Omit narration, commented-out code, and `///` documentation that repeats a name or signature. Use documentation comments for caller obligations such as ownership and lifetime.
- Keep prompts, status reports, bug history, and commit notes out of the source. Describe the constraint that still matters.
- Avoid time hedges such as “currently” and “today” and undated timings or counts. Use dated measurements, specification constants, or explicit tolerances when they explain a decision.
- Let longer comments run to roughly 140 characters before wrapping. Start a new line earlier for a distinct point or paragraph. Avoid hard wrapping at 72 or 80 columns.
- Never use em dashes or semicolons in Zig comments. Use separate sentences or connect ideas with words such as “because” and “while”.

## Before committing

Run `zig fmt --check src examples build.zig build.zig.zon` and `zig build test`. For widget or visual changes, run `zig build snapshots` and inspect every generated PNG in `snapshots/images/`. Check layout, focus rings, state layers, and contrast across the rendered themes.

Keep each commit focused on one change. Use a Conventional Commit subject such as `fix(fields): keep scrolling text between icon slots`.
