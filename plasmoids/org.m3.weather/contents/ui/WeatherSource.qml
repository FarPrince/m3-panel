// Weather from Open-Meteo, which needs no API key, the same source and codes
// as the m3-widgets weather card. It keeps the last good reading when a
// refresh fails, so a dropped connection only adds a note instead of
// blanking the panel.
import QtQuick

QtObject {
    id: source

    property real latitude
    property real longitude
    property bool imperial: false
    property bool enabled: true

    property var current: null     // { temp, feels, humidity, wind, code, isDay }
    property var hours: []         // every hour of the 7 days: [{ day, at, hour, temp, pop, precip, kind, wind, windDir, code, isDay }]
    property var hourly: []        // the next 24 of them
    property var daily: []         // 7 days: [{ date, code, max, min, pop, sunrise, sunset, uv }]
    property string error: ""
    property bool loading: false
    property date updated

    readonly property string windUnit: imperial ? "mph" : "km/h"
    readonly property string precipUnit: imperial ? "in" : "mm"

    // WMO weather code → [label, day icon, night icon] (Material Icons names).
    readonly property var codes: ({
        0: ["Clear", "wb_sunny", "nights_stay"], 1: ["Mostly clear", "wb_sunny", "nights_stay"],
        2: ["Partly cloudy", "wb_cloudy", "wb_cloudy"], 3: ["Overcast", "cloud", "cloud"],
        45: ["Fog", "dehaze", "dehaze"], 48: ["Freezing fog", "dehaze", "dehaze"],
        51: ["Light drizzle", "grain", "grain"], 53: ["Drizzle", "grain", "grain"], 55: ["Heavy drizzle", "grain", "grain"],
        56: ["Freezing drizzle", "grain", "grain"], 57: ["Freezing drizzle", "grain", "grain"],
        61: ["Light rain", "opacity", "opacity"], 63: ["Rain", "opacity", "opacity"], 65: ["Heavy rain", "opacity", "opacity"],
        66: ["Freezing rain", "opacity", "opacity"], 67: ["Freezing rain", "opacity", "opacity"],
        71: ["Light snow", "ac_unit", "ac_unit"], 73: ["Snow", "ac_unit", "ac_unit"], 75: ["Heavy snow", "ac_unit", "ac_unit"], 77: ["Snow grains", "ac_unit", "ac_unit"],
        80: ["Light showers", "opacity", "opacity"], 81: ["Showers", "opacity", "opacity"], 82: ["Heavy showers", "opacity", "opacity"],
        85: ["Snow showers", "ac_unit", "ac_unit"], 86: ["Snow showers", "ac_unit", "ac_unit"],
        95: ["Thunderstorm", "flash_on", "flash_on"], 96: ["Thunderstorm, hail", "flash_on", "flash_on"], 99: ["Thunderstorm, hail", "flash_on", "flash_on"]
    })

    // Clear skies read as "Sunny" by day; pass isDay where it is known.
    function label(code, isDay) {
        if (isDay !== false && code === 0) return "Sunny";
        if (isDay !== false && code === 1) return "Mostly sunny";
        return (codes[code] || ["Unknown"])[0];
    }
    // What would fall in an hour: "Rain", "Snow", "Sleet" (rain and snow
    // together, as the forecast's own split says), "Hail", "Freezing rain",
    // "Freezing drizzle" or "Drizzle". The amounts decide when there are any; a dry hour with
    // a chance of something goes by its condition code, and rain otherwise.
    function precipKind(code, rain, snow) {
        if (code === 96 || code === 99) return "Hail";
        if (snow > 0) return rain > 0 ? "Sleet" : "Snow";
        if (code === 56 || code === 57) return "Freezing drizzle";
        if (code === 66 || code === 67) return "Freezing rain";
        if (rain > 0) return code >= 51 && code <= 55 ? "Drizzle" : "Rain";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "Snow";
        if (code >= 51 && code <= 55) return "Drizzle";
        return "Rain";
    }
    function icon(code, isDay) { const c = codes[code]; return c ? (isDay === false ? c[2] : c[1]) : "help_outline"; }

    // An hour of the place's own day, or one of its times, as a Date that
    // formats to the same digits here whatever our own time zone.
    function atTime(h, m) { return new Date(2000, 0, 1, h, m); }
    function placeTime(list, i) {
        const m = /T(\d\d):(\d\d)/.exec(list && list[i] || "");
        return m ? atTime(parseInt(m[1]), parseInt(m[2])) : null;
    }

    // ---- what's falling next ------------------------------------------------------
    //
    // { kind, falling, start, time, end }: `falling` while it has begun, `start`
    // when it begins (ms since epoch), `time` and `end` the place's hours it begins
    // and stops (`end` is null if it goes on past the forecast). Null when nothing
    // is likely in the next twelve hours. Open-Meteo's amount and chance for an
    // hour are for the hour that leads up to it, so rain listed at 15:00 falls
    // from 14:00.
    property real clock: Date.now()
    property Timer clockTick: Timer {
        interval: 60000; repeat: true
        running: source.enabled && source.hourly.length > 0
        onTriggered: source.clock = Date.now()
    }
    // The forecast day that is today at the place, or null once the readings
    // are old enough that it has gone: the sun's times and the UV index of
    // yesterday must not show after a refresh has failed overnight.
    property real utcOffset: 0
    readonly property var today: {
        const day = new Date(clock + utcOffset).toISOString().slice(0, 10);
        return daily.find(d => d.day === day) || null;
    }
    readonly property var nextRain: {
        const hour = 3600000, enough = imperial ? 0.004 : 0.1;
        const wet = h => h.precip >= enough && h.pop >= 40;
        const from = h => atTime((h.hour + 23) % 24, 0);
        const ahead = hourly.filter(h => h.at > clock && h.at - hour < clock + 12 * hour);
        const first = ahead.findIndex(wet);
        if (first < 0) return null;
        const h = ahead[first], stop = hourly.find(x => x.at > h.at && !wet(x));
        return { kind: h.kind, falling: h.at - hour <= clock, start: h.at - hour, time: from(h), end: stop ? from(stop) : null };
    }

    function parse(d) {
        const c = d.current;
        current = {
            temp: c.temperature_2m, feels: c.apparent_temperature, humidity: c.relative_humidity_2m,
            wind: c.wind_speed_10m, code: c.weather_code, isDay: c.is_day === 1
        };
        // Times are local to the place ("timezone=auto"), so compare them as
        // strings rather than through Date, which would apply our own zone.
        const now = c.time.slice(0, 13);
        const start = Math.max(0, d.hourly.time.findIndex(t => t.slice(0, 13) >= now));
        // A missing temperature (null) takes the hour before's, so it can't
        // stretch the chart's scale down to 0°.
        const h = [];
        for (let i = 0; i < d.hourly.time.length; i++)
            h.push({ day: d.hourly.time[i].slice(0, 10), at: Date.parse(d.hourly.time[i] + ":00Z") - (d.utc_offset_seconds || 0) * 1000, hour: parseInt(d.hourly.time[i].slice(11, 13)),
                     temp: d.hourly.temperature_2m[i] ?? (h.length ? h[h.length - 1].temp : c.temperature_2m),
                     pop: d.hourly.precipitation_probability[i] || 0, precip: d.hourly.precipitation[i] || 0,
                     kind: precipKind(d.hourly.weather_code[i], (d.hourly.rain[i] || 0) + (d.hourly.showers[i] || 0), d.hourly.snowfall[i] || 0),
                     wind: d.hourly.wind_speed_10m[i] || 0, windDir: d.hourly.wind_direction_10m[i] || 0, code: d.hourly.weather_code[i], isDay: d.hourly.is_day[i] === 1 });
        hours = h;
        hourly = h.slice(start, start + 24);
        daily = d.daily.time.map((t, i) => ({
            day: t, date: new Date(t + "T12:00:00"), code: d.daily.weather_code[i], max: d.daily.temperature_2m_max[i],
            min: d.daily.temperature_2m_min[i], pop: d.daily.precipitation_probability_max[i] || 0,
            // The place's own clock times ("2026-12-31T07:20"); none in polar day or night.
            sunrise: placeTime(d.daily.sunrise, i), sunset: placeTime(d.daily.sunset, i),
            uv: d.daily.uv_index_max && d.daily.uv_index_max[i] !== null ? d.daily.uv_index_max[i] : -1
        }));
        utcOffset = (d.utc_offset_seconds || 0) * 1000;
        updated = new Date();
        clock = Date.now();
        error = "";
    }

    function refresh() {
        if (!enabled) return;
        const url = "https://api.open-meteo.com/v1/forecast?latitude=" + latitude + "&longitude=" + longitude
            + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,is_day"
            + "&hourly=temperature_2m,precipitation_probability,precipitation,rain,showers,snowfall,weather_code,wind_speed_10m,wind_direction_10m,is_day"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset,uv_index_max"
            + (imperial ? "&temperature_unit=fahrenheit&wind_speed_unit=mph&precipitation_unit=inch" : "")
            + "&timezone=auto&forecast_days=7";
        const xhr = new XMLHttpRequest();
        // Answers to an older place or unit setting are dropped, so a slow
        // reply can't overwrite a newer one.
        const asked = url;
        loading = true;
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (asked !== source.lastUrl) return;
            loading = false;
            if (xhr.status !== 200) { error = "Weather unavailable"; retryLater(); return; }
            try { parse(JSON.parse(xhr.responseText)); failures = 0; }
            catch (e) { error = "Weather data unreadable"; console.warn("m3-panel weather: parse failed:", e); retryLater(); }
        };
        lastUrl = url;
        xhr.open("GET", url);
        xhr.send();
    }
    property string lastUrl

    // A changed place or unit clears the old place's numbers at once (they
    // would be wrong), then asks again; the short wait folds the latitude and
    // longitude changes of one place pick into a single request.
    function settingsChanged() { retry.stop(); failures = 0; current = null; hours = []; hourly = []; daily = []; error = ""; again.restart(); }
    onLatitudeChanged: settingsChanged()
    onLongitudeChanged: settingsChanged()
    onImperialChanged: settingsChanged()
    onEnabledChanged: settingsChanged()

    property Timer again: Timer { interval: 300; onTriggered: source.refresh() }

    // A failed fetch (the network isn't up yet at login or after a wake)
    // tries again after 1, 2, 5, then every 10 minutes, rather than leaving
    // the panel empty until the next half-hourly poll.
    property int failures: 0
    function retryLater() {
        const steps = [1, 2, 5, 10];
        retry.interval = steps[Math.min(failures, steps.length - 1)] * 60000;
        failures++;
        retry.restart();
    }
    property Timer retry: Timer { onTriggered: source.refresh() }
    property Timer poll: Timer {
        interval: 30 * 60 * 1000
        running: source.enabled
        repeat: true
        triggeredOnStart: true
        onTriggered: source.refresh()
    }
}
