#include <arpa/inet.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <cstring>
#include <set>
#include <string>
#include <hilog/log.h>
#include <napi/native_api.h>

#include "bridge.h"
#include "libclash.h"
#include "socket_protect.h"

#undef LOG_DOMAIN
#undef LOG_TAG
#define LOG_DOMAIN 0x0000
#define LOG_TAG "ClashNapi"

namespace {

bool GetArgString(napi_env env, napi_value val, std::string &out) {
    size_t len = 0;
    if (napi_get_value_string_utf8(env, val, nullptr, 0, &len) != napi_ok) {
        return false;
    }
    out.assign(len, '\0');
    if (len > 0) {
        size_t copied = 0;
        if (napi_get_value_string_utf8(env, val, &out[0], len + 1, &copied) != napi_ok) {
            return false;
        }
    }
    return true;
}

napi_value MakeString(napi_env env, const char *str) {
    napi_value result = nullptr;
    const char *safe = (str != nullptr) ? str : "";
    napi_create_string_utf8(env, safe, NAPI_AUTO_LENGTH, &result);
    return result;
}

napi_value MakeInt32(napi_env env, int32_t val) {
    napi_value result = nullptr;
    napi_create_int32(env, val, &result);
    return result;
}

napi_value NapiInitCore(napi_env env, napi_callback_info info) {
    size_t argc = 2;
    napi_value args[2] = {nullptr, nullptr};
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    if (argc < 2) {
        return MakeInt32(env, -1);
    }
    std::string homeDir;
    std::string versionName;
    if (!GetArgString(env, args[0], homeDir) || !GetArgString(env, args[1], versionName)) {
        return MakeInt32(env, -2);
    }

    RefreshPhysicalNetwork();
    ohos_set_protect_callback(&OhosProtectSocket);

    int rc = ClashInit(const_cast<char *>(homeDir.c_str()), const_cast<char *>(versionName.c_str()));
    OH_LOG_INFO(LOG_APP, "ClashInit home=%{public}s rc=%{public}d", homeDir.c_str(), rc);
    return MakeInt32(env, rc);
}

napi_value NapiStartCore(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value args[1] = {nullptr};
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    if (argc < 1) {
        return MakeString(env, "missing paramsJson");
    }
    std::string paramsJson;
    if (!GetArgString(env, args[0], paramsJson)) {
        return MakeString(env, "invalid paramsJson");
    }

    RefreshPhysicalNetwork();
    ohos_set_protect_callback(&OhosProtectSocket);

    char *errPtr = ClashStart(const_cast<char *>(paramsJson.c_str()));
    if (errPtr == nullptr) {
        return MakeString(env, "");
    }
    std::string errStr(errPtr);
    ClashFreeString(errPtr);
    return MakeString(env, errStr.c_str());
}

napi_value NapiStopCore(napi_env env, napi_callback_info info) {
    (void)info;
    int rc = ClashStop();
    OH_LOG_INFO(LOG_APP, "ClashStop rc=%{public}d", rc);
    return MakeInt32(env, rc);
}

napi_value NapiReloadConfig(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value args[1] = {nullptr};
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    if (argc < 1) {
        return MakeString(env, "missing paramsJson");
    }
    std::string paramsJson;
    if (!GetArgString(env, args[0], paramsJson)) {
        return MakeString(env, "invalid paramsJson");
    }

    char *errPtr = ClashReloadConfig(const_cast<char *>(paramsJson.c_str()));
    if (errPtr == nullptr) {
        return MakeString(env, "");
    }
    std::string errStr(errPtr);
    ClashFreeString(errPtr);
    return MakeString(env, errStr.c_str());
}

napi_value NapiValidateConfig(napi_env env, napi_callback_info info) {
    size_t argc = 2;
    napi_value args[2] = {nullptr, nullptr};
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);

    napi_value obj = nullptr;
    napi_create_object(env, &obj);

    if (argc < 2) {
        napi_value bFalse = nullptr;
        napi_get_boolean(env, false, &bFalse);
        napi_set_named_property(env, obj, "ok", bFalse);
        napi_set_named_property(env, obj, "error", MakeString(env, "missing arguments"));
        napi_set_named_property(env, obj, "proxyCount", MakeInt32(env, 0));
        napi_set_named_property(env, obj, "groupCount", MakeInt32(env, 0));
        napi_set_named_property(env, obj, "ruleCount", MakeInt32(env, 0));
        return obj;
    }

