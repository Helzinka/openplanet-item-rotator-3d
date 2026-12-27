[Setting category="General" name="Window open (closed = plugin paused)"]
bool S_WindowOpen = true;

[Setting category="General" name="Rotation step (degrees)"]
float S_Step = 15.0f;

[Setting category="General" name="Move step (metres)"]
float S_MoveStep = 1.0f;

[Setting category="General" name="Snap to step while dragging"]
bool S_Snap = true;

[Setting category="General" name="Show handles around the picked item"]
bool S_ShowHandles = true;

[Setting category="Shortcuts" name="Pick an item"]
VirtualKey S_KeyPick = VirtualKey::H;

[Setting category="Shortcuts" name="Enable the shortcuts below (only while an item is picked)"]
bool S_ToolKeys = true;

[Setting category="Shortcuts" name="Rotate"]
VirtualKey S_KeyRotate = VirtualKey::R;

[Setting category="Shortcuts" name="Move"]
VirtualKey S_KeyMove = VirtualKey::M;

[Setting category="Shortcuts" name="X axis only (press again for all axes)"]
VirtualKey S_KeyAxisX = VirtualKey::X;

[Setting category="Shortcuts" name="Y axis only (press again for all axes)"]
VirtualKey S_KeyAxisY = VirtualKey::Y;

[Setting category="Shortcuts" name="Z axis only (press again for all axes)"]
VirtualKey S_KeyAxisZ = VirtualKey::Z;

[Setting hidden]
bool S_MoveTool = false;

const string PluginName = "Item Rotator 3D";
const string WindowTitle = "\\$fb3" + Icons::Cube + "\\$z " + PluginName;
const float FastRotateStep = 90.0f;
const float FastMoveStep = 32.0f;

void Notify(const string &in text)
{
    UI::ShowNotification(PluginName, text, 5000);
}

void RenderMenu()
{
    if (UI::MenuItem(WindowTitle, "", S_WindowOpen)) {
        S_WindowOpen = !S_WindowOpen;
    }
}

void RenderInterface()
{
    auto editor = GetEditor();
    if (!IsActive(editor)) return;

    UI::SetNextWindowSize(400, 520, UI::Cond::FirstUseEver);
    if (UI::Begin(WindowTitle, S_WindowOpen, UI::WindowFlags::NoCollapse)) {
        UI::BeginDisabled(g_mode == ViewMode::Drag);
        RenderTool();
        UI::Separator();
        RenderCopiedItem(editor);
        UI::Separator();
        RenderSelected(editor);
        UI::EndDisabled();
        UI::Separator();
        RenderStatus();
    }
    UI::End();
}

void RenderTool()
{
    if (UI::RadioButton("Rotate", !S_MoveTool)) ChooseTool(false);
    UI::SameLine();
    if (UI::RadioButton("Move", S_MoveTool)) ChooseTool(true);

    if (UI::RadioButton("All axes", g_axisFilter == AxisAll)) g_axisFilter = AxisAll;
    for (int axis = 0; axis < 3; axis++) {
        UI::SameLine();
        if (UI::RadioButton(AxisLabel(axis), g_axisFilter == axis)) g_axisFilter = axis;
    }

    if (S_MoveTool) {
        S_MoveStep = UI::InputFloat("Step (m)", S_MoveStep, 0.1f, 1.0f, "%.2f");
        S_MoveStep = RenderStepButtons(S_MoveStep, { 0.1f, 0.5f, 1.0f, 8.0f, 32.0f }, " m");
    } else {
        S_Step = UI::InputFloat("Step (°)", S_Step, 1.0f, 5.0f, "%.2f");
        S_Step = RenderStepButtons(S_Step, { 1.0f, 5.0f, 15.0f, 45.0f, 90.0f }, "°");
    }

    S_Snap = UI::Checkbox("Snap to step", S_Snap);
    UI::SameLine();
    S_ShowHandles = UI::Checkbox("Show handles", S_ShowHandles);
}

float RenderStepButtons(float current, float[]@ presets, const string &in unit)
{
    for (uint i = 0; i < presets.Length; i++) {
        if (i > 0) UI::SameLine();
        if (UI::Button(tostring(presets[i]) + unit)) current = presets[i];
    }
    return current;
}

void RenderCopiedItem(CGameCtnEditorFree@ editor)
{
    UI::BeginDisabled(!IsCursorRotated(editor));
    if (UI::Button("Reset copied item rotation to 0°")) startnew(ResetCursorRotation);
    UI::EndDisabled();
}

void RenderSelected(CGameCtnEditorFree@ editor)
{
    if (UI::Button("Pick an item (" + tostring(S_KeyPick) + ")")) g_mode = ViewMode::Pick;
    UI::SameLine();
    if (UI::Button("Select last placed")) SelectLast(editor);

    if (FindSelected(editor) is null) {
        UI::TextDisabled("No item picked.");
        return;
    }

    UI::TextWrapped("\\$fb3" + g_selected.Model);
    RenderRotationFields();
    RenderPositionFields();

    UI::BeginDisabled(!HasPendingEdits());
    if (UI::Button("Apply")) startnew(ApplyToSelected);
    UI::SameLine();
    if (UI::Button("Reset")) ResetEdits();
    UI::EndDisabled();
    UI::SameLine();
    if (UI::Button("Deselect")) Pick(null);
}

void RenderRotationFields()
{
    float step = GetRotateStep();
    UI::Text("Rotation (°)");
    UI::PushID("rotation");
    g_editDeg.x = UI::InputFloat("X (pitch)", g_editDeg.x, step, FastRotateStep, "%.2f");
    g_editDeg.y = UI::InputFloat("Y (roll)", g_editDeg.y, step, FastRotateStep, "%.2f");
    g_editDeg.z = UI::InputFloat("Z (yaw)", g_editDeg.z, step, FastRotateStep, "%.2f");
    UI::PopID();
    UI::BeginDisabled(IsClose(ToDegrees(g_selected.Rot), vec3(0, 0, 0)));
    if (UI::Button("Set rotation to 0°")) ResetSelectedRotation();
    UI::EndDisabled();
}

// The game stores the height in `y`; the interface calls it Z, like the arrows.
void RenderPositionFields()
{
    float step = GetMoveStep();
    UI::Text("Position (m)");
    UI::PushID("position");
    g_editPos.x = UI::InputFloat("X", g_editPos.x, step, FastMoveStep, "%.3f");
    g_editPos.z = UI::InputFloat("Y", g_editPos.z, step, FastMoveStep, "%.3f");
    g_editPos.y = UI::InputFloat("Z (height)", g_editPos.y, step, FastMoveStep, "%.3f");
    UI::PopID();
}

void RenderStatus()
{
    if (IsGameDialogOpen()) {
        UI::TextDisabled("Game dialog open: shortcuts paused.");
        return;
    }
    if (g_selected is null) {
        UI::TextWrapped("Press " + tostring(S_KeyPick) + ", then click an item.");
        return;
    }
    if (!S_ShowHandles) {
        UI::TextWrapped("Edit the values, then click Apply.");
        return;
    }

    UI::TextWrapped(S_MoveTool ? "Drag an arrow to move the item." : "Drag a ring to rotate the item.");
    if (S_ToolKeys) {
        UI::TextWrapped("Shortcuts: " + tostring(S_KeyRotate) + " rotate, " + tostring(S_KeyMove) + " move, "
            + tostring(S_KeyAxisX) + " / " + tostring(S_KeyAxisY) + " / " + tostring(S_KeyAxisZ)
            + " one axis only (press again for all axes).");
    }
}
