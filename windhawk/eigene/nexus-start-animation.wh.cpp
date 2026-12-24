// ==WindhawkMod==
// @id              nexus-start-animation
// @name            NEXUS Start Animation
// @description     Slows down the animations of the Start menu
// @version         1.0
// @author          NEXUS OS contributors
// @include         StartMenuExperienceHost.exe
// @compilerOptions -lole32 -loleaut32 -lruntimeobject
// @license         GPL-3.0-or-later
// ==/WindhawkMod==

// ==WindhawkModSettings==
/*
- percent: 160
  $name: Duration, percent of the original
*/
// ==/WindhawkModSettings==

// The Start menu moves and fades through composition key frame animations. All of
// them get their length from IKeyFrameAnimation::put_Duration, so only this one
// function is hooked. It needs no symbols and doesn't depend on the Windows build.

#include <windows.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.System.h>
#include <winrt/Windows.UI.Composition.h>

#include <atomic>
#include <vector>

namespace wuc = winrt::Windows::UI::Composition;

std::atomic<int> g_percent{100};

using PutDuration_t = HRESULT(STDMETHODCALLTYPE*)(void* self, int64_t duration);
constexpr int kMaxTargets = 8;
PutDuration_t g_original[kMaxTargets];

template <int N>
HRESULT STDMETHODCALLTYPE PutDuration_Hook(void* self, int64_t duration) {
    constexpr int64_t kSecond = 10'000'000;
    if (duration > 0 && duration <= kSecond) {
        duration = duration * g_percent / 100;
    }
    return g_original[N](self, duration);
}

constexpr PutDuration_t g_hooks[kMaxTargets] = {
    PutDuration_Hook<0>, PutDuration_Hook<1>, PutDuration_Hook<2>,
    PutDuration_Hook<3>, PutDuration_Hook<4>, PutDuration_Hook<5>,
    PutDuration_Hook<6>, PutDuration_Hook<7>,
};

void LoadSettings() {
    int percent = Wh_GetIntSetting(L"percent");
    g_percent = percent < 50 ? 50 : percent > 400 ? 400 : percent;
}

void HookCompositor() {
    // A compositor needs a dispatcher queue on its thread.
    struct Options {
        DWORD size;
        int threadType;
        int apartmentType;
    } options{sizeof(Options), 2 /*DQTYPE_THREAD_CURRENT*/, 0 /*DQTAT_COM_NONE*/};
    using Create_t = HRESULT(WINAPI*)(Options, void**);
    HMODULE module = LoadLibraryExW(L"CoreMessaging.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
    auto create = module ? (Create_t)GetProcAddress(module, "CreateDispatcherQueueController") : nullptr;
    winrt::Windows::System::DispatcherQueueController controller{nullptr};
    if (!create || FAILED(create(options, winrt::put_abi(controller)))) {
        Wh_Log(L"No dispatcher queue");
        return;
    }

    wuc::Compositor compositor;
    const wuc::KeyFrameAnimation animations[] = {
        compositor.CreateScalarKeyFrameAnimation(),
        compositor.CreateVector2KeyFrameAnimation(),
        compositor.CreateVector3KeyFrameAnimation(),
        compositor.CreateVector4KeyFrameAnimation(),
        compositor.CreateColorKeyFrameAnimation(),
        compositor.CreateQuaternionKeyFrameAnimation(),
    };

    // IInspectable takes six slots, then get/put DelayTime, get/put Duration.
    constexpr int kPutDuration = 9;
    std::vector<void*> targets;
    for (const auto& animation : animations) {
        auto specific = animation.as<wuc::IKeyFrameAnimation>();
        void* target = (*(void***)winrt::get_abi(specific))[kPutDuration];
        bool known = false;
        for (void* other : targets) {
            known = known || other == target;
        }
        if (!known && targets.size() < kMaxTargets) {
            targets.push_back(target);
        }
    }
    for (size_t i = 0; i < targets.size(); i++) {
        Wh_SetFunctionHook(targets[i], (void*)g_hooks[i], (void**)&g_original[i]);
    }
    Wh_ApplyHookOperations();
    Wh_Log(L"Hooked %d functions", (int)targets.size());
    compositor.Close();
}

DWORD WINAPI SetupThread(void*) {
    try {
        winrt::init_apartment(winrt::apartment_type::single_threaded);
        HookCompositor();
    } catch (const winrt::hresult_error& error) {
        Wh_Log(L"Error %08X", (unsigned)error.code());
    }
    return 0;
}

HANDLE g_thread;

BOOL Wh_ModInit() {
    LoadSettings();
    return TRUE;
}

void Wh_ModAfterInit() {
    g_thread = CreateThread(nullptr, 0, SetupThread, nullptr, 0, nullptr);
}

void Wh_ModBeforeUninit() {
    if (g_thread) {
        WaitForSingleObject(g_thread, 5000);
        CloseHandle(g_thread);
        g_thread = nullptr;
    }
}

void Wh_ModSettingsChanged() {
    LoadSettings();
}
