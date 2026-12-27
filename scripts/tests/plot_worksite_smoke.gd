extends SceneTree

const SCENE_PATH := "res://scenes/plot_worksite.tscn"
const CONTROLLER_PATH := "res://scripts/world/plot_worksite.gd"
const ARROW_SCRIPT_PATH := "res://scripts/phone_worksite_glass_arrow_button.gd"


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	root.size = Vector2i(1280, 720)
	var packed_scene := load(SCENE_PATH) as PackedScene
	if packed_scene == null:
		_fail("The authored Plot Worksite scene could not be loaded.")
		return

	var overlay := packed_scene.instantiate() as CanvasLayer
	if overlay == null:
		_fail("Plot Worksite must be an authored CanvasLayer overlay.")
		return
	root.add_child(overlay)
	await process_frame
	await process_frame

	var page := overlay.get_node_or_null("PlotWorksite") as Control
	if page == null:
		_fail("The authored Plot Worksite page is missing.")
		return

	var authored_fence_types: Array = page.get_meta("worksite_fence_types", [])
	if authored_fence_types != ["Wood", "Bricks", "Metal", "Glass"]:
		_fail("Plot Worksite must offer Wood, Bricks, Metal and Glass in the agreed selector order.")
		return
	var background := page.get_node_or_null("DarkBackground") as ColorRect
	var workspace := page.get_node_or_null("ContentMargin/PageLayout/PlotWorksiteWorkspace") as HBoxContainer
	var preview_region := workspace.get_node_or_null("PlotPreviewRegion") as Control if workspace != null else null
	var preview_renderer := preview_region.get_node_or_null("PlotPreviewRenderer") as Control if preview_region != null else null
	var preview_container := preview_renderer.get_node_or_null("PreviewViewportContainer") as SubViewportContainer if preview_renderer != null else null
	var preview_viewport := preview_container.get_node_or_null("PreviewViewport") as SubViewport if preview_container != null else null
	var preview_environment_node := preview_viewport.get_node_or_null("PreviewWorld/PreviewWorldEnvironment") as WorldEnvironment if preview_viewport != null else null
	var preview_model_root := preview_renderer.get_node_or_null("PreviewViewportContainer/PreviewViewport/PreviewWorld/PreviewModelRoot") as Node3D if preview_renderer != null else null
	var controls_region := workspace.get_node_or_null("PlotControlsRegion") as VBoxContainer if workspace != null else null
	var section_heading := controls_region.get_node_or_null("PlotSectionHeaderRow/PlotSectionHeading") as Label if controls_region != null else null
	var section_counter := controls_region.get_node_or_null("PlotSectionHeaderRow/PlotSectionCounter") as Label if controls_region != null else null
	var controls_host := controls_region.get_node_or_null("PlotSectionContentHost") as Control if controls_region != null else null
	var floor_selector := controls_host.get_node_or_null("FloorSurfaceSelector") as HBoxContainer if controls_host != null else null
	var floor_previous_button := floor_selector.get_node_or_null("PreviousFloorSurfaceButton") as Button if floor_selector != null else null
	var floor_heading := floor_selector.get_node_or_null("FloorSurfaceHeading") as Label if floor_selector != null else null
	var floor_next_button := floor_selector.get_node_or_null("NextFloorSurfaceButton") as Button if floor_selector != null else null
	var floor_select_button := controls_host.get_node_or_null("SelectFloorSurfaceButton") as Button if controls_host != null else null
	var fence_select_button := controls_host.get_node_or_null("SelectFenceTypeButton") as Button if controls_host != null else null
	var gate_selector := controls_host.get_node_or_null("GateTypeSelector") as HBoxContainer if controls_host != null else null
	var gate_previous_button := gate_selector.get_node_or_null("PreviousGateTypeButton") as Button if gate_selector != null else null
	var gate_heading := gate_selector.get_node_or_null("GateTypeHeading") as Label if gate_selector != null else null
	var gate_next_button := gate_selector.get_node_or_null("NextGateTypeButton") as Button if gate_selector != null else null
	var gate_select_button := controls_host.get_node_or_null("SelectGateTypeButton") as Button if controls_host != null else null
	var fence_selector := controls_host.get_node_or_null("FenceTypeSelector") as HBoxContainer if controls_host != null else null
	var fence_previous_button := fence_selector.get_node_or_null("PreviousFenceTypeButton") as Button if fence_selector != null else null
	var fence_heading := fence_selector.get_node_or_null("FenceTypeHeading") as Label if fence_selector != null else null
	var fence_next_button := fence_selector.get_node_or_null("NextFenceTypeButton") as Button if fence_selector != null else null
	var previous_button := page.get_node_or_null("ContentMargin/PageLayout/WorksiteFooter/PreviousSectionButton") as Button
	var next_button := page.get_node_or_null("ContentMargin/PageLayout/WorksiteFooter/NextSectionButton") as Button
	var back_button := page.get_node_or_null("ContentMargin/PageLayout/HeaderRow/BackToWorld") as Button

	if background == null or workspace == null or preview_region == null or controls_region == null or section_heading == null or section_counter == null or controls_host == null:
		_fail("The Plot Worksite must contain its background, preview, controls region, section header and controls host.")
		return
	if floor_selector == null or floor_previous_button == null or floor_heading == null or floor_next_button == null or floor_select_button == null or fence_select_button == null or gate_select_button == null:
		_fail("The authored floor surface selector and its controls are missing.")
		return
	if floor_select_button.get_meta("button_visual_design", "") != "plot_worksite_glass_panel":
		_fail("The Floor Select button must use the shared rounded glass-panel button design.")
		return
	if floor_select_button.get_script() == null or floor_select_button.get_script().resource_path != "res://scripts/plot_worksite_glass_panel_button.gd":
		_fail("The Floor Select button must use the shared glossy glass-panel drawing script used by World buttons.")
		return
	if fence_select_button.get_meta("button_visual_design", "") != "plot_worksite_glass_panel" or fence_select_button.get_script() == null or fence_select_button.get_script().resource_path != "res://scripts/plot_worksite_glass_panel_button.gd":
		_fail("The Fence Select button must reuse the shared glossy glass-panel button style.")
		return
	if gate_select_button.get_meta("button_visual_design", "") != "plot_worksite_glass_panel" or gate_select_button.get_script() == null or gate_select_button.get_script().resource_path != "res://scripts/plot_worksite_glass_panel_button.gd":
		_fail("The Gate Select button must reuse the shared glossy glass-panel button style.")
		return
	if gate_selector == null or gate_previous_button == null or gate_heading == null or gate_next_button == null:
		_fail("The authored gate type selector and its controls are missing.")
		return
	if page.get_meta("implemented_gate_types", []) != ["Wood", "Standard", "Premium", "Elite"]:
		_fail("Only the authored Wood, Standard, Premium and Elite gate models may be selected at this stage.")
		return
	if fence_selector == null or fence_previous_button == null or fence_heading == null or fence_next_button == null:
		_fail("The authored fence type selector and its controls are missing.")
		return
	if previous_button == null or next_button == null or back_button == null:
		_fail("The Plot Worksite section navigation and Back button must remain present.")
		return
	if not (background.color.r < 0.2 and background.color.g < 0.2 and background.color.b < 0.2):
		_fail("Plot Worksite must retain its dark charcoal background.")
		return
	if workspace.get_child_count() != 2 or workspace.get_child(0) != preview_region or workspace.get_child(1) != controls_region:
		_fail("The workspace must remain split into exactly the preview and controls regions.")
		return
	if preview_region.get_child_count() != 1 or preview_renderer == null or preview_container == null or preview_viewport == null or preview_environment_node == null or preview_model_root == null or controls_host.get_child_count() != 6:
		_fail("The left region must contain one authored transparent 3D viewport preview while the right controls host retains its six existing controls.")
		return
	if preview_renderer.get_node_or_null("PreviewBackdrop") != null or not preview_viewport.transparent_bg or preview_environment_node.environment == null or preview_environment_node.environment.background_color.a > 0.001:
		_fail("The 3D preview must have no independent backdrop and must transparently inherit the same Worksite background as the right section.")
		return
	if not preview_region.clip_contents or not preview_renderer.clip_contents or not preview_container.clip_contents or not preview_container.stretch:
		_fail("The larger responsive 3D previews must remain clipped inside the left preview section and use its native dimensions.")
		return
	var preview_render_aspect := float(preview_viewport.size.x) / maxf(float(preview_viewport.size.y), 1.0)
	var preview_region_aspect := preview_container.size.x / maxf(preview_container.size.y, 1.0)
	if not preview_container.stretch or Vector2(preview_viewport.size).distance_to(preview_container.size) > 2.0 or absf(preview_render_aspect - preview_region_aspect) > 0.02 or preview_region.size_flags_stretch_ratio <= controls_region.size_flags_stretch_ratio:
		_fail("The 3D previews must fill the responsive left region using the native matching viewport aspect ratio, without stretching or distortion.")
		return
	if floor_selector.get_parent() != controls_host or gate_selector.get_parent() != controls_host or fence_selector.get_parent() != controls_host or floor_select_button.get_parent() != controls_host or gate_select_button.get_parent() != controls_host or fence_select_button.get_parent() != controls_host:
		_fail("All three selectors must be authored directly inside PlotSectionContentHost.")
		return
	if section_heading.text != "FENCE" or section_counter.text != "01  /  03":
		_fail("The Plot Worksite must open on FENCE and show the first of three sections.")
		return
	if not fence_selector.visible or gate_selector.visible or gate_select_button.visible or floor_selector.visible or floor_select_button.visible or not fence_select_button.visible or fence_select_button.disabled:
		_fail("Only the Fence selector must be visible when Plot Worksite opens on FENCE.")
		return
	if not _check_selector(fence_selector, fence_previous_button, fence_heading, fence_next_button, "Wood", 0, 4, "Fence"):
		return
	if not _check_selector(gate_selector, gate_previous_button, gate_heading, gate_next_button, "Wood", 0, 4, "Gate"):
		return
	if not _check_selector(floor_selector, floor_previous_button, floor_heading, floor_next_button, "GRASS", 0, 3, "Floor"):
		return
	if not _check_arrow_scripts(previous_button, next_button, "section"):
		return
	if not _check_arrow_scripts(floor_previous_button, floor_next_button, "floor"):
		return
	if not _check_arrow_scripts(gate_previous_button, gate_next_button, "gate"):
		return
	if not _check_arrow_scripts(fence_previous_button, fence_next_button, "fence"):
		return
	if not previous_button.disabled or next_button.disabled:
		_fail("The first section must disable Previous and keep Next enabled.")
		return
	if str(page.get_meta("worksite_layout", "")) != "phone_creation_split_preview_controls" or not bool(page.get_meta("standard_worksite_shell", false)):
		_fail("Plot Worksite must identify its standard split-preview/control shell.")
		return
	if not _check_component_preview(preview_renderer, "FENCE", "Wood", "res://scenes/world/world_plot_fence_geometry.tscn"):
		return
	if preview_model_root.get_child_count() != 1 or not bool(preview_renderer.get_meta("preview_uses_world_scene_assets", false)):
		_fail("The initial Fence preview must instantiate an isolated section from the authored World Wood asset.")
		return

	var scene_source := FileAccess.get_file_as_string(SCENE_PATH)
	var controller_source := FileAccess.get_file_as_string(CONTROLLER_PATH)
	if not scene_source.begins_with("[gd_scene load_steps=10 format=3]"):
		_fail("The authored Plot Worksite TSCN must retain the expected resource load count.")
		return
	if not scene_source.contains('[node name="PlotWorksiteOverlay" type="CanvasLayer"]') or not scene_source.contains('[node name="PlotWorksite" type="Control" parent="."]'):
		_fail("Plot Worksite UI must remain an authored CanvasLayer and page in the TSCN.")
		return
	if not scene_source.contains('[node name="PlotPreviewRenderer"') or not scene_source.contains('path="res://scenes/world/plot_worksite_preview.tscn"') or not scene_source.contains('[node name="FloorSurfaceSelector"') or not scene_source.contains('[node name="GateTypeSelector"') or not scene_source.contains('[node name="FenceTypeSelector"') or not scene_source.contains('[node name="SelectGateTypeButton"') or not scene_source.contains('[node name="SelectFenceTypeButton"'):
		_fail("Floor, Gate and Fence selectors must all be authored in the TSCN.")
		return
	var preview_scene_source := FileAccess.get_file_as_string("res://scenes/world/plot_worksite_preview.tscn")
	if not preview_scene_source.contains('[node name="PreviewWorld" type="Node3D" parent="PreviewViewportContainer/PreviewViewport"]') or not preview_scene_source.contains('[node name="PreviewCamera" type="Camera3D" parent="PreviewViewportContainer/PreviewViewport/PreviewWorld"]'):
		_fail("The live preview's 3D camera and scene must stay nested under the SubViewport in the authored preview TSCN.")
		return
	if scene_source.count("[node name=") < 30:
		_fail("The complete Plot Worksite layout and all selector controls must remain authored in the TSCN.")
		return
	if controller_source.contains(".new()") or controller_source.contains("add_child(") or controller_source.contains("instantiate("):
		_fail("The Plot Worksite controller must bind and navigate authored nodes only; it must not generate UI at runtime.")
		return

	var changed_sections: Array[String] = []
	page.section_changed.connect(func(section_name: String, _section_index: int) -> void:
		changed_sections.append(section_name)
	)
	var changed_gate_types: Array[String] = []
	page.gate_type_changed.connect(func(gate_name: String, _gate_index: int) -> void:
		changed_gate_types.append(gate_name)
	)
	var changed_fence_types: Array[String] = []
	page.fence_type_changed.connect(func(fence_name: String, _fence_index: int) -> void:
		changed_fence_types.append(fence_name)
	)
	var changed_floor_surfaces: Array[String] = []
	page.floor_surface_changed.connect(func(surface_name: String, _surface_index: int) -> void:
		changed_floor_surfaces.append(surface_name)
	)
	var selected_gate_types: Array[String] = []
	page.gate_type_selected.connect(func(gate_name: String, _gate_index: int) -> void:
		selected_gate_types.append(gate_name)
	)
	var selected_fence_types: Array[String] = []
	page.fence_type_selected.connect(func(fence_name: String, _fence_index: int) -> void:
		selected_fence_types.append(fence_name)
	)
	var selected_floor_surfaces: Array[String] = []
	page.floor_surface_selected.connect(func(surface_name: String, _surface_index: int) -> void:
		selected_floor_surfaces.append(surface_name)
	)

	next_button.pressed.emit()
	if section_heading.text != "GATE" or section_counter.text != "02  /  03" or previous_button.disabled or next_button.disabled:
		_fail("Next must navigate from FENCE to GATE and update the section header.")
		return
	if not _check_component_preview(preview_renderer, "GATE", "Wood", "res://scenes/world/wood_gate_step_1.tscn"):
		return
	if not gate_selector.visible or not gate_select_button.visible or gate_select_button.disabled or fence_selector.visible or floor_selector.visible or floor_select_button.visible or fence_select_button.visible:
		_fail("Only the Gate selector must be visible in the GATE section.")
		return
	if not _check_selector(gate_selector, gate_previous_button, gate_heading, gate_next_button, "Wood", 0, 4, "Gate"):
		return
	if not _check_selector_center(gate_selector, controls_host, "Gate"):
		return
	gate_select_button.pressed.emit()
	gate_next_button.pressed.emit()
	if not _check_selector(gate_selector, gate_previous_button, gate_heading, gate_next_button, "Standard", 1, 4, "Gate"):
		return
	if not _check_component_preview(preview_renderer, "GATE", "Standard", "res://scenes/world/standard_gate_step_1.tscn"):
		return
	gate_select_button.pressed.emit()
	gate_next_button.pressed.emit()
	if not _check_selector(gate_selector, gate_previous_button, gate_heading, gate_next_button, "Premium", 2, 4, "Gate"):
		return
	if not _check_component_preview(preview_renderer, "GATE", "Premium", "res://scenes/world/premium_gate_step_1.tscn"):
		return
	if gate_select_button.disabled or not bool(page.get_meta("active_gate_selection_available", false)):
		_fail("The completed Premium gate must be available for selection.")
		return
	gate_select_button.pressed.emit()
	gate_next_button.pressed.emit()
	if not _check_selector(gate_selector, gate_previous_button, gate_heading, gate_next_button, "Elite", 3, 4, "Gate"):
		return
	if not _check_component_preview(preview_renderer, "GATE", "Elite", "res://scenes/world/elite_gate_step_1.tscn"):
		return
	if str(page.get_meta("active_gate_type", "")) != "Elite" or int(page.get_meta("active_gate_type_index", -1)) != 3:
		_fail("The Elite selector must publish its active name and index before selection.")
		return
	if gate_select_button.disabled or not bool(page.get_meta("active_gate_selection_available", false)):
		_fail("The completed Elite geometry gate must be available for selection.")
		return
	gate_select_button.pressed.emit()
	gate_next_button.pressed.emit()
	if gate_heading.text != "Elite":
		_fail("Gate selection must stop at Elite.")
		return
	gate_previous_button.pressed.emit()
	gate_previous_button.pressed.emit()
	gate_previous_button.pressed.emit()
	if not _check_selector(gate_selector, gate_previous_button, gate_heading, gate_next_button, "Wood", 0, 4, "Gate"):
		return
	gate_previous_button.pressed.emit()
	if gate_heading.text != "Wood":
		_fail("Gate selection must not move before Wood.")
		return
	if changed_gate_types != ["Standard", "Premium", "Elite", "Premium", "Standard", "Wood"]:
		_fail("Gate selection must emit each changed type in the correct order.")
		return
	if selected_gate_types != ["Wood", "Standard", "Premium", "Elite"]:
		_fail("The Gate Select button must emit every currently displayed, implemented gate type.")
		return

	next_button.pressed.emit()
	if section_heading.text != "FLOOR" or section_counter.text != "03  /  03" or not next_button.disabled:
		_fail("Next must navigate from GATE to FLOOR and disable at the final section.")
		return
	if not _check_component_preview(preview_renderer, "FLOOR", "GRASS", "") or not bool(preview_renderer.get_node("PreviewViewportContainer/PreviewViewport/PreviewWorld/PreviewGroundFullPlot").visible):
		_fail("The Floor section must show the full plot surface as a 2D material preview.")
		return
	if not _check_world_ground_preview(preview_renderer, "res://scenes/world/world_grass_material.tres"):
		return
	if not floor_selector.visible or gate_selector.visible or gate_select_button.visible or fence_selector.visible or not floor_select_button.visible or fence_select_button.visible:
		_fail("Only the Floor selector must be visible in the FLOOR section.")
		return
	if not _check_selector_center(floor_selector, controls_host, "Floor"):
		return
	var floor_selector_rect := floor_selector.get_global_rect()
	var floor_select_rect := floor_select_button.get_global_rect()
	if absf(floor_selector_rect.get_center().x - floor_select_rect.get_center().x) > 2.0 or floor_select_rect.position.y < floor_selector_rect.position.y + floor_selector_rect.size.y:
		_fail("The Floor Select button must be centered directly below the Floor option row.")
		return
	floor_next_button.pressed.emit()
	if not _check_selector(floor_selector, floor_previous_button, floor_heading, floor_next_button, "CONCRETE", 1, 3, "Floor"):
		return
	if not _check_component_preview(preview_renderer, "FLOOR", "CONCRETE", "") or str(preview_renderer.get_meta("preview_ground_material_path", "")) != "res://scenes/world/world_concrete_plot_material.tres":
		_fail("The Concrete preview must reuse the exact material resource used by World plots.")
		return
	if not _check_world_ground_preview(preview_renderer, "res://scenes/world/world_concrete_plot_material.tres"):
		return
	floor_select_button.pressed.emit()
	floor_next_button.pressed.emit()
	if not _check_selector(floor_selector, floor_previous_button, floor_heading, floor_next_button, "INTERLOCK", 2, 3, "Floor"):
		return
	if not _check_component_preview(preview_renderer, "FLOOR", "INTERLOCK", "") or str(preview_renderer.get_meta("preview_ground_material_path", "")) != "res://scenes/world/world_interlock_plot_material.tres":
		_fail("The Interlock preview must reuse the exact material resource used by World plots.")
		return
	if not _check_world_ground_preview(preview_renderer, "res://scenes/world/world_interlock_plot_material.tres"):
		return
	floor_select_button.pressed.emit()
	floor_next_button.pressed.emit()
	if floor_heading.text != "INTERLOCK":
		_fail("Floor selection must not move beyond INTERLOCK.")
		return
	floor_previous_button.pressed.emit()
	floor_previous_button.pressed.emit()
	if not _check_selector(floor_selector, floor_previous_button, floor_heading, floor_next_button, "GRASS", 0, 3, "Floor"):
		return
	floor_previous_button.pressed.emit()
	if floor_heading.text != "GRASS":
		_fail("Floor selection must not move before GRASS.")
		return
	if changed_floor_surfaces != ["CONCRETE", "INTERLOCK", "CONCRETE", "GRASS"]:
		_fail("Floor surface changes must emit the matching names in order.")
		return
	if selected_floor_surfaces != ["CONCRETE", "INTERLOCK"]:
		_fail("The Floor Select button must emit the currently displayed finish without changing it.")
		return

	previous_button.pressed.emit()
	if section_heading.text != "GATE" or not gate_selector.visible or not gate_select_button.visible or floor_selector.visible or fence_selector.visible:
		_fail("Previous must return from FLOOR to GATE and show only the Gate selector.")
		return
	previous_button.pressed.emit()
	if section_heading.text != "FENCE" or not fence_selector.visible or gate_selector.visible or gate_select_button.visible or floor_selector.visible or not fence_select_button.visible:
		_fail("Previous must return from GATE to FENCE and show only the Fence selector.")
		return
	if not _check_selector(fence_selector, fence_previous_button, fence_heading, fence_next_button, "Wood", 0, 4, "Fence"):
		return
	if not _check_selector_center(fence_selector, controls_host, "Fence"):
		return
	fence_select_button.pressed.emit()
	fence_next_button.pressed.emit()
	if not _check_selector(fence_selector, fence_previous_button, fence_heading, fence_next_button, "Bricks", 1, 4, "Fence"):
		return
	if not _check_component_preview(preview_renderer, "FENCE", "Bricks", "res://scenes/world/brick_fence_step_1.tscn"):
		return
	if fence_select_button.disabled:
		_fail("The Bricks option must be selectable in this stage.")
		return
	fence_select_button.pressed.emit()
	fence_next_button.pressed.emit()
	if not _check_selector(fence_selector, fence_previous_button, fence_heading, fence_next_button, "Metal", 2, 4, "Fence"):
		return
	if not _check_component_preview(preview_renderer, "FENCE", "Metal", "res://scenes/world/world_plot_metal_fence_geometry.tscn"):
		return
	if fence_select_button.disabled or not bool(page.get_meta("active_fence_selection_available", false)):
		_fail("Metal must be enabled and marked selectable in this stage.")
		return
	fence_select_button.pressed.emit()
	fence_next_button.pressed.emit()
	if not _check_selector(fence_selector, fence_previous_button, fence_heading, fence_next_button, "Glass", 3, 4, "Fence"):
		return
	if not _check_component_preview(preview_renderer, "FENCE", "Glass", "res://scenes/world/world_plot_glass_fence_geometry.tscn"):
		return
	fence_next_button.pressed.emit()
	if fence_heading.text != "Glass":
		_fail("Fence selection must stop at Glass.")
		return
	if fence_select_button.disabled or not bool(page.get_meta("active_fence_selection_available", false)):
		_fail("Glass must be enabled and marked selectable in this stage.")
		return
	fence_select_button.pressed.emit()
	if selected_fence_types.is_empty() or selected_fence_types[selected_fence_types.size() - 1] != "Glass":
		_fail("Selecting Glass must emit the Glass fence selection.")
		return
	fence_previous_button.pressed.emit()
	fence_previous_button.pressed.emit()
	fence_previous_button.pressed.emit()
	if not _check_selector(fence_selector, fence_previous_button, fence_heading, fence_next_button, "Wood", 0, 4, "Fence"):
		return
	fence_previous_button.pressed.emit()
	if fence_heading.text != "Wood":
		_fail("Fence selection must not move before Wood.")
		return
	if changed_fence_types != ["Bricks", "Metal", "Glass", "Metal", "Bricks", "Wood"]:
		_fail("Fence selection must emit each changed type in the correct order.")
		return
	if selected_fence_types != ["Wood", "Bricks", "Metal", "Glass"]:
		_fail("Wood, Bricks, Metal and Glass must be emitted by the Fence Select button in this stage.")
		return
	if changed_sections != ["GATE", "FLOOR", "GATE", "FENCE"]:
		_fail("Section navigation must emit the matching section-changed events in order.")
		return
	if not previous_button.disabled or next_button.disabled:
		_fail("The first section must remain the navigation boundary after returning to FENCE.")
		return

	var back_requested := [false]
	page.back_requested.connect(func() -> void:
		back_requested[0] = true
	)
	back_button.pressed.emit()
	if not back_requested[0]:
		_fail("The Back button must emit back_requested for its host to handle.")
		return

	print("PLOT_WORKSITE_LAYOUT_SMOKE_TEST: PASS")
	quit(0)


