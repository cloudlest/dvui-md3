pub const dvui = @import("dvui");
pub const space = @import("color/space.zig");
pub const Cam16 = @import("color/Cam16.zig");
pub const Hct = @import("color/Hct.zig");
pub const TonalPalette = @import("color/TonalPalette.zig");
pub const DislikeAnalyzer = @import("color/DislikeAnalyzer.zig");
pub const Contrast = @import("color/Contrast.zig");

pub const ColorScheme = @import("color/ColorScheme.zig");
pub const DynamicScheme = @import("color/DynamicScheme.zig");

test {
    _ = DynamicScheme;
    _ = TonalPalette;
    _ = DislikeAnalyzer;
    _ = Contrast;
}

test "headless DVUI window" {
    var t = try dvui.testing.init(.{});
    defer t.deinit();
    try @import("std").testing.expect(t.window == dvui.currentWindow());
}

pub const Theme = @import("theme.zig").Theme;
pub const currentTheme = @import("theme.zig").currentTheme;
pub const setTheme = @import("theme.zig").setTheme;
pub const layer = @import("tokens/layer.zig");
pub const typography = @import("tokens/typography.zig");
pub const shape = @import("tokens/shape.zig");
pub const shapes = @import("tokens/shapes.zig");
pub const Elevation = @import("tokens/elevation.zig").Level;
pub const motion = @import("tokens/motion.zig");

test {
    _ = Theme;
    _ = typography;
    _ = shapes;
    _ = motion;
}

const actions = @import("widgets/actions.zig");
pub const Icon = @import("widgets/control.zig").Icon;
pub const Button = actions.Button;
pub const IconButton = actions.IconButton;
pub const Fab = actions.Fab;
pub const button = actions.button;
pub const iconButton = actions.iconButton;
pub const fab = actions.fab;
pub const extendedFab = actions.extendedFab;

const split_buttons = @import("widgets/split_button.zig");
pub const SplitButton = split_buttons.SplitButton;
pub const splitButton = split_buttons.splitButton;

test {
    _ = @import("widgets/control.zig");
    _ = actions;
    _ = split_buttons;
}

const containers = @import("widgets/containers.zig");
pub const Surface = containers.Surface;
pub const Card = containers.Card;
pub const Divider = containers.Divider;
pub const surface = containers.surface;
pub const card = containers.card;
pub const divider = containers.divider;
pub const Reveal = @import("widgets/Reveal.zig");

const lists = @import("widgets/list.zig");
pub const ListItem = lists.ListItem;
pub const ListItemFrame = lists.ListItemFrame;
pub const listItem = lists.listItem;
pub const listItemBegin = lists.listItemBegin;

const sheets = @import("widgets/sheets.zig");
pub const BottomSheet = sheets.BottomSheet;
pub const BottomSheetFrame = sheets.BottomSheetFrame;
pub const SideSheet = sheets.SideSheet;
pub const SideSheetFrame = sheets.SideSheetFrame;
pub const bottomSheetBegin = sheets.bottomSheetBegin;
pub const sideSheetBegin = sheets.sideSheetBegin;

test {
    _ = containers;
    _ = Reveal;
    _ = lists;
    _ = sheets;
}

const selection = @import("widgets/selection.zig");
pub const CheckState = selection.CheckState;
pub const Checkbox = selection.Checkbox;
pub const RadioButton = selection.RadioButton;
pub const Switch = selection.Switch;
pub const checkbox = selection.checkbox;
pub const radioButton = selection.radioButton;
pub const switchButton = selection.switchButton;

test {
    _ = selection;
}

const sliders = @import("widgets/slider.zig");
pub const Slider = sliders.Slider;
pub const slider = sliders.slider;

test {
    _ = sliders;
}

const chips = @import("widgets/chips.zig");
pub const Chip = chips.Chip;
pub const ChipOption = chips.ChipOption;
pub const ChipChooser = chips.ChipChooser;
pub const chip = chips.chip;
pub const chipChooser = chips.chipChooser;

test {
    _ = chips;
}

const connected = @import("widgets/connected_buttons.zig");
pub const ConnectedItem = connected.ConnectedItem;
pub const ConnectedButtons = connected.ConnectedButtons;
pub const connectedButtons = connected.connectedButtons;

