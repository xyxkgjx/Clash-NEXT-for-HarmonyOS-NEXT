#include "bridge.h"
#include <stddef.h>

static volatile ohos_protect_fn g_protect_cb = NULL;

void ohos_set_protect_callback(ohos_protect_fn fn) {
    g_protect_cb = fn;
}

void ohos_invoke_protect(int fd) {
    ohos_protect_fn cb = g_protect_cb;
    if (cb != NULL && fd >= 0) {
        cb(fd);
    }
}