func _check_component_preview(
	preview_renderer: Control,
	section_name: String,
	component_name: String,
	scene_path: String
) -> bool:
	if str(preview_renderer.get_meta("preview_section", "")) != section_name:
		_fail("The live preview must follow the %s section." % section_name)
		return false
	if str(preview_renderer.get_meta("preview_component", "")) != component_name:
		_fail("The live preview must display the currently browsed %s component." % component_name)
		return false
	if str(preview_renderer.get_meta("preview_scene_path", "")) != scene_path:
		_fail("The preview must use the exact World scene asset for %s." % component_name)
		return false
	if not bool(preview_renderer.get_meta("preview_model_loaded", false)):
		_fail("The preview asset for %s must be instantiated and visible." % component_name)
		return false
	if not bool(preview_renderer.get_meta("preview_uses_shared_worksite_background", false)) or not bool(preview_renderer.get_meta("preview_uses_authored_world_assets", false)):
		_fail("Every 3D preview must share the Worksite background and reuse the authored World component assets.")
		return false
	var preview_container := preview_renderer.get_node_or_null("PreviewViewportContainer") as SubViewportContainer
	var preview_camera := preview_container.get_node_or_null("PreviewViewport/PreviewWorld/PreviewCamera") as Camera3D if preview_container != null else null
	if preview_camera == null or preview_container.size.y <= 1.0:
		_fail("The active World component preview must have a valid responsive camera and viewport.")
		return false
	var aspect := clampf(preview_container.size.x / preview_container.size.y, 0.24, 1.8)
	var expected_frame_width := 136.0 if section_name == "FLOOR" else 8.9
	if not is_equal_approx(preview_camera.size * aspect, expected_frame_width):
		_fail("The %s preview must use the enlarged responsive camera framing." % component_name)
		return false
	if section_name in ["FENCE", "GATE"] and not _check_component_preview_ground(preview_renderer):
		return false
	if section_name == "FENCE" and not _check_isolated_fence_preview(preview_renderer, component_name):
		return false
	return true



