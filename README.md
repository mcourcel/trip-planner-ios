# Trip Planner for iPhone

SwiftUI port of the Android Trip Planner (C:\jaws\trip-planner-android). Trips shared as
`.tripplanner.json` files open in either app.

- `TripPlanner/Logic` - data and packing list rules, no UI. Tested with `swift test`.
- `TripPlanner/App` - the SwiftUI screens and the store (trips.json in Application Support).
- `project.yml` - XcodeGen project; `xcodegen generate` makes TripPlanner.xcodeproj.
- `.github/workflows/build.yml` - builds on a GitHub Mac on every push.
