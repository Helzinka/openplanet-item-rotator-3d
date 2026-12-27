const int RingSegments = 64;
const float HandleHoverPixels = 10.0f;
const float MinArrowPixels = 15.0f;  // an arrow pointing at the camera cannot be dragged
const float PickHoverPixels = 90.0f;
const float PickShowPixels = 260.0f;
const float GuideLength = 2000.0f; // metres, on each side of the item
const float GuideNearDepth = 1.0f; // metres in front of the camera
const float OutOfReach = 100000.0f;
const vec4 ColorSelected = vec4(1.0f, 0.6f, 0.1f, 1.0f);
const vec4 ColorWhite = vec4(1.0f, 1.0f, 1.0f, 1.0f);

int g_font = nvg::LoadFont("DroidSans.ttf");

ItemRef@ g_pickHover = null;
int g_hoverAxis = -1; // -1: no ring or arrow under the mouse
vec2 g_hoverTangent;

float g_scale = 1.0f;
vec3[] g_ringPoints(3 * (RingSegments + 1)); // on screen, one ring after the other

void Render()
{
    // After Alt+Tab, the release of Alt or Ctrl goes to the other window.
    if (!GetApp().InputPort.IsFocused) {
        g_altDown = false;
        g_ctrlDown = false;
    }

    auto editor = GetEditor();
    if (!IsActive(editor)) {
        LeaveView(editor);
        return;
    }

    g_scale = Math::Max(1.0f, UI::GetScale());
    g_hoverAxis = -1;
    if (g_mode == ViewMode::Drag) UpdateDrag(editor);

    if (g_mode == ViewMode::Pick) DrawPick(editor);
    else if (FindSelected(editor) !is null) DrawSelected();
    if (g_mode == ViewMode::Drag) DrawDragHelp();

    UpdateInputLock(editor);
}

void LeaveView(CGameCtnEditorFree@ editor)
{
    if (g_mode == ViewMode::Drag) CancelDrag();
    g_mode = ViewMode::Idle;
    g_hoverAxis = -1;
    @g_pickHover = null;
    SetInputLock(editor, false);
}

// Metres; about constant on screen.
float HandleRadius(const vec3 &in center)
{
    return Math::Max(2.0f, Math::Distance(Camera::GetCurrentPosition(), center) * 0.16f);
}

void DrawSelected()
{
    vec3 center = g_editPos;
    float radius = HandleRadius(center);

    DrawOrientedBox(center, RotationMatrix(g_editDeg), radius * 0.4f);
    if (S_ShowHandles) DrawHandles(center, radius);

    vec3 screen = Camera::ToScreen(center);
    if (screen.z >= 0) return; // behind the camera, here and below
    DrawDot(screen.xy, 6.0f, ColorSelected);
    DrawLabel(screen.xy + vec2(14, -14) * g_scale, ShortName(g_selected.Model), ColorSelected);
}

void DrawHandles(const vec3 &in center, float radius)
{
    bool dragging = g_mode == ViewMode::Drag;
    if (!S_MoveTool) {
        for (int axis = 0; axis < 3; axis++) {
            if (IsHandleShown(axis)) ProjectRing(center, radius, axis);
        }
    }
    if (CanHoverHandles()) FindHoveredHandle(center, radius);
    if (dragging && S_MoveTool) DrawGuide(center);

    for (int axis = 0; axis < 3; axis++) {
        if (!IsHandleShown(axis)) continue;
        bool strong = dragging || axis == g_hoverAxis;
        float width = (strong ? 6.0f : 3.0f) * g_scale;
        if (S_MoveTool) DrawArrow(center, radius, axis, width);
        else DrawRing(axis, width);
    }
}

bool IsHandleShown(int axis)
{
    return g_mode == ViewMode::Drag ? axis == g_dragAxis : IsAxisShown(axis);
}

