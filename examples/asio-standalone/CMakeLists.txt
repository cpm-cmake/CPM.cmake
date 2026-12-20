cmake_minimum_required(VERSION 3.14 FATAL_ERROR)

project(CPMExampleASIOStandalone)

# ---- Dependencies ----

include(../../cmake/CPM.cmake)

find_package(Threads REQUIRED)

CPMAddPackage("gh:chriskohlhoff/asio#asio-1-18-1@1.18.1")

# ASIO doesn't use CMake, we have to configure it manually. Extra notes for using on Windows:
#
# 1) If _WIN32_WINNT is not set, ASIO assumes _WIN32_WINNT=0x0501, i.e. Windows XP target, which is
# definitely not the platform which most users target.
#
# 2) WIN32_LEAN_AND_MEAN is defined to make Winsock2 work.
if(asio_ADDED)
  add_library(asio INTERFACE)

  target_include_directories(asio SYSTEM INTERFACE ${asio_SOURCE_DIR}/asio/include)

  target_compile_definitions(asio INTERFACE ASIO_STANDALONE ASIO_NO_DEPRECATED)

  target_link_libraries(asio INTERFACE Threads::Threads)

  if(WIN32)
    # macro see @ https://stackoverflow.com/a/40217291/1746503
    macro(get_win32_winnt version)
      # Convert a decimal value into a 2 digit upper case hex value with leading zero
      macro(make_hex2 in out)
        math(EXPR ${out} ${in} OUTPUT_FORMAT HEXADECIMAL)
        # Convert math() hex output from 0xa to 0A
        string(SUBSTRING ${${out}} 2 -1 ${out})
        string(TOUPPER ${${out}} ${out})
        if(${in} LESS 16)
          string(PREPEND ${out} 0)
        endif()
      endmacro()
      if(CMAKE_SYSTEM_VERSION MATCHES [[^(([0-9]+)\.([0-9]+))(\.[0-9]+)*]])
        make_hex2(${CMAKE_MATCH_2} verMajor)
        make_hex2(${CMAKE_MATCH_3} verMinor)
        set(${version} 0x${verMajor}${verMinor})
      endif()
    endmacro()

    if(NOT DEFINED _WIN32_WINNT)
      get_win32_winnt(_WIN32_WINNT)
    endif()

    message(STATUS "Set _WIN32_WINNT=${_WIN32_WINNT}")

    target_compile_definitions(asio INTERFACE _WIN32_WINNT=${_WIN32_WINNT} WIN32_LEAN_AND_MEAN)
  endif()
endif()

# ---- Executable ----

add_executable(CPMExampleASIOStandalone main.cpp)
target_link_libraries(CPMExampleASIOStandalone asio)
target_compile_features(CPMExampleASIOStandalone PRIVATE cxx_std_11)
