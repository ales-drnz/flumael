import BackgroundTasks
import Flutter

/// The downloads that go on with the app out of sight
/// (lib/infrastructure/downloads/background_downloads.dart).
///
/// Dart fetches the songs. The task holds the process, on iOS 26 and later,
/// and the system shows how far they are. Everything here runs on the main
/// queue.
enum BackgroundDownloads {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "flumael/background_downloads",
      binaryMessenger: messenger
    )
    #if compiler(>=6.2)
      if #available(iOS 26.0, *) {
        let task = DownloadsTask(channel: channel)
        channel.setMethodCallHandler { call, result in task.told(call, result) }
        return
      }
    #endif
    channel.setMethodCallHandler { call, result in
      // Not taken: they wait for the app to come back.
      result(call.method != "begin")
    }
  }
}

#if compiler(>=6.2)
  @available(iOS 26.0, *)
  private final class DownloadsTask {
    /// In `BGTaskSchedulerPermittedIdentifiers`, and once for each launch: the
    /// system ends an app that registers one twice.
    private static let id = "\(Bundle.main.bundleIdentifier ?? "").downloads"
    private static var registered = false
    private static weak var current: DownloadsTask?

    private let channel: FlutterMethodChannel
    private var task: BGContinuedProcessingTask?

    /// Null when there is nothing to do.
    private var words: (title: String, text: String, percent: Int)?

    init(channel: FlutterMethodChannel) {
      self.channel = channel
      Self.current = self
    }

    func told(_ call: FlutterMethodCall, _ result: FlutterResult) {
      switch call.method {
      case "begin":
        take(call)
        result(begin())
      case "update":
        take(call)
        show()
        result(true)
      case "end":
        end()
        result(true)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    private func take(_ call: FlutterMethodCall) {
      let said = call.arguments as? [String: Any]
      words = (
        said?["title"] as? String ?? "",
        said?["text"] as? String ?? "",
        said?["percent"] as? Int ?? 0
      )
    }

    private func begin() -> Bool {
      guard let words else { return false }
      if !Self.registered {
        Self.registered = BGTaskScheduler.shared.register(
          forTaskWithIdentifier: Self.id,
          using: .main
        ) { task in
          guard let task = task as? BGContinuedProcessingTask, let current = Self.current else {
            return task.setTaskCompleted(success: false)
          }
          current.started(task)
        }
      }
      guard Self.registered else {
        self.words = nil
        return false
      }
      let request = BGContinuedProcessingTaskRequest(
        identifier: Self.id,
        title: words.title,
        subtitle: words.text
      )
      do {
        try BGTaskScheduler.shared.submit(request)
        return true
      } catch {
        self.words = nil
        return false
      }
    }

    private func started(_ task: BGContinuedProcessingTask) {
      // All came while it waited for its turn.
      guard words != nil else { return task.setTaskCompleted(success: true) }
      self.task = task
      task.progress.totalUnitCount = 100
      task.expirationHandler = { [weak self, weak task] in
        DispatchQueue.main.async {
          guard let self, let task, self.task === task else { return }
          self.task = nil
          self.words = nil
          task.setTaskCompleted(success: false)
          self.channel.invokeMethod("ended", arguments: nil)
        }
      }
      show()
      channel.invokeMethod("started", arguments: nil)
    }

    private func show() {
      guard let task, let words else { return }
      task.progress.completedUnitCount = Int64(words.percent)
      task.updateTitle(words.title, subtitle: words.text)
    }

    private func end() {
      words = nil
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.id)
      task?.progress.completedUnitCount = 100
      task?.setTaskCompleted(success: true)
      task = nil
    }
  }
#endif
