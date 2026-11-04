# Configure the upstream solver in function scope so its build options do not
# change Fields2Cover, Python bindings or steering_functions.
function(f2c_add_private_ortools)
  include(FetchContent)
  foreach(_option BUILD_CXX BUILD_ZLIB BUILD_absl BUILD_Protobuf BUILD_re2)
    set(${_option} ON)
  endforeach()
  foreach(_option BUILD_SHARED_LIBS BUILD_DEPS BUILD_Eigen3 BUILD_TESTING
      BUILD_SAMPLES BUILD_EXAMPLES BUILD_PYTHON BUILD_JAVA BUILD_DOTNET
      BUILD_FLATZINC USE_COINOR USE_GLPK USE_HIGHS USE_PDLP USE_SCIP USE_CPLEX
      INSTALL_BUILD_DEPS)
    set(${_option} OFF)
  endforeach()
  set(CMAKE_POSITION_INDEPENDENT_CODE ON)
  FetchContent_Declare(ortools
    GIT_REPOSITORY https://github.com/google/or-tools.git
    GIT_TAG v9.9
    GIT_SHALLOW TRUE)
  FetchContent_GetProperties(ortools)
  if(NOT ortools_POPULATED)
    FetchContent_Populate(ortools)
  endif()
  # This excludes upstream install rules as well as unused executables. Only
  # Fields2Cover is installed; solver headers and CMake packages stay private.
  add_subdirectory("${ortools_SOURCE_DIR}" "${ortools_BINARY_DIR}" EXCLUDE_FROM_ALL)

  # Imported packages normally supply system headers. Preserve that behavior
  # for source-built dependencies without weakening Fields2Cover's warnings.
  foreach(_dependency ortools protobuf::libprotobuf re2::re2)
    get_target_property(_real_target ${_dependency} ALIASED_TARGET)
    if(NOT _real_target)
      set(_real_target ${_dependency})
    endif()
    get_target_property(_includes ${_real_target} INTERFACE_INCLUDE_DIRECTORIES)
    if(_includes)
      set_property(TARGET ${_real_target} APPEND PROPERTY
        INTERFACE_SYSTEM_INCLUDE_DIRECTORIES "${_includes}")
    endif()
  endforeach()
endfunction()
