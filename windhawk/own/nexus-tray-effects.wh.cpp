// ==WindhawkMod==
// @id              nexus-tray-effects
// @name            NEXUS Tray Effects
// @description     Gives the icons next to the clock the effects of the dock
// @version         1.0
// @author          NEXUS OS contributors
// @include         explorer.exe
// @compilerOptions -lole32 -loleaut32 -lruntimeobject
// @license         GPL-3.0-or-later
// ==/WindhawkMod==

// ==WindhawkModSettings==
/*
- maxScale: 120
  $name: Largest size of an icon under the pointer, percent
- effectRadius: 125
  $name: Distance from the pointer in which icons grow, pixels
- rim: ""
  $name: Color of the outline as #aarrggbb, empty for none
- radius: 16
  $name: Corner radius of the outline
*/
// ==/WindhawkModSettings==

// Icons grow with the same curve and timing as in the mod "Taskbar Dock
// Animation", which leaves out the area next to the clock on purpose.
// GetTaskbarXamlRoot and RunFromWindowThread follow the mods by m417z in
// https://github.com/ramensoftware/windhawk-mods (GPL-3.0).

#include <windhawk_utils.h>

#include <windows.h>

#undef GetCurrentTime

#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.UI.Input.h>
#include <winrt/Windows.UI.Xaml.h>
#include <winrt/Windows.UI.Xaml.Controls.h>
#include <winrt/Windows.UI.Xaml.Input.h>
#include <winrt/Windows.UI.Xaml.Media.h>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cwchar>
#include <functional>
#include <memory>
#include <string_view>
#include <vector>

using namespace winrt::Windows::UI::Xaml;
using winrt::Windows::Foundation::IInspectable;

constexpr double kFadeMs = 200;     // How long the effect fades in and out.
constexpr double kFollowSpeed = 60; // How closely the icons follow the pointer.
constexpr double kSpacing = 0.5;    // How far neighbors move, as part of the growth.
constexpr double kMaxShift = 5;     // The glass around the icons doesn't grow.
constexpr double kFullWidth = 48;   // Wider items, such as the clock, grow less.

struct {
    double maxScale;
    double effectRadius;
    bool hasRim;
    winrt::Windows::UI::Color rim;
    double radius;
} g_settings;

// Runs a step and logs a failure, so that the following steps still happen.
template <typename Step>
bool Try(const Step& step) {
    try {
        step();
        return true;
    } catch (...) {
        Wh_Log(L"Error %08X", (unsigned)winrt::to_hresult());
        return false;
    }
}

struct Item {
    FrameworkElement element{nullptr};
    Media::Transform original{nullptr};
    Media::CompositeTransform transform;
    double center;
    double width;
    double scale = 1;
    double shift = 0;
};

struct Tray {
    HWND window;
    winrt::weak_ref<FrameworkElement> frame;
    std::vector<std::pair<RoutedEvent, IInspectable>> handlers;
    // A weak reference to an element without other owners in code expires while
    // the element is still shown.
    Controls::Grid rimGrid{nullptr};
    Controls::Border rim{nullptr};
    std::vector<Item> items;
    bool inside = false;
    double pointer = 0;
    double intensity = 0;
    winrt::event_token rendering{};
    std::chrono::steady_clock::time_point last;
};

// Only used on the thread of the taskbar windows.
[[clang::no_destroy]] std::vector<std::shared_ptr<Tray>> g_trays;

HANDLE g_stop;
HANDLE g_thread;

// --- Access to the taskbar -------------------------------------------------

using GetTaskbarHost_t = void*(WINAPI*)(void* self, void** result);
using Decref_t = void(WINAPI*)(void* self);
void* g_mainVftable;
void* g_secondaryVftable;
GetTaskbarHost_t g_getMainHost;
GetTaskbarHost_t g_getSecondaryHost;
void* g_frameHeight;
Decref_t g_decref;

