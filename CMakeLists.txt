cmake_minimum_required(VERSION 3.22)
project(EmptyVoid VERSION 1.1.1)

# Copy the built plugin into the user plugin folders after each build (macOS ~/Library/Audio/Plug-Ins,
# Windows %LOCALAPPDATA%\Programs\Common\VST3). Off by default: the copy would overwrite a per-user
# install, or sit next to an all-users one so hosts see the plugin twice. Install with the installers;
# turn it on for development.
option(EMPTYVOID_COPY_PLUGIN_AFTER_BUILD "Copy the built plugin into the user plugin folders" OFF)

# JUCE setup
# Supports both git submodule and manual clone
set(JUCE_DIR ${CMAKE_CURRENT_SOURCE_DIR}/JUCE)
if(NOT EXISTS ${JUCE_DIR})
    message(FATAL_ERROR "JUCE not found. Please add JUCE as a git submodule or clone it into the JUCE subdirectory.")
endif()

add_subdirectory(${JUCE_DIR} JUCE)

# Set VST3 install path to user-writable location on Windows
if(CMAKE_SYSTEM_NAME STREQUAL "Windows")
    set_property(GLOBAL PROPERTY JUCE_VST3_COPY_DIR "$ENV{LOCALAPPDATA}/Programs/Common/VST3")
endif()

option(EMPTYVOID_WERROR "Treat compiler warnings in Empty Void sources as errors" OFF)
option(EMPTYVOID_BUILD_TESTS "Build the unit tests and register CTest tests" ON)

# Fixed IDs: hosts identify the plugin by these (AU type/subtype/manufacturer, VST3 class ID).
# Changing them makes existing DAW projects lose the plugin. Without PLUGIN_CODE, JUCE picks
# a random code on every configure. Tests/EmptyVoidTests.cpp checks them on purpose.
set(EMPTYVOID_MANUFACTURER_CODE Stro)
set(EMPTYVOID_PLUGIN_CODE Sp00)

# Create the plugin
juce_add_plugin(EmptyVoid
    PRODUCT_NAME "EmptyVoid"
    PLUGIN_NAME "Empty Void"
    COMPANY_NAME "sttek.com"
    PLUGIN_MANUFACTURER_CODE ${EMPTYVOID_MANUFACTURER_CODE}
    PLUGIN_CODE ${EMPTYVOID_PLUGIN_CODE}
    IS_SYNTH TRUE
    NEEDS_CXX TRUE
    FORMATS VST3 AU
    COPY_PLUGIN_AFTER_BUILD ${EMPTYVOID_COPY_PLUGIN_AFTER_BUILD}
)

# JUCE generates the Windows version resource (EmptyVoid_resources.rc, the DLL's file version) from
# Info.txt, which holds the version and is rewritten at every configure, but doesn't make the .rc depend
# on it. Without this, an incremental build after a version bump ships the old file version.
if(WIN32)
    get_target_property(EMPTYVOID_JUCE_CODE_DIR EmptyVoid JUCE_GENERATED_SOURCES_DIRECTORY)
    get_target_property(EMPTYVOID_JUCE_INFO_FILE EmptyVoid JUCE_INFO_FILE)
    add_custom_command(OUTPUT "${EMPTYVOID_JUCE_CODE_DIR}/EmptyVoid_resources.rc"
        APPEND DEPENDS "${EMPTYVOID_JUCE_INFO_FILE}")
endif()

# Define version as preprocessor macro for use in code
target_compile_definitions(EmptyVoid
    PRIVATE
    EMPTYVOID_VERSION="${PROJECT_VERSION}"
)

# Explicitly enable MIDI input
set_target_properties(EmptyVoid PROPERTIES JUCE_NEEDS_MIDI_INPUT TRUE)

# Source files
target_sources(EmptyVoid
    PRIVATE
    Source/PluginProcessor.cpp
    Source/PluginProcessor.h
    Source/PluginEditor.cpp
    Source/PluginEditor.h
)

# Embed background image as binary data
juce_add_binary_data(EmptyVoidBinaryData
    NAMESPACE EmptyVoidResources
    HEADER_NAME "BinaryData.h"
    SOURCES
        Resources/background.png
)

target_link_libraries(EmptyVoid PRIVATE EmptyVoidBinaryData)

# JUCE configuration
juce_generate_juce_header(EmptyVoid)

target_compile_definitions(EmptyVoid
    PRIVATE
    JUCE_WEB_BROWSER=0
    JUCE_USE_CURL=0
    JUCE_VST3_CAN_REPLACE_VST2=0
)

