// The editor stays paused while a key or button used by the plugin is held,
// or it would act on it too (a click places an item).
const uint64 OwnTimeout = 1500; // ms, in case a release gets lost
const int LockFrames = 3;

bool g_ownLeft = false;
bool g_ownRight = false;
uint64 g_ownSince = 0;
int g_ownKey = -1;
uint64 g_ownKeySince = 0;
bool g_altDown = false;
bool g_ctrlDown = false;

bool g_locked = false;
bool g_lockPrevious = false;
int g_lockFrames = 0;

UI::InputBlocking Blocking(bool block)
{
    return block ? UI::InputBlocking::Block : UI::InputBlocking::DoNothing;
}

UI::InputBlocking OnKeyPress(bool down, VirtualKey key)
{
    int code = int(key);
    if (key == VirtualKey::Menu) g_altDown = down;
    if (key == VirtualKey::Control) g_ctrlDown = down;
    if (!down) {
        if (code == g_ownKey) g_ownKey = -1;
        return UI::InputBlocking::DoNothing;
    }

    auto editor = GetEditor();
    if (!IsActive(editor)) return UI::InputBlocking::DoNothing;

    bool isRepeat = code == g_ownKey && Time::Now < g_ownKeySince + OwnTimeout;
    if (isRepeat) {
        g_ownKeySince = Time::Now;
        return UI::InputBlocking::Block;
    }

    bool used = HandleKey(key);
    if (used) {
        g_ownKey = code;
        g_ownKeySince = Time::Now;
        PauseEditorNow(editor);
    }
    return Blocking(used);
}

// Returns true if the game must not get this key.
bool HandleKey(VirtualKey key)
{
    if (g_mode == ViewMode::Drag) {
        if (key != VirtualKey::Escape) return false;
        CancelDrag();
        return true;
    }
    if (g_mode == ViewMode::Pick) {
        if (key != VirtualKey::Escape && key != S_KeyPick) return false;
        g_mode = ViewMode::Idle;
        return true;
    }
    if (g_ctrlDown || g_altDown) return false;
    if (UI::WantCaptureKeyboard() || IsGameDialogOpen()) return false;
    if (key == S_KeyPick) {
        g_mode = ViewMode::Pick;
        return true;
    }
    return HandleToolKey(key);
}

bool HandleToolKey(VirtualKey key)
{
    if (!S_ToolKeys || !S_ShowHandles) return false;
    if (FindSelected(GetEditor()) is null) return false;

    if (key == S_KeyRotate) ChooseTool(false);
    else if (key == S_KeyMove) ChooseTool(true);
    else if (key == S_KeyAxisX) ToggleAxisFilter(AxisX);
    else if (key == S_KeyAxisY) ToggleAxisFilter(AxisY);
    else if (key == S_KeyAxisZ) ToggleAxisFilter(AxisZ);
    else return false;
    return true;
}

UI::InputBlocking OnMouseButton(bool down, int button, int x, int y)
{
    auto editor = GetEditor();
    if (button > 1 || !IsActive(editor)) return UI::InputBlocking::DoNothing;

    bool left = button == 0;
    if (!down) return Blocking(HandleMouseUp(editor, left));

    bool used = HandleMouseDown(editor, left);
    if (left) g_ownLeft = used;
    else g_ownRight = used;
    if (used) {
        g_ownSince = Time::Now;
        PauseEditorNow(editor);
    }
    return Blocking(used);
}

bool HandleMouseDown(CGameCtnEditorFree@ editor, bool left)
{
    if (g_mode == ViewMode::Drag) {
        if (left) ConfirmDrag(editor);
        else CancelDrag();
        return true;
    }
    if (g_altDown || UI::WantCaptureMouse()) return false;
    if (g_mode == ViewMode::Pick) {
        if (left) ConfirmPick();
        else g_mode = ViewMode::Idle;
        return true;
    }
    if (left && g_hoverAxis >= 0 && FindSelected(editor) !is null) {
        BeginDrag(g_hoverAxis, g_hoverTangent);
        return true;
    }
    return false;
}

bool HandleMouseUp(CGameCtnEditorFree@ editor, bool left)
{
    if (left && g_mode == ViewMode::Drag) ConfirmDrag(editor);

    bool owned = left ? g_ownLeft : g_ownRight;
    if (left) g_ownLeft = false;
    else g_ownRight = false;
    return owned;
}

bool IsAnyMouseButtonDown()
{
    return UI::IsMouseDown(UI::MouseButton::Left)
        || UI::IsMouseDown(UI::MouseButton::Right)
        || UI::IsMouseDown(UI::MouseButton::Middle);
}

void UpdateInputLock(CGameCtnEditorFree@ editor)
{
    bool busy = g_mode != ViewMode::Idle;
    if (busy) g_ownSince = Time::Now;

    bool holdingButton = (g_ownLeft || g_ownRight) && Time::Now < g_ownSince + OwnTimeout;
    bool holdingKey = g_ownKey >= 0 && Time::Now < g_ownKeySince + OwnTimeout;
    if (busy || g_hoverAxis >= 0 || holdingButton || holdingKey) g_lockFrames = LockFrames;
    else if (g_lockFrames > 0) g_lockFrames--;

    bool cameraWanted = g_altDown && g_mode == ViewMode::Pick;
    SetInputLock(editor, g_lockFrames > 0 && !cameraWanted);
}

// The game reads the key or click right after this event: the next frame is too late.
void PauseEditorNow(CGameCtnEditorFree@ editor)
{
    g_lockFrames = LockFrames;
    SetInputLock(editor, true);
}

// Called every frame while the pause lasts: a title's script could reset it.
void SetInputLock(CGameCtnEditorFree@ editor, bool lock)
{
    if (editor is null || editor.PluginMapType is null) {
        g_locked = false;
        return;
    }
    auto pmt = editor.PluginMapType;
    if (lock) {
        if (!g_locked) g_lockPrevious = pmt.EnableEditorInputsCustomProcessing;
        pmt.EnableEditorInputsCustomProcessing = true;
    } else if (g_locked) {
        pmt.EnableEditorInputsCustomProcessing = g_lockPrevious;
    }
    g_locked = lock;
}

void OnDisabled()
{
    LeaveView(GetEditor());
}

void OnDestroyed()
{
    LeaveView(GetEditor());
}
