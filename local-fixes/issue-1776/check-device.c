#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <libimobiledevice/libimobiledevice.h>
#include <libimobiledevice/installation_proxy.h>
#include <libimobiledevice/lockdown.h>
#include <plist/plist.h>

static void print_string(plist_t dictionary, const char *key) {
    char *value = NULL;
    plist_t node = plist_dict_get_item(dictionary, key);
    if (node) plist_get_string_val(node, &value);
    printf("%s: %s\n", key, value ? value : "(absent)");
    free(value);
}

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    idevice_t device = NULL;
    idevice_error_t connection = idevice_new(&device, argv[1]);
    printf("USB connection: %d\n", connection);
    if (connection != IDEVICE_E_SUCCESS) return 1;
    lockdownd_client_t lockdown = NULL;
    lockdownd_error_t handshake = lockdownd_client_new_with_handshake(device, &lockdown, "AltStoreFixVerification");
    printf("Pairing handshake: %d\n", handshake);
    if (handshake == LOCKDOWN_E_SUCCESS) {
        plist_t enabled = NULL;
        lockdownd_get_value(lockdown, "com.apple.security.mac.amfi", "DeveloperModeStatus", &enabled);
        if (enabled) {
            uint8_t value = 0;
            plist_get_bool_val(enabled, &value);
            printf("Developer Mode: %s\n", value ? "enabled" : "disabled");
            plist_free(enabled);
        }
        lockdownd_client_free(lockdown);
    }
    instproxy_client_t proxy = NULL;
    instproxy_error_t service = instproxy_client_start_service(device, &proxy, "AltStoreFixVerification");
    printf("Installation service: %d\n", service);
    if (service != INSTPROXY_E_SUCCESS) { idevice_free(device); return 1; }
    plist_t options = instproxy_client_options_new();
    instproxy_client_options_add(options, "ApplicationType", "User", NULL);
    plist_t apps = NULL;
    instproxy_error_t result = instproxy_browse(proxy, options, &apps);
    printf("App list: %d\n", result);
    int found = 0;
    if (apps) {
        for (uint32_t i = 0; i < plist_array_get_size(apps); i++) {
            plist_t app = plist_array_get_item(apps, i);
            char *identifier = NULL;
            plist_get_string_val(plist_dict_get_item(app, "CFBundleIdentifier"), &identifier);
            if (identifier && strstr(identifier, "com.rileytestut.AltStore")) {
                found++;
                print_string(app, "CFBundleIdentifier");
                print_string(app, "CFBundleShortVersionString");
                print_string(app, "CFBundleVersion");
                print_string(app, "ALTDeviceID");
                print_string(app, "ALTServerID");
                print_string(app, "Path");
            }
            free(identifier);
        }
        plist_free(apps);
    }
    printf("Installed AltStore apps: %d\n", found);
    instproxy_client_options_free(options);
    instproxy_client_free(proxy);
    idevice_free(device);
    return result == INSTPROXY_E_SUCCESS ? 0 : 1;
}