# Link JUCE libraries. juce_audio_processors is all the plugin uses; juce_audio_utils would also pull
# in juce_audio_devices, whose JUCE 9.0.0 CoreAudio code doesn't compile with the macOS 13 SDK
# (Xcode 14.x): it uses kAudioAggregateDriftCompensationHighQuality, which only the macOS 14 SDK has.
target_link_libraries(EmptyVoid
    PRIVATE
    juce::juce_audio_processors
)

# Warnings: JUCE's recommended set (/W4 on MSVC, a curated -W list on Clang/GCC),
# applied only to our own sources so JUCE's module code isn't affected.
get_target_property(JUCE_RECOMMENDED_WARNINGS juce::juce_recommended_warning_flags INTERFACE_COMPILE_OPTIONS)
set(EMPTYVOID_WARNING_FLAGS ${JUCE_RECOMMENDED_WARNINGS})
if(EMPTYVOID_WERROR)
    list(APPEND EMPTYVOID_WARNING_FLAGS $<IF:$<CXX_COMPILER_ID:MSVC>,/WX,-Werror>)
endif()
set_source_files_properties(
    Source/PluginProcessor.cpp
    Source/PluginEditor.cpp
    PROPERTIES COMPILE_OPTIONS "${EMPTYVOID_WARNING_FLAGS}"
)

# Windows installers (Inno Setup .exe and WiX .msi), built for whatever configuration is being built.
# Output: build/<Config>/EmptyVoid-Installer-<version>.{exe,msi}
if(WIN32)
    set(VST3_BUNDLE_PATH "${CMAKE_BINARY_DIR}/EmptyVoid_artefacts/$<CONFIG>/VST3/EmptyVoid.vst3")
    set(WIX_FRAGMENT_FILE "${CMAKE_BINARY_DIR}/installer_obj/$<CONFIG>/vst3_files.wxs")
    set(INSTALLER_OUTPUT_DIR "${CMAKE_BINARY_DIR}/$<CONFIG>")
    set(INSTALLER_BASE_NAME "EmptyVoid-Installer-${PROJECT_VERSION}")
    # Also used by the "installers" test below
    set(EMPTYVOID_INSTALLER_EXE "${INSTALLER_OUTPUT_DIR}/${INSTALLER_BASE_NAME}.exe")
    set(EMPTYVOID_INSTALLER_MSI "${INSTALLER_OUTPUT_DIR}/${INSTALLER_BASE_NAME}.msi")
    cmake_path(NATIVE_PATH VST3_BUNDLE_PATH VST3_BUNDLE_NATIVE)

    add_custom_command(
        OUTPUT ${WIX_FRAGMENT_FILE}
        COMMAND ${CMAKE_COMMAND}
            -DVST3_BUNDLE=${VST3_BUNDLE_PATH}
            -DOUTPUT_FILE=${WIX_FRAGMENT_FILE}
            -DWIX_DIRECTORY_ID=PLUGINDIR
            -P ${CMAKE_SOURCE_DIR}/cmake/GenerateWixVST3.cmake
        DEPENDS EmptyVoid_VST3 ${CMAKE_SOURCE_DIR}/cmake/GenerateWixVST3.cmake
        COMMENT "Generating WiX VST3 fragment"
        VERBATIM
    )

    add_custom_target(EmptyVoidInstaller ALL
        DEPENDS ${WIX_FRAGMENT_FILE}
        COMMAND iscc
            /Q
            /DAppVersion=${PROJECT_VERSION}
            /DBundleDir=${VST3_BUNDLE_NATIVE}
            /O${INSTALLER_OUTPUT_DIR}
            ${CMAKE_SOURCE_DIR}/installer.iss
        COMMAND wix build
            -arch x64
            -ext WixToolset.UI.wixext
            -d ProductVersion=${PROJECT_VERSION}
            ${CMAKE_SOURCE_DIR}/installer.wxs
            ${WIX_FRAGMENT_FILE}
            -o ${EMPTYVOID_INSTALLER_MSI}
        WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
        COMMENT "Building Empty Void installers (Inno Setup .exe and WiX .msi)"
        VERBATIM
    )
endif()

