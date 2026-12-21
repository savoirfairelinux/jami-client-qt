cmake_minimum_required(VERSION 3.16)

enable_testing()

set(JAMI_TEST_QPA_PLATFORM "offscreen" CACHE STRING "Qt platform plugin used by client tests")

set(QT_TESTING_MODULES
    ${QT_MODULES}
    QuickControls2
    QuickTest
    Test
    Widgets
    HttpServer
)
find_package(Qt${QT_VERSION_MAJOR} CONFIG REQUIRED ${QT_TESTING_MODULES})
foreach(MODULE ${QT_TESTING_MODULES})
    list(APPEND QT_TEST_LIBS "Qt::${MODULE}")
endforeach()

if(MSVC)
    # Download and unpack googletest for windows
    include(FetchContent)
    FetchContent_Declare(
        googletest
        URL https://github.com/google/googletest/archive/refs/tags/release-1.11.0.zip
    )
    if(MSVC)
        # for Windows: Prevent overriding the parent project's compiler/linker settings
        set(gtest_force_shared_crt ON CACHE BOOL "" FORCE)
    endif()
    FetchContent_MakeAvailable(googletest)
elseif(APPLE)
    # Use pkg-config to find gtest on macOS
    find_package(PkgConfig REQUIRED)
    pkg_search_module(GTEST REQUIRED gtest)
    list(APPEND EXTRA_TEST_LIBS ${GTEST_LIBRARIES})
    list(APPEND EXTRA_TEST_LIB_DIRS ${GTEST_LIBRARY_DIRS})
    # Add the link directories to the target
    link_directories(${EXTRA_TEST_LIB_DIRS})
    list(APPEND EXTRA_TEST_INCLUDES ${GTEST_INCLUDE_DIRS})
else()
    find_package(GTest REQUIRED)
    list(APPEND EXTRA_TEST_LIBS gtest)
endif()

set(QML_TEST_LIBS ${QT_LIBS} ${QT_TEST_LIBS})
set(TESTS_INCLUDES
    ${EXTRA_TEST_INCLUDES}
    ${CMAKE_SOURCE_DIR}/src
    ${CMAKE_SOURCE_DIR}/tests/qml
    ${CMAKE_SOURCE_DIR}/tests/unittests)
set(TEST_QML_RESOURCES
    ${CMAKE_SOURCE_DIR}/tests/qml/resources.qrc
    ${CMAKE_SOURCE_DIR}/src/app/resources.qrc)

set_source_files_properties(
    ${LIBCLIENT_HEADERS_EXPLICIT_MOC}
    ${LIBCLIENT_HEADERS_PRIVATE}
    PROPERTIES SKIP_AUTOMOC ON)

# Common jami files
add_library(test_common_obj OBJECT
    ${COMMON_SOURCES}
    ${COMMON_HEADERS}
    ${LIBCLIENT_SOURCES}
    ${LIBCLIENT_HEADERS}
    ${LIBCLIENT_HEADERS_MOC})
set_source_files_properties(${LIBCLIENT_HEADERS_MOC} PROPERTIES GENERATED TRUE SKIP_AUTOGEN ON)

target_include_directories(test_common_obj PRIVATE
    ${CLIENT_INCLUDE_DIRS}
    ${CMAKE_CURRENT_SOURCE_DIR}
    ${CMAKE_SOURCE_DIR}/src)
target_link_directories(test_common_obj PRIVATE ${CLIENT_LINK_DIRS})
target_link_libraries(test_common_obj ${QML_TEST_LIBS} ${CLIENT_LIBS})
target_compile_definitions(test_common_obj PRIVATE BUILD_TESTING="ON")

set(COMMON_TESTS_SOURCES
    ${QML_RESOURCES}
    ${QML_RESOURCES_QML}
    $<TARGET_OBJECTS:test_common_obj>)

if(MSVC)
    list(APPEND WINDOWS_LIBS
        ${QTWRAPPER_LIB}
        ${RINGCLIENT_STATIC_LIB}
        ${GNUTLS_LIB}
        ${DRING_LIB}
        ${WINDOWS_SYS_LIBS})

    list(APPEND WINDOWS_INCLUDES
        ${LRC_SRC_PATH}
        ${DRING_SRC_PATH})
