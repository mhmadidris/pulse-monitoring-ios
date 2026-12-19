# PulseMonitoring (iOS)

Native iOS SDK for Pulse Monitoring: crashes, errors, sessions, HTTP, screens, and custom events, plus
in-app information from the dashboard (new feature, banner, maintenance).
Data is sent in batches to `POST {baseURL}/monitoring/batch` (default `https://pulse-api.mhmadidris.site/api/v1`).

- Swift 5.9+, iOS 15+.
- No third-party dependencies.
- App languages: Swift and Objective-C. Flutter uses the `pulse_monitoring` plugin.
- Owner: **Idris — idris3097@gmail.com**. Native iOS license: **proprietary**.

## Platforms and requirements

| Component | Support |
| --- | --- |
| iOS devices | iOS 15+, arm64 |
| iOS Simulator | arm64 and x86_64 |
| Swift source | Swift 5.9+; release testing uses Xcode 27.1 |
| App language | Swift or Objective-C |
| Distribution | Swift Package Manager, XCFramework binary from this repository's releases |
| Android/web/other desktop | Not supported by this iOS SDK |

For the XCFramework binary, use an Xcode/toolchain compatible with the bundled Swift
interfaces. iOS 15 is the package's minimum deployment target; it does not require
the latest iOS version on users' devices.

## Installation

