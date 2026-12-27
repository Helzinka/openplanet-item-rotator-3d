// Never keep a handle to a placed item from one frame to the next: undo and redo
// recreate every item of the map, and an old handle crashes the game.
class ItemRef
{
    string Model;
    vec3 Pos;
    vec3 Rot; // radians: pitch, roll, yaw
    uint Index;

    ItemRef(CGameCtnAnchoredObject@ item, uint index)
    {
        Model = ModelName(item);
        Pos = item.AbsolutePositionInMap;
        Rot = RotationOf(item);
        Index = index;
    }

    bool SamePlace(CGameCtnAnchoredObject@ item)
    {
        return item !is null
            && Math::Distance2(item.AbsolutePositionInMap, Pos) < SamePlaceLimit
            && ModelName(item) == Model;
    }
}

ItemRef@ g_selected = null;

vec3 g_editDeg; // pitch, roll, yaw
vec3 g_editPos; // y is the height

vec3[] g_places; // where the picked item has been, to follow it through undo and redo

const uint MaxPlaces = 100;
const float MaxDistanceFromMap = 2048.0f;
const float MaxTypedAngle = 36000.0f;

const float SamePlaceLimit = 0.0001f; // squared metres
const float SameRotationLimit = 0.000001f; // squared radians
const float KeptRotationLimit = 0.0001f; // squared radians
const float EditTolerance = 0.0005f; // degrees or metres

string ModelName(CGameCtnAnchoredObject@ item)
{
    if (item.ItemModel is null) return "";
    return item.ItemModel.IdName;
}

vec3 RotationOf(CGameCtnAnchoredObject@ item)
{
    return vec3(item.Pitch, item.Roll, item.Yaw);
}

bool SameRotation(CGameCtnAnchoredObject@ item, const vec3 &in rot)
{
    return Math::Distance2(RotationOf(item), rot) < SameRotationLimit;
}

string ShortName(const string &in model)
{
    string name = model.SubStr(model.LastIndexOf("\\") + 1);
    int dot = name.IndexOf(".");
    return dot > 0 ? name.SubStr(0, dot) : name;
}

void Pick(ItemRef@ item)
{
    g_places.RemoveRange(0, g_places.Length);
    Select(item);
}

void Select(ItemRef@ item)
{
    @g_selected = item;
    if (item !is null) ResetEdits();
}

void ResetEdits()
{
    g_editDeg = ToDegrees(g_selected.Rot);
    g_editPos = g_selected.Pos;
}

bool HasPendingEdits()
{
    return !IsClose(g_editDeg, ToDegrees(g_selected.Rot)) || !IsClose(g_editPos, g_selected.Pos);
}

bool IsClose(const vec3 &in a, const vec3 &in b)
{
    return Math::Distance(a, b) < EditTolerance;
}

// Updates what is known of the picked item, and keeps the values being edited.
void RefreshSelected(CGameCtnAnchoredObject@ item, uint index)
{
    bool pending = HasPendingEdits();
    g_selected.Pos = item.AbsolutePositionInMap;
    g_selected.Rot = RotationOf(item);
    g_selected.Index = index;
    if (!pending) ResetEdits();
}

// Applies at once, without the position being edited.
void ResetSelectedRotation()
{
    g_editDeg = vec3(0, 0, 0);
    g_editPos = g_selected.Pos;
    startnew(ApplyToSelected);
}

void RememberPlace(const vec3 &in pos)
{
    if (g_places.Length > 0 && Math::Distance2(g_places[g_places.Length - 1], pos) < SamePlaceLimit) return;
    if (g_places.Length >= MaxPlaces) g_places.RemoveAt(0);
    g_places.InsertLast(pos);
}

void SelectLast(CGameCtnEditorFree@ editor)
{
    auto map = editor.Challenge;
    if (map !is null && map.AnchoredObjects.Length > 0) {
        uint last = map.AnchoredObjects.Length - 1;
        auto item = map.AnchoredObjects[last];
        if (item !is null) {
            Pick(ItemRef(item, last));
            return;
        }
    }
    Notify("There is no item on this map.");
}

// Finds the picked item, even after its move was undone or redone.
// Forgets the pick if the item is gone.
CGameCtnAnchoredObject@ FindSelected(CGameCtnEditorFree@ editor)
{
    auto map = editor.Challenge;
    if (g_selected is null || map is null) return null;

    if (g_selected.Index < map.AnchoredObjects.Length) {
        auto item = map.AnchoredObjects[g_selected.Index];
        if (g_selected.SamePlace(item) && SameRotation(item, g_selected.Rot)) {
            RefreshSelected(item, g_selected.Index);
            return item;
        }
    }

    int index = FindIndex(map);
    bool samePlace = index >= 0;
    for (int i = int(g_places.Length) - 1; index < 0 && i >= 0; i--) {
        g_selected.Pos = g_places[i];
        index = FindIndex(map);
    }
    if (index < 0) {
        @g_selected = null;
        return null;
    }

    auto item = map.AnchoredObjects[index];
    if (samePlace && SameRotation(item, g_selected.Rot)) RefreshSelected(item, uint(index));
    else Select(ItemRef(item, uint(index)));
    return item;
}

