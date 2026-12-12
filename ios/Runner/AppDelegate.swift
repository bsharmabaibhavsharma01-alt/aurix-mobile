import EventKit
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let eventStore = EKEventStore()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Show AURIX reminders even while the app is open.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Phone calendar, read only (V2).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AurixCalendar") {
      let channel = FlutterMethodChannel(
        name: "aurix/calendar", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { [weak self] call, result in
        self?.handleCalendar(call, result: result)
      }
    }
  }

  private func hasCalendar() -> Bool {
    let status = EKEventStore.authorizationStatus(for: .event)
    if #available(iOS 17.0, *) {
      return status == .fullAccess
    }
    return status == .authorized
  }

  private func handleCalendar(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "hasPermission":
      result(hasCalendar())
    case "requestPermission":
      if hasCalendar() {
        result(true)
        return
      }
      let done: (Bool, Error?) -> Void = { granted, _ in
        DispatchQueue.main.async { result(granted) }
      }
      if #available(iOS 17.0, *) {
        eventStore.requestFullAccessToEvents(completion: done)
      } else {
        eventStore.requestAccess(to: .event, completion: done)
      }
    case "events":
      guard hasCalendar(),
        let args = call.arguments as? [String: Any],
        let from = (args["from"] as? NSNumber)?.doubleValue,
        let to = (args["to"] as? NSNumber)?.doubleValue
      else {
        result([[String: Any]]())
        return
      }
      let predicate = eventStore.predicateForEvents(
        withStart: Date(timeIntervalSince1970: from / 1000),
        end: Date(timeIntervalSince1970: to / 1000),
        calendars: nil)
      let events = eventStore.events(matching: predicate).prefix(300).map { e -> [String: Any] in
        [
          "title": e.title ?? "",
          "start": Int64(e.startDate.timeIntervalSince1970 * 1000),
          "end": Int64(e.endDate.timeIntervalSince1970 * 1000),
          "allDay": e.isAllDay,
          "calendar": e.calendar?.title ?? "",
        ]
      }
      result(Array(events))
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