// With Alt or a button already held, the user is moving the camera.
bool CanHoverHandles()
{
    return g_mode == ViewMode::Idle && !g_altDown && !IsAnyMouseButtonDown()
        && !UI::WantCaptureMouse() && !IsGameDialogOpen();
}

void FindHoveredHandle(const vec3 &in center, float radius)
{
    float best = HandleHoverPixels * g_scale;
    vec2 mouse = UI::GetMousePos();

    for (int axis = 0; axis < 3; axis++) {
        if (!IsHandleShown(axis)) continue;
        vec2 tangent;
        float dist;
        if (S_MoveTool) dist = ArrowDistance(center, radius, axis, mouse);
        else dist = RingDistance(axis, mouse, tangent);
        if (dist < best) {
            best = dist;
            g_hoverAxis = axis;
            g_hoverTangent = tangent;
        }
    }
}

void ProjectRing(const vec3 &in center, float radius, int axis)
{
    vec3 u = RingPoint(g_editDeg, axis, 0) * radius;
    vec3 v = RingPoint(g_editDeg, axis, 90) * radius;
    int first = axis * (RingSegments + 1);
    for (int i = 0; i <= RingSegments; i++) {
        float t = i * 2.0f * Math::PI / RingSegments;
        g_ringPoints[first + i] = Camera::ToScreen(center + u * Math::Cos(t) + v * Math::Sin(t));
    }
}

void DrawRing(int axis, float width)
{
    int first = axis * (RingSegments + 1);
    nvg::BeginPath();
    bool pen = false;
    for (int i = 0; i <= RingSegments; i++) {
        vec3 screen = g_ringPoints[first + i];
        if (screen.z >= 0) {
            pen = false;
            continue;
        }
        if (pen) nvg::LineTo(screen.xy);
        else nvg::MoveTo(screen.xy);
        pen = true;
    }
    nvg::StrokeColor(AxisColor(axis));
    nvg::StrokeWidth(width);
    nvg::Stroke();
}

// `tangent`: how many pixels the closest point moves when the item turns by one radian.
float RingDistance(int axis, const vec2 &in mouse, vec2 &out tangent)
{
    int first = axis * (RingSegments + 1);
    float segment = 2.0f * Math::PI / RingSegments;
    float best = OutOfReach;

    vec3 previous = g_ringPoints[first];
    for (int i = 1; i <= RingSegments; i++) {
        vec3 current = g_ringPoints[first + i];
        if (previous.z < 0 && current.z < 0) {
            float dist = SegmentDistance(mouse, previous.xy, current.xy);
            if (dist < best) {
                best = dist;
                tangent = (current.xy - previous.xy) / segment;
            }
        }
        previous = current;
    }
    return best;
}

void DrawArrow(const vec3 &in center, float radius, int axis, float width)
{
    vec3 base = Camera::ToScreen(center);
    vec3 tip = Camera::ToScreen(center + AxisDirection(axis) * radius);
    if (base.z >= 0 || tip.z >= 0) return;

    vec2 dir = (tip.xy - base.xy).Normalized();
    vec2 side = vec2(-dir.y, dir.x);
    vec2 neck = tip.xy - dir * width * 3.0f;

    nvg::BeginPath();
    nvg::MoveTo(base.xy);
    nvg::LineTo(neck);
    nvg::StrokeColor(AxisColor(axis));
    nvg::StrokeWidth(width);
    nvg::Stroke();

    nvg::BeginPath();
    nvg::MoveTo(tip.xy);
    nvg::LineTo(neck + side * width * 1.6f);
    nvg::LineTo(neck - side * width * 1.6f);
    nvg::ClosePath();
    nvg::FillColor(AxisColor(axis));
    nvg::Fill();
}