This repository contains only the binary distribution: a `Package.swift` whose binary target is
the XCFramework attached to each [release](https://github.com/mhmadidris/pulse-monitoring-ios/releases). Swift Package Manager verifies its checksum.
No GitHub account or token is needed.

In Xcode, choose **File → Add Package Dependencies**, enter `https://github.com/mhmadidris/pulse-monitoring-ios`, and pick version `0.1.10`.
Or in `Package.swift`:

```swift
.package(url: "https://github.com/mhmadidris/pulse-monitoring-ios", from: "0.1.10"),
// Dependency on the app target:
.product(name: "PulseMonitoring", package: "pulse-monitoring-ios"),
```

Then `import PulseMonitoring`. Releases are immutable; a new SDK version is a new tag.

## Getting started

Call `start` as early as possible. If you use Firebase Crashlytics, call it **after**
`FirebaseApp.configure()`.

### Swift (AppDelegate)

```swift
import UIKit
import PulseMonitoring

func application(_ application: UIApplication,
                 didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    // If you use Firebase, run FirebaseApp.configure() first.
    // Firebase is configured by the app and is not a dependency of the Pulse SDK.

    PulseMonitoring.start(PulseConfig(
        workspaceKey: "pk_xxx",    // Pulse → Pengaturan → Workspace (Settings → Workspace)
        autoScreens: true          // UIKit view controller names
        // baseURL: URL(string: "http://127.0.0.1:8080/api/v1")!  // only for local / self-hosted pulse-api
        // debug: true, autoScreens: false, flushInterval: 30, enabled: true, gzipEnabled: true
    ))
    return true
}

// After login / logout
PulseMonitoring.setUser(id: "123")
PulseMonitoring.setUser(id: nil)
```

### Objective-C

```objc
@import PulseMonitoring;

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    PulseConfig *config = [[PulseConfig alloc] initWithWorkspaceKey:@"pk_xxx"];
    config.debug = NO;
    [PulseMonitoring startWithConfig:config];
    return YES;
}

[PulseMonitoring setUserId:@"123"];
```

## API

```swift
PulseMonitoring.start(_ config: PulseConfig)
PulseMonitoring.setUser(id: String?)
PulseMonitoring.recordError(_ error: Error, fatal: Bool = false)
PulseMonitoring.recordError(type: String, message: String, stackTrace: String, fatal: Bool = false,
                            source: String = "manual", fingerprint: String? = nil)
PulseMonitoring.recordHttp(method: String, url: URL, status: Int, durationMs: Int,
                           requestBytes: Int? = nil, responseBytes: Int? = nil, error: String? = nil)
PulseMonitoring.trackScreen(_ name: String)
PulseMonitoring.trackEvent(_ name: String, properties: [String: Any] = [:])
PulseMonitoring.flush()
PulseMonitoring.isStarted
```

Objective-C: `startWithConfig:`, `setUserId:`, `recordError:fatal:`,
`recordErrorWithType:message:stackTrace:fatal:source:fingerprint:`,
`recordHttpWithMethod:url:status:durationMs:requestBytes:responseBytes:error:` (negative bytes = unknown),
`trackScreen:`, `trackEvent:properties:`, `flush`.

All methods are safe to call from any thread, never throw errors, and are ignored before
`start`.

### Flutter apps

Use the [pulse_monitoring plugin on pub.dev](https://pub.dev/packages/pulse_monitoring):

```yaml
dependencies:
  pulse_monitoring: ^0.1.3
```

The Flutter plugin handles the native dependency and bridge registration. Do not add a
MethodChannel or initialize the native SDK again in the Flutter AppDelegate.
Plugin guide: [Flutter README](https://pub.dev/packages/pulse_monitoring).

## HTTP metrics (URLSession)

```swift
let session = URLSession(configuration: .default,
                         delegate: PulseURLSessionMetrics(),
                         delegateQueue: nil)

// iOS 15+: per task
let (data, response) = try await URLSession.shared.data(for: request, delegate: PulseURLSessionMetrics())
```

If the app already has its own delegate, subclass `PulseURLSessionMetrics` (call `super`), or
call it from your delegate:

```swift
func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
    PulseURLSessionMetrics.record(task: task, metrics: metrics)
}
```

What is recorded: method, URL (**without** query string, fragment, and user/password), status (0 = no
response), duration, request/response bytes, and the network error text. Requests to the Pulse endpoint itself
are not recorded. For other HTTP clients (e.g. Alamofire), call `recordHttp` manually.

## What is collected automatically

| Data | When |
| --- | --- |
| `session_start` / `session_end` | A session starts when the app enters the foreground with no active session; it ends after 30 seconds in the background. If the app is killed, `session_end` is sent on the next start with the duration from the last activity. |
| Fatal `error` | Crash diagnostics from Apple's MetricKit. Sent when the system hands the diagnostic payload to the SDK. |
| `screen` | Only if `autoScreens = true` (swizzles `viewDidAppear`, uses the view controller class name; UIKit containers are skipped). |
| Device info | Bundle ID, app version/build, model (`iPhone15,2`), iOS version, locale, and a random UUID per installation (UserDefaults, not a hardware ID). |

Not collected automatically: email, name, IDFA, IDFV, request/response bodies, query
strings. User IDs, custom events and error messages follow the data the app provides.

## Delivery

- On-disk queue: `Application Support/PulseMonitoring/events` (not backed up to iCloud),
  up to 1000 events, with the oldest dropped first.
- Batches of up to 100 events / 512 KiB, body gzipped (`gzipEnabled`).
- Flush: every `flushInterval` (30 seconds), when the queue reaches 50 events, when the app goes to the background
  (using `beginBackgroundTask`), and when `flush()` is called.
- Network errors, 429, and 5xx: retry with exponential backoff 5 s, 10 s, 20 s … up to 5 minutes
  (`Retry-After` is honored, max. 5 minutes). Other 4xx: the batch is dropped.
- Events are stored with the user id and app version at the time the event occurred. Batches do not mix different
  contexts, so events from before a logout or app update still carry the correct user/version.

## Crash diagnostics: MetricKit and Crashlytics

Pulse receives `MXCrashDiagnostic` from Apple's MetricKit. The SDK does not install a signal
handler, does not call `backtrace()` at crash time, and does not replace the
Crashlytics or system crash reporter handlers. Manual `recordError` calls remain available.

- Reports follow MetricKit's delivery schedule; they are not guaranteed to be available on the
  next launch and do not replace full crash reports from Apple/Crashlytics.
- The diagnostic keeps the original version/build from MetricKit. Because the payload only
  provides the reporting interval, the event uses the end of the interval as its timestamp
  and explains this uncertainty in the message.
- The user is not guessed from the account that is logged in when the payload is received. The session
  uses its own diagnostic id, so it is not part of the app's current session.
- The event id is stable when the same diagnostic is resent; the server can
  ignore duplicates. The diagnostic JSON is stored as the stack trace with the protocol
  limit of 32 KiB; server-side symbolication is not yet available.
- `crash-signal.txt` and `crash-exception.json` files from older SDK versions are still
  consumed on upgrade.
- MetricKit delivery is tested with a device and Xcode diagnostic payloads;
  unit tests verify data mapping and compatibility with old files.

## Privacy manifest and information images

`PrivacyInfo.xcprivacy` is included in every slice of the XCFramework. Its declarations cover UserDefaults (`CA92.1`), identifiers, crash,
performance, diagnostics, and app interaction for app functionality/analytics;
the SDK does not use advertising identifiers or cross-app tracking. The app's privacy
declarations need to reflect the custom data that the app sends.

Information images are downloaded with an 8 MiB limit checked while streaming,
including when Content-Length is unavailable. ImageIO creates thumbnails of at most
1600 pixels on the longest side in the background. The 30 MiB cache counts the cost of the
decoded bitmap, not the compressed image file size.

## Information (new feature, banner, maintenance)

The SDK also displays information published in the Pulse dashboard. This module runs automatically from `PulseMonitoring.start`.

```swift
PulseMonitoring.start(PulseConfig(
    workspaceKey: "pk_xxx",
    information: true,   // default true; false = information module fully off
    autoPopups: true,    // default true; false = show them yourself with showPopups(from:)
    pushTopics: true     // default true; subscribe to FCM topics via the app's own Firebase (if present)
))
```

Objective-C: `config.information`, `config.autoPopups`, `config.pushTopics` (or
`initWithWorkspaceKey:baseURL:debug:autoScreens:flushInterval:enabled:gzipEnabled:information:autoPopups:pushTopics:`).

### How it works

- **Feed**: `GET {baseURL}/information/active?package_id=<bundle id>&platform=ios&build_number=<CFBundleVersion>`
  with the `X-Workspace-Key` header. Refreshed on start, every time the app returns to the foreground,
  when a push arrives, and when `PulseInformation.refresh()` is called. The last successful result
  is stored in memory and on disk (`Application Support/PulseMonitoring/information.json`), so it still
  shows while offline. Items whose `ends_at` has passed are hidden locally without a request.
- `build_number` is only sent when `CFBundleVersion` is a whole number (e.g. `57`). Builds such as
  `1.4.0.57` are not sent, so only items for **all versions** appear and the `.b<build>` topic
  is not subscribed.
- **Automatic popups**: one at a time from the topmost view controller in the key window (also above
  `FlutterViewController`), in the order maintenance → new_feature → banner, then priority.
  - maintenance: every time the app is opened or returns from the background while active; cannot be dismissed by tapping outside the card
    (the **Tutup** (Close) button remains); closes itself when the maintenance ends.
  - new_feature and banner: once per `id` + `updated_at` (stored in UserDefaults); if the item is edited
    in the dashboard, the popup appears again.
  - new_feature with 2–10 `pages`: swipe horizontally with page dots, **Lewati** (Skip) /
    **Lanjut** (Next) buttons, and the last page shows the action button or **Selesai** (Done).
  - banner with `image_url`: large 16:9 image, tapping the image runs the action.
  - Images are loaded with URLSession + a memory cache. If loading fails, the header uses an SF Symbol.
- **Colors**: accent = `color` from the dashboard or the type default (maintenance `#B45309`, new_feature
  `#1D4ED8`, banner `#0F766E`); the background tint = accent at 8% over white; text on the accent is white,
  or `#111827` if contrast is < 4.5:1; accent as text over white is darkened (×0.95 per step)
  until contrast is ≥ 4.5:1. Cards always use the light appearance.

### API

```swift
PulseInformation.items                       // [InformationItem] active, in priority order
PulseInformation.activeMaintenance           // InformationItem? topmost active maintenance
let token = PulseInformation.addListener { items in … }   // main thread; called once immediately
PulseInformation.removeListener(token)
PulseInformation.refresh()
PulseInformation.handlePush(userInfo) -> Bool
PulseInformation.showPopups(from: viewController)        // manual, for autoPopups = false
PulseInformation.actionHandler = { url in … return true } // true = handled
PulseInformation.performAction(url)
PulseInformation.labels.later = "Later"       // also maintenance, newFeature, banner, close, next, back, gotIt, until, retry
```

`InformationItem`: `id`, `type` (`.maintenance` / `.newFeature` / `.banner`), `typeName`, `title`,
`body`, `colorHex`, `color` (UIColor?), `accentHex`, `accentColor`, `pages` (`InformationPage`:
`title`, `body`, `imageURL`), `imageURL`, `actionLabel`, `actionURL`, `priority`, `startsAt`, `endsAt`,
`updatedAt`, `isMaintenance`.

Actions (popup/banner buttons) open `action_url` with `UIApplication.shared.open`, unless
`actionHandler` returns `true` (e.g. for internal deep links).

Objective-C: `PulseInformation.items`, `addListener:`, `removeListener:`, `refresh`, `handlePush:`,
`showPopupsFromViewController:`, `actionHandler`, `labels`; classes `PulseInformationItem`,
`PulseInformationPage`, `PulseInformationLabels`, `PulseMaintenanceBannerView`.

### Push (FCM topic)

If `pushTopics = true` and the app uses Firebase Messaging, the SDK (without a Firebase dependency, via the
Objective-C runtime) subscribes to:

```
pulse.<bundle id>.ios.all
pulse.<bundle id>.ios.b<CFBundleVersion>
```

and unsubscribes from old topics (e.g. from a previous build). The list of successfully subscribed topics is stored in
UserDefaults; failed ones are retried on the next start. Call `start` **after**
`FirebaseApp.configure()`. Without Firebase, FCM subscription is skipped; basic
monitoring keeps running.
With `pushTopics = false`, previously subscribed topics are unsubscribed.

Forward every push to the SDK. `handlePush` returns `true` for Pulse pushes
(`type = information`): the feed is refreshed and, if the app is active and `autoPopups` is on, that item
is displayed (maintenance is still displayed even if it already appeared in this launch). A push tapped while the app
is not yet active is displayed as soon as the app becomes active (max. 10 minutes). Pushes before `start` are remembered.

**UNUserNotificationCenter:**

```swift
extension AppDelegate: UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let userInfo = notification.request.content.userInfo
        if PulseInformation.handlePush(userInfo) {
            completionHandler([]) // app is open: the Pulse popup is shown (if autoPopups = true)
            return
        }
        if let options = PulseNotifications.presentationOptions(for: userInfo) {
            completionHandler(options) // dashboard notification (see below)
            return
        }
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        if !PulseInformation.handlePush(userInfo) {
            PulseNotifications.handleTap(userInfo) // open the dashboard notification's `url`, if any
        }
        completionHandler()
    }
}

// Data message (content-available) in background / foreground:
func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                 fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
    PulseInformation.handlePush(userInfo)
    completionHandler(.newData)
}
```

**Firebase Messaging:** FCM messages arrive through the delegate above (`userInfo` contains the data keys
`type`, `information_id`, `information_type`, …). If you use Firebase swizzling, still forward the same
`userInfo`. `MessagingDelegate` itself does not need to change; topics are managed by Pulse.

For Flutter apps, forward pushes through `PulseMonitoring.handlePush()` in the
Dart plugin. Follow the [Flutter FCM example](https://pub.dev/packages/pulse_monitoring), without adding a native
bridge or forwarding the same message through two paths.

### Maintenance banner

`PulseMaintenanceBannerView` is a compact card (icon, title, body, optional action) that is only visible
while there is active maintenance and updates itself (refresh, push, `ends_at`). Put it in a
`UIStackView` so it collapses automatically when hidden:

```swift
let banner = PulseMaintenanceBannerView()
stackView.insertArrangedSubview(banner, at: 0)
banner.onVisibilityChange = { visible in /* optional: animate layout */ }
```

It can also be used from a storyboard (set the class `PulseMaintenanceBannerView`, module `PulseMonitoring`).

### Maintenance badge

`PulseMaintenanceBadge` is a dot shown while there is active maintenance, with the color from the
dashboard. Tapping it opens the maintenance popup (`opensPopupOnTap`, default `true`).

```swift
PulseMaintenanceBadge.attach(to: bellButton)                 // dot at the top-right corner of the view
PulseMaintenanceBadge.bind(tabBarItem: homeController.tabBarItem)   // "!" badge on the tab
```

For your own UI, use `PulseInformation.activeMaintenance` / `addListener`, then
`PulseInformation.show(item)` to open the popup for a specific item (it is shown even if it has already been
shown before).

For apps that show maintenance as their own chip, set
`config.autoMaintenancePopups = false` before `PulseMonitoring.start(config)`.
The feed and listeners stay active; maintenance does not open a popup automatically, including
via push. `PulseInformation.show(item)` can still be used when the chip is tapped.

**Blocking maintenance and mandatory updates (0.1.4+).** An automatic maintenance popup has no
close button: it stays until the maintenance ends or is withdrawn in the dashboard, and replaces a
feature popup that is open. `config.maintenanceDismissible = true` brings back the close button
(shown once per foreground). With `config.forceUpdate` (default `true`) the SDK checks
`/version-app/check` on start, on becoming active (at most once a minute) and on an information
push; when a newer release is marked mandatory it shows a popup that cannot be closed, whose button
opens the release's App Store link. It goes away once the installed build is no longer behind. The
last result is cached per build, so it also holds offline. Both follow `autoPopups`; texts are in
`InformationLabels` (`maintenanceBlocking`, `updateTitle`, `updateBody`, `updateVersion`,
`updateNow`).

From 0.1.5 a newer release that is not mandatory is offered as "Update available" with a Later
button (`optionalUpdates`, default on). From 0.1.6 it is offered again only after
`optionalUpdateInterval` (3 days by default), or at once for a newer release (texts `updateAvailableTitle`,
`updateAvailableBody`, `later`).

From 0.1.7 a blocking maintenance has a "Try again" button that checks the feed at once: the popup
goes when the maintenance has ended, so people keep the version they have; otherwise it says the
maintenance is still in progress (texts `retry`, `maintenanceStillActive`). Mark a release mandatory
only when older builds cannot work with the backend; for a temporary outage use maintenance.

From 0.1.8 the update popup takes the colour picked for the release in the dashboard (Master warna,
sent as `latest.color` by `/version-app/check`); without one it keeps the default accent.

From 0.1.9 the built-in popups match the Flutter UI: maintenance and updates are bottom sheets
(blocking ones have no handle and cannot be dismissed; others close by swipe down, outside tap or Back),
new features and banners are a dialog with an icon tile or image, a page indicator and Lanjut/Mengerti
with Nanti/Kembali.

From 0.1.10 a cached maintenance stops blocking the app when the feed has not been refreshed for
`maintenanceMaxAge` seconds (default 6 hours), e.g. while the Pulse API is unreachable. It returns
with the next successful refresh. `0` keeps a cached maintenance indefinitely, as before.

## Notifications from the dashboard

Besides information pushes, the dashboard (**Push & distribusi → Kirim notifikasi** (Push & distribution → Send notification)) can send
regular notifications written directly by the team, usually to the topic `pulse.<bundle id>.ios.all` (all installations),
or to a specific topic / device token. The FCM message contents:

| Part | Contents |
| --- | --- |
| `notification` | `title`, `body`, optional `image` (https URL) |
| `pulse_type` (data) | `notification`: marks a Pulse dashboard notification |
| `url` (data) | optional; opened when the notification is tapped (https URL or app deep link) |
| other data keys | custom strings, passed through as is |
| `apns` (if there is an image) | `mutable-content = 1` and `fcm_options.image` for the Notification Service Extension |

SDK behavior (0.1.3):

- Only messages with `pulse_type == "notification"` are recognized; other pushes are left untouched, including
  information pushes (`type = information`), which are still handled by `PulseInformation.handlePush`.
- **When the app is open**, iOS does not display a notification unless the delegate allows it.
  `PulseNotifications.presentationOptions(for:)` returns `[.banner, .list, .sound]` for
  dashboard notifications and `nil` for other notifications.
- **On tap**, `PulseNotifications.handleTap(userInfo)` opens `url` (if present and valid) through the
  same path as the information buttons: `PulseInformation.actionHandler`, or
  `UIApplication.shared.open` if there is no handler / it returns `false`. Runs on the main thread.
- Each tap is recorded once as a `pulse_notification_opened` event with the property `has_url`
  (`true` / `false`), without the URL or notification text. Before `start`, the event is skipped, but the URL is
  still opened.
- No data is stored and no token is sent to pulse-api.

### UNUserNotificationCenterDelegate integration

```swift
import UserNotifications
import PulseMonitoring

extension AppDelegate: UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let userInfo = notification.request.content.userInfo
        if PulseInformation.handlePush(userInfo) { completionHandler([]); return }
        if let options = PulseNotifications.presentationOptions(for: userInfo) { completionHandler(options); return }
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        if !PulseInformation.handlePush(userInfo) { PulseNotifications.handleTap(userInfo) }
        completionHandler()
    }
}
```

Internal deep links (e.g. `myapp://orders/1`) are handled through `PulseInformation.actionHandler`; return
`true` if the app has already navigated on its own.

Other APIs:

```swift
PulseNotifications.isPulseNotification(userInfo) -> Bool
PulseNotifications.presentationOptions(for: userInfo) -> UNNotificationPresentationOptions?
PulseNotifications.handleTap(userInfo) -> Bool   // @discardableResult; true = dashboard notification
```

Objective-C: `[PulseNotifications isPulseNotification:]`, `[PulseNotifications presentationOptionsForUserInfo:]`
(returns `0` / empty options for other notifications), `[PulseNotifications handleTap:]`.

For Flutter apps, use foreground presentation from firebase_messaging /
flutter_local_notifications and `PulseMonitoring.notificationLink(data)` in the Dart plugin
(see the [Flutter README](https://pub.dev/packages/pulse_monitoring)).

### Notification images (Notification Service Extension)

iOS does not display images (`notification.image`) automatically. The app needs to add a
**Notification Service Extension**; the PulseMonitoring SDK is not installed in the extension (the SDK is not
extension-safe) and is not needed there. The dashboard already sends `mutable-content = 1` and
`fcm_options.image` when there is an image.

1. Xcode → File → New → Target → **Notification Service Extension** (e.g. `NotificationService`).
2. Add **FirebaseMessaging** to the extension target only (SPM: product `FirebaseMessaging`;
   CocoaPods: `target 'NotificationService' do pod 'Firebase/Messaging' end`).
3. Replace the contents of `NotificationService.swift`:

```swift
import UserNotifications
import FirebaseMessaging

final class NotificationService: UNNotificationServiceExtension {
    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var bestAttempt: UNMutableNotificationContent?

    override func didReceive(_ request: UNNotificationRequest,
                             withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        self.contentHandler = contentHandler
        bestAttempt = request.content.mutableCopy() as? UNMutableNotificationContent
        guard let content = bestAttempt else { contentHandler(request.content); return }
        // Downloads `fcm_options.image` and attaches it to the notification.
        Messaging.serviceExtension().populateNotificationContent(content, withContentHandler: contentHandler)
    }

    override func serviceExtensionTimeWillExpire() {
        // Time is up: show it without the image.
        if let handler = contentHandler, let content = bestAttempt { handler(content) }
    }
}
```

The extension's deployment target should match the app's. Without the extension, the notification is still shown
without the image.

## Recommended usage practices

- Initialize once after app startup/Firebase is ready, before reporting
  events. In SwiftUI, use the `App` startup configuration or a delegate adaptor.
- Use `setUser(id:)` with an internal ID after login, and `nil` on logout.
  Avoid email/full name, document contents, tokens, or sensitive data in events/errors.
- Use separate workspaces/endpoints for dev and production, with flavor bundle IDs
  registered in the correct workspace. Use HTTPS for production.
- Enable `autoScreens` to report UIKit view controllers. For SwiftUI or a custom
  router, disable autoScreens and call `trackScreen` from your navigation.
- Use the URLSession metrics delegate or manual `recordHttp`, once per request.
  Reuse the app's URLSession and keep any existing delegate.
- For a maintenance chip, set `autoMaintenancePopups = false`, keep the listener token,
  then call `removeListener` when the UI owner is no longer in use.
- Let the SDK's queue/retry do its work; `flush()` only requests an immediate upload and is not
  confirmation that the server received the data. The queue has limited capacity.
- Test on physical devices and release builds. MetricKit diagnostics can be delayed;
  simulator testing does not guarantee that system crash reports will be received.
- Align the app's privacy declarations with the events and identity it sends.
  The framework's privacy manifest is still required in binary distribution.

Force update has no built-in SDK checker or UI. The app needs to use its own
version API and dialog/bottom sheet; maintenance is not a substitute for
checking the app version.

## Upgrade and troubleshooting

Change the package version in Xcode (or `from:` in `Package.swift`) to the new release, then
**File → Packages → Update to Latest Package Versions**.

| Symptom | What to check |
| --- | --- |
| Data does not appear in the dashboard | Check the workspace key, the full baseURL including `/api/v1`, connectivity, and the bundle ID/flavor. |
| Maintenance is not visible | Check the published status, schedule, targeting, feed, and popup/chip configuration. |
| SwiftUI screens are not recorded | Call `trackScreen` manually in the navigation flow. |
| HTTP requests are not recorded | Attach the metrics delegate to the correct URLSession or use manual `recordHttp`. |
| Crash not yet received | Diagnostics follow the MetricKit schedule; check with a device and Xcode diagnostic payloads. |
| Checksum mismatch on download | Clear the package cache (**File → Packages → Reset Package Caches**) and resolve again. |
| Duplicate framework/symbol | Use one SDK installation per target, not this package together with a CocoaPods install. |