# Tests: run with `ctest -C Release` from the build directory
if(EMPTYVOID_BUILD_TESTS)
    enable_testing()

    # Unit tests link the plugin's shared-code library, so they test the real
    # processor/editor and the real JucePlugin_* identity macros.
    add_executable(EmptyVoidTests Tests/EmptyVoidTests.cpp)
    target_link_libraries(EmptyVoidTests PRIVATE EmptyVoid EmptyVoidBinaryData)
    target_include_directories(EmptyVoidTests PRIVATE $<TARGET_PROPERTY:EmptyVoid,INCLUDE_DIRECTORIES>)
    target_compile_definitions(EmptyVoidTests PRIVATE $<TARGET_PROPERTY:EmptyVoid,COMPILE_DEFINITIONS>)
    target_compile_features(EmptyVoidTests PRIVATE cxx_std_17)
    # Same symbol visibility as the shared code (JUCE builds it hidden); with the default visibility,
    # ld warns "direct access ... to global weak symbol" for every JUCE singleton and static.
    set_target_properties(EmptyVoidTests PROPERTIES CXX_VISIBILITY_PRESET hidden VISIBILITY_INLINES_HIDDEN TRUE)
    set_source_files_properties(Tests/EmptyVoidTests.cpp PROPERTIES COMPILE_OPTIONS "${EMPTYVOID_WARNING_FLAGS}")

    add_test(NAME unit COMMAND EmptyVoidTests)

    set(EMPTYVOID_VST3_PATH "${CMAKE_BINARY_DIR}/EmptyVoid_artefacts/$<CONFIG>/VST3/EmptyVoid.vst3")
    set(EMPTYVOID_AU_PATH "${CMAKE_BINARY_DIR}/EmptyVoid_artefacts/$<CONFIG>/AU/EmptyVoid.component")

    # auval checks the AU registered with the system, not the one in build/. Only registered when the
    # build copies the AU into ~/Library/Audio/Plug-Ins/Components, so it tests this build
    # (scripts/check.sh turns the copy on); otherwise it would check an installed or stale copy.
    if(APPLE AND EMPTYVOID_COPY_PLUGIN_AFTER_BUILD)
        add_test(NAME auval COMMAND auval -strict -v aumu ${EMPTYVOID_PLUGIN_CODE} ${EMPTYVOID_MANUFACTURER_CODE})
    endif()

    # pluginval (https://github.com/Tracktion/pluginval) loads the plugin like a host and stress-tests it.
    # Optional: the tests are only registered when pluginval is found.
    find_program(PLUGINVAL_EXECUTABLE pluginval
        PATHS
            /Applications/pluginval.app/Contents/MacOS
            "$ENV{ProgramFiles}/pluginval"
            "$ENV{LOCALAPPDATA}/Programs/pluginval"
    )
    # Steinberg's VST3 validator (built from the VST3 SDK, public.sdk/samples/vst-hosting/validator).
    # Optional: when found, pluginval runs it as part of its tests; otherwise pluginval skips that step.
    find_program(VST3_VALIDATOR_EXECUTABLE validator
        PATHS
            "$ENV{ProgramFiles}/Steinberg/VST3 SDK"
        DOC "Steinberg VST3 validator, passed to pluginval with --vst3validator"
    )
    if(PLUGINVAL_EXECUTABLE)
        set(PLUGINVAL_STRICTNESS 10 CACHE STRING "pluginval strictness level (1-10)")
        set(PLUGINVAL_ARGS --strictness-level ${PLUGINVAL_STRICTNESS} --validate-in-process)
        if(VST3_VALIDATOR_EXECUTABLE)
            list(APPEND PLUGINVAL_ARGS --vst3validator ${VST3_VALIDATOR_EXECUTABLE})
        else()
            message(STATUS "VST3 validator not found: pluginval will skip it")
        endif()
        add_test(NAME pluginval_vst3
            COMMAND ${PLUGINVAL_EXECUTABLE} ${PLUGINVAL_ARGS} --validate ${EMPTYVOID_VST3_PATH})
        if(APPLE)
            add_test(NAME pluginval_au
                COMMAND ${PLUGINVAL_EXECUTABLE} ${PLUGINVAL_ARGS} --validate ${EMPTYVOID_AU_PATH})
        endif()
    else()
        message(STATUS "pluginval not found: pluginval tests are not registered")
    endif()

    if(WIN32)
        add_test(NAME installers
            COMMAND ${CMAKE_COMMAND}
                -DFILES=${EMPTYVOID_INSTALLER_EXE}$<SEMICOLON>${EMPTYVOID_INSTALLER_MSI}
                -P ${CMAKE_SOURCE_DIR}/cmake/CheckFilesExist.cmake)
    endif()
endif()