float ArrowDistance(const vec3 &in center, float radius, int axis, const vec2 &in mouse)
{
    vec3 base = Camera::ToScreen(center);
    vec3 tip = Camera::ToScreen(center + AxisDirection(axis) * radius);
    if (base.z >= 0 || tip.z >= 0) return OutOfReach;
    if (Math::Distance(base.xy, tip.xy) < MinArrowPixels * g_scale) return OutOfReach;
    // The first part is left out: the 3 arrows meet there.
    return SegmentDistance(mouse, base.xy + (tip.xy - base.xy) * 0.2f, tip.xy);
}

// Where the mouse is along an axis, in metres from `origin`. Exact in perspective:
// a point at distance t shows up at t * slope / (1 + t * depth) from the origin.
float AxisDistance(const vec3 &in origin, int axis, const vec2 &in mouse)
{
    float probe = HandleRadius(origin) * 0.1f;
    vec3 a = Camera::ToScreen(origin);
    vec3 b = Camera::ToScreen(origin + AxisDirection(axis) * probe);
    if (a.z >= 0 || b.z >= 0) return 0.0f;

    vec2 slope = (b.xy - a.xy) * (b.z / (a.z * probe)); // pixels per metre at the origin
    float depth = (b.z - a.z) / (a.z * probe);          // relative depth change per metre
    float pixelsPerMetre = Math::Max(slope.Length(), 0.0001f);
    float pixels = Math::Dot(mouse - a.xy, slope) / pixelsPerMetre;
    // The floor stops the item from flying off near the vanishing point.
    return pixels / Math::Max(pixelsPerMetre - pixels * depth, pixelsPerMetre * 0.05f);
}

void DrawGuide(const vec3 &in center)
{
    vec3 reach = AxisDirection(g_dragAxis) * GuideLength;
    vec3 from = center - reach;
    vec3 to = center + reach;
    vec3 a = Camera::ToScreen(from);
    vec3 b = Camera::ToScreen(to);
    bool fromHidden = a.z > -GuideNearDepth;
    bool toHidden = b.z > -GuideNearDepth;
    if (fromHidden && toHidden) return;
    if (fromHidden) a = Camera::ToScreen(ClipToFront(from, a.z, to, b.z));
    else if (toHidden) b = Camera::ToScreen(ClipToFront(to, b.z, from, a.z));

    vec4 color = AxisColor(g_dragAxis);
    color.w = 0.5f;
    nvg::BeginPath();
    nvg::MoveTo(a.xy);
    nvg::LineTo(b.xy);
    nvg::StrokeColor(color);
    nvg::StrokeWidth(1.5f * g_scale);
    nvg::Stroke();
}

// Point of the segment that is GuideNearDepth in front of the camera. The `z` given
// by Camera::ToScreen is the depth, negative in front, and is linear along a line.
vec3 ClipToFront(const vec3 &in hidden, float hiddenZ, const vec3 &in visible, float visibleZ)
{
    float t = (-GuideNearDepth - hiddenZ) / (visibleZ - hiddenZ);
    return hidden + (visible - hidden) * t;
}

float SegmentDistance(const vec2 &in p, const vec2 &in a, const vec2 &in b)
{
    vec2 ab = b - a;
    float t = Math::Dot(p - a, ab) / Math::Max(ab.LengthSquared(), 0.0001f);
    return Math::Distance(p, a + ab * Math::Clamp(t, 0.0f, 1.0f));
}

// Shows the requested place and orientation: the item itself only changes on release.
void DrawOrientedBox(const vec3 &in center, const mat4 &in rotation, float size)
{
    vec3[] corners(8);
    for (int i = 0; i < 8; i++) {
        vec3 corner = vec3(
            (i & 1) == 0 ? -size : size,
            (i & 2) == 0 ? -size : size,
            (i & 4) == 0 ? -size : size
        );
        corners[i] = Camera::ToScreen(center + (rotation * corner).xyz);
    }

    nvg::BeginPath();
    for (int i = 0; i < 8; i++) {
        for (int bit = 1; bit < 8; bit *= 2) {
            if ((i & bit) != 0) continue;
            vec3 a = corners[i];
            vec3 b = corners[i | bit];
            if (a.z >= 0 || b.z >= 0) continue;
            nvg::MoveTo(a.xy);
            nvg::LineTo(b.xy);
        }
    }
    nvg::StrokeColor(ColorSelected);
    nvg::StrokeWidth(2.0f * g_scale);
    nvg::Stroke();
}

