cmake_minimum_required(VERSION 3.22)
project(EmptyVoid VERSION 1.0.0)

# Set install prefix to user-writable location on Windows
if(CMAKE_SYSTEM_NAME STREQUAL "Windows")
    if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
        set(CMAKE_INSTALL_PREFIX "$ENV{LOCALAPPDATA}/Programs/Common/VST3" CACHE PATH "Install path" FORCE)
    endif()
endif()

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

# Create the plugin
juce_add_plugin(EmptyVoid
    PRODUCT_NAME "EmptyVoid"
    VERSION "1.0.0"
    COMPANY_NAME "sttek.com"
    IS_SYNTH TRUE
    NEEDS_CXX TRUE
    FORMATS VST3 AU
    COPY_PLUGIN_AFTER_BUILD TRUE
)

# Define version as preprocessor macro for use in code
target_compile_definitions(EmptyVoid
    PRIVATE
    EMPTYVOID_VERSION="${PROJECT_VERSION}"
    JucePlugin_Name="Empty Void"
)

# Explicitly enable MIDI input
set_target_properties(EmptyVoid PROPERTIES JUCE_NEEDS_MIDI_INPUT TRUE)

# Force bundle filename without spaces (overrides JUCE's automatic name splitting)
set_target_properties(EmptyVoid PROPERTIES JUCE_BUNDLE_NAME "EmptyVoid")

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

# Add Resources directory to plugin bundle
if(APPLE)
    set_target_properties(EmptyVoid PROPERTIES
        JUCE_BUNDLE_RESOURCES_DIR "${CMAKE_SOURCE_DIR}/Resources"
    )
endif()

# JUCE configuration
juce_generate_juce_header(EmptyVoid)

target_compile_definitions(EmptyVoid
    PRIVATE
    JUCE_WEB_BROWSER=0
    JUCE_USE_CURL=0
    JUCE_VST3_CAN_REPLACE_VST2=0
)

# Link JUCE libraries
target_link_libraries(EmptyVoid
    PRIVATE
    juce::juce_audio_utils
    juce::juce_dsp
)

# Set VST3 install path to user-writable location
if(CMAKE_SYSTEM_NAME STREQUAL "Windows")
    set_target_properties(EmptyVoid PROPERTIES JUCE_VST3_COPY_DIR "$ENV{LOCALAPPDATA}/Programs/Common/VST3")
endif()

# Generate WiX VST3 fragment after build
if(WIN32)
    set(WIX_FRAGMENT_FILE ${CMAKE_BINARY_DIR}/installer_obj/vst3_files.wxs)
    set(VST3_BUNDLE_PATH "${CMAKE_BINARY_DIR}/EmptyVoid_artefacts/$<CONFIG>/VST3/EmptyVoid.vst3")
    set(VST3_DEPENDENCY_TARGET EmptyVoid)

    if(TARGET EmptyVoid_VST3)
        set(VST3_DEPENDENCY_TARGET EmptyVoid_VST3)
    endif()

    add_custom_command(
        OUTPUT ${WIX_FRAGMENT_FILE}
        COMMAND ${CMAKE_COMMAND}
            -DVST3_BUNDLE=${VST3_BUNDLE_PATH}
            -DOUTPUT_FILE=${WIX_FRAGMENT_FILE}
            -DWIX_DIRECTORY_ID=PLUGINDIR
            -P ${CMAKE_SOURCE_DIR}/cmake/GenerateWixVST3.cmake
        DEPENDS ${VST3_DEPENDENCY_TARGET}
        COMMENT "Generating WiX VST3 fragment"
        VERBATIM
    )

    add_custom_target(EmptyVoidWixFragment DEPENDS ${WIX_FRAGMENT_FILE})

    add_custom_target(EmptyVoidInstaller ALL
        DEPENDS EmptyVoidWixFragment
    )

    # Build Inno Setup installer
    set(EMPTYVOID_INSTALLER_EXE ${CMAKE_BINARY_DIR}/Release/EmptyVoid-Installer-${PROJECT_VERSION}.exe)

    add_custom_command(TARGET EmptyVoidInstaller POST_BUILD
        COMMAND iscc
            /DAppVersion=${PROJECT_VERSION}
            /O${CMAKE_BINARY_DIR}/Release
            ${CMAKE_SOURCE_DIR}/installer.iss
        WORKING_DIRECTORY
            ${CMAKE_SOURCE_DIR}
        COMMENT "Building Empty Void Inno Setup installer"
    )

    # Build WiX MSI installer
    set(EMPTYVOID_INSTALLER_MSI ${CMAKE_BINARY_DIR}/Release/EmptyVoid-Installer-${PROJECT_VERSION}.msi)

    add_custom_command(TARGET EmptyVoidInstaller POST_BUILD
        COMMAND wix build
            ${CMAKE_SOURCE_DIR}/installer.wxs
            ${WIX_FRAGMENT_FILE}
            -o ${EMPTYVOID_INSTALLER_MSI}
        WORKING_DIRECTORY
            ${CMAKE_SOURCE_DIR}
        COMMENT "Building Empty Void WiX MSI installer"
    )
endif()