bool FindSymbols() {
    HMODULE module = LoadLibraryExW(L"taskbar.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
    if (!module) {
        return false;
    }
    WindhawkUtils::SYMBOL_HOOK symbols[] = {
        {{LR"(const CTaskBand::`vftable'{for `ITaskListWndSite'})"}, &g_mainVftable},
        {{LR"(public: virtual class std::shared_ptr<class TaskbarHost> __cdecl CTaskBand::GetTaskbarHost(void)const )"}, &g_getMainHost},
        {{LR"(const CSecondaryTaskBand::`vftable'{for `ITaskListWndSite'})"}, &g_secondaryVftable, nullptr, true},
        {{LR"(public: virtual class std::shared_ptr<class TaskbarHost> __cdecl CSecondaryTaskBand::GetTaskbarHost(void)const )"}, &g_getSecondaryHost, nullptr, true},
        {{LR"(public: int __cdecl TaskbarHost::FrameHeight(void)const )"}, &g_frameHeight},
        {{LR"(public: void __cdecl std::_Ref_count_base::_Decref(void))"}, &g_decref},
    };
    return WindhawkUtils::HookSymbols(module, symbols, ARRAYSIZE(symbols));
}

FrameworkElement GetTaskbarContent(HWND window) {
    WCHAR name[32];
    bool main = GetClassNameW(window, name, ARRAYSIZE(name)) && wcscmp(name, L"Shell_TrayWnd") == 0;
    HWND band = main ? (HWND)GetPropW(window, L"TaskbandHWND") : FindWindowExW(window, nullptr, L"WorkerW", nullptr);
    void* vftable = main ? g_mainVftable : g_secondaryVftable;
    GetTaskbarHost_t getHost = main ? g_getMainHost : g_getSecondaryHost;
    void** site = band ? (void**)GetWindowLongPtrW(band, 0) : nullptr;
    if (!site || !vftable || !getHost) {
        return nullptr;
    }
    for (int i = 0; *site != vftable; i++, site++) {
        if (i == 20) {
            return nullptr;
        }
    }
    void* host[2]{};
    getHost(site, host);
    if (!host[0]) {
        return nullptr;
    }

    // The function starts with: sub rsp,28h; add rcx,offset. The offset leads
    // to the element of the taskbar.
    FrameworkElement element{nullptr};
    const BYTE* code = (const BYTE*)g_frameHeight;
    if (code[0] == 0x48 && code[1] == 0x83 && code[2] == 0xEC && code[4] == 0x48 && code[5] == 0x83 &&
        code[6] == 0xC1 && code[7] <= 0x7F) {
        if (auto unknown = *(IUnknown**)((BYTE*)host[0] + code[7])) {
            unknown->QueryInterface(winrt::guid_of<FrameworkElement>(), winrt::put_abi(element));
        }
    }
    FrameworkElement content{nullptr};
    if (element && element.XamlRoot()) {
        content = element.XamlRoot().Content().try_as<FrameworkElement>();
    }
    if (host[1]) {
        g_decref(host[1]);
    }
    return content;
}

bool RunOnWindowThread(HWND window, const std::function<void()>& work) {
    static const UINT message = RegisterWindowMessageW(L"Windhawk_RunFromWindowThread_" WH_MOD_ID);
    DWORD thread = GetWindowThreadProcessId(window, nullptr);
    if (!thread) {
        return false;
    }
    HHOOK hook = SetWindowsHookExW(
        WH_CALLWNDPROC,
        [](int code, WPARAM wParam, LPARAM lParam) -> LRESULT {
            auto call = (const CWPSTRUCT*)lParam;
            if (code == HC_ACTION && call->message == message) {
                Try(*(const std::function<void()>*)call->lParam);
            }
            return CallNextHookEx(nullptr, code, wParam, lParam);
        },
        nullptr, thread);
    if (!hook) {
        return false;
    }
    SendMessageW(window, message, 0, (LPARAM)&work);
    UnhookWindowsHookEx(hook);
    return true;
}

template <typename Visit>
void Walk(const DependencyObject& parent, const Visit& visit) {
    // visit returns whether to look inside the element.
    int count = Media::VisualTreeHelper::GetChildrenCount(parent);
    for (int i = 0; i < count; i++) {
        auto child = Media::VisualTreeHelper::GetChild(parent, i).try_as<FrameworkElement>();
        if (child && visit(child)) {
            Walk(child, visit);
        }
    }
}

// --- The effect ------------------------------------------------------------

void CollectItems(Tray& tray, const FrameworkElement& frame) {
    tray.items.clear();
    Walk(frame, [&](const FrameworkElement& element) {
        if (element.Visibility() != Visibility::Visible || element.Name() == L"ShowDesktopStack") {
            return false;
        }
        winrt::hstring className = winrt::get_class_name(element);
        std::wstring_view name = className;
        if (!name.starts_with(L"SystemTray.") || !name.ends_with(L"IconView")) {
            return true;
        }
        double width = element.ActualWidth();
        double height = element.ActualHeight();
        if (width >= 12 && height >= 12) {
            Item item;
            item.element = element;
            item.original = element.RenderTransform();
            item.width = width;
            item.center = element.TransformToVisual(frame).TransformPoint({(float)(width / 2), 0}).X;
            item.transform.CenterX(width / 2);
            item.transform.CenterY(height);
            element.RenderTransform(item.transform);
            tray.items.push_back(std::move(item));
        }
        return false;
    });
    std::sort(tray.items.begin(), tray.items.end(), [](const Item& a, const Item& b) { return a.center < b.center; });
}

void Rest(Tray& tray) {
    if (tray.rendering) {
        Try([&] { Media::CompositionTarget::Rendering(tray.rendering); });
        tray.rendering = {};
    }
    for (auto& item : tray.items) {
        Try([&] { item.element.RenderTransform(item.original); });
    }
    tray.items.clear();
    tray.intensity = 0;
}

void Render(Tray& tray) {
    auto now = std::chrono::steady_clock::now();
    double ms = std::min(100.0, std::chrono::duration<double, std::milli>(now - tray.last).count());
    tray.last = now;
    // The pointer can leave without an event, for example with a drag or when
    // the monitor is unplugged.
    POINT pointer;
    RECT window;
    if (!GetWindowRect(tray.window, &window) || (GetCursorPos(&pointer) && !PtInRect(&window, pointer))) {
        tray.inside = false;
    }
    tray.intensity = std::clamp(tray.intensity + (tray.inside ? ms : -ms) / kFadeMs, 0.0, 1.0);
    if (!tray.inside && tray.intensity <= 0) {
        Rest(tray);
        return;
    }

    size_t count = tray.items.size();
    std::vector<double> scales(count), extra(count);
    double total = 0;
    for (size_t i = 0; i < count; i++) {
        const Item& item = tray.items[i];
        double distance = std::abs(tray.pointer - item.center);
        double factor = distance < g_settings.effectRadius ? (std::cos(distance / g_settings.effectRadius * 3.14159) + 1) / 2 : 0;
        double growth = (g_settings.maxScale - 1) * std::min(1.0, kFullWidth / item.width);
        scales[i] = 1 + growth * factor * tray.intensity;
        extra[i] = (scales[i] - 1) * item.width * kSpacing;
        total += extra[i];
    }
    double follow = 1 - std::exp(-kFollowSpeed * ms / 1000);
    double left = 0;
    for (size_t i = 0; i < count; i++) {
        Item& item = tray.items[i];
        double shift = std::clamp(left + extra[i] / 2 - total / 2, -kMaxShift, kMaxShift);
        left += extra[i];
        item.scale += (scales[i] - item.scale) * follow;
        item.shift += (shift - item.shift) * follow;
        item.transform.ScaleX(item.scale);
        item.transform.ScaleY(item.scale);
        item.transform.TranslateX(item.shift);
    }
}

void OnPointer(const std::shared_ptr<Tray>& tray, const Input::PointerRoutedEventArgs& args, bool inside) {
    auto frame = tray->frame.get();
    if (!frame || g_settings.maxScale <= 1) {
        return;
    }
    tray->inside = inside;
    if (!inside) {
        return;
    }
    tray->pointer = args.GetCurrentPoint(frame).Position().X;
    if (!tray->rendering) {
        CollectItems(*tray, frame);
        tray->last = std::chrono::steady_clock::now();
        tray->rendering = Media::CompositionTarget::Rendering([weak = std::weak_ptr(tray)](const auto&, const auto&) {
            if (auto tray = weak.lock()) {
                if (!Try([&] { Render(*tray); })) {
                    Rest(*tray);
                }
            }
        });
    }
}

IInspectable MakeHandler(const std::shared_ptr<Tray>& tray, bool inside) {
    return winrt::box_value(Input::PointerEventHandler(
        [weak = std::weak_ptr(tray), inside](const auto&, const Input::PointerRoutedEventArgs& args) {
            if (auto tray = weak.lock()) {
                Try([&] { OnPointer(tray, args, inside); });
            }
        }));
}

void AddRim(Tray& tray, const FrameworkElement& frame) {
    // The glass fills the area inside the wide, invisible border of this grid.
    // A child that covers the same area draws the thin outline.
    Controls::Grid grid{nullptr};
    Walk(frame, [&](const FrameworkElement& element) {
        if (!grid && element.Name() == L"SystemTrayFrameGrid") {
            grid = element.try_as<Controls::Grid>();
        }
        return !grid;
    });
    if (!grid) {
        return;
    }
    Controls::Border rim;
    rim.BorderBrush(Media::SolidColorBrush(g_settings.rim));
    rim.BorderThickness({1, 1, 1, 1});
    rim.CornerRadius({g_settings.radius, g_settings.radius, g_settings.radius, g_settings.radius});
    rim.IsHitTestVisible(false);
    auto padding = grid.Padding();
    rim.Margin({-padding.Left, -padding.Top, -padding.Right, -padding.Bottom});
    Controls::Grid::SetColumnSpan(rim, std::max(1, (int)grid.ColumnDefinitions().Size()));
    Controls::Grid::SetRowSpan(rim, std::max(1, (int)grid.RowDefinitions().Size()));
    tray.rimGrid = grid;
    tray.rim = rim;
    grid.Children().Append(rim);
}

void Detach(Tray& tray) {
    Rest(tray);
    if (auto frame = tray.frame.get()) {
        for (auto& [event, handler] : tray.handlers) {
            Try([&] { frame.RemoveHandler(event, handler); });
        }
    }
    tray.handlers.clear();
    Try([&] {
        uint32_t index;
        if (tray.rim && tray.rimGrid.Children().IndexOf(tray.rim, index)) {
            tray.rimGrid.Children().RemoveAt(index);
        }
    });
    tray.rim = nullptr;
    tray.rimGrid = nullptr;
}

// Returns whether the taskbar in this window has the effects now.
bool Attach(HWND window) {
    auto known = std::find_if(g_trays.begin(), g_trays.end(), [&](const auto& tray) { return tray->window == window; });
    if (known != g_trays.end()) {
        auto frame = (*known)->frame.get();
        if (frame && Media::VisualTreeHelper::GetParent(frame)) {
            return true;
        }
        Detach(**known);
        g_trays.erase(known);
    }
    auto content = GetTaskbarContent(window);
    FrameworkElement frame{nullptr};
    if (content) {
        Walk(content, [&](const FrameworkElement& element) {
            if (!frame && winrt::get_class_name(element) == L"SystemTray.SystemTrayFrame") {
                frame = element;
            }
            return !frame;
        });
    }
    if (!frame) {
        return false;
    }
    auto tray = std::make_shared<Tray>();
    tray->window = window;
    tray->frame = frame;
    g_trays.push_back(tray);
    auto handle = [&](const RoutedEvent& event, bool inside) {
        IInspectable handler = MakeHandler(tray, inside);
        frame.AddHandler(event, handler, true);
        tray->handlers.emplace_back(event, handler);
    };
    bool complete = Try([&] {
        handle(UIElement::PointerMovedEvent(), true);
        handle(UIElement::PointerEnteredEvent(), true);
        handle(UIElement::PointerExitedEvent(), false);
        handle(UIElement::PointerCanceledEvent(), false);
        handle(UIElement::PointerCaptureLostEvent(), false);
        if (g_settings.hasRim) {
            AddRim(*tray, frame);
        }
    });
    if (!complete) {
        Detach(*tray);
        g_trays.pop_back();
        return false;
    }
    Wh_Log(L"Attached to %p", window);
    return true;
}

std::vector<HWND> GetTaskbars() {
    std::vector<HWND> windows;
    for (PCWSTR name : {L"Shell_TrayWnd", L"Shell_SecondaryTrayWnd"}) {
        HWND window = nullptr;
        while ((window = FindWindowExW(nullptr, window, name, nullptr))) {
            DWORD process = 0;
            GetWindowThreadProcessId(window, &process);
            if (process == GetCurrentProcessId()) {
                windows.push_back(window);
            }
        }
    }
    return windows;
}

DWORD WINAPI Watch(void*) {
    // Taskbars appear after Explorer has started and when monitors change.
    std::vector<HWND> done;
    for (int round = 0; WaitForSingleObject(g_stop, 2000) == WAIT_TIMEOUT; round++) {
        if (round % 15 == 0) {
            done.clear();
        }
        for (HWND window : GetTaskbars()) {
            if (std::find(done.begin(), done.end(), window) != done.end()) {
                continue;
            }
            bool attached = false;
            RunOnWindowThread(window, [&] { attached = Attach(window); });
            if (attached) {
                done.push_back(window);
            }
        }
    }
    return 0;
}

void Start() {
    ResetEvent(g_stop);
    g_thread = CreateThread(nullptr, 0, Watch, nullptr, 0, nullptr);
}

void Stop() {
    SetEvent(g_stop);
    if (g_thread) {
        WaitForSingleObject(g_thread, INFINITE);
        CloseHandle(g_thread);
        g_thread = nullptr;
    }
    // All taskbars of Explorer share one thread, so any of them will do.
    bool detached = false;
    for (int attempt = 0; !detached && attempt < 10; attempt++) {
        auto windows = GetTaskbars();
        if (windows.empty()) {
            break;
        }
        for (HWND window : windows) {
            RunOnWindowThread(window, [&] {
                for (auto& tray : g_trays) {
                    Detach(*tray);
                }
                g_trays.clear();
                detached = true;
            });
            if (detached) {
                break;
            }
        }
        if (!detached) {
            Sleep(100);
        }
    }
}

void LoadSettings() {
    g_settings.maxScale = std::clamp(Wh_GetIntSetting(L"maxScale"), 100, 200) / 100.0;
    g_settings.effectRadius = std::clamp(Wh_GetIntSetting(L"effectRadius"), 20, 500);
    g_settings.radius = std::clamp(Wh_GetIntSetting(L"radius"), 0, 40);
    PCWSTR rim = Wh_GetStringSetting(L"rim");
    unsigned a, r, g, b;
    g_settings.hasRim = swscanf(rim, L"#%2x%2x%2x%2x", &a, &r, &g, &b) == 4;
    if (g_settings.hasRim) {
        g_settings.rim = {(uint8_t)a, (uint8_t)r, (uint8_t)g, (uint8_t)b};
    }
    Wh_FreeStringSetting(rim);
}

BOOL Wh_ModInit() {
    LoadSettings();
    if (!FindSymbols()) {
        Wh_Log(L"This version of the taskbar is not supported");
        return FALSE;
    }
    g_stop = CreateEventW(nullptr, TRUE, FALSE, nullptr);
    return TRUE;
}

void Wh_ModAfterInit() {
    Start();
}

void Wh_ModBeforeUninit() {
    Stop();
}

void Wh_ModUninit() {
    CloseHandle(g_stop);
}

void Wh_ModSettingsChanged() {
    Stop();
    LoadSettings();
    Start();
}