func _check_component_preview_ground(preview_renderer: Control) -> bool:
	var preview_world := preview_renderer.get_node_or_null("PreviewViewportContainer/PreviewViewport/PreviewWorld") as Node3D
	var full_plot_ground := preview_world.get_node_or_null("PreviewGroundFullPlot") as Node3D if preview_world != null else null
	var gate_style_ground := preview_world.get_node_or_null("PreviewGroundGatePad") as MeshInstance3D if preview_world != null else null
	var pad_material := gate_style_ground.material_override as StandardMaterial3D if gate_style_ground != null else null
	if full_plot_ground == null or gate_style_ground == null or pad_material == null:
		_fail("Fence and gate previews must provide their own authored neutral floor pad.")
		return false
	if full_plot_ground.visible or not gate_style_ground.visible:
		_fail("Fence and gate previews must show only the component-sized floor pad.")
		return false
	var pad_color := pad_material.albedo_color
	if absf(pad_color.r - 0.28) > 0.01 or absf(pad_color.g - 0.30) > 0.01 or absf(pad_color.b - 0.32) > 0.01:
		_fail("Fence and gate preview floor must use the darker graphite-grey display finish, not the green plot grass.")
		return false
	var grass_material := load("res://scenes/world/world_grass_material.tres") as StandardMaterial3D
	if grass_material == null or pad_material == grass_material:
		_fail("Fence and gate preview ground must remain independent from the selectable World floor materials.")
		return false
	return true


