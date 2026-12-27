// Same letters and colours as Blender: X red, Y green, Z blue (vertical).
// Angles use the same order in a vec3: x = pitch, y = roll, z = yaw.
const int AxisX = 0;
const int AxisY = 1;
const int AxisZ = 2;
const int AxisAll = -1;

int g_axisFilter = AxisAll;

bool IsAxisShown(int axis)
{
    return g_axisFilter == AxisAll || g_axisFilter == axis;
}

void ToggleAxisFilter(int axis)
{
    g_axisFilter = g_axisFilter == axis ? AxisAll : axis;
}

void ChooseTool(bool move)
{
    S_MoveTool = move;
    g_axisFilter = AxisAll;
}

string AxisLabel(int axis)
{
    if (axis == AxisX) return "X";
    if (axis == AxisY) return "Y";
    return "Z";
}

vec4 AxisColor(int axis)
{
    if (axis == AxisX) return vec4(1.0f, 0.25f, 0.3f, 1.0f);
    if (axis == AxisY) return vec4(0.45f, 0.9f, 0.2f, 1.0f);
    return vec4(0.25f, 0.55f, 1.0f, 1.0f);
}

// The game's vertical axis is `y`, shown to the user as Z.
vec3 AxisDirection(int axis)
{
    if (axis == AxisX) return vec3(1, 0, 0);
    if (axis == AxisY) return vec3(0, 0, 1);
    return vec3(0, 1, 0);
}

vec3 WithAngle(vec3 deg, int axis, float value)
{
    if (axis == AxisX) deg.x = value;
    else if (axis == AxisY) deg.y = value;
    else deg.z = value;
    return deg;
}

float AngleOf(const vec3 &in deg, int axis)
{
    if (axis == AxisX) return deg.x;
    if (axis == AxisY) return deg.y;
    return deg.z;
}

// The game applies pitch first, then roll, then yaw.
mat4 RotationMatrix(const vec3 &in deg)
{
    mat4 pitch = mat4::Rotate(-Math::ToRad(deg.x), vec3(1, 0, 0));
    mat4 roll = mat4::Rotate(-Math::ToRad(deg.y), vec3(0, 0, 1));
    mat4 yaw = mat4::Rotate(-Math::ToRad(deg.z), vec3(0, 1, 0));
    return mat4::Inverse(pitch * roll * yaw);
}

// Point of an axis' ring after turning by `turn` degrees around that axis.
vec3 RingPoint(const vec3 &in deg, int axis, float turn)
{
    if (axis == AxisX) return (RotationMatrix(vec3(deg.x + turn, deg.y, deg.z)) * vec3(0, 0, 1)).xyz;
    if (axis == AxisY) return (RotationMatrix(vec3(0, deg.y + turn, deg.z)) * vec3(1, 0, 0)).xyz;
    return (RotationMatrix(vec3(0, 0, deg.z + turn)) * vec3(0, 0, 1)).xyz;
}
