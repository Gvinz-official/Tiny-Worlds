extends Node
## Global signal bus.
##
## Systems emit and listen here instead of holding direct references to each
## other. Add signals as systems need them; keep each one documented.

## A user setting changed. [param key] is a key of [code]Settings.DEFAULTS[/code].
signal setting_changed(key: StringName, value: Variant)

## The active UI language changed (after TranslationServer was updated).
signal locale_changed(locale: String)
