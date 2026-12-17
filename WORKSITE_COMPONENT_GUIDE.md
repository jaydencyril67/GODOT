# Universal Worksite Component

The Universal Worksite Component is a small, independent two-region worksite shell. Its layout strictly follows the Phone Creation Worksite structure:

- One shared grey worksite backdrop.
- A left **Display** region for the visual result or preview.
- A right **Controls** region for the controls that change that result.
- Back navigation and step progress at the top.
- Previous and next step navigation at the bottom.

The Display and Controls regions are not separate cards or different visual layers. They sit directly on the same worksite background and share one visual treatment.

## Integration

A worksite instances `res://scenes/universal_worksite_component.tscn`, configures its step labels, then mounts its own content into the two hosts:

```gdscript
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
```

The Display host accepts any Control, including an authored SubViewportContainer for a 3D preview. The Controls host accepts a Control containing the worksite's own settings and tools. The component emits `back_requested`, `previous_requested` and `next_requested`; the host worksite remains responsible for the actual navigation and all specialized behavior.

## Lab status

The Universal Worksite Lab is an independent preview of this two-region structure. It has one simple display sample and a few controls that change that sample. Existing worksites have not been migrated or connected.
