cmake_minimum_required(VERSION 3.5.0)
project(clash_napi)

set(NATIVERENDER_ROOT_PATH ${CMAKE_CURRENT_SOURCE_DIR})
set(PREBUILT_ARCH_DIR ${NATIVERENDER_ROOT_PATH}/prebuilt/${OHOS_ARCH})

include_directories(
    ${NATIVERENDER_ROOT_PATH}
    ${PREBUILT_ARCH_DIR}
    ${NATIVERENDER_ROOT_PATH}/../../../../core/ohosbridge
)

add_library(clash_napi SHARED
    napi_init.cpp
    socket_protect.cpp
)

target_link_libraries(clash_napi PUBLIC
    -Wl,--whole-archive
    ${PREBUILT_ARCH_DIR}/libclash.a
    -Wl,--no-whole-archive
    libace_napi.z.so
    libhilog_ndk.z.so
    libnet_connection.so
    m
    dl
    pthread
)