func _check_world_ground_preview(preview_renderer: Control, expected_material_path: String) -> bool:
	const WORLD_PLOTS_SCENE_PATH := "res://scenes/world/world_plots.tscn"
	var preview_world := preview_renderer.get_node_or_null("PreviewViewportContainer/PreviewViewport/PreviewWorld") as Node3D
	var preview_ground := preview_world.get_node_or_null("PreviewGroundFullPlot") as Node3D if preview_world != null else null
	var preview_surface := preview_ground.get_node_or_null("PlotGround") as MeshInstance3D if preview_ground != null else null
	var world_plots_scene := load(WORLD_PLOTS_SCENE_PATH) as PackedScene
	var world_plots := world_plots_scene.instantiate() as Node3D if world_plots_scene != null else null
	var world_plot := world_plots.get_node_or_null("Plot_01") as Node3D if world_plots != null else null
	var world_surface := world_plot.get_node_or_null("PlotGround") as MeshInstance3D if world_plot != null else null
	if preview_ground == null or preview_surface == null or world_plot == null or world_surface == null:
		if world_plots != null:
			world_plots.free()
		_fail("The Worksite ground must instance the same authored World plot surface and PlotGround child.")
		return false

	var preview_plane := preview_surface.mesh as PlaneMesh
	var world_plane := world_surface.mesh as PlaneMesh
	var matches_world := (
		str(preview_renderer.get_meta("preview_ground_scene_path", "")) == "res://scenes/world/world_plot_surface.tscn"
		and preview_ground.scale.distance_to(world_plot.scale) <= 0.0001
		and preview_plane != null
		and world_plane != null
		and preview_plane.size.distance_to(world_plane.size) <= 0.0001
		and preview_surface.cast_shadow == world_surface.cast_shadow
		and preview_surface.gi_mode == world_surface.gi_mode
	)
	var expected_material := load(expected_material_path) as StandardMaterial3D
	if expected_material == null or preview_surface.material_override != expected_material:
		matches_world = false

	# Verify the exact current texture maps behind each selectable World finish,
	# not merely that a material resource with the expected filename was assigned.
	var expected_texture_paths: Array[String] = []
	var expected_heightmap_path := ""
	match expected_material_path:
		"res://scenes/world/world_grass_material.tres":
			expected_texture_paths = [
				"res://Textures/Grass/grass_dec_27_basecolor.jpg",
				"res://Textures/Grass/grass_dec_27_normal.jpg",
				"res://Textures/Grass/grass_dec_27_roughness.jpg",
				"res://Textures/Grass/grass_dec_27_ao.jpg"
			]
			expected_heightmap_path = "res://Textures/Grass/grass_dec_27_height.jpg"
		"res://scenes/world/world_concrete_plot_material.tres":
			expected_texture_paths = [
				"res://Textures/Concrete/Albedo.jpg",
				"res://Textures/Concrete/Normal.jpg",
				"res://Textures/Concrete/Roughness.jpg",
				"res://Textures/Concrete/AO.jpg"
			]
		"res://scenes/world/world_interlock_plot_material.tres":
			expected_texture_paths = [
				"res://Textures/Interlock/Albedo.jpg",
				"res://Textures/Interlock/Normal.jpg",
				"res://Textures/Interlock/Roughness.jpg",
				"res://Textures/Interlock/Ao.jpg"
			]
	var actual_texture_paths: Array[String] = []
	var material_maps_match := expected_material != null
	if material_maps_match:
		material_maps_match = (
			expected_material.albedo_texture != null
			and expected_material.normal_texture != null
			and expected_material.roughness_texture != null
			and expected_material.ao_texture != null
		)
	if material_maps_match:
		actual_texture_paths = [
			expected_material.albedo_texture.resource_path,
			expected_material.normal_texture.resource_path,
			expected_material.roughness_texture.resource_path,
			expected_material.ao_texture.resource_path
		]
		material_maps_match = actual_texture_paths == expected_texture_paths
	if not expected_heightmap_path.is_empty():
		material_maps_match = (
			material_maps_match
			and expected_material.heightmap_enabled
			and expected_material.heightmap_texture != null
			and expected_material.heightmap_texture.resource_path == expected_heightmap_path
		)
	if not material_maps_match:
		matches_world = false

	# The live World assigns these same shared resources when a floor finish is
	# selected. Apply the selected shared resource to this detached test plot so
	# both render paths can be compared without changing the actual World scene.
	world_surface.material_override = expected_material
	if world_surface.material_override != preview_surface.material_override:
		matches_world = false
	world_plots.free()
	if not matches_world:
		_fail("The %s Worksite ground preview must match the exact World plot scene, instance scale, mesh settings and shared PBR material." % expected_material_path.get_file())
		return false
	return true




