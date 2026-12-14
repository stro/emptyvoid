# Usage: cmake -DFILES="a;b" -P CheckFilesExist.cmake
# Fails if any of the listed files is missing or empty.
if(NOT DEFINED FILES)
    message(FATAL_ERROR "FILES not specified")
endif()

foreach(FILE ${FILES})
    if(NOT EXISTS "${FILE}")
        message(FATAL_ERROR "Missing: ${FILE}")
    endif()
    file(SIZE "${FILE}" FILE_SIZE)
    if(FILE_SIZE EQUAL 0)
        message(FATAL_ERROR "Empty: ${FILE}")
    endif()
    message(STATUS "OK: ${FILE} (${FILE_SIZE} bytes)")
endforeach()
