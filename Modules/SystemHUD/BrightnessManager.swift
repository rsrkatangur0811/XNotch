import Foundation
import AppKit
import Combine
import IOKit
import IOKit.graphics

// Dynamically load DisplayServices framework for brightness
private let displayServicesGetBrightness: (@convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> CGError)? = {
    guard let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY) else { return nil }
    guard let sym = dlsym(handle, "DisplayServicesGetBrightness") else { return nil }
    return unsafeBitCast(sym, to: (@convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> CGError).self)
}()

@MainActor
final class BrightnessManager: ObservableObject {
    static let shared = BrightnessManager()

    @Published var brightness: Float = 0.5

    private var pollTimer: Timer?
    private var lastBrightness: Float = -1
    private let manualChangeThreshold: Float = 0.025

    private init() {
        updateBrightness()
        lastBrightness = brightness
        startPolling()
    }

    private func startPolling() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkForChange()
            }
        }
    }

    private func checkForChange() {
        let previousBrightness = lastBrightness
        updateBrightness()

        guard previousBrightness >= 0 else {
            lastBrightness = brightness
            return
        }

        let delta = abs(brightness - previousBrightness)
        lastBrightness = brightness

        if delta >= manualChangeThreshold {
            AppState.shared.showCompactHUD(.brightness)
        }
    }

    private func updateBrightness() {
        // Primary: DisplayServices private framework (works on all notch Macs)
        if let getBrightness = displayServicesGetBrightness {
            var level: Float = 0
            let err = getBrightness(CGMainDisplayID(), &level)
            if err == .success {
                brightness = max(0, min(1, level))
                return
            }
        }

        // Fallback: IOKit IODisplayConnect
        var iterator: io_iterator_t = 0
        let result = IOServiceGetMatchingServices(
            kIOMainPortDefault,
            IOServiceMatching("IODisplayConnect"),
            &iterator
        )
        guard result == kIOReturnSuccess else { return }

        var service = IOIteratorNext(iterator)
        while service != 0 {
            var brightnessVal: Float = 0
            let ioErr = IODisplayGetFloatParameter(
                service, 0,
                kIODisplayBrightnessKey as CFString,
                &brightnessVal
            )
            if ioErr == kIOReturnSuccess {
                brightness = max(0, min(1, brightnessVal))
            }
            IOObjectRelease(service)
            service = IOIteratorNext(iterator)
        }
        IOObjectRelease(iterator)
    }

    // MARK: - Helpers

    var brightnessIconName: String {
        if brightness < 0.01 {
            return "sun.min"
        } else if brightness < 0.35 {
            return "sun.min.fill"
        } else if brightness < 0.7 {
            return "sun.max"
        } else {
            return "sun.max.fill"
        }
    }

    var brightnessPercentage: Int {
        Int(brightness * 100)
    }

    deinit {
        pollTimer?.invalidate()
    }
}
