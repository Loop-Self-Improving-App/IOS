# Loop iOS

Native SwiftUI application for [Loop](https://github.com/Loop-Self-Improving-App).
Backend: [API](https://github.com/Loop-Self-Improving-App/API), with the canonical API contract in `api/openapi.yaml` there.

## Development

Open `loop.xcodeproj` in Xcode. Use the shared `loop` scheme and an iOS simulator or your iPhone. The project retains its existing Swift and iOS deployment requirements.

- `main`: release branch.
- `develop`: ongoing development.
- `Config/Debug.xcconfig`: local API endpoint. Use your Mac's LAN address for a physical iPhone.
- `Config/Release.xcconfig`: production endpoint.

The debug authentication token is empty; authenticate through the app rather than committing a token. Signing and restricted capabilities still require your Apple team and device permissions.

## Tests

```sh
xcodebuild test -project loop.xcodeproj -scheme loop -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO
```

Choose a simulator available in your Xcode installation. CI resolves dependencies and selects an available iPhone simulator automatically. It does not publish an app or use signing credentials.

See [migration notes](MIGRATION.md) for branch provenance.
