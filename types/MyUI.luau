--!strict
--[[
    MyUI · 公开类型定义（不参与打包，给编辑器和用户查 API 用）

    用法（编辑器里）：
        local Types = require("path.to.types.MyUI")
        local cfg: Types.ToggleConfig = { Name = "a.b", Text = "Enabled" }
]]

export type Color = Color3

export type WindowConfig = {
	Title: string?,
	Name: string?,
	Size: UDim2?,
	Position: UDim2?,
	DisplayOrder: number?,
	MinimizeKey: Enum.KeyCode?,
}

export type TabConfig = {
	Name: string?,
}

export type ToggleConfig = {
	Name: string?,
	Text: string?,
	Default: boolean?,
	Callback: ((value: boolean) -> ())?,
}

export type SliderConfig = {
	Name: string?,
	Text: string?,
	Min: number?,
	Max: number?,
	Default: number?,
	Rounding: number?,
	Callback: ((value: number) -> ())?,
}

export type DropdownConfig = {
	Name: string?,
	Text: string?,
	Values: { any },
	Default: any?,
	Multi: boolean?,
	Searchable: boolean?,
	AllowNull: boolean?,
	KeepOpen: boolean?,
	Displayer: ((value: any) -> string)?,
	Callback: ((value: any) -> ())?,
}

export type InputConfig = {
	Name: string?,
	Text: string?,
	Default: string?,
	Placeholder: string?,
	Numeric: boolean?,
	MaxLength: number?,
	Finished: boolean?,
	Callback: ((value: string) -> ())?,
}

export type KeybindConfig = {
	Name: string?,
	Text: string?,
	Default: string?,
	Mode: "Toggle" | "Hold" | "Always"?,
	Callback: ((state: boolean) -> ())?,
	ChangedCallback: ((key: string) -> ())?,
}

export type ColorpickerConfig = {
	Name: string?,
	Text: string?,
	Default: Color3?,
	DefaultAlpha: number?,
	Callback: ((color: Color3, alpha: number) -> ())?,
}

export type ButtonConfig = {
	Text: string?,
	Small: boolean?,
	AutoSize: boolean?,
	Width: number?,
	Height: number?,
	Callback: (() -> ())?,
}

export type DragConfig = {
	Name: string?,
	Text: string?,
	Min: number?,
	Max: number?,
	Increment: number?,
	Rounding: number?,
	Width: number?,
	Default: number?,
	Callback: ((value: number) -> ())?,
}

export type VectorConfig = {
	Name: string?,
	Text: string?,
	Min: number?,
	Max: number?,
	Increment: number?,
	Rounding: number?,
	FieldWidth: number?,
	Default: Vector2 | Vector3?,
	Callback: ((value: Vector2 | Vector3) -> ())?,
}

export type RadioConfig = {
	Name: string?,
	Text: string?,
	Options: { any },
	Default: any?,
	Callback: ((value: any) -> ())?,
}

export type SelectableConfig = {
	Name: string?,
	Text: string?,
	Value: any?,
	Default: any?,
	Callback: ((value: any) -> ())?,
}

export type ProgressBarConfig = {
	Name: string?,
	Text: string?,
	Value: number?,
	Default: number?,
	Height: number?,
}

export type ImageButtonConfig = {
	Image: string?,
	Text: string?,
	Width: number?,
	Height: number?,
	IconSize: number?,
	Inline: boolean?,
	Callback: (() -> ())?,
}

export type Toggle = {
	GetValue: (self: Toggle) -> boolean,
	SetValue: (self: Toggle, value: boolean) -> (),
	OnChanged: (self: Toggle, callback: (value: boolean) -> ()) -> (() -> ()),
	GetKey: (self: Toggle) -> string,
	Destroy: (self: Toggle) -> (),
}

export type Slider = {
	GetValue: (self: Slider) -> number,
	SetValue: (self: Slider, value: number) -> (),
	OnChanged: (self: Slider, callback: (value: number) -> ()) -> (() -> ()),
	GetKey: (self: Slider) -> string,
	Destroy: (self: Slider) -> (),
}

