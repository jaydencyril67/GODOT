# Universal Worksite Component

The Universal Worksite Component is an independent, reusable UI shell. It is not a migration layer and does not import the existing Phone, OS, Processor, Camera, Building, Ground, Gate or Fence worksite implementations.

## Responsibilities

- Shared header, back navigation and state presentation.
- Configuration-driven section navigation.
- A workspace content slot and an optional inspector content slot.
- Shared action buttons, busy-state locking and setup progress.
- A compact-screen section selector and inspector toggle.

## Worksite integration contract

A future worksite can instance `res://scenes/universal_worksite_component.tscn`, configure its identity and sections, then mount its own authored Control scenes into the content slots:

```gdscript
var shell_scene: PackedScene = load("res://scenes/universal_worksite_component.tscn")
var shell: Control = shell_scene.instantiate()
add_child(shell)

shell.call("configure", {
    "title": "MY WORKSITE",
    "subtitle": "Specialized worksite description",
    "sections": [
        {"id": "design", "label": "Design"},
        {"id": "materials", "label": "Materials"}
    ],
    "primary_action": "APPLY",
    "secondary_action": "RESET",
    "show_inspector": true
})
shell.call("set_workspace_content", my_workspace_control)
shell.call("set_inspector_content", my_inspector_control)
```

The workspace slot accepts a Control. A 3D preview can be hosted inside it through an authored SubViewportContainer. Back, section, primary-action, secondary-action and lifecycle signals are emitted by the component; the host worksite remains responsible for business rules, data, validation and actual navigation.

## Current status

The Universal Worksite Lab is a standalone demonstration of the component. No existing worksite has been migrated or connected. Migration begins only after the component and its contract are reviewed and approved.
