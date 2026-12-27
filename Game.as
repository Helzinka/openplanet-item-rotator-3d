CGameCtnEditorFree@ GetEditor()
{
    return cast<CGameCtnEditorFree>(GetApp().Editor);
}

bool HasPermission()
{
#if TMNEXT
    return Permissions::OpenAdvancedMapEditor();
#else
    return true;
#endif
}

bool IsPlaytesting(CGameCtnEditorFree@ editor)
{
#if TMNEXT
    return GetApp().CurrentPlayground !is null;
#else
    return editor.PluginMapType !is null && editor.PluginMapType.IsSwitchedToPlayground;
#endif
}

bool IsActive(CGameCtnEditorFree@ editor)
{
    return S_WindowOpen && HasPermission() && editor !is null && !IsPlaytesting(editor);
}

bool IsGameDialogOpen()
{
    auto dialogs = GetApp().BasicDialogs;
    return dialogs !is null
        && dialogs.Dialogs !is null
        && dialogs.Dialogs.CurrentFrame !is null;
}

// Brings an angle into ]-180 ; 180].
float WrapDeg(float deg)
{
    float wrapped = deg - 360.0f * Math::Floor((deg + 180.0f) / 360.0f);
    return wrapped <= -180.0f ? wrapped + 360.0f : wrapped;
}

vec3 ToDegrees(const vec3 &in rad)
{
    return vec3(
        WrapDeg(Math::ToDeg(rad.x)),
        WrapDeg(Math::ToDeg(rad.y)),
        WrapDeg(Math::ToDeg(rad.z))
    );
}

float GetRotateStep()
{
    return Math::Clamp(S_Step, 0.01f, 180.0f);
}

float GetMoveStep()
{
    return Math::Clamp(S_MoveStep, 0.001f, 1024.0f);
}
