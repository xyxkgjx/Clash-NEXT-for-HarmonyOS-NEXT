#ifndef CLASH_OHOS_BRIDGE_H
#define CLASH_OHOS_BRIDGE_H

#ifdef __cplusplus
extern "C" {
#endif

typedef void (*ohos_protect_fn)(int fd);

void ohos_set_protect_callback(ohos_protect_fn fn);
void ohos_invoke_protect(int fd);

#ifdef __cplusplus
}
#endif

#endif
