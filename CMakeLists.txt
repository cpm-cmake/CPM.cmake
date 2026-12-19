cmake_minimum_required(VERSION 3.14 FATAL_ERROR)

include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/git_version.cmake")

project(
  CPM.cmake
  VERSION "${EXTRACTED_CPM_VERSION}"
  DESCRIPTION
    "CMake's missing package manager. A small CMake script for setup-free, cross-platform, reproducible dependency management."
  HOMEPAGE_URL "https://github.com/cpm-cmake/CPM.cmake"
  LANGUAGES NONE
)

include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/CPM.cmake")
