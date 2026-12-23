#if defined _panel_settings_included
  #endinput
#endif
#define _panel_settings_included

typedef PanelSettingHandler = function void (const char[] name, const char[] value);

/**
 * Reads a KeyValues settings file, sections of "convar" "value" lines, and calls
 * the handler for each line. "yes" and "no" are passed as 1 and 0.
 *
 * @return          False if the file could not be read
 */
stock bool PanelSettings_Read(const char[] file, PanelSettingHandler handler) {
    char path[PLATFORM_MAX_PATH];
    BuildPath(Path_SM, path, sizeof(path), "configs/%s", file);

    KeyValues kv = new KeyValues("Settings");
    if (!FileExists(path) || !kv.ImportFromFile(path)) {
        LogError("Could not read %s, so the plugin's own defaults are used", path);
        delete kv;
        return false;
    }

    if (kv.GotoFirstSubKey()) {
        do {
            if (!kv.GotoFirstSubKey(false)) {
                continue;
            }
            do {
                char name[64];
                char value[256];
                kv.GetSectionName(name, sizeof(name));
                kv.GetString(NULL_STRING, value, sizeof(value));
                if (StrEqual(value, "yes", false)) {
                    value = "1";
                } else if (StrEqual(value, "no", false)) {
                    value = "0";
                }

                Call_StartFunction(null, handler);
                Call_PushString(name);
                Call_PushString(value);
                Call_Finish();
            } while (kv.GotoNextKey(false));
            kv.GoBack();
        } while (kv.GotoNextKey());
    }

    delete kv;
    return true;
}

/**
 * Sets a convar, or logs that the settings file names one that does not exist.
 */
stock void PanelSettings_Set(const char[] name, const char[] value) {
    ConVar convar = FindConVar(name);
    if (convar == null) {
        LogError("Unknown setting \"%s\"", name);
        return;
    }
    convar.SetString(value);
}