export type Dropdown = {
	Open: (self: Dropdown) -> (),
	Close: (self: Dropdown) -> (),
	SetValue: (self: Dropdown, value: any) -> (),
	GetValue: (self: Dropdown) -> any,
	SetValues: (self: Dropdown, values: { any }) -> (),
	OnChanged: (self: Dropdown, callback: (value: any) -> ()) -> (() -> ()),
	GetKey: (self: Dropdown) -> string,
	Destroy: (self: Dropdown) -> (),
}

export type Input = {
	GetValue: (self: Input) -> string,
	SetValue: (self: Input, value: string) -> (),
	OnChanged: (self: Input, callback: (value: string) -> ()) -> (() -> ()),
	GetKey: (self: Input) -> string,
	Destroy: (self: Input) -> (),
}

export type Keybind = {
	GetValue: (self: Keybind) -> string,
	SetValue: (self: Keybind, value: string) -> (),
	GetState: (self: Keybind) -> boolean,
	OnChanged: (self: Keybind, callback: (value: string) -> ()) -> (() -> ()),
	OnClick: (self: Keybind, callback: (state: boolean) -> ()) -> (),
	GetKey: (self: Keybind) -> string,
	Destroy: (self: Keybind) -> (),
}

export type Colorpicker = {
	GetValue: (self: Colorpicker) -> Color3,
	SetValue: (self: Colorpicker, value: Color3, alpha: number?) -> (),
	GetAlpha: (self: Colorpicker) -> number,
	SetAlpha: (self: Colorpicker, alpha: number) -> (),
	OnChanged: (self: Colorpicker, callback: (value: Color3, alpha: number) -> ()) -> (() -> ()),
	Open: (self: Colorpicker) -> (),
	Close: (self: Colorpicker) -> (),
	GetKey: (self: Colorpicker) -> string,
	Destroy: (self: Colorpicker) -> (),
}

export type Drag = {
	GetValue: (self: Drag) -> number,
	SetValue: (self: Drag, value: number) -> (),
	BeginEdit: (self: Drag) -> (),
	OnChanged: (self: Drag, callback: (value: number) -> ()) -> (() -> ()),
	GetKey: (self: Drag) -> string,
	Destroy: (self: Drag) -> (),
}

export type Vector = {
	GetValue: (self: Vector) -> Vector2 | Vector3,
	SetValue: (self: Vector, value: Vector2 | Vector3) -> (),
	GetComponent: (self: Vector, index: number) -> number,
	OnChanged: (self: Vector, callback: (value: Vector2 | Vector3) -> ()) -> (() -> ()),
	GetKey: (self: Vector) -> string,
	Destroy: (self: Vector) -> (),
}

export type Radio = {
	GetValue: (self: Radio) -> any,
	SetValue: (self: Radio, value: any) -> (),
	OnChanged: (self: Radio, callback: (value: any) -> ()) -> (() -> ()),
	GetKey: (self: Radio) -> string,
	Destroy: (self: Radio) -> (),
}

export type Selectable = {
	IsSelected: (self: Selectable) -> boolean,
	SetSelected: (self: Selectable, selected: boolean) -> (),
	GetValue: (self: Selectable) -> any,
	GetKey: (self: Selectable) -> string,
	Destroy: (self: Selectable) -> (),
}

export type ProgressBar = {
	SetProgress: (self: ProgressBar, value: number) -> (),
	GetProgress: (self: ProgressBar) -> number,
	SetValue: (self: ProgressBar, value: number) -> (),
	GetValue: (self: ProgressBar) -> number,
	SetText: (self: ProgressBar, text: string) -> (),
	Destroy: (self: ProgressBar) -> (),
}

export type Row = {
	Button: (self: Row, config: ButtonConfig) -> { Frame: Instance },
	SmallButton: (self: Row, config: ButtonConfig) -> { Frame: Instance },
	ImageButton: (self: Row, config: ImageButtonConfig) -> { Frame: Instance },
}

