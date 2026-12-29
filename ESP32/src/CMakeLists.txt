# App sources + the shared pendant core (../../pendant_core, same code as XIAO/).
FILE(GLOB_RECURSE app_sources ${CMAKE_SOURCE_DIR}/src/*.*)
FILE(GLOB core_sources ${CMAKE_SOURCE_DIR}/../pendant_core/src/*.cpp)

idf_component_register(SRCS ${app_sources} ${core_sources}
                       INCLUDE_DIRS ${CMAKE_SOURCE_DIR}/include ${CMAKE_SOURCE_DIR}/../pendant_core/include)
