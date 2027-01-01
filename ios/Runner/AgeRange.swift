import DeclaredAgeRange
import Flutter
import UIKit

/// The age range of the Apple Account (lib/shared/services/age_signal.dart),
/// asked for only where the system says that the law wants it. Nil when it
/// does not, when it is not shared and when it cannot be known.
enum AgeRange {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "flumael/age_range", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "read", let minimum = call.arguments as? Int else {
        return result(FlutterMethodNotImplemented)
      }
      Task { @MainActor in result(await read(minimum)) }
    }
  }

  /// The lower and the upper bound, either of them null when open.
  @MainActor
  private static func read(_ minimum: Int) async -> [Any]? {
    guard #available(iOS 26.4, *) else { return nil }
    let service = AgeRangeService.shared
    do {
      guard try await service.requiredRegulatoryFeatures.contains(.declaredAgeRangeRequired),
        let controller = UIApplication.shared.controllerInSight,
        case .sharing(let range) = try await service.requestAgeRange(
          ageGates: minimum, in: controller)
      else { return nil }
      return [range.lowerBound ?? NSNull(), range.upperBound ?? NSNull()]
    } catch {
      // No account, no network, or a build without the entitlement.
      return nil
    }
  }
}
