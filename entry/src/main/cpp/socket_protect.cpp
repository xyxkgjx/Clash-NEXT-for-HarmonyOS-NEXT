#include "socket_protect.h"

#include <cstring>
#include <mutex>
#include <hilog/log.h>
#include <network/netmanager/net_connection.h>
#include <network/netmanager/net_connection_type.h>

#undef LOG_DOMAIN
#undef LOG_TAG
#define LOG_DOMAIN 0x0000
#define LOG_TAG "ClashSocketProtect"

namespace {
std::mutex g_netMutex;
NetConn_NetHandle g_physicalNet{0};

bool HasCapability(const NetConn_NetCapabilities &caps, NetConn_NetCap target) {
    for (int32_t i = 0; i < caps.netCapsSize && i < NETCONN_MAX_CAP_SIZE; ++i) {
        if (caps.netCaps[i] == target) {
            return true;
        }
    }
    return false;
}

bool IsVpnBearer(const NetConn_NetCapabilities &caps) {
    for (int32_t i = 0; i < caps.bearerTypesSize && i < NETCONN_MAX_BEARER_TYPE_SIZE; ++i) {
        if (caps.bearerTypes[i] == NETCONN_BEARER_VPN) {
            return true;
        }
    }
    return false;
}

int BearerPriority(const NetConn_NetCapabilities &caps) {
    int best = 0;
    for (int32_t i = 0; i < caps.bearerTypesSize && i < NETCONN_MAX_BEARER_TYPE_SIZE; ++i) {
        switch (caps.bearerTypes[i]) {
            case NETCONN_BEARER_ETHERNET:
                if (best < 4) best = 4;
                break;
            case NETCONN_BEARER_WIFI:
                if (best < 3) best = 3;
                break;
            case NETCONN_BEARER_CELLULAR:
                if (best < 2) best = 2;
                break;
            case NETCONN_BEARER_BLUETOOTH:
                if (best < 1) best = 1;
                break;
            default:
                break;
        }
    }
    return best;
}
} // namespace

int32_t RefreshPhysicalNetwork() {
    NetConn_NetHandleList netList;
    std::memset(&netList, 0, sizeof(netList));

    int32_t bestNetId = 0;
    int bestScore = -1;

    int32_t ret = OH_NetConn_GetAllNets(&netList);
    if (ret == NETCONN_SUCCESS) {
        for (int32_t i = 0; i < netList.netHandleListSize && i < NETCONN_MAX_NET_SIZE; ++i) {
            NetConn_NetHandle candidate = netList.netHandles[i];
            if (candidate.netId <= 0) {
                continue;
            }
            NetConn_NetCapabilities caps;
            std::memset(&caps, 0, sizeof(caps));
            if (OH_NetConn_GetNetCapabilities(&candidate, &caps) != NETCONN_SUCCESS) {
                continue;
            }
            if (IsVpnBearer(caps)) {
                continue;
            }
            if (!HasCapability(caps, NETCONN_NET_CAPABILITY_INTERNET)) {
                continue;
            }
            int score = BearerPriority(caps) * 10;
            if (HasCapability(caps, NETCONN_NET_CAPABILITY_VALIDATED)) {
                score += 100;
            }
            if (HasCapability(caps, NETCONN_NET_CAPABILITY_NOT_VPN)) {
                score += 2;
            }
            if (score > bestScore) {
                bestScore = score;
                bestNetId = candidate.netId;
            }
        }
    }

    if (bestNetId <= 0) {
        NetConn_NetHandle defNet{0};
        if (OH_NetConn_GetDefaultNet(&defNet) == NETCONN_SUCCESS && defNet.netId > 0) {
            NetConn_NetCapabilities caps;
            std::memset(&caps, 0, sizeof(caps));
            if (OH_NetConn_GetNetCapabilities(&defNet, &caps) == NETCONN_SUCCESS && !IsVpnBearer(caps)) {
                bestNetId = defNet.netId;
            }
        }
    }

    {
        std::lock_guard<std::mutex> lock(g_netMutex);
        g_physicalNet.netId = bestNetId;
    }

    OH_LOG_INFO(LOG_APP, "RefreshPhysicalNetwork -> netId=%{public}d", bestNetId);
    return bestNetId;
}

void OhosProtectSocket(int fd) {
    if (fd < 0) {
        return;
    }

    NetConn_NetHandle handle{0};
    {
        std::lock_guard<std::mutex> lock(g_netMutex);
        handle = g_physicalNet;
    }

    if (handle.netId <= 0) {
        int32_t refreshed = RefreshPhysicalNetwork();
        if (refreshed <= 0) {
            return;
        }
        handle.netId = refreshed;
    }

    int32_t rc = OH_NetConn_BindSocket(fd, &handle);
    if (rc != NETCONN_SUCCESS) {
        int32_t refreshed = RefreshPhysicalNetwork();
        if (refreshed > 0 && refreshed != handle.netId) {
            handle.netId = refreshed;
            rc = OH_NetConn_BindSocket(fd, &handle);
        }
        if (rc != NETCONN_SUCCESS) {
            OH_LOG_WARN(LOG_APP, "OH_NetConn_BindSocket(fd=%{public}d, netId=%{public}d) failed: %{public}d",
                        fd, handle.netId, rc);
        }
    }
}