func _get_descendants(root: Node) -> Array[Node]:
	var descendants: Array[Node] = []
	var pending: Array[Node] = root.get_children()
	while not pending.is_empty():
		var current: Node = pending.pop_back()
		descendants.append(current)
		pending.append_array(current.get_children())
	return descendants


func _check_isolated_fence_preview(preview_renderer: Control, component_name: String) -> bool:
	var preview_world := preview_renderer.get_node_or_null("PreviewViewportContainer/PreviewViewport/PreviewWorld") as Node3D
	var model_root := preview_world.get_node_or_null("PreviewModelRoot") as Node3D if preview_world != null else null
	var full_plot_ground := preview_world.get_node_or_null("PreviewGroundFullPlot") as Node3D if preview_world != null else null
	var gate_style_ground := preview_world.get_node_or_null("PreviewGroundGatePad") as MeshInstance3D if preview_world != null else null
	var preview_camera := preview_world.get_node_or_null("PreviewCamera") as Camera3D if preview_world != null else null
	if model_root == null or full_plot_ground == null or gate_style_ground == null or preview_camera == null:
		_fail("Fence preview must keep its authored model root and the same ground pad and camera used by gate previews.")
		return false
	if full_plot_ground.visible or not gate_style_ground.visible or not bool(preview_renderer.get_meta("preview_fence_ground_visible", false)):
		_fail("Fence preview must use the gate-style ground pad, not the full plot ground plane.")
		return false
	var preview_caption := preview_renderer.get_node_or_null("PreviewFootnote") as Label
	if preview_caption == null or not preview_caption.text.begins_with("FENCE OPENING DETAIL"):
		_fail("Fence preview caption must match the gate-style component presentation.")
		return false
	if (
		not bool(preview_renderer.get_meta("preview_fence_isolated", false))
		or not bool(preview_renderer.get_meta("preview_fence_far_lod_hidden", false))
		or str(preview_renderer.get_meta("preview_fence_side", "")) != "North"
		or not is_equal_approx(float(preview_renderer.get_meta("preview_fence_segment_length", 0.0)), 7.64)
		or str(preview_renderer.get_meta("preview_presentation_style", "")) != "gate_component"
	):
		_fail("Fence preview must isolate one gate-width north-side fence panel and use the gate component presentation style.")
		return false

	var expected_camera_direction := Vector3(0.14, 0.31, 1.0).normalized()
	var expected_camera_position := Vector3(0.0, 0.96, 0.0) + expected_camera_direction * 18.0
	if preview_camera.global_position.distance_to(expected_camera_position) > 0.001:
		_fail("Fence and gate previews must use the exact same three-quarter camera position.")
		return false

	var visible_geometry_count := 0
	var glass_footing_visible := false
	var near_board_batch_visible := false
	var brick_preview_piece_names: Array[String] = []
	for item in _get_descendants(model_root):
		if not (item is MultiMeshInstance3D):
			continue
		var fence_batch := item as MultiMeshInstance3D
		if not fence_batch.visible:
			continue
		if fence_batch.name.ends_with("BoardsFar"):
			_fail("Fence preview must hide the distant LOD batch so it does not overlap the detailed near geometry.")
			return false
		if component_name in ["Wood", "Metal"] and fence_batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			_fail("Wood and Metal preview fence batches must cast preview-only shadows for a clean sculpted finish.")
			return false
		if fence_batch.name == "NorthBoardsNear":
			near_board_batch_visible = true
		if fence_batch.name == "ConcretePavement":
			if component_name != "Glass" or fence_batch.multimesh == null or fence_batch.multimesh.instance_count != 1:
				_fail("Only the Glass fence preview may show one cropped concrete footing strip.")
				return false
			glass_footing_visible = true
		elif not fence_batch.name.begins_with("North") or fence_batch.multimesh == null or fence_batch.multimesh.instance_count <= 0 or fence_batch.multimesh.instance_count >= 150:
			_fail("Fence preview must contain only cropped batches from one side, not full-perimeter batches.")
			return false
		visible_geometry_count += 1
	if component_name in ["Wood", "Metal"] and not near_board_batch_visible:
		_fail("Wood and Metal fence previews must show their detailed near-LOD board batch.")
		return false
	if component_name == "Glass" and not glass_footing_visible:
		_fail("The Glass fence preview must retain its own low concrete footing strip.")
		return false

	for item in _get_descendants(model_root):
		if not (item is MeshInstance3D):
			continue
		var fence_piece := item as MeshInstance3D
		if not fence_piece.visible:
			continue
		if component_name != "Bricks" or not [ "NorthWallLeft", "NorthBeltLeft", "NorthCopingLeft" ].has(fence_piece.name):
			_fail("Fence preview must not show plot or unrelated geometry beside the selected fence component.")
			return false
		if fence_piece.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			_fail("Brick preview wall, belt and coping must cast preview-only shadows for clear sculpted edges.")
			return false
		var brick_box := fence_piece.mesh as BoxMesh
		if brick_box == null or brick_box.size.x > 7.65:
			_fail("Brick fence preview must crop its wall, belt and coping meshes to the gate-width display panel.")
			return false
		brick_preview_piece_names.append(fence_piece.name)
		var brick_material := brick_box.material as StandardMaterial3D
		if fence_piece.name == "NorthCopingLeft":
			if brick_material == null or brick_material.resource_path != "res://scenes/world/world_brick_fence_coping_material.tres":
				_fail("The Brick preview coping must keep its exact graphite concrete cap material.")
				return false
		else:
			if (
				brick_material == null
				or brick_material.resource_path != "res://scenes/world/world_brick_fence_north_south_material.tres"
				or brick_material.albedo_texture == null
				or brick_material.albedo_texture.resource_path != "res://Textures/Bricks/file_00000000aa1491f485401d8a9630e707_diffuse.jpg"
				or brick_material.normal_texture == null
				or brick_material.normal_texture.resource_path != "res://Textures/Bricks/file_00000000aa1491f485401d8a9630e707_normal.jpg"
				or brick_material.roughness_texture == null
				or brick_material.roughness_texture.resource_path != "res://Textures/Bricks/file_00000000aa1491f485401d8a9630e707_roughness.jpg"
				or brick_material.ao_texture == null
				or brick_material.ao_texture.resource_path != "res://Textures/Bricks/file_00000000aa1491f485401d8a9630e707_ao.jpg"
				or not brick_material.uv1_scale.is_equal_approx(Vector3(0.25, 0.625, 0.25))
				or not brick_material.uv1_triplanar
				or not brick_material.uv1_world_triplanar
			):
				_fail("Brick preview wall and belt must preserve the exact shared World Bricks PBR maps and world-space texture scale.")
				return false
		visible_geometry_count += 1
	if component_name == "Bricks":
		for required_piece in ["NorthWallLeft", "NorthBeltLeft", "NorthCopingLeft"]:
			if not brick_preview_piece_names.has(required_piece):
				_fail("Brick preview must retain the complete textured wall, belt and graphite coping assembly.")
				return false

	if visible_geometry_count == 0:
		var debug_summary: Array[String] = []
		var debug_descendants := _get_descendants(model_root)
		for debug_node in debug_descendants:
			if debug_node is MultiMeshInstance3D:
				var debug_batch := debug_node as MultiMeshInstance3D
				var debug_count := debug_batch.multimesh.instance_count if debug_batch.multimesh != null else -1
				debug_summary.append("%s<%s> visible=%s instances=%d" % [debug_node.name, debug_node.get_class(), str(debug_node.visible), debug_count])
			elif debug_node is MeshInstance3D:
				var debug_mesh := debug_node as MeshInstance3D
				debug_summary.append("%s<%s> visible=%s" % [debug_node.name, debug_node.get_class(), str(debug_mesh.visible)])
			else:
				debug_summary.append("%s<%s>" % [debug_node.name, debug_node.get_class()])
		_fail("Fence preview has no visible batches (descendants=%d): %s" % [debug_descendants.size(), " | ".join(debug_summary)])
		return false
	return true

