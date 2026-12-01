#ifndef TWORIVO_SINGLE_INSTANCE_H_
#define TWORIVO_SINGLE_INSTANCE_H_
#include <windows.h>

// Lock the Windows session before Flutter or its plugins open the vault.
class TworivoSingleInstance {
 public:
  TworivoSingleInstance() = default;
  TworivoSingleInstance(const TworivoSingleInstance&) = delete;
  TworivoSingleInstance& operator=(const TworivoSingleInstance&) = delete;
  ~TworivoSingleInstance() {
    if (owns_) ReleaseMutex(mutex_);
    if (mutex_) CloseHandle(mutex_);
  }
  bool AcquireOrActivate() {
    mutex_ = CreateMutexW(nullptr, FALSE,
        L"Local\\Tworivo.SingleInstance.E3801CB4-77DA-4DD9-9615-E923C11161CA");
    if (!mutex_) {
      MessageBoxW(nullptr, L"Tworivo could not check whether it is already running.",
          L"Tworivo", MB_OK | MB_ICONERROR);
      return false;
    }
    for (int i = 0; i < 120; ++i) {
      const DWORD result = WaitForSingleObject(mutex_, 0);
      if (result == WAIT_OBJECT_0 || result == WAIT_ABANDONED) {
        owns_ = true;
        return true;
      }
      if (result != WAIT_TIMEOUT) return false;
      HWND existing = FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"Tworivo");
      if (existing) {
        DWORD pid = 0;
        GetWindowThreadProcessId(existing, &pid);
        if (pid && pid != GetCurrentProcessId()) {
          AllowSetForegroundWindow(pid);
          ShowWindowAsync(existing, IsIconic(existing) ? SW_RESTORE : SW_SHOW);
          if (!SetForegroundWindow(existing)) {
            FLASHWINFO info = {sizeof(FLASHWINFO), existing,
                               FLASHW_TRAY | FLASHW_TIMERNOFG, 3, 0};
            FlashWindowEx(&info);
          }
          return false;
        }
      }
      Sleep(100);
    }
    return false;
  }
 private:
  HANDLE mutex_ = nullptr;
  bool owns_ = false;
};
#endif
