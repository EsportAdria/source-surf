#include <sourcemod>
#include <shavit/core>
#include <panel_settings>

#pragma newdecls required
#pragma semicolon 1

public Plugin myinfo = {
	name = "Surf: settings",
	author = "EsportAdria",
	description = "Applies configs/surf_settings.cfg to the surf timer",
	version = "1.0.0",
	url = "https://github.com/EsportAdria/source-surf"
};

ConVar g_AirAccelerate;

public void OnPluginStart() {
	g_AirAccelerate = CreateConVar("surf_airaccelerate", "150", "Air acceleration for every surf style", _, true, 1.0, true, 10000.0);

	if (GetEngineVersion() == Engine_CSGO) {
		HookEvent("round_start", Event_RoundStart, EventHookMode_PostNoCopy);
	}
}

// A match restart turns sv_full_alltalk off again.
public void Event_RoundStart(Event event, const char[] name, bool dontBroadcast) {
	ServerCommand("exec sourcemod/surf/surf_game_csgo.cfg");
}

public void OnMapStart() {
	ApplySettings();
}

public void OnAutoConfigsBuffered() {
	ApplySettings();
	ServerCommand("exec sourcemod/surf/surf_game.cfg");
	if (GetEngineVersion() == Engine_CSGO) {
		ServerCommand("exec sourcemod/surf/surf_game_csgo.cfg");
	}
}

// The timer loads its styles in its own OnMapStart, which can run before ours.
public void Shavit_OnStyleConfigLoaded(int styles) {
	ApplySettings();
	for (int style = 0; style < styles; style++) {
		Shavit_SetStyleSettingFloat(style, "airaccelerate", g_AirAccelerate.FloatValue);
	}
}

static void ApplySettings() {
	PanelSettings_Read("surf_settings.cfg", PanelSettings_Set);
}