    std::string homeDir;
    std::string configPath;
    if (!GetArgString(env, args[0], homeDir) || !GetArgString(env, args[1], configPath)) {
        napi_value bFalse = nullptr;
        napi_get_boolean(env, false, &bFalse);
        napi_set_named_property(env, obj, "ok", bFalse);
        napi_set_named_property(env, obj, "error", MakeString(env, "invalid arguments"));
        napi_set_named_property(env, obj, "proxyCount", MakeInt32(env, 0));
        napi_set_named_property(env, obj, "groupCount", MakeInt32(env, 0));
        napi_set_named_property(env, obj, "ruleCount", MakeInt32(env, 0));
        return obj;
    }

    int32_t proxyCount = 0;
    int32_t groupCount = 0;
    int32_t ruleCount = 0;
    char *errPtr = ClashValidateConfig(
        const_cast<char *>(homeDir.c_str()),
        const_cast<char *>(configPath.c_str()),
        &proxyCount,
        &groupCount,
        &ruleCount
    );

    bool ok = (errPtr == nullptr || errPtr[0] == '\0');
    std::string errMsg = (errPtr != nullptr) ? std::string(errPtr) : "";
    if (errPtr != nullptr) {
        ClashFreeString(errPtr);
    }

    napi_value bOk = nullptr;
    napi_get_boolean(env, ok, &bOk);
    napi_set_named_property(env, obj, "ok", bOk);
    napi_set_named_property(env, obj, "error", MakeString(env, errMsg.c_str()));
    napi_set_named_property(env, obj, "proxyCount", MakeInt32(env, proxyCount));
    napi_set_named_property(env, obj, "groupCount", MakeInt32(env, groupCount));
    napi_set_named_property(env, obj, "ruleCount", MakeInt32(env, ruleCount));
    return obj;
}

struct StringWork {
    bool preview = false;
    napi_async_work work = nullptr;
    napi_deferred deferred = nullptr;
    std::string pass, input, output;
    bool encrypt = false;
};

void StringExecute(napi_env, void *raw) {
    auto *job = static_cast<StringWork *>(raw);
    char *out = job->preview ? ClashPreview(job->input.data()) : ClashBackupCrypt(job->pass.data(), job->input.data(), job->encrypt);
    if (out) {
        job->output.assign(out);
        ClashFreeString(out);
    }
}

void StringComplete(napi_env env, napi_status status, void *raw) {
    auto *job = static_cast<StringWork *>(raw);
    if (status == napi_ok && !job->output.empty()) {
        napi_resolve_deferred(env, job->deferred, MakeString(env, job->output.c_str()));
    } else {
        napi_reject_deferred(env, job->deferred, MakeString(env, job->preview ? "Profile preview failed" : "Backup failed"));
    }
    if (job->work) napi_delete_async_work(env, job->work);
    delete job;
}

napi_value BackupAsync(napi_env env, napi_callback_info info) {
    napi_value promise, args[3];
    size_t count = 3;
    auto *job = new StringWork();
    if (napi_create_promise(env, &job->deferred, &promise) != napi_ok) {
        delete job;
        napi_throw_error(env, nullptr, "Cannot create promise");
        return nullptr;
    }
    if (napi_get_cb_info(env, info, &count, args, nullptr, nullptr) != napi_ok || count != 3 ||
        !GetArgString(env, args[0], job->pass) || !GetArgString(env, args[1], job->input) ||
        job->pass.find('\0') != std::string::npos ||
        napi_get_value_bool(env, args[2], &job->encrypt) != napi_ok ||
        napi_create_async_work(env, nullptr, MakeString(env, "Backup"), StringExecute, StringComplete,
                               job, &job->work) != napi_ok || napi_queue_async_work(env, job->work) != napi_ok) {
        StringComplete(env, napi_generic_failure, job);
    }
    return promise;
}

