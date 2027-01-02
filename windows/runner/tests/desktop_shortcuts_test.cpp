#include "../desktop_shortcuts.h"

#include <windows.h>
#include <shobjidl.h>
#include <wrl/client.h>

#include <array>
#include <chrono>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>

namespace {
namespace fs = std::filesystem;
int checks = 0;

void Check(bool success, const char* description) {
  if (!success) throw std::runtime_error(description);
  ++checks;
}

void PutFile(const fs::path& path, const char* content = "synthetic fixture") {
  fs::create_directories(path.parent_path());
  std::ofstream(path) << content;
}

struct LinkDetails {
  fs::path target;
  fs::path working_directory;
};

LinkDetails ReadLink(const fs::path& path) {
  Microsoft::WRL::ComPtr<IShellLinkW> link;
  if (FAILED(::CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                                IID_PPV_ARGS(link.GetAddressOf())))) {
    throw std::runtime_error("Cannot inspect shortcut");
  }
  Microsoft::WRL::ComPtr<IPersistFile> file;
  if (FAILED(link.As(&file)) || FAILED(file->Load(path.c_str(), STGM_READ))) {
    throw std::runtime_error("Cannot load shortcut");
  }
  std::array<wchar_t, 32768> target{};
  std::array<wchar_t, 32768> working_directory{};
  if (FAILED(link->GetPath(target.data(), static_cast<int>(target.size()), nullptr,
                           SLGP_RAWPATH)) ||
      FAILED(link->GetWorkingDirectory(working_directory.data(),
                                       static_cast<int>(working_directory.size())))) {
    throw std::runtime_error("Cannot inspect shortcut properties");
  }
  return {target.data(), working_directory.data()};
}

void Run(const fs::path& root) {
  using buildify::EnsureShortcut;
  using buildify::ShortcutResult;
  const auto executable = root / L"App with spaces" / L"buildify_flutter.exe";
  const auto working = root / L"existing project data";
  PutFile(executable);
  fs::create_directories(working);
  const auto desktop = root / L"User One" / L"OneDrive" / L"Desktop";
  const auto programs = root / L"User Two" / L"Start Menu";

  Check(EnsureShortcut(desktop, executable, working) == ShortcutResult::created,
        "Create shortcut in the supplied Desktop");
  Check(EnsureShortcut(programs, executable, working) == ShortcutResult::created,
        "Create a separate user Start menu shortcut");
  const auto details = ReadLink(desktop / L"Buildify.lnk");
  Check(details.target == executable, "Shortcut targets the actual app");
  Check(details.working_directory == working,
        "Keep the existing database working directory");
  Check(ReadLink(programs / L"Buildify.lnk").target == executable,
        "Start menu shortcut targets the same app");

  const auto changed = fs::last_write_time(desktop / L"Buildify.lnk");
  Check(EnsureShortcut(desktop, executable, working) == ShortcutResult::preserved,
        "Repeated launches preserve an existing shortcut");
  Check(fs::last_write_time(desktop / L"Buildify.lnk") == changed,
        "Repeated launches do not rewrite shortcut files");

  const auto replacement = root / L"Another installation" / L"buildify_flutter.exe";
  PutFile(replacement);
  Check(EnsureShortcut(desktop, replacement, working) == ShortcutResult::preserved,
        "A development build cannot replace a valid installed app shortcut");
  Check(ReadLink(desktop / L"Buildify.lnk").target == executable,
        "Existing installation target is retained");

  fs::remove(executable);
  Check(EnsureShortcut(desktop, replacement, working) == ShortcutResult::created,
        "Repair a stale Buildify shortcut after a build folder was removed");
  Check(ReadLink(desktop / L"Buildify.lnk").target == replacement,
        "Repaired shortcut points to the new build");

  const auto unrelated = root / L"Other shortcut";
  fs::create_directories(unrelated);
  PutFile(unrelated / L"Buildify.lnk", "do not overwrite");
  Check(EnsureShortcut(unrelated, replacement, working) == ShortcutResult::preserved,
        "Preserve an unrecognized existing shortcut file");
  Check(fs::file_size(unrelated / L"Buildify.lnk") == 16,
        "Unrecognized shortcut contents are unchanged");

  const auto blocked = root / L"not a directory";
  PutFile(blocked);
  Check(EnsureShortcut(blocked, replacement, working) == ShortcutResult::failed,
        "An unavailable shortcut folder returns a nonfatal failure");
  const auto missing = root / L"missing executable" / L"buildify_flutter.exe";
  Check(EnsureShortcut(root / L"Missing app desktop", missing, working) ==
            ShortcutResult::failed,
        "Do not create a shortcut to a missing app");
}
}  // namespace

int wmain(int argc, wchar_t** argv) {
  if (argc != 2 || FAILED(::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED))) {
    return 1;
  }
  const auto base = fs::weakly_canonical(fs::path(argv[1]));
  const auto fixture = base / (L"shortcut-fixture-" + std::to_wstring(
      std::chrono::steady_clock::now().time_since_epoch().count()));
  int result = 0;
  try {
    Run(fixture);
    std::cout << checks << " native Windows shortcut checks passed.\n";
  } catch (const std::exception& error) {
    std::cerr << error.what() << '\n';
    result = 1;
  }
  // Only remove this run's generated child fixture, never a user folder.
  if (fs::weakly_canonical(fixture).parent_path() == base) {
    fs::remove_all(fixture);
  }
  ::CoUninitialize();
  return result;
}
