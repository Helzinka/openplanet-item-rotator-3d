enum ViewMode
{
    Idle,
    Pick,
    Drag
}

const float MinPixelsPerRad = 40.0f; // keeps a ring seen edge-on from spinning too fast

ViewMode g_mode = ViewMode::Idle;

int g_dragAxis = AxisX;
vec3 g_startDeg;
vec3 g_startPos;
float g_delta = 0.0f; // degrees or metres
vec2 g_mouseStart;
vec2 g_ringTangent; // pixels per radian
bool g_sawButtonDown = false;

void BeginDrag(int axis, const vec2 &in ringTangent)
{
    g_dragAxis = axis;
    g_startDeg = g_editDeg;
    g_startPos = g_editPos;
    g_delta = 0.0f;
    g_mouseStart = UI::GetMousePos();
    g_ringTangent = ringTangent;
    g_sawButtonDown = false;
    g_mode = ViewMode::Drag;
}

float DraggedAngle()
{
    vec2 move = UI::GetMousePos() - g_mouseStart;
    float pixelsPerRad = Math::Max(g_ringTangent.Length(), MinPixelsPerRad);
    return Math::ToDeg(Math::Dot(move, g_ringTangent.Normalized()) / pixelsPerRad);
}

float DraggedDistance()
{
    return AxisDistance(g_startPos, g_dragAxis, UI::GetMousePos())
        - AxisDistance(g_startPos, g_dragAxis, g_mouseStart);
}

float SnapTo(float value, float step)
{
    return S_Snap ? Math::Round(value / step) * step : value;
}

// Returns false if the item is gone.
bool FollowMouse(CGameCtnEditorFree@ editor)
{
    if (FindSelected(editor) is null) {
        g_mode = ViewMode::Idle;
        return false;
    }

    if (S_MoveTool) {
        g_delta = SnapTo(DraggedDistance(), GetMoveStep());
        g_editPos = g_startPos + AxisDirection(g_dragAxis) * g_delta;
    } else {
        g_delta = SnapTo(DraggedAngle(), GetRotateStep());
        g_editDeg = WithAngle(g_startDeg, g_dragAxis, WrapDeg(AngleOf(g_startDeg, g_dragAxis) + g_delta));
    }
    return true;
}

void UpdateDrag(CGameCtnEditorFree@ editor)
{
    // The release event can get lost (Alt+Tab, mouse over a window).
    bool held = UI::IsMouseDown();
    if (g_sawButtonDown && !held) {
        ConfirmDrag(editor);
        return;
    }
    if (held) g_sawButtonDown = true;
    FollowMouse(editor);
}

void ConfirmDrag(CGameCtnEditorFree@ editor)
{
    if (!FollowMouse(editor)) return;
    g_mode = ViewMode::Idle;
    if (g_delta != 0.0f) startnew(ApplyToSelected);
}

void CancelDrag()
{
    g_editDeg = g_startDeg;
    g_editPos = g_startPos;
    g_mode = ViewMode::Idle;
}