napi_value PreviewAsync(napi_env env, napi_callback_info info) {
    napi_value promise, arg;
    size_t count = 1;
    auto *job = new StringWork();
    job->preview = true;
    if (napi_create_promise(env, &job->deferred, &promise) != napi_ok) {
        delete job;
        napi_throw_error(env, nullptr, "Cannot create promise");
        return nullptr;
    }
    if (napi_get_cb_info(env, info, &count, &arg, nullptr, nullptr) != napi_ok || count != 1 ||
        !GetArgString(env, arg, job->input) ||
        napi_create_async_work(env, nullptr, MakeString(env, "ProxyPreview"), StringExecute, StringComplete,
                               job, &job->work) != napi_ok || napi_queue_async_work(env, job->work) != napi_ok) {
        StringComplete(env, napi_generic_failure, job);
    }
    return promise;
}

napi_value CancelPreview(napi_env env, napi_callback_info) {
    ClashCancelPreview();
    return MakeInt32(env, 0);
}

struct ValidateAsyncWorkData {
    napi_async_work work = nullptr;
    napi_deferred deferred = nullptr;
    std::string homeDir;
    std::string configPath;
    bool ok = false;
    std::string errMsg;
    int32_t proxyCount = 0;
    int32_t groupCount = 0;
    int32_t ruleCount = 0;
};

void ValidateAsyncExecute(napi_env env, void *data) {
    (void)env;
    auto *workData = static_cast<ValidateAsyncWorkData *>(data);
    char *errPtr = ClashValidateConfig(
        const_cast<char *>(workData->homeDir.c_str()),
        const_cast<char *>(workData->configPath.c_str()),
        &workData->proxyCount,
        &workData->groupCount,
        &workData->ruleCount
    );
    workData->ok = (errPtr == nullptr || errPtr[0] == '\0');
    workData->errMsg = (errPtr != nullptr) ? std::string(errPtr) : "";
    if (errPtr != nullptr) {
        ClashFreeString(errPtr);
    }
}

void ValidateAsyncComplete(napi_env env, napi_status status, void *data) {
    auto *workData = static_cast<ValidateAsyncWorkData *>(data);
    napi_value obj = nullptr;
    napi_create_object(env, &obj);

    bool finalOk = (status == napi_ok) && workData->ok;
    std::string finalErr = (status == napi_ok) ? workData->errMsg : "async validation failed";

    napi_value bOk = nullptr;
    napi_get_boolean(env, finalOk, &bOk);
    napi_set_named_property(env, obj, "ok", bOk);
    napi_set_named_property(env, obj, "error", MakeString(env, finalErr.c_str()));
    napi_set_named_property(env, obj, "proxyCount", MakeInt32(env, workData->proxyCount));
    napi_set_named_property(env, obj, "groupCount", MakeInt32(env, workData->groupCount));
    napi_set_named_property(env, obj, "ruleCount", MakeInt32(env, workData->ruleCount));

    napi_resolve_deferred(env, workData->deferred, obj);
    napi_delete_async_work(env, workData->work);
    delete workData;
}

napi_value NapiValidateConfigAsync(napi_env env, napi_callback_info info) {
    size_t argc = 2;
    napi_value args[2] = {nullptr, nullptr};
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);

    napi_deferred deferred = nullptr;
    napi_value promise = nullptr;
    napi_create_promise(env, &deferred, &promise);

    std::string homeDir;
    std::string configPath;
    if (argc < 2 || !GetArgString(env, args[0], homeDir) || !GetArgString(env, args[1], configPath)) {
        napi_value obj = nullptr;
        napi_create_object(env, &obj);
        napi_value bFalse = nullptr;
        napi_get_boolean(env, false, &bFalse);
        napi_set_named_property(env, obj, "ok", bFalse);
        napi_set_named_property(env, obj, "error", MakeString(env, "invalid arguments"));
        napi_set_named_property(env, obj, "proxyCount", MakeInt32(env, 0));
        napi_set_named_property(env, obj, "groupCount", MakeInt32(env, 0));
        napi_set_named_property(env, obj, "ruleCount", MakeInt32(env, 0));
        napi_resolve_deferred(env, deferred, obj);
        return promise;
    }

    auto *workData = new ValidateAsyncWorkData();
    workData->deferred = deferred;
    workData->homeDir = std::move(homeDir);
    workData->configPath = std::move(configPath);

    napi_value resourceName = MakeString(env, "ClashValidateConfigAsync");
    if (napi_create_async_work(env, nullptr, resourceName, ValidateAsyncExecute, ValidateAsyncComplete, workData,
                               &workData->work) != napi_ok) {
        napi_value obj = nullptr;
        napi_create_object(env, &obj);
        napi_value bFalse = nullptr;
        napi_get_boolean(env, false, &bFalse);
        napi_set_named_property(env, obj, "ok", bFalse);
        napi_set_named_property(env, obj, "error", MakeString(env, "failed to schedule async validation"));
        napi_set_named_property(env, obj, "proxyCount", MakeInt32(env, 0));
        napi_set_named_property(env, obj, "groupCount", MakeInt32(env, 0));
        napi_set_named_property(env, obj, "ruleCount", MakeInt32(env, 0));
        napi_resolve_deferred(env, deferred, obj);
        delete workData;
        return promise;
    }

    napi_queue_async_work(env, workData->work);
    return promise;
}