// Returns -1 if the item is gone. If identical items share the same place, takes
// the one with the closest rotation.
int FindIndex(CGameCtnChallenge@ map)
{
    int best = -1;
    float bestDiff = 0.0f;
    for (uint i = 0; i < map.AnchoredObjects.Length; i++) {
        auto item = map.AnchoredObjects[i];
        if (!g_selected.SamePlace(item)) continue;
        float diff = Math::Distance2(RotationOf(item), g_selected.Rot);
        if (best < 0 || diff < bestDiff) {
            best = int(i);
            bestDiff = diff;
        }
    }
    return best;
}

int CellOf(float pos, float cellSize, int ground, uint count)
{
    return Math::Clamp(int(Math::Floor(pos / cellSize)) + ground, 0, int(count) - 1);
}

uint MovedCell(uint cell, float from, float to, float cellSize, int ground, uint count)
{
    if (cellSize <= 0.0f) return cell;
    int shift = CellOf(to, cellSize, ground, count) - CellOf(from, cellSize, ground, count);
    return uint(Math::Clamp(int(cell) + shift, 0, int(count) - 1));
}

// The game also stores the square an item stands on: it has to follow the move.
nat3 MovedCoord(CGameCtnEditorFree@ editor, const nat3 &in coord, const vec3 &in from, const vec3 &in to)
{
    nat3 size = editor.Challenge.Size;
    bool onMap = coord.x < size.x && coord.y < size.y && coord.z < size.z;
    if (!onMap) return coord; // an item without a square stays that way

    float square = editor.PluginMapType.CollectionSquareSize;
    float height = editor.PluginMapType.CollectionSquareHeight;
    int ground = int(editor.PluginMapType.CollectionGroundY);
    return nat3(
        MovedCell(coord.x, from.x, to.x, square, 0, size.x),
        MovedCell(coord.y, from.y, to.y, height, ground, size.y),
        MovedCell(coord.z, from.z, to.z, square, 0, size.z)
    );
}

// False for NaN too.
bool IsInRange(float value, float low, float high)
{
    return value >= low && value <= high;
}

bool IsAllowedPosition(CGameCtnEditorFree@ editor, const vec3 &in pos)
{
    nat3 size = editor.Challenge.Size;
    float square = editor.PluginMapType.CollectionSquareSize;
    float height = editor.PluginMapType.CollectionSquareHeight;
    float bottom = -float(editor.PluginMapType.CollectionGroundY) * height;
    return IsInRange(pos.x, -MaxDistanceFromMap, size.x * square + MaxDistanceFromMap)
        && IsInRange(pos.y, bottom - MaxDistanceFromMap, bottom + size.y * height + MaxDistanceFromMap)
        && IsInRange(pos.z, -MaxDistanceFromMap, size.z * square + MaxDistanceFromMap);
}

bool IsAllowedRotation(const vec3 &in deg)
{
    return IsInRange(deg.x, -MaxTypedAngle, MaxTypedAngle)
        && IsInRange(deg.y, -MaxTypedAngle, MaxTypedAngle)
        && IsInRange(deg.z, -MaxTypedAngle, MaxTypedAngle);
}

// Call it with startnew(): the map must not change while the interface is drawn.
void ApplyToSelected()
{
    auto editor = GetEditor();
    if (editor is null || IsPlaytesting(editor)) return;

    auto pmt = editor.PluginMapType;
    if (pmt is null) {
        Notify("This title does not allow editing a placed item.");
        return;
    }

    vec3 wantedDeg = g_editDeg;
    vec3 wantedPos = g_editPos;
    auto item = FindSelected(editor);
    if (item is null) {
        Notify("The picked item is gone.");
        return;
    }
    bool samePos = IsClose(wantedPos, g_selected.Pos);
    if (!(samePos || IsAllowedPosition(editor, wantedPos)) || !IsAllowedRotation(wantedDeg)) {
        Notify("These values are out of range: nothing was changed.");
        ResetEdits();
        return;
    }

    item.Pitch = Math::ToRad(WrapDeg(wantedDeg.x));
    item.Roll = Math::ToRad(WrapDeg(wantedDeg.y));
    item.Yaw = Math::ToRad(WrapDeg(wantedDeg.z));
    item.BlockUnitCoord = MovedCoord(editor, item.BlockUnitCoord, item.AbsolutePositionInMap, wantedPos);
    item.AbsolutePositionInMap = wantedPos;
    vec3 wantedRot = RotationOf(item);
    RememberPlace(g_selected.Pos);
    RememberPlace(wantedPos);
    g_selected.Rot = wantedRot;
    g_selected.Pos = wantedPos;
    @item = null; // invalid as soon as the undo below runs

    // The game does not redraw the item by itself: saving the state, then undo and
    // redo, makes it reload the map with the new values. Always do both, then judge
    // by the result. The input pause is lifted during these three calls.
    bool paused = pmt.EnableEditorInputsCustomProcessing;
    pmt.EnableEditorInputsCustomProcessing = false;
    pmt.AutoSave();
    bool undone = pmt.Undo();
    bool redone = pmt.Redo();
    pmt.EnableEditorInputsCustomProcessing = paused;

    auto after = FindSelected(editor);
    if (after is null
        || Math::Distance2(RotationOf(after), wantedRot) > KeptRotationLimit
        || Math::Distance2(after.AbsolutePositionInMap, wantedPos) > SamePlaceLimit) {
        Notify("The game did not keep this change.");
        return;
    }
    if (!undone || !redone) {
        Notify("Done, but the view may not be up to date.");
    }
    ResetEdits();
}
