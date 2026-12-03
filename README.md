# Home Assistant tab for caelestia-shell 2.5.0

Adds a **Home** tab to the caelestia dashboard for controlling Home Assistant devices.

![Home tab: dragging an alarm](screenshot.png)

* **Layout:** up to 4 rooms side by side, plus an **automations list** on the right. Each room shows its scenes as chips at the top, then a two-column grid of up to 12 entities.
* **Lights:** click to toggle on/off. Drag horizontally across the tile to set the brightness, if the light supports it. The tile background fills up to show the current brightness, and the exact value is shown while you drag.
* **Thermostats (`climate.*`):** click to switch between off and the last heating mode. Drag to set the target temperature, with the same fill indicator and value readout. Dragging a thermostat that is off also turns it on, just as dragging a light does.
* **Alarm clocks:** a tile tied to two helpers. Click to arm or disarm the alarm (an `input_boolean`). Drag to set the time on an `input_datetime`, from 06:00 to 12:00 in 5-minute steps; both limits and the step are configurable. Dragging a disarmed alarm also arms it, like lights and thermostats.
* **Switches:** on/off only, no dragging, for power plugs and similar. These send an explicit `turn_on` / `turn_off` rather than a toggle.
* **Scrolling:** on any tile that supports dragging, scrolling works the same way: one notch is one step (5 % brightness, the thermostat's own step, or 5 minutes for alarms). The value readout appears while you scroll, and the value is sent once you've stopped for 600 ms, so a burst of scrolling is a single request. Scrolling up raises the value, matching caelestia's volume and brightness scrolling. Touchpad scrolling is collected into whole notches.
* **Scenes (`scene.*`, `script.*`):** shown above the entities. Click one to activate it.
* **Automations:** a side panel listing the automations you choose, each with a caelestia switch and the time it last triggered. Clicking the row or the switch turns the automation on or off. Past `automationsMaxVisible` entries, the list scrolls.
* **Theming:** uses caelestia's own components (`StyledRect`, `StateLayer`, `MaterialIcon`, `StyledSwitch`…), `Tokens` and the `Colours` M3 palette, so the tab follows your scheme and transparency. Every colour comes from the dynamic palette. Lights use `primary`, thermostats `tertiary`, and switches and alarms `secondary` (configurable via `accents`).
* **Demo mode:** until a `url` and `token` are set, the tab runs on simulated entities so you can try it straight away.

## Why a patch?

In caelestia-shell 2.5.0, plugin loading isn't implemented yet. The Nexus "Plugins" page is a placeholder that always reports 0. This plugin is therefore a self-contained module folder plus a 13-line patch to `modules/dashboard/Content.qml` that registers the tab. If upstream ships a real plugin API later, only that registration needs to change.

## Installation

```sh
./install.sh                      # auto-detects ~/.config/quickshell/caelestia or /etc/xdg/quickshell/caelestia
./install.sh /path/to/caelestia   # or point it at the folder containing shell.qml
caelestia shell -d                # restart the shell
```

The script:
1. copies `homeassistant/` to `<shell>/modules/dashboard/homeassistant/`
2. applies `patches/content-qml.patch` (keeping a backup)
3. writes `~/.config/caelestia/homeassistant.json` from the example, unless that file already exists

`./install.sh --uninstall` reverts all of this.

> A system install in `/etc/xdg/quickshell/caelestia` is overwritten whenever the package updates. A local install in `~/.config/quickshell/caelestia` avoids that (see the caelestia-shell README for the CMake flags).

### Manual installation

Copy `homeassistant/` into `modules/dashboard/`, then make these changes in `modules/dashboard/Content.qml`:

```qml
import qs.modules.dashboard.homeassistant        // with the other imports

// add to the allTabs array:
{
    component: homeAssistantComponent,
    iconName: "home_iot_device",
    text: Tr.tr("Home"),
    enabled: Hass.enabled
}

// next to the other tab Components inside the Flickable:
Component {
    id: homeAssistantComponent

    HassTab {}
}
```

## Configuration: `~/.config/caelestia/homeassistant.json`

The file is watched, so changes apply live.

| Key | Default | |
|---|---|---|
| `enabled` | `true` | Show the tab |
| `url` | – | e.g. `http://homeassistant.local:8123` |
| `token` | – | Long-lived access token (HA → Profile → Security). Can also come from the `HASS_TOKEN` env var or `tokenFile`. |
| `tokenFile` | – | Path to a file that holds only the token (`~` allowed). Keeps the secret out of the config. |
| `demo` | `false` | Force demo mode. Demo mode is also used automatically while `url` or `token` is missing. |
| `pollInterval` | `5000` | ms between state refreshes. Polling only runs while the tab is open. |
| `tileWidth` / `tileHeight` | `128` / `88` | Tile size in px. The total tab width is roughly `4 × (2 × tileWidth + 32) + 48 + automationsWidth`. |
| `thermostatDragRange` | `10` | Degrees covered by dragging across the full width of a tile |
| `alarmMin` / `alarmMax` | `"06:00"` / `"12:00"` | Alarm drag limits (24 h `HH:MM`) |
| `alarmStep` | `5` | Alarm increment in minutes |
| `alarmDragRange` | `120` | Minutes covered by dragging across the full width of a tile |
| `lightScrollStep` | `5` | Brightness % per scroll notch |
| `scrollCommitDelay` | `600` | ms after the last scroll notch before the value is sent |
| `accents` | see below | Accent colour per tile kind |
| `automationsWidth` | `300` | Width of the automations panel in px |
| `automationsMaxVisible` | `8` | Rows shown before the list scrolls |
| `automations` | 4 examples | Automations for the side panel; the panel is hidden when this is empty |
| `rooms` | 4 example rooms | Only the first 4 are shown, with up to 12 entities each |

**Accents:** `accents` maps each tile kind (`light`, `thermostat`, `alarm`, `switch`) to `primary`, `secondary`, `tertiary`, `error` or `success`. The defaults are `primary`, `tertiary`, `secondary` and `secondary`. Note that caelestia generates only `primary`, `secondary` and `tertiary` from your wallpaper. `success` is a fixed green, and `error` is a fixed red in generated schemes, so those two won't follow wallpaper changes. With three dynamic accents for four tile kinds, alarms share `secondary` with switches by default. They're still easy to tell apart, since an alarm shows a partial fill and a time while a switch is either full or empty.

The example rooms and automations are only used when no config file exists. Once you have your own file, only the rooms and automations listed in it are shown.

Room:

```jsonc
{
  "name": "Bedroom",
  "icon": "bed",                       // any Material Symbols name
  "scenes":   ["scene.good_night", { "entity": "scene.reading", "name": "Reading", "icon": "menu_book" }],
  "entities": [
    "light.bedside",                                                       // → light
    { "entity": "climate.bedroom", "name": "Thermostat", "onMode": "heat" }, // → thermostat
    "switch.fan_plug",                                                     // → switch
    { "type": "switch", "entity": "light.printer_plug", "icon": "electrical_services" },
    { "type": "alarm", "entity": "input_boolean.alarm", "time": "input_datetime.alarm", "name": "Alarm" }
  ]
}
```

An entity can be a plain entity ID or an object with `entity` and these optional keys:

* `type`: `light`, `thermostat`, `switch` or `alarm`. If omitted, it's chosen by domain: `light.*` becomes a light, `climate.*` a thermostat, and anything else a switch. Setting `"type": "switch"` turns, say, a smart plug that HA exposes as a light into a plain on/off tile.
* `time`: for alarms, the `input_datetime` that holds the alarm time. `entity` is the `input_boolean` that arms it.
* `name`, `icon` (any Material Symbols name).
* `onMode`: the HVAC mode used when turning a thermostat on. If omitted, the last active mode is used, falling back to the first of `heat`, `heat_cool`, `auto`, `cool`.

Automations take the same plain ID or `{ entity, name, icon }` form.

### Alarm helpers in Home Assistant

The alarm tile only *sets* the two helpers. Your own automation does the ringing. Create the helpers under Settings → Devices & services → Helpers, or in YAML:

```yaml
input_boolean:
  alarm_weekdays:
    name: Weekday alarm
input_datetime:
  alarm_weekdays:
    name: Weekday alarm time
    has_date: false
    has_time: true
```

Then trigger on `platform: time` with `at: input_datetime.alarm_weekdays`, with a condition that `input_boolean.alarm_weekdays` is `on`.

`homeassistant.example.json` contains one light, one thermostat and one scene for each of four rooms.

## How it works

* Uses the HA REST API: `GET /api/states` to poll, `POST /api/services/<domain>/<service>` for actions. Requests go through QML's `XMLHttpRequest`, so no extra Qt modules are needed.
* **Light brightness:** `light.turn_on` with `brightness_pct`; dragging to 0 sends `light.turn_off`. Brightness is supported when `supported_color_modes` contains anything other than `onoff`.
* **Thermostats:** `climate.set_temperature` (adding `hvac_mode` when the thermostat is off) and `climate.set_hvac_mode` for on/off. Thermostats in dual-setpoint mode (`target_temp_low`/`target_temp_high`) work as toggles only.
* **Alarms:** `input_boolean.turn_on` / `turn_off`, and `input_datetime.set_datetime` with `time: "HH:MM:00"`. If the helper also stores a date, the date is left unchanged.
* **Switches and automations:** `<domain>.turn_on` / `turn_off`, or `homeassistant.turn_on` / `turn_off` for other domains.
* **Responsiveness:** changes are applied optimistically, then confirmed by the states HA returns for the service call. For 2 seconds after a command, polled values for that entity are ignored so the tile doesn't flicker back.
* Failed calls show a caelestia toast, and connection or auth errors appear in a banner at the top of the tab.
* Tiles that support dragging stop the dashboard's horizontal tab swipe from taking over the drag. Swiping still works on scenes and on plain toggles.

## Files

```
homeassistant/
  Hass.qml         singleton: config, REST client, polling, demo mode
  HassTab.qml      the dashboard tab (rooms side by side + status banner)
  RoomCard.qml     header, scene chips, 2-column entity grid
  EntityTile.qml   light / thermostat / alarm / switch tile with fill indicator
  SceneChip.qml    scene button
  AutomationList.qml  side panel of automation toggles
patches/content-qml.patch
homeassistant.example.json
install.sh
```

## AI Disclaimer
This was created by Claude Code according to my specifications