test {
    _ = connected;
}

const fields = @import("widgets/text_field.zig");
pub const TextField = fields.TextField;
pub const TextFieldMultiline = fields.TextFieldMultiline;
pub const textField = fields.textField;
pub const textFieldMultiline = fields.textFieldMultiline;

const search_bars = @import("widgets/search_bar.zig");
pub const SearchBar = search_bars.SearchBar;
pub const searchBar = search_bars.searchBar;

const date_pickers = @import("widgets/date_picker.zig");
pub const Date = date_pickers.Date;
pub const DateField = date_pickers.DateField;
pub const DatePickerDocked = date_pickers.DatePickerDocked;
pub const dateField = date_pickers.dateField;
pub const datePickerDocked = date_pickers.datePickerDocked;

const time_pickers = @import("widgets/time_picker.zig");
pub const Time = time_pickers.Time;
pub const TimePickerDial = time_pickers.TimePickerDial;
pub const timePickerDial = time_pickers.timePickerDial;

test {
    _ = fields;
    _ = search_bars;
    _ = date_pickers;
    _ = time_pickers;
}

const indicators = @import("widgets/indicators.zig");
pub const WavyLinearProgress = indicators.WavyLinearProgress;
pub const LoadingIndicator = indicators.LoadingIndicator;
pub const DecorativeShape = indicators.DecorativeShape;
pub const badge = indicators.badge;
pub const linearProgress = indicators.linearProgress;
pub const wavyLinearProgress = indicators.wavyLinearProgress;
pub const circularProgress = indicators.circularProgress;
pub const loadingIndicator = indicators.loadingIndicator;
pub const decorativeShape = indicators.decorativeShape;

test {
    _ = indicators;
}

const navigation = @import("widgets/navigation.zig");
pub const Destination = navigation.Destination;
pub const Tabs = navigation.Tabs;
pub const VariableTabs = navigation.VariableTabs;
pub const NavCmlx = navigation.NavCmlx;
pub const tabs = navigation.tabs;
pub const variableTabs = navigation.variableTabs;
pub const navCmlx = navigation.navCmlx;

test {
    _ = navigation;
}

pub const Navigation = navigation.Navigation;
pub const navigationBar = navigation.navigationBar;
pub const navigationRail = navigation.navigationRail;
pub const navigationDrawer = navigation.navigationDrawer;

pub const IconAction = @import("widgets/content.zig").IconAction;
const app_bar = @import("widgets/app_bar.zig");
pub const TopAppBar = app_bar.TopAppBar;
pub const topAppBar = app_bar.topAppBar;

test {
    _ = app_bar;
}

pub const TextAction = @import("widgets/content.zig").TextAction;
const dialogs = @import("widgets/dialog.zig");
pub const Dialog = dialogs.Dialog;
pub const CustomDialog = dialogs.CustomDialog;
pub const DialogFrame = dialogs.DialogFrame;
pub const dialog = dialogs.dialog;
pub const dialogBegin = dialogs.dialogBegin;

test {
    _ = dialogs;
}

pub const design = @import("design.zig");

test {
    _ = design;
}

const menus = @import("widgets/menu.zig");
pub const MenuItem = menus.MenuItem;
pub const Menu = menus.Menu;
pub const Dropdown = menus.Dropdown;
pub const menu = menus.menu;
pub const dropdown = menus.dropdown;

test {
    _ = menus;
}

const snackbars = @import("widgets/snackbar.zig");
pub const Snackbar = snackbars.Snackbar;
pub const snackbar = snackbars.snackbar;

test {
    _ = snackbars;
}

const tooltips = @import("widgets/tooltip.zig");
pub const Tooltip = tooltips.Tooltip;
pub const tooltip = tooltips.tooltip;

test {
    _ = tooltips;
}

const title_bar = @import("widgets/title_bar.zig");
pub const WindowFrame = @import("widgets/WindowFrame.zig");
pub const TitleBar = title_bar.TitleBar;
pub const titleBar = title_bar.titleBar;
pub const titleBarBegin = title_bar.titleBarBegin;

test {
    _ = WindowFrame;
    _ = title_bar;
}
