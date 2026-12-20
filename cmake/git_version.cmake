if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/.git")
  find_package(Git REQUIRED)
  execute_process(
    COMMAND "${GIT_EXECUTABLE}" describe --tags --long --match "v[0-9]*"
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
    OUTPUT_VARIABLE DESCRIBE_NAME COMMAND_ERROR_IS_FATAL ANY
  )
else()
  file(
    STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/.git_archival.txt" DESCRIBE_NAME
    REGEX [[^describe-name:.*]]
    LIMIT_COUNT 1
  )
  string(REGEX REPLACE [[^describe-name:(.*)]] [[\1]] DESCRIBE_NAME "${DESCRIBE_NAME}")
endif()
string(STRIP "${DESCRIBE_NAME}" DESCRIBE_NAME)
if(DESCRIBE_NAME MATCHES [[^v([0-9]+(\.[0-9]+)*)([+-].*)?$]])
  set(EXTRACTED_CPM_VERSION ${CMAKE_MATCH_1})
else()
  message(WARNING "Unable to determine version information")
  set(EXTRACTED_CPM_VERSION 0.0.0)
endif()
if(DESCRIBE_NAME MATCHES [[-[1-9][0-9]*-g[a-fA-f0-9]+$]])
  set(CPM_DEVELOPMENT "-development-version")
endif()
