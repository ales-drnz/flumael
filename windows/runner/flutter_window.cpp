#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <optional>

#include "flutter/generated_plugin_registrant.h"
#include "utils.h"

FlutterWindow::FlutterWindow(const flutter::DartProject &project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

void FlutterWindow::OpenLink(const std::wstring &link) {
  if (link.empty()) {
    return;
  }
  link_ = Utf8FromUtf16(link.c_str());
  if (links_) {
    links_->InvokeMethod("link", nullptr);
  }
}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  links_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "flumael/links",
      &flutter::StandardMethodCodec::GetInstance());
  links_->SetMethodCallHandler([this](const auto &call, auto result) {
    if (call.method_name() != "take") {
      result->NotImplemented();
    } else if (link_.empty()) {
      result->Success();
    } else {
      result->Success(flutter::EncodableValue(link_));
      link_.clear();
    }
  });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // The window stays hidden here: the app sizes, places and shows it
  // (lib/shared/services/desktop_window.dart).

  return true;
}

void FlutterWindow::OnDestroy() {
  links_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
  case WM_COPYDATA: {
    // From any program: Dart reads the link as hostile.
    const auto *data = reinterpret_cast<const COPYDATASTRUCT *>(lparam);
    if (data == nullptr || data->dwData != kLinkMessage ||
        data->cbData > 4096 || data->lpData == nullptr) {
      break;
    }
    OpenLink(std::wstring(static_cast<const wchar_t *>(data->lpData),
                          data->cbData / sizeof(wchar_t)));
    return TRUE;
  }
  case WM_FONTCHANGE:
    flutter_controller_->engine()->ReloadSystemFonts();
    break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