else()
    set(PTHREAD_LIB pthread)
endif()

if(CMAKE_BUILD_TYPE)
    string(TOUPPER ${CMAKE_BUILD_TYPE} BUILD_TYPE)
endif()

set(QML_TESTS_SOURCE_FILES
    ${CMAKE_SOURCE_DIR}/tests/qml/main.cpp
    ${TEST_QML_RESOURCES}
    ${COMMON_TESTS_SOURCES})

set(UNIT_TESTS_SOURCE_FILES
    ${CMAKE_SOURCE_DIR}/tests/unittests/main_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/account_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/contact_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/contacttags_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/currentconversation_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/messagelistmodel_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/threadedmsglistmodel_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/messageparser_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/interactiontype_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/otheraudioduckinglistmodel_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/swarmpermissions_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/collabrichbinding_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/paste_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/previewengine_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/conversationcalldisplay_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/conversationswitch_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/conversationlistproxymodel_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/apitokenmanager_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/apiserver_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/sharedservices_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/mainapplication_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/qmlregistration_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/videothumbnail_unittest.cpp
    ${CMAKE_SOURCE_DIR}/tests/unittests/resources.qrc
    ${CMAKE_SOURCE_DIR}/tests/unittests/globaltestenvironment.h
    ${COMMON_TESTS_SOURCES})

if(ENABLE_CRASHREPORTS)
    list(APPEND UNIT_TESTS_SOURCE_FILES
        ${CMAKE_SOURCE_DIR}/tests/unittests/crashreportclient_unittest.cpp)
endif()

set(ALL_TESTS_LIBS
    ${QML_TEST_LIBS}
    ${EXTRA_TEST_LIBS}
    ${CLIENT_LIBS})

set(ALL_TESTS_INCLUDES
    ${TESTS_INCLUDES}
    ${CLIENT_INCLUDE_DIRS})

function(setup_test TEST_NAME TEST_SOURCES TEST_INPUT)
    string(TOLOWER ${TEST_NAME} TEST_BINARY_NAME)
    add_executable(${TEST_BINARY_NAME} ${TEST_SOURCES})
    target_compile_definitions(${TEST_BINARY_NAME} PRIVATE BUILD_TESTING="ON")
    target_link_libraries(${TEST_BINARY_NAME} ${ALL_TESTS_LIBS})
    target_include_directories(${TEST_BINARY_NAME} PUBLIC ${ALL_TESTS_INCLUDES})
    if(MSVC)
        string(TOUPPER ${CMAKE_BUILD_TYPE} BUILD_TYPE)
        set_target_properties(${TEST_BINARY_NAME} PROPERTIES
            RUNTIME_OUTPUT_DIRECTORY_${BUILD_TYPE} ${OUTPUT_DIRECTORY})
    endif()
    add_test(NAME ${TEST_NAME} COMMAND ${TEST_BINARY_NAME} -input ${TEST_INPUT} --mutejamid)
endfunction()

# QML tests
setup_test(Qml_Tests
    "${QML_TESTS_SOURCE_FILES}"
    "${PROJECT_SOURCE_DIR}/tests/qml/src")

# Unit tests
setup_test(Unit_Tests
    "${UNIT_TESTS_SOURCE_FILES}" "")

if(APPLE)
    add_test(NAME MacOSDeploymentTarget_Test
        COMMAND ${CMAKE_COMMAND}
            -DCONTRIB_MAIN_MAK=${CMAKE_SOURCE_DIR}/daemon/contrib/src/main.mak
            -DDEPLOYMENT_TARGET=${CMAKE_OSX_DEPLOYMENT_TARGET}
            -P ${CMAKE_CURRENT_SOURCE_DIR}/cmake/check_macos_deployment_target.cmake)
endif()

# Use offscreen platform when no display is available (e.g. CI, SSH)
set_tests_properties(Qml_Tests Unit_Tests PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=${JAMI_TEST_QPA_PLATFORM}")
