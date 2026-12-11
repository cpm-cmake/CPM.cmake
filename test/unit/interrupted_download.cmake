cmake_minimum_required(VERSION 3.14 FATAL_ERROR)

include(${CPM_PATH}/testing.cmake)
include(CMakePackageConfigHelpers)

set(CPM_SOURCE_CACHE_DIR "${CMAKE_CURRENT_BINARY_DIR}/CPM-interrupted")
set(TEST_BUILD_DIR ${CMAKE_CURRENT_BINARY_DIR}/remote_dependency_interrupted)
set(FIBONACCI_VERSION 1.0)

configure_package_config_file(
  "${CMAKE_CURRENT_LIST_DIR}/remote_dependency/CMakeLists.txt.in"
  "${CMAKE_CURRENT_LIST_DIR}/remote_dependency/CMakeLists.txt"
  INSTALL_DESTINATION ${CMAKE_CURRENT_BINARY_DIR}/junk
)

function(configure_project build_dir)
  execute_process(
    COMMAND ${CMAKE_COMMAND} "-S${CMAKE_CURRENT_LIST_DIR}/remote_dependency" "-B${build_dir}"
            "-DCPM_SOURCE_CACHE=${CPM_SOURCE_CACHE_DIR}"
    RESULT_VARIABLE ret
    OUTPUT_VARIABLE out
    ERROR_VARIABLE err
  )
  assert_equal("${ret}" "0")
  set(configure_output
      "${out}${err}"
      PARENT_SCOPE
  )
endfunction()

file(REMOVE_RECURSE ${CPM_SOURCE_CACHE_DIR} ${TEST_BUILD_DIR})

# A completed download leaves its marker beside the cached sources.
configure_project(${TEST_BUILD_DIR}-1)
file(GLOB markers "${CPM_SOURCE_CACHE_DIR}/fibonacci/*.download")
list(LENGTH markers marker_count)
assert_equal("${marker_count}" "1")
string(REGEX REPLACE "\\.download$" "" cached_dir "${markers}")
assert_exists("${cached_dir}/CMakeLists.txt")

# An interrupted download leaves the directory without the marker, here empty. It is downloaded
# again instead of being used as is.
file(REMOVE_RECURSE "${cached_dir}" "${markers}")
file(MAKE_DIRECTORY "${cached_dir}")
configure_project(${TEST_BUILD_DIR}-2)
assert_exists("${cached_dir}/CMakeLists.txt")
assert_exists("${markers}")
string(FIND "${configure_output}" "is incomplete, downloading it again" warned)
assert_not_equal("${warned}" "-1")

# A complete cache entry is used without downloading it again.
configure_project(${TEST_BUILD_DIR}-3)
string(FIND "${configure_output}" "is incomplete" warned)
assert_equal("${warned}" "-1")

file(REMOVE_RECURSE ${CPM_SOURCE_CACHE_DIR})
