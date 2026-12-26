cmake_minimum_required(VERSION 3.14)
project(buildify_shortcut_tests LANGUAGES CXX)

enable_testing()
add_executable(desktop_shortcuts_test
  "desktop_shortcuts_test.cpp"
  "../desktop_shortcuts.cpp"
)
target_compile_features(desktop_shortcuts_test PRIVATE cxx_std_17)
target_compile_definitions(desktop_shortcuts_test PRIVATE UNICODE _UNICODE NOMINMAX)
target_compile_options(desktop_shortcuts_test PRIVATE /W4 /WX /EHsc /utf-8)
target_link_libraries(desktop_shortcuts_test PRIVATE ole32 shell32 uuid)
add_test(NAME desktop_shortcuts
  COMMAND desktop_shortcuts_test "${CMAKE_CURRENT_BINARY_DIR}")
