// Zones that come with the plugin, one text file per map in data/surf-zones.
// Lines are "type track data x1 y1 z1 x2 y2 z2 [trigger name]", see tools/convert-zones.py.

#if defined _shavit_shipped_zones_included
	#endinput
#endif
#define _shavit_shipped_zones_included

// Saves the shipped zones of this map as the server's own and loads those. Only for a map
// without any zones, so what admins make, change or delete with !zones stays. After
// !deleteallzones the shipped zones are back on the next load of the map.
void ImportShippedZones()
{
	static int importedLoad;
	if (importedLoad == gI_ZoneLoads)
	{
		return;
	}
	importedLoad = gI_ZoneLoads;

	char path[PLATFORM_MAX_PATH];
	BuildPath(Path_SM, path, sizeof(path), "data/surf-zones/%s.txt", gS_Map);

	File file = OpenFile(path, "r");
	if (file == null)
	{
		return;
	}

	ArrayList zones = new ArrayList(sizeof(zone_cache_t));
	bool hasStart[TRACKS_SIZE];
	bool hasEnd[TRACKS_SIZE];
	int missing = 0;
	char line[256];

	while (file.ReadLine(line, sizeof(line)))
	{
		TrimString(line);

		char part[10][64];
		int parts = ExplodeString(line, " ", part, sizeof(part), sizeof(part[]), true);
		int track = parts < 9 ? -1 : StringToInt(part[1]);
		if (track < 0 || track >= TRACKS_SIZE)
		{
			continue;
		}

		zone_cache_t cache;
		cache.iType = StringToInt(part[0]);
		cache.iTrack = track;
		cache.iData = StringToInt(part[2]);

		for (int i = 0; i < 3; i++)
		{
			cache.fCorner1[i] = StringToFloat(part[3 + i]);
			cache.fCorner2[i] = StringToFloat(part[6 + i]);
		}

		if (parts == 10 && part[9][0] != '\0')
		{
			cache.iForm = ZoneForm_trigger_multiple;
			strcopy(cache.sTarget, sizeof(cache.sTarget), part[9]);

			// A trigger from another build of the map: its search would run every frame.
			int trigger = FindTrigger(cache.sTarget);
			if (trigger == -1)
			{
				missing++;
				continue;
			}

			// Teleports to the zone need its place.
			GetTriggerBox(trigger, cache.fCorner1, cache.fCorner2);
			cache.fCorner1[2] += 1.0; // so you don't get stuck in the ground
			cache.fCorner2[2] += 1.0;
		}
		else
		{
			cache.iForm = ZoneForm_Box;
		}

		hasStart[track] = hasStart[track] || cache.iType == Zone_Start;
		hasEnd[track] = hasEnd[track] || cache.iType == Zone_End;
		zones.PushArray(cache);
	}
	delete file;

	Transaction trans = new Transaction();
	char query[1024];

	int added = 0;
	for (int i = 0; i < zones.Length; i++)
	{
		zone_cache_t cache;
		zones.GetArray(i, cache);

		// A route nobody can start or finish.
		if (!hasStart[cache.iTrack] || !hasEnd[cache.iTrack])
		{
			missing++;
			continue;
		}

		char target[sizeof(cache.sTarget) * 2 + 1];
		gH_SQL.Escape(cache.sTarget, target, sizeof(target));
		FormatEx(query, sizeof(query),
			"INSERT INTO %smapzones (map, type, corner1_x, corner1_y, corner1_z, corner2_x, corner2_y, corner2_z, \
			destination_x, destination_y, destination_z, track, flags, data, form, target) \
			VALUES ('%s', %d, %f, %f, %f, %f, %f, %f, 0.0, 0.0, 0.0, %d, 0, %d, %d, '%s');",
			gS_MySQLPrefix, gS_Map, cache.iType, EXPAND_VECTOR(cache.fCorner1), EXPAND_VECTOR(cache.fCorner2),
			cache.iTrack, cache.iData, cache.iForm, target);
		AddQueryLog(trans, query);
		added++;
	}
	delete zones;

	if (missing > 0)
	{
		PrintToServer("[Surf] %s: %d shipped zones left out, this build of the map does not have all the triggers.", gS_Map, missing);
	}

	if (added == 0)
	{
		delete trans;
		return;
	}

	PrintToServer("[Surf] %s: %d shipped zones added.", gS_Map, added);
	gH_SQL.Execute(trans, Trans_ImportShippedZones, Trans_ImportShippedZonesFailed, gI_ZoneLoads, DBPrio_High);
}

public void Trans_ImportShippedZones(Database db, any load, int numQueries, DBResultSet[] results, any[] queryData)
{
	// The map changed or its zones were loaded again in the meantime.
	if (load == gI_ZoneLoads && gI_MapZones == 0)
	{
		RefreshZones();
	}
}

public void Trans_ImportShippedZonesFailed(Database db, any load, int numQueries, const char[] error, int failIndex, any[] queryData)
{
	LogError("Saving the shipped zones failed at query %d: %s", failIndex, error);
}

// The box around a trigger in the world, also when the map turned it.
static void GetTriggerBox(int trigger, float low[3], float high[3])
{
	float origin[3], angles[3], mins[3], maxs[3], axis[3][3];
	GetEntPropVector(trigger, Prop_Data, "m_vecAbsOrigin", origin);
	GetEntPropVector(trigger, Prop_Data, "m_angAbsRotation", angles);
	GetEntPropVector(trigger, Prop_Send, "m_vecMins", mins);
	GetEntPropVector(trigger, Prop_Send, "m_vecMaxs", maxs);
	GetAngleVectors(angles, axis[0], axis[1], axis[2]);
	NegateVector(axis[1]); // the second axis points left

	for (int i = 0; i < 3; i++)
	{
		low[i] = high[i] = origin[i];
		for (int j = 0; j < 3; j++)
		{
			float a = axis[j][i] * mins[j];
			float b = axis[j][i] * maxs[j];
			low[i] += a < b ? a : b;
			high[i] += a < b ? b : a;
		}
	}
}

static int FindTrigger(const char[] name)
{
	int entity = -1;
	char targetname[64];

	while ((entity = FindEntityByClassname(entity, "trigger_multiple")) != -1)
	{
		GetEntPropString(entity, Prop_Data, "m_iName", targetname, sizeof(targetname));
		if (StrEqual(targetname, name))
		{
			return entity;
		}
	}

	return -1;
}