napi_value NapiQueryTraffic(napi_env env, napi_callback_info info) {
    (void)info;
    uint64_t upNow = 0;
    uint64_t downNow = 0;
    uint64_t upTotal = 0;
    uint64_t downTotal = 0;
    ClashQueryTraffic(&upNow, &downNow, &upTotal, &downTotal);

    napi_value obj = nullptr;
    napi_create_object(env, &obj);
    napi_value vUpNow = nullptr, vDownNow = nullptr, vUpTotal = nullptr, vDownTotal = nullptr;
    napi_create_double(env, static_cast<double>(upNow), &vUpNow);
    napi_create_double(env, static_cast<double>(downNow), &vDownNow);
    napi_create_double(env, static_cast<double>(upTotal), &vUpTotal);
    napi_create_double(env, static_cast<double>(downTotal), &vDownTotal);
    napi_set_named_property(env, obj, "upNow", vUpNow);
    napi_set_named_property(env, obj, "downNow", vDownNow);
    napi_set_named_property(env, obj, "upTotal", vUpTotal);
    napi_set_named_property(env, obj, "downTotal", vDownTotal);
    return obj;
}

napi_value NapiQueryLogs(napi_env env, napi_callback_info info) {
    size_t argc = 2;
    napi_value args[2] = {nullptr, nullptr};
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    int64_t sinceSeq = 0;
    int32_t maxCount = 200;
    if (argc >= 1) {
        napi_get_value_int64(env, args[0], &sinceSeq);
    }
    if (argc >= 2) {
        napi_get_value_int32(env, args[1], &maxCount);
    }
    char *jsonPtr = ClashQueryLogs(sinceSeq, maxCount);
    if (jsonPtr == nullptr) {
        return MakeString(env, "{\"logs\":[],\"lastSeq\":0}");
    }
    std::string jsonStr(jsonPtr);
    ClashFreeString(jsonPtr);
    return MakeString(env, jsonStr.c_str());
}

napi_value NapiSetMode(napi_env env, napi_callback_info info) {
    size_t argc = 1;
    napi_value args[1] = {nullptr};
    napi_get_cb_info(env, info, &argc, args, nullptr, nullptr);
    if (argc < 1) {
        return MakeInt32(env, -1);
    }
    std::string mode;
    if (!GetArgString(env, args[0], mode)) {
        return MakeInt32(env, -1);
    }
    return MakeInt32(env, ClashSetMode(const_cast<char *>(mode.c_str())));
}

napi_value NapiGetCoreVersion(napi_env env, napi_callback_info info) {
    (void)info;
    char *verPtr = ClashGetVersion();
    if (verPtr == nullptr) {
        return MakeString(env, "mihomo");
    }
    std::string verStr(verPtr);
    ClashFreeString(verPtr);
    return MakeString(env, verStr.c_str());
}

