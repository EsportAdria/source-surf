// Zones that come with the plugin, one text file per map in data/surf-zones.
// Lines are "type track data x1 y1 z1 x2 y2 z2 [trigger name]", see tools/convert-zones.py.

#if defined _shavit_shipped_zones_included
	#endinput
#endif
#define _shavit_shipped_zones_included

// Called once the server's own zones are in. A shipped zone is only added when the
// map has no zone of that kind yet, so zones made with !zones always win.
void AddShippedZones()
{
	char path[PLATFORM_MAX_PATH];
	BuildPath(Path_SM, path, sizeof(path), "data/surf-zones/%s.txt", gS_Map);

	File file = OpenFile(path, "r");
	if (file == null)
	{
		return;
	}

	int existing = gI_MapZones;
	int added = 0;
	int missing = 0;
	char line[256];

	while (file.ReadLine(line, sizeof(line)))
	{
		TrimString(line);

		char part[10][64];
		int parts = ExplodeString(line, " ", part, sizeof(part), sizeof(part[]), true);
		if (parts < 9)
		{
			continue;
		}

		zone_cache_t cache;
		cache.iType = StringToInt(part[0]);
		cache.iTrack = StringToInt(part[1]);
		cache.iData = StringToInt(part[2]);
		cache.iEntity = -1;
		cache.iDatabaseID = -1;
		cache.sSource = "shipped";

		for (int i = 0; i < 3; i++)
		{
			cache.fCorner1[i] = StringToFloat(part[3 + i]);
			cache.fCorner2[i] = StringToFloat(part[6 + i]);
		}

		if (parts == 10 && part[9][0] != '\0')
		{
			cache.iForm = ZoneForm_trigger_multiple;
			strcopy(cache.sTarget, sizeof(cache.sTarget), part[9]);
		}
		else
		{
			cache.iForm = ZoneForm_Box;
		}

		// A trigger from another build of the map: its search would run every frame.
		if (cache.iForm == ZoneForm_trigger_multiple && !HasTrigger(cache.sTarget))
		{
			missing++;
			continue;
		}

		if (!HasZoneLike(cache, existing) && Shavit_AddZone(cache) != -1)
		{
			added++;
		}
	}

	delete file;
	PrintToServer("[Surf] %s: %d shipped zones, %d of its own.", gS_Map, added, existing);
	if (missing > 0)
	{
		PrintToServer("[Surf] %s: %d shipped zones left out, this build of the map does not have their triggers.", gS_Map, missing);
	}
}

static bool HasTrigger(const char[] name)
{
	int entity = -1;
	char targetname[64];

	while ((entity = FindEntityByClassname(entity, "trigger_multiple")) != -1)
	{
		GetEntPropString(entity, Prop_Data, "m_iName", targetname, sizeof(targetname));
		if (StrEqual(targetname, name))
		{
			return true;
		}
	}

	return false;
}

static bool HasZoneLike(zone_cache_t cache, int count)
{
	for (int i = 0; i < count; i++)
	{
		if (gA_ZoneCache[i].iType == cache.iType && gA_ZoneCache[i].iTrack == cache.iTrack
			&& (cache.iType != Zone_Stage || gA_ZoneCache[i].iData == cache.iData))
		{
			return true;
		}
	}

	return false;
}
