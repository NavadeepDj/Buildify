#include "desktop_shortcuts.h"

#include <windows.h>
#include <shlobj.h>
#include <shobjidl.h>
#include <wrl/client.h>

#include <array>
#include <system_error>

namespace buildify {

ShortcutResult EnsureShortcut(const std::filesystem::path& directory,
                              const std::filesystem::path& executable,
                              const std::filesystem::path& working_directory) {
  std::error_code error;
  if (!std::filesystem::is_regular_file(executable, error) || error) {
    return ShortcutResult::failed;
  }
  std::filesystem::create_directories(directory, error);
  if (error) return ShortcutResult::failed;
  const auto shortcut = directory / L"Buildify.lnk";
  const bool exists = std::filesystem::exists(shortcut, error);
  if (error) return ShortcutResult::failed;

  Microsoft::WRL::ComPtr<IShellLinkW> link;
  if (FAILED(::CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                                IID_PPV_ARGS(link.GetAddressOf())))) {
    return ShortcutResult::failed;
  }
  Microsoft::WRL::ComPtr<IPersistFile> file;
  if (FAILED(link.As(&file))) return ShortcutResult::failed;

  if (exists) {
    // Keep a user's existing installation or custom shortcut. Only repair a
    // stale link that is recognizably a Buildify executable.
    if (FAILED(file->Load(shortcut.c_str(), STGM_READ))) {
      return ShortcutResult::preserved;
    }
    std::array<wchar_t, 32768> target{};
    if (FAILED(link->GetPath(target.data(), static_cast<int>(target.size()),
                             nullptr, SLGP_RAWPATH)) || target[0] == L'\0') {
      return ShortcutResult::preserved;
    }
    const std::filesystem::path old_target(target.data());
    if (_wcsicmp(old_target.filename().c_str(), L"buildify_flutter.exe") != 0 ||
        std::filesystem::exists(old_target, error) || error) {
      return ShortcutResult::preserved;
    }
  }

  // A repaired link must not retain arguments from a previous configuration.
  if (FAILED(link->SetPath(executable.c_str())) ||
      FAILED(link->SetArguments(L"")) ||
      FAILED(link->SetWorkingDirectory(working_directory.c_str())) ||
      FAILED(link->SetIconLocation(executable.c_str(), 0)) ||
      FAILED(link->SetDescription(L"Open Buildify")) ||
      FAILED(link->SetShowCmd(SW_SHOWNORMAL)) ||
      FAILED(file->Save(shortcut.c_str(), TRUE))) {
    return ShortcutResult::failed;
  }
  ::SHChangeNotify(SHCNE_CREATE, SHCNF_PATHW, shortcut.c_str(), nullptr);
  return ShortcutResult::created;
}

void EnsureUserShortcuts() {
  std::array<wchar_t, 32768> executable{};
  const DWORD length = ::GetModuleFileNameW(
      nullptr, executable.data(), static_cast<DWORD>(executable.size()));
  if (length == 0 || length >= executable.size()) return;
  std::error_code error;
  const auto working_directory = std::filesystem::current_path(error);
  if (error) return;

  for (const KNOWNFOLDERID* folder : {&FOLDERID_Desktop, &FOLDERID_Programs}) {
    PWSTR directory = nullptr;
    if (SUCCEEDED(::SHGetKnownFolderPath(*folder, KF_FLAG_DEFAULT, nullptr,
                                        &directory))) {
      if (EnsureShortcut(directory, executable.data(), working_directory) ==
          ShortcutResult::failed) {
        ::OutputDebugStringW(L"Buildify: could not create a user shortcut.\n");
      }
    }
    ::CoTaskMemFree(directory);
  }
}

}  // namespace buildify
