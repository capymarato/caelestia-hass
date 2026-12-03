pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import qs.utils

// Home Assistant client for the caelestia dashboard.
// Talks to the Home Assistant REST API (GET /api/states, POST /api/services/...).
// Polls only while at least one Home Assistant tab is alive (see `consumers`).
Singleton {
    id: root

    // ───────────────────────── Configuration ─────────────────────────

    readonly property string configPath: `${Paths.config}/homeassistant.json`

    // Used when ~/.config/caelestia/homeassistant.json does not exist, and as the base
    // that the user's file is merged onto.
    readonly property var defaultConfig: ({
            enabled: true,
            demo: false, // demo mode is also used automatically while url or token is missing
            url: "",
            token: "",
            pollInterval: 5000,
            tileWidth: 128,
            tileHeight: 88,
            thermostatDragRange: 10,
            alarmMin: "06:00",
            alarmMax: "12:00",
            alarmStep: 5,
            alarmDragRange: 120,
            lightScrollStep: 5,
            scrollCommitDelay: 600,
            accents: {
                light: "primary",
                thermostat: "tertiary",
                alarm: "secondary",
                switch: "secondary"
            },
            automationsWidth: 300,
            automationsMaxVisible: 8,
            rooms: [
                {
                    name: "Living Room",
                    icon: "weekend",
                    scenes: [
                        {
                            entity: "scene.living_room_movie_night",
                            name: "Movie night",
                            icon: "movie"
                        }
                    ],
                    entities: [
                        {
                            entity: "light.living_room_ceiling",
                            name: "Ceiling"
                        },
                        {
                            entity: "climate.living_room",
                            name: "Thermostat"
                        },
                        {
                            entity: "switch.living_room_tv_plug",
                            name: "TV",
                            icon: "tv"
                        }
                    ]
                },
                {
                    name: "Kitchen",
                    icon: "kitchen",
                    scenes: [
                        {
                            entity: "scene.kitchen_cooking",
                            name: "Cooking",
                            icon: "skillet"
                        }
                    ],
                    entities: [
                        {
                            entity: "light.kitchen_pendant",
                            name: "Pendant"
                        },
                        {
                            entity: "climate.kitchen",
                            name: "Thermostat"
                        },
                        {
                            entity: "switch.kitchen_coffee_machine",
                            name: "Coffee",
                            icon: "coffee_maker"
                        }
                    ]
                },
                {
                    name: "Bedroom",
                    icon: "bed",
                    scenes: [
                        {
                            entity: "scene.bedroom_good_night",
                            name: "Good night",
                            icon: "bedtime"
                        }
                    ],
                    entities: [
                        {
                            entity: "light.bedroom_bedside",
                            name: "Bedside"
                        },
                        {
                            entity: "climate.bedroom",
                            name: "Thermostat"
                        },
                        {
                            type: "alarm",
                            entity: "input_boolean.alarm_weekdays",
                            time: "input_datetime.alarm_weekdays",
                            name: "Weekdays"
                        },
                        {
                            type: "alarm",
                            entity: "input_boolean.alarm_weekend",
                            time: "input_datetime.alarm_weekend",
                            name: "Weekend"
                        }
                    ]
                },
                {
                    name: "Office",
                    icon: "desk",
                    scenes: [
                        {
                            entity: "scene.office_focus",
                            name: "Focus",
                            icon: "center_focus_strong"
                        }
                    ],
                    entities: [
                        {
                            entity: "light.office_desk",
                            name: "Desk lamp"
                        },
                        {
                            entity: "climate.office",
                            name: "Thermostat"
                        },
                        {
                            entity: "switch.office_monitor_plug",
                            name: "Monitors",
                            icon: "desktop_windows"
                        },
                        {
                            entity: "switch.office_3d_printer",
                            name: "3D printer",
                            icon: "electrical_services"
                        }
                    ]
                }
            ],
            automations: [
                {
                    entity: "automation.hallway_motion_lights",
                    name: "Hallway motion lights",
                    icon: "motion_sensor_active"
                },
                {
                    entity: "automation.outdoor_lights_at_sunset",
                    name: "Outdoor lights at sunset",
                    icon: "wb_twilight"
                },
                {
                    entity: "automation.eco_heating_when_away",
                    name: "Eco heating when away",
                    icon: "nest_eco_leaf"
                },
                {
                    entity: "automation.wake_up_routine",
                    name: "Wake-up routine",
                    icon: "sunny"
                }
            ]
        })

    property var config: defaultConfig
    property string tokenFromFile

    readonly property bool enabled: config.enabled ?? true
    readonly property string url: (config.url ?? "").replace(/\/+$/, "")
    readonly property string token: config.token || Quickshell.env("HASS_TOKEN") || tokenFromFile
    readonly property bool demo: config.demo === true || !url || !token
    readonly property int pollInterval: Math.max(1000, config.pollInterval ?? 5000)
    readonly property int tileWidth: config.tileWidth ?? 128
    readonly property int tileHeight: config.tileHeight ?? 88
    readonly property real thermostatDragRange: config.thermostatDragRange ?? 10

    // Alarm drag limits, in minutes after midnight
    readonly property int alarmMin: parseTime(config.alarmMin ?? "06:00") ?? 360
    readonly property int alarmMax: parseTime(config.alarmMax ?? "12:00") ?? 720
    readonly property int alarmStep: Math.max(1, config.alarmStep ?? 5)
    readonly property int alarmDragRange: config.alarmDragRange ?? 120

    readonly property int lightScrollStep: Math.max(1, config.lightScrollStep ?? 5)
    readonly property int scrollCommitDelay: Math.max(100, config.scrollCommitDelay ?? 600)

    // Accent per tile kind. Only colours generated from the wallpaper are allowed by default,
    // so tiles follow the scheme (m3success is a fixed colour in caelestia's schemes).
    readonly property var defaultAccents: ({
            light: "primary",
            thermostat: "tertiary",
            alarm: "secondary",
            switch: "secondary"
        })
    readonly property var allowedAccents: ["primary", "secondary", "tertiary", "error", "success"]

    function accentFor(kind: string): string {
        const role = (config.accents ?? {})[kind];
        return allowedAccents.includes(role) ? role : (defaultAccents[kind] ?? "primary");
    }

    readonly property int automationsWidth: config.automationsWidth ?? 300
    readonly property int automationsMaxVisible: config.automationsMaxVisible ?? 8

    readonly property int maxRooms: 4
    readonly property int maxEntitiesPerRoom: 12

    // Normalised rooms: [{ name, icon, scenes: [spec], entities: [spec] }]
    // spec = { entity, kind, name?, icon?, onMode?, time? }
    readonly property var rooms: (config.rooms ?? []).slice(0, maxRooms).map(r => ({
                name: r.name ?? "",
                icon: r.icon ?? "home",
                scenes: (r.scenes ?? []).map(normaliseSpec).filter(s => s.entity),
                entities: (r.entities ?? []).map(normaliseSpec).filter(s => s.entity).slice(0, maxEntitiesPerRoom)
            }))

    readonly property var automations: (config.automations ?? []).map(normaliseSpec).filter(s => s.entity)

    readonly property var watchedEntities: {
        const ids = new Set();
        for (const r of rooms) {
            for (const s of r.scenes)
                ids.add(s.entity);
            for (const e of r.entities) {
                ids.add(e.entity);
                if (e.time)
                    ids.add(e.time);
            }
        }
        for (const a of automations)
            ids.add(a.entity);
        return ids;
    }

    // ───────────────────────── State ─────────────────────────

    property var states: ({})
    property bool connected
    property bool loading
    property string lastError
    property string tempUnit: "°C"

    // Number of live HA tabs. Polling only runs while > 0.
    property int consumers: 0

    // entityId -> timestamp of the last command we sent. Polled values for these
    // entities are ignored for a short time so optimistic updates don't flicker back.
    property var commandTimes: ({})
    // entityId -> last non-off hvac mode we saw, used when turning a thermostat back on.
    property var lastHvacModes: ({})

    // ───────────────────────── Helpers ─────────────────────────

    function domainOf(entityId: string): string {
        return entityId.split(".")[0];
    }

    // Tile kind: "light" | "thermostat" | "alarm" | "switch" | "scene"
    function kindOf(spec: var): string {
        const type = spec.type;
        if (["light", "thermostat", "alarm", "switch"].includes(type))
            return type;
        if (spec.time)
            return "alarm";
        const domain = domainOf(spec.entity ?? "");
        if (domain === "light")
            return "light";
        if (domain === "climate")
            return "thermostat";
        if (domain === "scene" || domain === "script")
            return "scene";
        return "switch";
    }

    function normaliseSpec(s: var): var {
        const spec = Object.assign({}, typeof s === "string" ? {
            entity: s
        } : (s ?? {}));
        if (spec.entity)
            spec.kind = kindOf(spec);
        return spec;
    }

    function prettyName(entityId: string): string {
        const obj = entityId.split(".")[1] ?? entityId;
        const s = obj.replace(/_/g, " ");
        return s.charAt(0).toUpperCase() + s.slice(1);
    }

    function friendlyName(spec: var): string {
        return spec.name || states[spec.entity]?.attributes?.friendly_name || prettyName(spec.entity);
    }

    function isLightDimmable(attrs: var): bool {
        const modes = attrs?.supported_color_modes;
        if (Array.isArray(modes) && modes.length > 0)
            return modes.some(m => m !== "onoff");
        return ((attrs?.supported_features ?? 0) & 1) === 1; // legacy SUPPORT_BRIGHTNESS
    }

    function isAvailable(entityId: string): bool {
        const s = states[entityId];
        return s !== undefined && s.state !== "unavailable" && s.state !== "unknown";
    }

    // "07:30" / "07:30:00" -> 450, or null
    function parseTime(str: var): var {
        const m = /^(\d{1,2}):(\d{2})/.exec(String(str ?? ""));
        return m ? parseInt(m[1]) * 60 + parseInt(m[2]) : null;
    }

    // Minutes of an input_datetime entity (time-only or date+time), or null
    function timeOf(entityId: string): var {
        const s = states[entityId];
        if (!s)
            return null;
        if (typeof s.attributes?.hour === "number")
            return s.attributes.hour * 60 + (s.attributes.minute ?? 0);
        const t = String(s.state).split(/[ T]/).pop();
        return parseTime(t);
    }

    function formatMinutes(mins: int): string {
        mins = ((Math.round(mins) % 1440) + 1440) % 1440;
        const d = new Date(2000, 0, 1, Math.floor(mins / 60), mins % 60);
        return Qt.formatTime(d, Units.twelveHourClock ? "h:mm AP" : "hh:mm");
    }

    function preferredOnMode(entityId: string, spec: var): string {
        if (spec?.onMode)
            return spec.onMode;
        if (lastHvacModes[entityId])
            return lastHvacModes[entityId];
        const modes = states[entityId]?.attributes?.hvac_modes ?? [];
        for (const m of ["heat", "heat_cool", "auto", "cool", "dry", "fan_only"])
            if (modes.includes(m))
                return m;
        return "heat";
    }

    // ───────────────────────── Actions ─────────────────────────

    // Click on a tile
    function toggle(spec: var): void {
        const entityId = spec.entity;
        const st = states[entityId];

        switch (spec.kind) {
        case "thermostat":
            {
                const turnOn = !st || st.state === "off";
                const mode = turnOn ? preferredOnMode(entityId, spec) : "off";
                patchState(entityId, mode, {});
                callService("climate", "set_hvac_mode", {
                    entity_id: entityId,
                    hvac_mode: mode
                });
                return;
            }
        case "scene":
            activate(entityId);
            return;
        case "light":
            {
                const on = st?.state === "on";
                patchState(entityId, on ? "off" : "on", !on && st?.attributes?.brightness == null ? {
                    brightness: 255
                } : {});
                callService("light", "toggle", {
                    entity_id: entityId
                });
                return;
            }
        default:
            // "switch" and "alarm": the toggled entity is spec.entity (input_boolean for alarms)
            setSwitch(entityId, st?.state !== "on");
        }
    }

    // Explicit on/off. Used by switch tiles, alarm tiles and the automation list.
    function setSwitch(entityId: string, on: bool): void {
        const domain = domainOf(entityId);
        patchState(entityId, on ? "on" : "off", {});
        const own = ["switch", "input_boolean", "light", "fan", "automation", "siren", "humidifier", "media_player", "remote"];
        callService(own.includes(domain) ? domain : "homeassistant", on ? "turn_on" : "turn_off", {
            entity_id: entityId
        });
    }

    function activate(entityId: string): void {
        callService(domainOf(entityId), "turn_on", {
            entity_id: entityId
        });
        if (demo)
            applyDemoScene(entityId);
    }

    function setBrightness(entityId: string, pct: real): void {
        pct = Math.round(CUtils.clamp(pct, 0, 100));
        if (pct <= 0) {
            patchState(entityId, "off", {
                brightness: null
            });
            callService("light", "turn_off", {
                entity_id: entityId
            });
        } else {
            patchState(entityId, "on", {
                brightness: Math.round(pct * 2.55)
            });
            callService("light", "turn_on", {
                entity_id: entityId,
                brightness_pct: pct
            });
        }
    }

    function setTemperature(entityId: string, temp: real, spec: var): void {
        const st = states[entityId];
        const data = {
            entity_id: entityId,
            temperature: temp
        };
        let newState = st?.state ?? "heat";
        // Dragging a thermostat that is off turns it on, just like dragging a light.
        if (!st || st.state === "off") {
            data.hvac_mode = preferredOnMode(entityId, spec);
            newState = data.hvac_mode;
        }
        patchState(entityId, newState, {
            temperature: temp
        });
        callService("climate", "set_temperature", data);
    }

    // Sets the alarm's input_datetime. Dragging an alarm that is off also arms it.
    function setAlarmTime(spec: var, mins: int): void {
        const h = Math.floor(mins / 60);
        const m = mins % 60;
        const time = `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}:00`;
        const prev = states[spec.time];
        const hasDate = prev?.attributes?.has_date === true;
        let newState = time;
        if (hasDate) {
            const date = String(prev.state).split(/[ T]/)[0];
            newState = `${date} ${time}`;
        }
        patchState(spec.time, newState, {
            hour: h,
            minute: m,
            second: 0
        });
        callService("input_datetime", "set_datetime", {
            entity_id: spec.time,
            time: time
        });
        if (states[spec.entity]?.state !== "on")
            setSwitch(spec.entity, true);
    }

    // ───────────────────────── Internals ─────────────────────────

    function patchState(entityId: string, newState: string, attrPatch: var): void {
        const prev = states[entityId] ?? {
            entity_id: entityId,
            state: "off",
            attributes: {}
        };
        const next = Object.assign({}, states);
        next[entityId] = {
            entity_id: entityId,
            state: newState,
            attributes: Object.assign({}, prev.attributes, attrPatch)
        };
        if (domainOf(entityId) === "climate" && newState !== "off")
            lastHvacModes[entityId] = newState;
        states = next;

        const times = Object.assign({}, commandTimes);
        times[entityId] = Date.now();
        commandTimes = times;
    }

    function applyStates(list: var, fromPoll: bool): void {
        if (!Array.isArray(list))
            return;
        const now = Date.now();
        const next = Object.assign({}, states);
        let changed = false;
        for (const s of list) {
            if (!s?.entity_id || !watchedEntities.has(s.entity_id))
                continue;
            if (fromPoll && now - (commandTimes[s.entity_id] ?? 0) < 2000)
                continue;
            next[s.entity_id] = s;
            if (domainOf(s.entity_id) === "climate" && s.state !== "off" && s.state !== "unavailable")
                lastHvacModes[s.entity_id] = s.state;
            changed = true;
        }
        if (changed)
            states = next;
    }

    function request(method: string, path: string, body: var, callback: var): void {
        const xhr = new XMLHttpRequest();
        xhr.open(method, root.url + path);
        xhr.setRequestHeader("Authorization", `Bearer ${root.token}`);
        xhr.setRequestHeader("Content-Type", "application/json");
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            if (xhr.status >= 200 && xhr.status < 300) {
                let data = null;
                try {
                    data = JSON.parse(xhr.responseText);
                } catch (e) {}
                callback?.(data, "");
            } else {
                let err;
                if (xhr.status === 0)
                    err = Tr.tr("Cannot reach %1").arg(root.url);
                else if (xhr.status === 401)
                    err = Tr.tr("Unauthorised: check your access token");
                else
                    err = `HTTP ${xhr.status}`;
                callback?.(null, err);
            }
        };
        xhr.send(body ? JSON.stringify(body) : null);
    }

    function refresh(): void {
        if (demo) {
            ensureDemoStates();
            return;
        }
        if (loading)
            return;
        loading = true;
        request("GET", "/api/states", null, (data, err) => {
            loading = false;
            connected = !err;
            lastError = err;
            if (!err)
                applyStates(data, true);
        });
    }

    function fetchConfig(): void {
        if (demo)
            return;
        request("GET", "/api/config", null, (data, err) => {
            const unit = data?.unit_system?.temperature;
            if (unit)
                tempUnit = unit;
        });
    }

    function callService(domain: string, service: string, data: var): void {
        if (demo)
            return; // Demo mode: the optimistic patch is the new state.
        request("POST", `/api/services/${domain}/${service}`, data, (resp, err) => {
            if (err) {
                lastError = err;
                Toaster.toast(Tr.tr("Home Assistant"), Tr.tr("%1.%2 failed: %3").arg(domain).arg(service).arg(err), "home_iot_device", Toast.Error);
                const times = Object.assign({}, commandTimes);
                delete times[data.entity_id];
                commandTimes = times;
                refresh();
                return;
            }
            // HA returns the states that changed during the call. Those are authoritative.
            applyStates(resp, false);
        });
    }

    // ───────────────────────── Demo mode ─────────────────────────

    function demoStateFor(entityId: string, index: int): var {
        const domain = domainOf(entityId);
        const name = prettyName(entityId);
        if (domain === "light")
            return {
                entity_id: entityId,
                state: index % 2 === 0 ? "on" : "off",
                attributes: {
                    friendly_name: name,
                    brightness: index % 2 === 0 ? 64 + (index * 47) % 190 : null,
                    supported_color_modes: ["brightness"]
                }
            };
        if (domain === "climate")
            return {
                entity_id: entityId,
                state: index % 4 === 3 ? "off" : "heat",
                attributes: {
                    friendly_name: name,
                    temperature: 20 + (index % 3) * 0.5,
                    current_temperature: 19 + (index % 4) * 0.5,
                    min_temp: 7,
                    max_temp: 30,
                    target_temp_step: 0.5,
                    hvac_modes: ["off", "heat"],
                    hvac_action: index % 4 === 3 ? "off" : index % 2 === 0 ? "heating" : "idle"
                }
            };
        if (domain === "input_datetime") {
            const mins = [390, 540, 420, 600][index % 4]; // 6:30, 9:00, 7:00, 10:00
            const h = Math.floor(mins / 60);
            const m = mins % 60;
            return {
                entity_id: entityId,
                state: `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}:00`,
                attributes: {
                    friendly_name: name,
                    has_date: false,
                    has_time: true,
                    hour: h,
                    minute: m,
                    second: 0
                }
            };
        }
        if (domain === "automation")
            return {
                entity_id: entityId,
                state: index % 3 === 2 ? "off" : "on",
                attributes: {
                    friendly_name: name,
                    last_triggered: index % 3 === 2 ? null : new Date(Date.now() - (index + 1) * 47 * 60000).toISOString()
                }
            };
        if (domain === "scene")
            return {
                entity_id: entityId,
                state: "2026-01-01T00:00:00+00:00",
                attributes: {
                    friendly_name: name
                }
            };
        return {
            entity_id: entityId,
            state: index % 2 === 0 ? "on" : "off",
            attributes: {
                friendly_name: name
            }
        };
    }

    function ensureDemoStates(): void {
        const next = Object.assign({}, states);
        const counters = {};
        let changed = false;
        for (const id of watchedEntities) {
            const d = domainOf(id);
            counters[d] = (counters[d] ?? -1) + 1;
            if (!next[id]) {
                next[id] = demoStateFor(id, counters[d]);
                changed = true;
            }
        }
        if (changed)
            states = next;
        connected = true;
        lastError = "";
    }

    function applyDemoScene(sceneId: string): void {
        // Fake a scene: set every light in the scene's room to a fixed level.
        const room = rooms.find(r => r.scenes.some(s => s.entity === sceneId));
        if (!room)
            return;
        const night = /night|sleep/.test(sceneId);
        for (const e of room.entities)
            if (e.kind === "light")
                setBrightness(e.entity, night ? 0 : 35);
    }

    // ───────────────────────── Wiring ─────────────────────────

    onDemoChanged: {
        states = {};
        connected = false;
        refresh();
        fetchConfig();
    }
    onWatchedEntitiesChanged: refresh()

    Timer {
        running: root.consumers > 0 && root.enabled && !root.demo
        interval: root.pollInterval
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    FileView {
        path: root.configPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                // Defaults for settings, but rooms/automations come only from the user's file
                root.config = Object.assign({}, root.defaultConfig, {
                    rooms: [],
                    automations: []
                }, JSON.parse(text()));
            } catch (e) {
                console.warn(`[homeassistant] Unable to parse ${root.configPath}: ${e}`);
                Toaster.toast(Tr.tr("Home Assistant"), Tr.tr("Invalid config: %1").arg(String(e)), "home_iot_device", Toast.Warning);
            }
        }
        onLoadFailed: root.config = root.defaultConfig
    }

    FileView {
        path: root.config.tokenFile ? Paths.absolutePath(root.config.tokenFile) : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.tokenFromFile = text().trim()
    }

    Component.onCompleted: {
        refresh();
        fetchConfig();
    }
}
