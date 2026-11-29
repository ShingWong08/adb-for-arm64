# Helpers for listing AOSP sources. No compiler settings here (see AospCommon.cmake).
include_guard(GLOBAL)

# aosp_sources(<out var> <base dir> <relative paths...>)
# Prefixes each path with <base dir> and fails at configure time if a file is missing,
# which is what happens when Android.bp source lists change between AOSP tags.
function(aosp_sources out base)
  set(result "")
  foreach(rel IN LISTS ARGN)
    set(path "${base}/${rel}")
    if(NOT EXISTS "${path}")
      message(FATAL_ERROR "AOSP source not found: ${path}\n"
                          "The Android.bp of this module probably changed at this tag.")
    endif()
    list(APPEND result "${path}")
  endforeach()
  set(${out} "${result}" PARENT_SCOPE)
endfunction()

# aosp_glob(<out var> <base dir> <glob patterns...>) — for Android.bp entries that use globs.
function(aosp_glob out base)
  set(result "")
  foreach(pattern IN LISTS ARGN)
    file(GLOB matched LIST_DIRECTORIES false "${base}/${pattern}")
    if(NOT matched)
      message(FATAL_ERROR "AOSP glob matched nothing: ${base}/${pattern}")
    endif()
    list(APPEND result ${matched})
  endforeach()
  list(SORT result)
  set(${out} "${result}" PARENT_SCOPE)
endfunction()

# aosp_require_dirs(<dirs...>) — fail early if a directory is missing.
function(aosp_require_dirs)
  foreach(dir IN LISTS ARGN)
    if(NOT IS_DIRECTORY "${dir}")
      message(FATAL_ERROR "AOSP directory not found: ${dir}")
    endif()
  endforeach()
endfunction()
