
cmake_minimum_required(VERSION 3.18...3.22)

project(Fields2Cover
  VERSION 2.1.1
  DESCRIPTION "Fields2Cover is a complete coverage path planning package for autonomous robots"
  HOMEPAGE_URL "http://fields2cover.github.io"
  LANGUAGES CXX
)



option(ALLOW_PARALLELIZATION "Allow parallel algorithms" ON)
option(BUILD_TUTORIALS "Build tutorials" ON)
option(BUILD_PYTHON "Build Python SWIG module" ON)
option(BUILD_DOC "Build Documentation" OFF)
option(BUILD_SHARED_LIBS "Build shared library(.so)" ON)
option(USE_ORTOOLS_RELEASE "Get or-tools from release tarball" OFF)
option(USE_ORTOOLS_FETCH_SRC "Get or-tools from source" OFF)
option(F2C_WITH_VISUALIZATION "Enable Matplot++ visualization" ON)
option(F2C_WITH_ORTOOLS "Enable OR-Tools route optimization" ON)
option(F2C_ISOLATE_ORTOOLS "Embed static OR-Tools with private symbols (Linux)" ON)

configure_file(cmake/Fields2CoverConfig.h.in
  "${CMAKE_CURRENT_BINARY_DIR}/include/fields2cover/config.h")


# Set C++ standard
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)



if(POLICY CMP0094)
  cmake_policy(SET CMP0094 NEW)
endif(POLICY CMP0094)
if(POLICY CMP0135)
  cmake_policy(SET CMP0135 NEW)
endif(POLICY CMP0135)


if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
  # set(CMAKE_BUILD_TYPE Testing)
  # set(CMAKE_BUILD_TYPE Debug)
endif(NOT CMAKE_BUILD_TYPE)