export type Section = {
	Toggle: (self: Section, config: ToggleConfig) -> Toggle,
	Slider: (self: Section, config: SliderConfig) -> Slider,
	Dropdown: (self: Section, config: DropdownConfig) -> Dropdown,
	Input: (self: Section, config: InputConfig) -> Input,
	Keybind: (self: Section, config: KeybindConfig) -> Keybind,
	Colorpicker: (self: Section, config: ColorpickerConfig) -> Colorpicker,
	Button: (self: Section, config: ButtonConfig) -> { Frame: Instance },
	Drag: (self: Section, config: DragConfig) -> Drag,
	Vector2: (self: Section, config: VectorConfig) -> Vector,
	Vector3: (self: Section, config: VectorConfig) -> Vector,
	Radio: (self: Section, config: RadioConfig) -> Radio,
	Selectable: (self: Section, config: SelectableConfig) -> Selectable,
	ProgressBar: (self: Section, config: ProgressBarConfig) -> ProgressBar,
	SeparatorText: (self: Section, text: string | { Text: string }) -> { Frame: Instance },
	SmallButton: (self: Section, config: ButtonConfig) -> { Frame: Instance },
	ImageButton: (self: Section, config: ImageButtonConfig) -> { Frame: Instance },
	Histogram: (self: Section, config: { [string]: any }) -> { Frame: Instance },
	Indent: (self: Section, amount: number?) -> Section,
	Row: (self: Section, config: { Justify: string? }?) -> Row,
}

export type Tab = {
	Section: (self: Tab, title: string?) -> Section,
	Toggle: (self: Tab, config: ToggleConfig) -> Toggle,
	Slider: (self: Tab, config: SliderConfig) -> Slider,
	Dropdown: (self: Tab, config: DropdownConfig) -> Dropdown,
	Input: (self: Tab, config: InputConfig) -> Input,
	Keybind: (self: Tab, config: KeybindConfig) -> Keybind,
	Colorpicker: (self: Tab, config: ColorpickerConfig) -> Colorpicker,
}

export type Window = {
	Tab: (self: Window, config: TabConfig) -> Tab,
	SelectTab: (self: Window, tab: Tab) -> (),
	Minimize: (self: Window) -> boolean,
	SetFocused: (self: Window, focused: boolean) -> (),
	Destroy: (self: Window) -> (),
}

export type SaveManager = {
	SetFolder: (self: SaveManager, folder: string) -> SaveManager,
	Save: (self: SaveManager, name: string) -> (boolean, string?),
	Load: (self: SaveManager, name: string) -> (boolean, string?),
	Delete: (self: SaveManager, name: string) -> (boolean, string?),
	List: (self: SaveManager) -> { string },
	SetAutoload: (self: SaveManager, name: string) -> boolean,
	LoadAutoload: (self: SaveManager) -> (boolean, string?),
	BuildSection: (self: SaveManager, tab: Tab) -> Section,
}

export type Library = {
	Version: string,
	Theme: { [string]: any },
	Tokens: { [string]: any },
	State: {
		Get: (self: any, key: string) -> any,
		Set: (self: any, key: string, value: any, silent: boolean?) -> any,
		Define: (self: any, key: string, config: { [string]: any }) -> any,
		On: (self: any, key: string, callback: (value: any, old: any) -> ()) -> (() -> ()),
		OnAny: (self: any, callback: (key: string, value: any) -> ()) -> (() -> ()),
		Snapshot: (self: any) -> { [string]: any },
		Restore: (self: any, values: { [string]: any }) -> (),
	},
	Options: { [string]: any },
	Windows: { any },
	SaveManager: SaveManager,

	Window: (self: Library, config: WindowConfig) -> Window,
	CreateWindow: (self: Library, config: WindowConfig) -> Window,
	Destroy: (self: Library) -> (),
	SafeCallback: (self: Library, callback: (...any) -> (), ...any) -> (),
	SetTheme: (self: Library, name: string) -> (boolean, string?),
	RegisterTheme: (self: Library, name: string, palette: { [string]: any }) -> (boolean, string?),
	Themes: (self: Library) -> { string },
	GetTheme: (self: Library) -> string?,
}

return {}
