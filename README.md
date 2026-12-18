# Halteblik for Garmin

**Less stress. More travel.**

Halteblik is a free, open-source public transport departure companion for Garmin Venu 4 (41 mm and 45 mm). It is designed to reduce cognitive load with a large countdown, favourite stops and directions, and a clear indication of when to leave.

![Illustrative interface preview](Halteblik-3.1-schermvoorbeeld.png)

## Features

- Nearby favourite stop selection using the watch's GPS.
- Up to 20 favourite stops and 8 preferred lines/directions per stop.
- Departure countdown, estimated walking-time buffer and optional reminders.
- Bus, train, tram, metro and ferry departure information in the Netherlands, subject to data availability.
- Three text sizes and colour themes.
- Recent cached information clearly marked as stale when connectivity is unavailable.

## Build and test

Install Garmin Connect IQ SDK Manager, the Venu 4 device profiles and Java 21. On Windows run `Bouw.cmd`, select your model, then copy the generated PRG to `GARMIN/APPS` on your watch. See [LEESMIJ.txt](LEESMIJ.txt) for the Dutch guide and limitations. `Exporteer-Halteblik.cmd` creates a store package using your existing local signing key.

The Transitous User-Agent in `source/App.mc` and `source/Front.mc` links to [this project](https://github.com/barmando/halteblik-garmin). If you distribute a fork, update both contact URLs.

Optional simulated tests: `node tests/test.cjs`. These are not a substitute for official SDK compilation and hardware validation. See [test results](tests/TESTRESULTATEN.txt). The screenshots are illustrative. No public release or compatibility beyond the specified models is claimed.

## Data, attribution and usage

- Departure data: [Transitous and its data sources](https://transitous.org/sources/).
- Stop data: [OVapi](https://gtfs.ovapi.nl/nl/) and [NDOV](https://data.ndovloket.nl/haltes/).
- Map data: [OpenStreetMap contributors](https://www.openstreetmap.org/copyright).

The app code is MIT-licensed (see [LICENSE.txt](LICENSE.txt)); third-party data retain their own terms. Transitous is a volunteer-operated service for noncommercial, open-source applications. Follow its [API usage policy](https://transitous.org/api/), including resource limits and contact information. Donation-funded or other commercial use is not assumed to be permitted. No paid features or personal donation link are part of this source release.

## Privacy and reliability

GPS is used locally to choose a stop; departure requests transmit the selected stop identifier through Garmin Connect to Transitous. Favourite stops and preferences are stored on the watch. Transitous may log requests as described in its [privacy policy](https://transitous.org/privacy/). See [PRIVACY.md](PRIVACY.md) for the app privacy notice. Departure estimates and reminders can be delayed or inaccurate; always check official travel information when necessary.

## Feedback

Use this repository's Issues tab to report bugs or suggest improvements. Please do not include personal location history, credentials or signing keys in reports.