list(PREPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake/Modules")


# Dependencies
include(GNUInstallDirs)
find_package(TinyXML2 REQUIRED)
find_package(Threads REQUIRED)
if(F2C_WITH_VISUALIZATION)
  find_package(Gnuplot)
endif()
find_package(GDAL 3.0 REQUIRED)
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
  # Keep every component, including the embedded solver, on Ubuntu's Eigen.
  set(Eigen3_DIR "/usr/share/eigen3/cmake" CACHE PATH "System Eigen CMake package" FORCE)
endif()
find_package(Eigen3 REQUIRED CONFIG)
find_library(MATH_LIBRARY m)

# Prefer the imported target from GEOS' CMake config (available since GEOS 3.8);
# fall back to the bare linker flag for distros that don't ship the config.
find_package(GEOS CONFIG QUIET)
set(F2C_GEOS_FROM_CONFIG ${GEOS_FOUND})  # consumed by Fields2CoverConfig.cmake.in
if(GEOS_FOUND)
  set(F2C_GEOS_C_LIBRARY GEOS::geos_c)
else()
  set(F2C_GEOS_C_LIBRARY -lgeos_c)
endif()


set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(THREADS_PREFER_PTHREAD_FLAG ON)


include(cmake/F2CUtils.cmake)
f2c_declare_dependencies()


file(GLOB_RECURSE fields2cover_src
  "${CMAKE_CURRENT_SOURCE_DIR}/src/*.cpp"
)
if(NOT F2C_WITH_ORTOOLS)
  list(REMOVE_ITEM fields2cover_src
    "${CMAKE_CURRENT_SOURCE_DIR}/src/fields2cover.cpp"
    "${CMAKE_CURRENT_SOURCE_DIR}/src/fields2cover/route_planning/route_planner_base.cpp")
endif()

if(NOT F2C_WITH_VISUALIZATION)
  list(REMOVE_ITEM fields2cover_src
    "${CMAKE_CURRENT_SOURCE_DIR}/src/fields2cover/utils/visualizer.cpp")
endif()

add_library(Fields2Cover ${fields2cover_src})


target_include_directories(Fields2Cover
  PUBLIC
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
    $<BUILD_INTERFACE:${CMAKE_CURRENT_BINARY_DIR}/include>
    $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>
  PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
)

target_link_libraries(Fields2Cover
  PUBLIC
    GDAL::GDAL
    ${CMAKE_THREAD_LIBS_INIT}
    ${F2C_GEOS_C_LIBRARY}
    ${MATH_LIBRARY}
  PRIVATE
    nlohmann_json::nlohmann_json
    tinyxml2::tinyxml2
    steering_functions
)
if(F2C_WITH_VISUALIZATION)
  target_link_libraries(Fields2Cover PRIVATE matplot)
endif()
if(F2C_WITH_ORTOOLS)
  target_link_libraries(Fields2Cover PRIVATE ortools::ortools)
endif()

if(F2C_WITH_ORTOOLS AND F2C_ISOLATE_ORTOOLS)
  get_target_property(_ortools_type ortools::ortools TYPE)
  if(NOT BUILD_SHARED_LIBS OR NOT _ortools_type STREQUAL "STATIC_LIBRARY")
    message(FATAL_ERROR
      "F2C_ISOLATE_ORTOOLS requires shared Fields2Cover and static OR-Tools. "
      "Enable the private source build or disable F2C_ISOLATE_ORTOOLS.")
  endif()
  if(NOT CMAKE_SYSTEM_NAME STREQUAL "Linux")
    message(FATAL_ERROR "F2C_ISOLATE_ORTOOLS currently requires an ELF linker on Linux")
  endif()
  set(_f2c_exports "${CMAKE_CURRENT_SOURCE_DIR}/cmake/Fields2Cover.exports")
  # Hide archive symbols AND dependency functions instantiated by our own
  # translation units, so system Protobuf may coexist in the same process.
  target_link_options(Fields2Cover PRIVATE
    "LINKER:--no-undefined"
    "LINKER:-z,nodynamic-undefined-weak"
    "LINKER:--exclude-libs,ALL"
    "LINKER:--version-script,${_f2c_exports}")
  set_property(TARGET Fields2Cover APPEND PROPERTY LINK_DEPENDS "${_f2c_exports}")
endif()

if(ALLOW_PARALLELIZATION)
  # Prefer the imported target from oneTBB's CMake config; fall back to the
  # bare library name for distros that don't ship the config.
  find_package(TBB CONFIG QUIET)
  set(F2C_TBB_FROM_CONFIG ${TBB_FOUND})  # consumed by Fields2CoverConfig.cmake.in
  if(TBB_FOUND)
    target_link_libraries(Fields2Cover PRIVATE TBB::tbb)
  else()
    target_link_libraries(Fields2Cover PRIVATE tbb)
  endif()
endif(ALLOW_PARALLELIZATION)




# Compiler options
include(cmake/F2CCompilerOptions.cmake)
f2c_set_compiler_options(Fields2Cover)


set(F2C_INSTALL_CMAKEDIR ${CMAKE_INSTALL_LIBDIR}/cmake/Fields2Cover)

# colcon.pkg registers this compatibility hook for ROS overlays with an older,
# globally exposed ortools_vendor in their underlay. It adds no private paths.
install(FILES cmake/system_dependencies.sh
  DESTINATION ${CMAKE_INSTALL_DATAROOTDIR}/fields2cover/hook)

set(f2c_install_targets Fields2Cover steering_functions)
if(F2C_WITH_VISUALIZATION)
  list(APPEND f2c_install_targets matplot)
endif()
install(TARGETS ${f2c_install_targets}
  EXPORT Fields2CoverTargets
  LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
  ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR}
  RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
  PUBLIC_HEADER DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}
)

install(DIRECTORY include/
  DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}
)
install(FILES "${CMAKE_CURRENT_BINARY_DIR}/include/fields2cover/config.h"
  DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}/fields2cover)