func _check_selector(
	selector: HBoxContainer,
	previous_button: Button,
	heading: Label,
	next_button: Button,
	expected_text: String,
	expected_index: int,
	item_count: int,
	selector_name: String
) -> bool:
	if selector.get_child_count() != 3:
		_fail("%s selector must contain exactly two arrows and one heading." % selector_name)
		return false
	if heading.text != expected_text:
		_fail("%s selector must display %s." % [selector_name, expected_text])
		return false
	if previous_button.disabled != (expected_index == 0) or next_button.disabled != (expected_index == item_count - 1):
		_fail("%s selector must disable arrows only at its first and final options." % selector_name)
		return false
	return true


func _check_arrow_scripts(previous_button: Button, next_button: Button, selector_name: String) -> bool:
	if previous_button.get_script() == null or previous_button.get_script().resource_path != ARROW_SCRIPT_PATH:
		_fail("%s Previous button must reuse the Phone Worksite glass arrow script." % selector_name)
		return false
	if next_button.get_script() == null or next_button.get_script().resource_path != ARROW_SCRIPT_PATH:
		_fail("%s Next button must reuse the Phone Worksite glass arrow script." % selector_name)
		return false
	if bool(previous_button.get("points_right")) or not bool(next_button.get("points_right")):
		_fail("%s selector arrows must point in their matching directions." % selector_name)
		return false
	return true


func _check_selector_center(selector: HBoxContainer, controls_host: Control, selector_name: String) -> bool:
	var selector_center := selector.get_global_rect().get_center()
	var controls_center := controls_host.get_global_rect().get_center()
	if selector_center.distance_to(controls_center) > 2.0:
		_fail("%s selector must be centered inside PlotSectionContentHost." % selector_name)
		return false
	return true


func _fail(message: String) -> void:
	push_error("PLOT_WORKSITE_LAYOUT_SMOKE_TEST: FAIL - " + message)
	quit(1)
