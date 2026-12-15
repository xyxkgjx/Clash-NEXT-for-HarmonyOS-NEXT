#ifndef CLASH_SOCKET_PROTECT_H
#define CLASH_SOCKET_PROTECT_H

#include <cstdint>

#ifdef __cplusplus
extern "C" {
#endif

int32_t RefreshPhysicalNetwork();
void OhosProtectSocket(int fd);

#ifdef __cplusplus
}
#endif

#endif
