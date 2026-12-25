// ==WindhawkMod==
// @id              nexus-start-guard
// @name            NEXUS Start Guard
// @description     Reloads the Start menu if it came up without its style
// @version         1.0
// @author          NEXUS OS contributors
// @include         StartMenuExperienceHost.exe
// @compilerOptions -lole32 -loleaut32 -lruntimeobject -ldwmapi
// @license         GPL-3.0-or-later
// ==/WindhawkMod==

// After Windows has started, the mod "Windows 11 Start Menu Styler" can be
// loaded without having any effect:
// https://github.com/m417z/my-windhawk-mods/pull/105
// The template of the reskin marks the background of the Start menu with a tag.
// If the background is there without the tag, this mod ends the process while
// the Start menu is closed. Windows starts it again right away, and the styler
// gets another chance.

#include <windows.h>

#include <dwmapi.h>

#undef GetCurrentTime

#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.UI.Xaml.h>
#include <winrt/Windows.UI.Xaml.Controls.h>
#include <winrt/Windows.UI.Xaml.Media.h>

using namespace winrt::Windows::UI::Xaml;

constexpr DWORD kInterval = 3000;   // Time between two checks.
constexpr int kMissesToReload = 4;  // The styler gets this many checks to work.
constexpr int kMaxReloads = 4;      // Then it's not a problem of the startup.
constexpr int kForgetAfter = 3600;  // Seconds until earlier reloads don't count.

enum class Look { Unknown, Missing, Present };

HANDLE g_stop;
HANDLE g_thread;

HWND FindCoreWindow() {
    HWND found = nullptr;
    EnumWindows(
        [](HWND window, LPARAM param) -> BOOL {
            DWORD process = 0;
            WCHAR name[32];
            GetWindowThreadProcessId(window, &process);
            if (process == GetCurrentProcessId() && GetClassNameW(window, name, ARRAYSIZE(name)) &&
                _wcsicmp(name, L"Windows.UI.Core.CoreWindow") == 0) {
                *(HWND*)param = window;
                return FALSE;
            }
            return TRUE;
        },
        (LPARAM)&found);
    return found;
}

bool IsOpen(HWND window) {
    DWORD cloaked = 0;
    DwmGetWindowAttribute(window, DWMWA_CLOAKED, &cloaked, sizeof(cloaked));
    return IsWindowVisible(window) && !cloaked;
}

Look FindLook(const DependencyObject& parent) {
    Look result = Look::Unknown;
    int count = Media::VisualTreeHelper::GetChildrenCount(parent);
    for (int i = 0; i < count && result != Look::Present; i++) {
        auto child = Media::VisualTreeHelper::GetChild(parent, i);
        if (auto border = child.try_as<Controls::Border>()) {
            auto name = border.Name();
            if (name == L"AcrylicBorder" || name == L"AppBorder" || name == L"AccentAppBorder") {
                auto tag = border.Tag().try_as<winrt::hstring>();
                result = tag && *tag == L"nexus" ? Look::Present : Look::Missing;
                continue;
            }
        }
        Look inside = FindLook(child);
        if (inside != Look::Unknown) {
            result = inside;
        }
    }
    return result;
}

Look CheckLook(HWND window) {
    static const UINT message = RegisterWindowMessageW(L"Windhawk_RunFromWindowThread_" WH_MOD_ID);
    HHOOK hook = SetWindowsHookExW(
        WH_CALLWNDPROC,
        [](int code, WPARAM wParam, LPARAM lParam) -> LRESULT {
            auto call = (const CWPSTRUCT*)lParam;
            if (code == HC_ACTION && call->message == message) {
                try {
                    auto page = Window::Current();
                    if (page && page.Content()) {
                        *(Look*)call->lParam = FindLook(page.Content());
                    }
                } catch (...) {
                    Wh_Log(L"Error %08X", (unsigned)winrt::to_hresult());
                }
            }
            return CallNextHookEx(nullptr, code, wParam, lParam);
        },
        nullptr, GetWindowThreadProcessId(window, nullptr));
    Look look = Look::Unknown;
    if (hook) {
        SendMessageW(window, message, 0, (LPARAM)&look);
        UnhookWindowsHookEx(hook);
    }
    return look;
}

DWORD WINAPI Watch(void*) {
    int misses = 0;
    while (WaitForSingleObject(g_stop, kInterval) == WAIT_TIMEOUT) {
        HWND window = FindCoreWindow();
        if (!window) {
            continue;
        }
        Look look = CheckLook(window);
        Wh_Log(L"Style: %d, misses: %d", (int)look, misses);
        if (look == Look::Present) {
            return 0;
        }
        misses = look == Look::Missing ? misses + 1 : 0;
        if (misses < kMissesToReload || IsOpen(window)) {
            continue;
        }

        // The number of reloads outlives the process, so that it can't end in
        // a loop. The time counts from the start of Windows.
        int now = (int)(GetTickCount64() / 1000);
        int last = Wh_GetIntValue(L"lastReload", 0);
        int reloads = now < last || now - last > kForgetAfter ? 0 : Wh_GetIntValue(L"reloads", 0);
        if (reloads >= kMaxReloads) {
            Wh_Log(L"The style doesn't arrive");
            return 0;
        }
        Wh_SetIntValue(L"lastReload", now);
        Wh_SetIntValue(L"reloads", reloads + 1);
        ExitProcess(0);
    }
    return 0;
}

BOOL Wh_ModInit() {
    g_stop = CreateEventW(nullptr, TRUE, FALSE, nullptr);
    return g_stop != nullptr;
}

void Wh_ModAfterInit() {
    g_thread = CreateThread(nullptr, 0, Watch, nullptr, 0, nullptr);
}

void Wh_ModBeforeUninit() {
    SetEvent(g_stop);
    if (g_thread) {
        WaitForSingleObject(g_thread, INFINITE);
        CloseHandle(g_thread);
        g_thread = nullptr;
    }
}

void Wh_ModUninit() {
    CloseHandle(g_stop);
}