// A tethering interface may be absent from the system list of upstream networks.
// Report only private IPv4 addresses, never the VPN gateway or cellular uplink.
napi_value NapiLanAddresses(napi_env env, napi_callback_info) {
    std::set<std::string> addresses;
    ifaddrs *interfaces = nullptr;
    if (getifaddrs(&interfaces) != 0) {
        return MakeString(env, "");
    }
    for (auto *it = interfaces; it != nullptr; it = it->ifa_next) {
        if (!it->ifa_addr || !it->ifa_name || it->ifa_addr->sa_family != AF_INET ||
            !(it->ifa_flags & IFF_UP) || (it->ifa_flags & (IFF_LOOPBACK | IFF_POINTOPOINT))) {
            continue;
        }
        const std::string name(it->ifa_name);
        if (name.find("tun") != std::string::npos || name.find("vpn") != std::string::npos ||
            name.find("rmnet") != std::string::npos || name.find("ccmni") != std::string::npos) {
            continue;
        }
        const auto &addr = reinterpret_cast<const sockaddr_in *>(it->ifa_addr)->sin_addr;
        const auto ip = ntohl(addr.s_addr);
        if ((ip >> 24) != 10 && (ip >> 20) != 0xac1 && (ip >> 16) != 0xc0a8) {
            continue;
        }
        char text[INET_ADDRSTRLEN] = {};
        if (inet_ntop(AF_INET, &addr, text, sizeof(text)) && std::strcmp(text, "172.19.0.1") != 0) {
            // Send host and matching peer subnet together. Do not infer the
            // hotspot from the first interface or assume a .1 gateway.
            std::string host(text);
            std::string peers;
            if (it->ifa_netmask && it->ifa_netmask->sa_family == AF_INET) {
                const auto mask = ntohl(reinterpret_cast<const sockaddr_in *>(it->ifa_netmask)->sin_addr.s_addr);
                if (mask == 0xffffff00u) {
                    peers = host.substr(0, host.rfind('.') + 1) + "*";
                } else if (mask && mask != 0xffffffffu) {
                    in_addr first{}, last{};
                    first.s_addr = htonl(ip & mask);
                    last.s_addr = htonl(ip | ~mask);
                    char lo[INET_ADDRSTRLEN] = {}, hi[INET_ADDRSTRLEN] = {};
                    if (inet_ntop(AF_INET, &first, lo, sizeof(lo)) && inet_ntop(AF_INET, &last, hi, sizeof(hi))) {
                        peers = std::string(lo) + "–" + hi;
                    }
                }
            }
            addresses.insert(host + "|" + peers);
        }
    }
    freeifaddrs(interfaces);
    std::string result;
    for (const auto &address : addresses) {
        if (!result.empty()) {
            result += ",";
        }
        result += address;
    }
    return MakeString(env, result.c_str());
}

napi_value NapiNetworkChanged(napi_env env, napi_callback_info) {
    ClashNetworkChanged();
    return MakeInt32(env, 0);
}

napi_value NapiRefreshPhysicalNetwork(napi_env env, napi_callback_info info) {
    (void)info;
    return MakeInt32(env, RefreshPhysicalNetwork());
}

} // namespace

EXTERN_C_START
static napi_value Init(napi_env env, napi_value exports) {
    napi_property_descriptor desc[] = {
        {"initCore", nullptr, NapiInitCore, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"startCore", nullptr, NapiStartCore, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"stopCore", nullptr, NapiStopCore, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"reloadConfig", nullptr, NapiReloadConfig, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"validateConfig", nullptr, NapiValidateConfig, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"previewAsync", nullptr, PreviewAsync, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"cancelPreview", nullptr, CancelPreview, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"backupAsync", nullptr, BackupAsync, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"validateConfigAsync", nullptr, NapiValidateConfigAsync, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"queryTraffic", nullptr, NapiQueryTraffic, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"queryLogs", nullptr, NapiQueryLogs, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"setMode", nullptr, NapiSetMode, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"getCoreVersion", nullptr, NapiGetCoreVersion, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"lanAddresses", nullptr, NapiLanAddresses, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"networkChanged", nullptr, NapiNetworkChanged, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"refreshPhysicalNetwork", nullptr, NapiRefreshPhysicalNetwork, nullptr, nullptr, nullptr, napi_default, nullptr},
    };
    napi_define_properties(env, exports, sizeof(desc) / sizeof(desc[0]), desc);
    return exports;
}
EXTERN_C_END

static napi_module clashNapiModule = {
    .nm_version = 1,
    .nm_flags = 0,
    .nm_filename = nullptr,
    .nm_register_func = Init,
    .nm_modname = "clash_napi",
    .nm_priv = ((void *)0),
    .reserved = {0},
};

extern "C" __attribute__((constructor)) void RegisterClashNapiModule(void) {
    napi_module_register(&clashNapiModule);
}
