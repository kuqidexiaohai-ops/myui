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
	Tooltip: string?,
}

export type ToggleConfig = {
	Name: string?,
	Text: string?,
	Tooltip: string?,
	Default: boolean?,
	Callback: ((value: boolean) -> ())?,
}

export type SliderConfig = {
	Name: string?,
	Text: string?,
	Tooltip: string?,
	Min: number?,
	Max: number?,
	Default: number?,
	Rounding: number?,
	Callback: ((value: number) -> ())?,
}

export type DropdownConfig = {
	Name: string?,
	Text: string?,
	Tooltip: string?,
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
	Tooltip: string?,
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
	Tooltip: string?,
	Default: string?,
	Mode: "Toggle" | "Hold" | "Always"?,
	Callback: ((state: boolean) -> ())?,
	ChangedCallback: ((key: string) -> ())?,
}

export type ColorpickerConfig = {
	Name: string?,
	Text: string?,
	Tooltip: string?,
	Default: Color3?,
	Callback: ((color: Color3) -> ())?,
}

export type ButtonConfig = {
	Text: string?,
	Tooltip: string?,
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
	SetValue: (self: Colorpicker, value: Color3) -> (),
	OnChanged: (self: Colorpicker, callback: (value: Color3) -> ()) -> (() -> ()),
	Open: (self: Colorpicker) -> (),
	Close: (self: Colorpicker) -> (),
	GetKey: (self: Colorpicker) -> string,
	Destroy: (self: Colorpicker) -> (),
}

export type Section = {
	Toggle: (self: Section, config: ToggleConfig) -> Toggle,
	Slider: (self: Section, config: SliderConfig) -> Slider,
	Dropdown: (self: Section, config: DropdownConfig) -> Dropdown,
	Input: (self: Section, config: InputConfig) -> Input,
	Keybind: (self: Section, config: KeybindConfig) -> Keybind,
	Colorpicker: (self: Section, config: ColorpickerConfig) -> Colorpicker,
	Button: (self: Section, config: ButtonConfig) -> { Frame: Instance },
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
