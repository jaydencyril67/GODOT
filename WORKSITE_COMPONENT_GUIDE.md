# Universal Worksite Component

The Universal Worksite Component is a small, independent two-region worksite shell. Its layout strictly follows the Phone Creation Worksite structure:

- One shared grey worksite backdrop.
- A left **Display** region for the visual result or preview.
- A right **Controls** region for the controls that change that result.
- Back navigation and step progress at the top.
- Previous and next step navigation at the bottom.

The Display and Controls regions are not separate cards or different visual layers. They sit directly on the same worksite background and share one visual treatment.

## Shared button system

Buttons mounted into either content region receive one shared glass treatment:

- Translucent fill that keeps the grey worksite backdrop visible.
- Bright, softly glowing edges and rounded corners.
- Subtle hover and pressed states without a solid-color button fill.
- Bold STIX typography, clear contrast, and no focus outline.

The shell also exposes the apply_glassy_button_style(button) function for a worksite that creates buttons after mounting its content. Buttons added later beneath a mounted content root are styled automatically.

The build_centered_button_layout(buttons, buttons_per_row) helper remains available to worksites that need centered button rows. The set_control_buttons(buttons, buttons_per_row) convenience function mounts that layout in the Controls region.

## Integration

A worksite instances res://scenes/universal_worksite_component.tscn, configures its step labels, then mounts its own content into the two hosts:

    var shell_scene: PackedScene = load("res://scenes/universal_worksite_component.tscn")
    var shell: Control = shell_scene.instantiate()
    add_child(shell)

    shell.call("configure", {
        "display_title": "DISPLAY",
        "controls_title": "CONTROLS",
        "current_step": 1,
        "total_steps": 5
    })
    shell.call("set_display_content", my_display_control)
    shell.call("set_controls_content", my_controls_control)

The Display host accepts any Control, including an authored SubViewportContainer for a 3D preview. The Controls host accepts a Control containing the worksite's own settings and tools. The component emits back_requested, previous_requested and next_requested; the host worksite remains responsible for the actual navigation and all specialized behavior.

## Lab status

The Universal Worksite Lab is an independent preview of the two-region structure. It uses a fixed set of three glass sample buttons to update the left-side surface preview. The old button amount selector has been removed.


## Reusable slider

The slider is an independently authored scene at `res://scenes/universal_worksite_slider.tscn`.
It owns its title, live value, horizontal range and glass minus/plus buttons, so worksites
configure data and connect behavior instead of rebuilding the control.

    var slider_scene: PackedScene = load("res://scenes/universal_worksite_slider.tscn")
    var slider: Control = slider_scene.instantiate()
    controls.add_child(slider)
    slider.call("configure", {
        "label_text": "BATTERY CAPACITY",
        "minimum": 1000.0,
        "maximum": 8000.0,
        "increment": 100.0,
        "value": 4500.0,
        "value_suffix": " mAh",
        "adjustment_step": 100.0
    })
    slider.value_changed.connect(_on_capacity_changed)

The public API includes `configure(Dictionary)`, `set_slider_value(float, emit_change)`,
`get_slider_value()`, `set_range(minimum, maximum, increment)`, and `set_title(String)`.
The component emits `value_changed(float)`, `drag_started`, and `drag_ended(float)`.
It is self-styled when used alone and uses the same shared glass-button style as the
Universal Worksite shell when mounted inside it.