void DrawPick(CGameCtnEditorFree@ editor)
{
    @g_pickHover = null;
    vec2 mouse = UI::GetMousePos();
    auto map = editor.Challenge;
    int best = -1;
    float bestScore = 0.0f;
    vec2 bestPos;

    if (map !is null && !UI::WantCaptureMouse()) {
        nvg::BeginPath();
        for (uint i = 0; i < map.AnchoredObjects.Length; i++) {
            auto item = map.AnchoredObjects[i];
            if (item is null) continue;
            vec3 screen = Camera::ToScreen(item.AbsolutePositionInMap);
            if (screen.z >= 0) continue;
            float dist = Math::Distance(screen.xy, mouse);
            if (dist > PickShowPixels * g_scale) continue;
            nvg::Circle(screen.xy, 4.0f * g_scale);

            if (dist > PickHoverPixels * g_scale) continue;
            float score = dist - screen.z * 0.05f; // prefers items close to the camera
            if (best < 0 || score < bestScore) {
                best = int(i);
                bestScore = score;
                bestPos = screen.xy;
            }
        }
        nvg::FillColor(vec4(1.0f, 1.0f, 1.0f, 0.7f));
        nvg::Fill();
    }

    if (best >= 0) {
        @g_pickHover = ItemRef(map.AnchoredObjects[best], uint(best));
        DrawDot(bestPos, 9.0f, ColorSelected);
        DrawLabel(bestPos + vec2(16, -16) * g_scale, ShortName(g_pickHover.Model), ColorSelected);
    }
    DrawLabel(mouse + vec2(24, 34) * g_scale, "Click: pick  |  Click on nothing: deselect", ColorWhite);
    DrawLabel(mouse + vec2(24, 58) * g_scale, "Alt: move the camera  |  Esc: cancel", ColorWhite);
}

void ConfirmPick()
{
    Pick(g_pickHover);
    @g_pickHover = null;
    g_mode = ViewMode::Idle;
}

void DrawDragHelp()
{
    vec2 pos = UI::GetMousePos() + vec2(24, 34) * g_scale;
    string change = S_MoveTool
        ? Text::Format("%+.2f", g_delta) + " m  =  "
            + Text::Format("%.2f", Math::Dot(g_editPos, AxisDirection(g_dragAxis))) + " m"
        : Text::Format("%+.1f", g_delta) + "°  =  "
            + Text::Format("%.1f", AngleOf(g_editDeg, g_dragAxis)) + "°";

    DrawLabel(pos, AxisLabel(g_dragAxis) + "  |  " + change, AxisColor(g_dragAxis));
    DrawLabel(pos + vec2(0, 24) * g_scale, "Release: apply  |  Right click or Esc: cancel", ColorWhite);
}

void DrawDot(const vec2 &in pos, float radius, const vec4 &in color)
{
    nvg::BeginPath();
    nvg::Circle(pos, radius * g_scale);
    nvg::FillColor(color);
    nvg::Fill();
    nvg::StrokeColor(vec4(0, 0, 0, 1));
    nvg::StrokeWidth(2.0f * g_scale);
    nvg::Stroke();
}

void DrawLabel(const vec2 &in pos, const string &in text, const vec4 &in color)
{
    nvg::FontFace(g_font);
    nvg::FontSize(20.0f * g_scale);
    nvg::TextAlign(nvg::Align::Left | nvg::Align::Middle);
    nvg::FillColor(vec4(0, 0, 0, 1));
    nvg::Text(pos + vec2(2, 2), text);
    nvg::FillColor(color);
    nvg::Text(pos, text);
}
