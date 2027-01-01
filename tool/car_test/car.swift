// What a car's screen says, and a click on the Mac.
//   car read <picture>            each line of words with its centre, 0 to 1
//   car find <picture> <words>    the centre of the first line with them
//   car click <x> <y>             a point of the Mac's screen
import AppKit
import Vision

func lines(_ path: String) -> [(String, CGPoint)] {
  guard let image = NSImage(contentsOfFile: path),
    let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
  else { return [] }
  let ask = VNRecognizeTextRequest()
  ask.recognitionLevel = .accurate
  ask.usesLanguageCorrection = false
  try? VNImageRequestHandler(cgImage: cg).perform([ask])
  return (ask.results ?? []).compactMap { seen in
    seen.topCandidates(1).first.map {
      ($0.string, CGPoint(x: seen.boundingBox.midX, y: 1 - seen.boundingBox.midY))
    }
  }
}

func post(_ type: CGEventType, _ at: CGPoint) {
  CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: at, mouseButton: .left)?
    .post(tap: .cghidEventTap)
}

let a = CommandLine.arguments
switch a.count > 1 ? a[1] : "" {
case "read" where a.count == 3:
  for (words, at) in lines(a[2]) { print(String(format: "%.3f %.3f ", at.x, at.y) + words) }
case "find" where a.count == 4:
  let wanted = a[3].lowercased()
  let all = lines(a[2])
  guard let at = (all.first { $0.0.lowercased() == wanted }
    ?? all.first { $0.0.lowercased().contains(wanted) })?.1
  else { exit(1) }
  print(at.x, at.y)
case "click" where a.count == 4:
  let at = CGPoint(x: Double(a[2]) ?? 0, y: Double(a[3]) ?? 0)
  post(.mouseMoved, at)
  usleep(40_000)
  post(.leftMouseDown, at)
  usleep(150_000)
  post(.leftMouseUp, at)
default:
  exit(2)
}
