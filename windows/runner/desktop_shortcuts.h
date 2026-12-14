#ifndef RUNNER_DESKTOP_SHORTCUTS_H_
#define RUNNER_DESKTOP_SHORTCUTS_H_

#include <filesystem>

namespace buildify {

enum class ShortcutResult { created, preserved, failed };

// Uses only the supplied directory, allowing tests to avoid the real Desktop.
// COM must be initialized by the caller.
ShortcutResult EnsureShortcut(const std::filesystem::path& directory,
                              const std::filesystem::path& executable,
                              const std::filesystem::path& working_directory);

// Best effort: a read-only Desktop must never prevent the application opening.
void EnsureUserShortcuts();

}  // namespace buildify

#endif  // RUNNER_DESKTOP_SHORTCUTS_H_
