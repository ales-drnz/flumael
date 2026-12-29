#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>
#include <string>

#include "win32_window.h"

// What a WM_COPYDATA with one of the app's links carries in dwData.
constexpr ULONG_PTR kLinkMessage = 0x464C4C4B;

// A window that hosts a Flutter view, and hands it the app's links.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

  // Keeps |link| until Dart takes it (lib/shared/services/app_links.dart),
  // and says it is there.
  void OpenLink(const std::wstring& link);

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  std::string link_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> links_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
