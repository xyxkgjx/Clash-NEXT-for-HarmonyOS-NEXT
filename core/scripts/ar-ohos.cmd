@echo off
if not defined DEVECO_SDK_HOME set "DEVECO_SDK_HOME=D:\Program Files\Huawei\DevEco Studio\sdk"
"%DEVECO_SDK_HOME%\default\openharmony\native\llvm\bin\llvm-ar.exe" %*
