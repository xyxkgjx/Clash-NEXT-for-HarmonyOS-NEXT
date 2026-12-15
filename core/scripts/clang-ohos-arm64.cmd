@echo off
if not defined DEVECO_SDK_HOME set "DEVECO_SDK_HOME=D:\Program Files\Huawei\DevEco Studio\sdk"
"%DEVECO_SDK_HOME%\default\openharmony\native\llvm\bin\clang.exe" --target=aarch64-linux-ohos --sysroot="%DEVECO_SDK_HOME%\default\openharmony\native\sysroot" -D__MUSL__ %*
