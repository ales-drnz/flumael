#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <appmodel.h>

#include <string>

#include "flutter_window.h"
#include "utils.h"

namespace {

// The app's own link among the arguments, if it was opened with one.
std::wstring LinkIn(const wchar_t *command_line) {
  const std::wstring line(command_line);
  const size_t start = line.find(L"flumael://");
  if (start == std::wstring::npos) return L"";
  // A link holds neither spaces nor quotes.
  return line.substr(start, line.find_first_of(L" \"", start) - start);
}

// Says that this program opens flumael:// links. A package from the Store says
// it in its manifest instead, and a debug build would take them away from the
// installed one.
void RegisterLinks() {
#ifdef NDEBUG
  UINT32 length = 0;
  if (::GetCurrentPackageFullName(&length, nullptr) !=
      APPMODEL_ERROR_NO_PACKAGE) {
    return;
  }
  wchar_t path[MAX_PATH];
  const DWORD size = ::GetModuleFileNameW(nullptr, path, MAX_PATH);
  if (size == 0 || size == MAX_PATH) return;
  const std::wstring key = L"Software\\Classes\\flumael";
  const auto write = [](const std::wstring &under, const wchar_t *name,
                        const std::wstring &value) {
    ::RegSetKeyValueW(
        HKEY_CURRENT_USER, under.c_str(), name, REG_SZ, value.c_str(),
        static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t)));
  };
  write(key, nullptr, L"URL:Flumael");
  write(key, L"URL Protocol", L"");
  write(key + L"\\shell\\open\\command", nullptr,
        L"\"" + std::wstring(path) + L"\" \"%1\"");
#endif
}

// Brings the running copy's window forward and gives it |link|.
void HandOver(HWND window, const std::wstring &link) {
  // Restored only if minimised: a maximised one stays so.
  if (::IsIconic(window)) ::ShowWindow(window, SW_RESTORE);
  ::SetForegroundWindow(window);
  if (link.empty()) return;
  COPYDATASTRUCT data = {};
  data.dwData = kLinkMessage;
  data.cbData = static_cast<DWORD>(link.size() * sizeof(wchar_t));
  data.lpData = const_cast<wchar_t *>(link.c_str());
  ::SendMessageTimeoutW(window, WM_COPYDATA, 0,
                        reinterpret_cast<LPARAM>(&data), SMTO_ABORTIFHUNG,
                        5000, nullptr);
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  const std::wstring link = LinkIn(command_line);

  // One copy at a time: two would write the same database. The mutex is there
  // before the window, so two launches together do not both go on.
  const HANDLE only = ::CreateMutexW(nullptr, FALSE, L"Local\\Flumael.Flumael");
  if (only != nullptr && ::GetLastError() == ERROR_ALREADY_EXISTS) {
    HWND hwnd = nullptr;
    // The first may not have its window yet.
    for (int i = 0; i < 50 && hwnd == nullptr; i++) {
      if (i > 0) ::Sleep(100);
      hwnd = ::FindWindow(L"FLUTTER_RUNNER_WIN32_WINDOW", L"Flumael");
    }
    if (hwnd != nullptr) HandOver(hwnd, link);
    return EXIT_SUCCESS;
  }
  RegisterLinks();

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments = GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  window.OpenLink(link);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"Flumael", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
