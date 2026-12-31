#!/usr/bin/env python3
"""An invented Open-Meteo forecast (for an invented place) as JSON on stdout,
for check.sh's weather screenshots. Times are local to "now"."""
import json, math, datetime as dt
now = dt.datetime.now().replace(minute=0, second=0, microsecond=0)
hours = [now - dt.timedelta(hours=now.hour) + dt.timedelta(hours=i) for i in range(7 * 24)]
def code(i):
    h = i % 24
    return [0, 1, 2, 3, 61, 80, 2][(i // 24 + (h // 6)) % 7] if i < 48 else [1, 2, 3, 61, 0][(i // 24) % 5]
hourly = {"time": [h.strftime("%Y-%m-%dT%H:00") for h in hours]}
temp = lambda i: round(12 + 6 * math.sin((i % 24 - 9) / 24 * 2 * math.pi) + (i // 24) * 0.4, 1)
hourly["temperature_2m"] = [temp(i) for i in range(len(hours))]
hourly["weather_code"] = [code(i) for i in range(len(hours))]
rainy = lambda i: hourly["weather_code"][i] in (61, 80)
hourly["precipitation_probability"] = [70 if rainy(i) else 10 for i in range(len(hours))]
hourly["precipitation"] = [0.6 if rainy(i) else 0 for i in range(len(hours))]
hourly["rain"] = hourly["precipitation"]
hourly["showers"] = [0] * len(hours)
hourly["snowfall"] = [0] * len(hours)
hourly["wind_speed_10m"] = [8 + 5 * math.sin(i / 5) for i in range(len(hours))]
hourly["wind_direction_10m"] = [(200 + i * 7) % 360 for i in range(len(hours))]
hourly["is_day"] = [1 if 6 <= h.hour < 20 else 0 for h in hours]
days = sorted({h.date() for h in hours})
daily = {"time": [d.isoformat() for d in days],
         "weather_code": [[1, 3, 61, 2, 0, 80, 2][i % 7] for i in range(len(days))],
         "temperature_2m_max": [17 + i % 4 for i in range(len(days))],
         "temperature_2m_min": [8 + i % 3 for i in range(len(days))],
         "precipitation_probability_max": [10, 20, 70, 30, 5, 60, 25][:len(days)],
         "sunrise": [f"{d.isoformat()}T06:{12 + i:02d}" for i, d in enumerate(days)],
         "sunset": [f"{d.isoformat()}T20:{31 - i:02d}" for i, d in enumerate(days)],
         "uv_index_max": [5.4, 3.1, 2.2, 4.8, 6.9, 1.7, 4.0][:len(days)]}
i = hours.index(now)
current = {"time": now.strftime("%Y-%m-%dT%H:00"), "temperature_2m": hourly["temperature_2m"][i],
           "relative_humidity_2m": 58, "apparent_temperature": hourly["temperature_2m"][i] - 1.5,
           "weather_code": hourly["weather_code"][i], "wind_speed_10m": round(hourly["wind_speed_10m"][i], 1),
           "is_day": hourly["is_day"][i]}
offset = int(dt.datetime.now().astimezone().utcoffset().total_seconds())
print(json.dumps({"utc_offset_seconds": offset, "current": current, "hourly": hourly, "daily": daily}))