# Wheels install only COMPONENT python, and with BUILD_SHARED_LIBS=OFF the
# export set would miss Fields2Cover's private deps (nlohmann_json, matplot).
if(NOT DEFINED SKBUILD)
  include(CMakePackageConfigHelpers)
  configure_package_config_file(
    ${CMAKE_CURRENT_SOURCE_DIR}/cmake/Fields2CoverConfig.cmake.in
    ${CMAKE_CURRENT_BINARY_DIR}/Fields2CoverConfig.cmake
    INSTALL_DESTINATION ${F2C_INSTALL_CMAKEDIR}
    PATH_VARS CMAKE_INSTALL_INCLUDEDIR CMAKE_INSTALL_LIBDIR
  )

  write_basic_package_version_file(
    ${CMAKE_CURRENT_BINARY_DIR}/Fields2CoverConfigVersion.cmake
    VERSION ${PROJECT_VERSION}
    COMPATIBILITY SameMajorVersion
  )

  install(FILES
    ${CMAKE_CURRENT_BINARY_DIR}/Fields2CoverConfig.cmake
    ${CMAKE_CURRENT_BINARY_DIR}/Fields2CoverConfigVersion.cmake
    DESTINATION ${F2C_INSTALL_CMAKEDIR}
  )

  install(EXPORT Fields2CoverTargets
    FILE Fields2CoverTargets.cmake
    NAMESPACE Fields2Cover::
    DESTINATION ${F2C_INSTALL_CMAKEDIR}
  )
endif()


#####################################################
#################### tutorials ######################
#####################################################

if(BUILD_TUTORIALS AND F2C_WITH_VISUALIZATION)
  add_subdirectory(tutorials)
elseif(BUILD_TUTORIALS)
  message(STATUS "Skipping tutorials: F2C_WITH_VISUALIZATION is OFF")
endif()

#####################################################
######################### swig ######################
#####################################################

if (BUILD_PYTHON)
  add_subdirectory(swig)
endif(BUILD_PYTHON)

#####################################################
######################### test ######################
#####################################################

if(BUILD_TESTING AND (NOT F2C_WITH_VISUALIZATION OR GNUPLOT_FOUND))
  find_package(GTest REQUIRED)
  include(CTest)
  enable_testing()
  add_custom_target(fields2cover_check COMMAND
    GTEST_COLOR=1 ${CMAKE_CTEST_COMMAND} --verbose --test-dir tests/
  )
  if(NOT TARGET check)
    add_custom_target(check DEPENDS fields2cover_check)
  endif()
  add_subdirectory(tests)
endif(BUILD_TESTING AND (NOT F2C_WITH_VISUALIZATION OR GNUPLOT_FOUND))

#####################################################
######################### docs ######################
#####################################################


if(BUILD_DOC)
  add_subdirectory(docs)
endif(BUILD_DOC)

set(CMAKE_EXPORT_PACKAGE_REGISTRY ON)
export(PACKAGE Fields2Cover)

# Packaging support
set(CPACK_PACKAGE_VENDOR "Wageningen University & Research")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY ${PACKAGE_DESCRIPTION})
set(CPACK_PACKAGE_VERSION_MAJOR ${FIELDS2COVER_VERSION_MAJOR})
set(CPACK_PACKAGE_VERSION_MINOR ${FIELDS2COVER_VERSION_MINOR})
set(CPACK_PACKAGE_VERSION_PATCH ${FIELDS2COVER_VERSION_PATCH})
set(CPACK_RESOURCE_FILE_LICENSE "${CMAKE_CURRENT_SOURCE_DIR}/LICENSE")
set(CPACK_RESOURCE_FILE_README "${CMAKE_CURRENT_SOURCE_DIR}/README.md")
set(CPACK_PACKAGE_CONTACT "gonzalo.miermunoz@wur.nl")
set(CPACK_DEBIAN_PACKAGE_MAINTAINER "Gonzalo Mier<${CPACK_PACKAGE_CONTACT}>")

set(CPACK_SOURCE_GENERATOR "TGZ;ZIP")
set(CPACK_SOURCE_IGNORE_FILES .git dist .*build.* \\\\.DS_Store .dockerignore)
include(CPack)
