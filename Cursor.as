// The editor cursor holds the rotation of the next block or item to place.
bool IsCursorRotated(CGameCtnEditorFree@ editor)
{
    auto cursor = editor.Cursor;
    if (cursor is null) return false;
    return cursor.Pitch != 0.0f
        || cursor.Roll != 0.0f
        || cursor.Dir != CGameCursorBlock::ECardinalDirEnum::North
        || cursor.AdditionalDir != CGameCursorBlock::EAdditionalDirEnum::P0deg;
}

// Call it with startnew(): the editor must not change while the interface is drawn.
void ResetCursorRotation()
{
    auto editor = GetEditor();
    if (editor is null || editor.Cursor is null || IsPlaytesting(editor)) return;

    auto cursor = editor.Cursor;
    cursor.Pitch = 0.0f;
    cursor.Roll = 0.0f;
    cursor.Dir = CGameCursorBlock::ECardinalDirEnum::North;
    cursor.AdditionalDir = CGameCursorBlock::EAdditionalDirEnum::P0deg;
}
