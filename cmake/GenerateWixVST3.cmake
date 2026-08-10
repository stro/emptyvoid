if(NOT DEFINED VST3_BUNDLE)
    message(FATAL_ERROR "VST3_BUNDLE not specified")
endif()

if(NOT DEFINED OUTPUT_FILE)
    message(FATAL_ERROR "OUTPUT_FILE not specified")
endif()

if(NOT DEFINED WIX_DIRECTORY_ID)
    set(WIX_DIRECTORY_ID "INSTALLDIR")
endif()

if(NOT EXISTS "${VST3_BUNDLE}")
    message(FATAL_ERROR "VST3 bundle does not exist: ${VST3_BUNDLE}")
endif()

if(NOT IS_DIRECTORY "${VST3_BUNDLE}")
    message(FATAL_ERROR "VST3 bundle is not a directory: ${VST3_BUNDLE}")
endif()

file(WRITE "${OUTPUT_FILE}"
"<?xml version=\"1.0\" encoding=\"UTF-8\"?>
<Wix xmlns=\"http://wixtoolset.org/schemas/v4/wxs\">
<Fragment>
")


set(COMPONENT_REFS_TMP "${OUTPUT_FILE}.refs")
file(WRITE "${COMPONENT_REFS_TMP}" "")

set(ROOT_NAME "Empty Void.vst3")


# Collect files
file(GLOB_RECURSE FILES
    RELATIVE "${VST3_BUNDLE}"
    "${VST3_BUNDLE}/*"
)


# Directory declarations and component generation
set(DIRECTORIES "")

foreach(FILE ${FILES})

    get_filename_component(DIR "${FILE}" DIRECTORY)

    while(NOT DIR STREQUAL "")

        list(FIND DIRECTORIES "${DIR}" FOUND)

        if(FOUND EQUAL -1)
            list(APPEND DIRECTORIES "${DIR}")
        endif()

        get_filename_component(DIR "${DIR}" DIRECTORY)
    endwhile()

endforeach()

list(SORT DIRECTORIES)

set(ROOT_DIRECTORIES "")
foreach(DIR ${DIRECTORIES})
    get_filename_component(DIR_PARENT "${DIR}" DIRECTORY)
    if(DIR_PARENT STREQUAL "")
        list(APPEND ROOT_DIRECTORIES "${DIR}")
    endif()
endforeach()
list(SORT ROOT_DIRECTORIES)

set(INDEX 0)

function(write_directory_tree output_file current_dir)
    if(current_dir STREQUAL "")
        return()
    endif()

    get_filename_component(NAME "${current_dir}" NAME)

    string(REPLACE "/" "_" ID "${current_dir}")
    string(REPLACE "\\" "_" ID "${ID}")
    string(REPLACE "-" "_" ID "${ID}")
    string(REPLACE "." "_" ID "${ID}")

    file(APPEND "${output_file}"
"  <Directory Id=\"DIR_${ID}\" Name=\"${NAME}\">
")

    set(CHILD_DIRS "")
    foreach(DIR ${DIRECTORIES})
        get_filename_component(DIR_PARENT "${DIR}" DIRECTORY)
        if(DIR_PARENT STREQUAL current_dir)
            list(APPEND CHILD_DIRS "${DIR}")
        endif()
    endforeach()
    list(SORT CHILD_DIRS)

    foreach(CHILD_DIR ${CHILD_DIRS})
        write_directory_tree("${output_file}" "${CHILD_DIR}")
    endforeach()

    set(CHILD_FILES "")
    foreach(FILE ${FILES})
        get_filename_component(FILE_DIR "${FILE}" DIRECTORY)
        if(FILE_DIR STREQUAL current_dir)
            list(APPEND CHILD_FILES "${FILE}")
        endif()
    endforeach()
    list(SORT CHILD_FILES)

    foreach(FILE ${CHILD_FILES})
        math(EXPR INDEX "${INDEX}+1")
        set(INDEX "${INDEX}" PARENT_SCOPE)

        get_filename_component(NAME "${FILE}" NAME)
        set(ID "VST3_FILE_${INDEX}")

        file(APPEND "${output_file}"
"
    <Component Id=\"${ID}\" Guid=\"*\">
        <File Source=\"${VST3_BUNDLE}/${FILE}\" KeyPath=\"yes\" />
    </Component>
")

        file(APPEND "${COMPONENT_REFS_TMP}" "    <ComponentRef Id=\"${ID}\" />\n")
    endforeach()

    file(APPEND "${output_file}"
"  </Directory>
")
endfunction()

file(APPEND "${OUTPUT_FILE}"
"<DirectoryRef Id=\"${WIX_DIRECTORY_ID}\">
")

foreach(DIR ${ROOT_DIRECTORIES})
    write_directory_tree("${OUTPUT_FILE}" "${DIR}")
endforeach()


file(APPEND "${OUTPUT_FILE}"
"</DirectoryRef>

<ComponentGroup Id=\"VST3Files\">
")

file(READ "${COMPONENT_REFS_TMP}" COMPONENT_REFS_CONTENT)
file(APPEND "${OUTPUT_FILE}" "${COMPONENT_REFS_CONTENT}")

file(APPEND "${OUTPUT_FILE}"
"</ComponentGroup>

</Fragment>
</Wix>
")

file(REMOVE "${COMPONENT_REFS_TMP}")

message(STATUS "Generated WiX fragment: ${OUTPUT_FILE}")
