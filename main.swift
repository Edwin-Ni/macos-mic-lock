// mic-lock: keeps the Mac's built-in microphone as the default input device.
//
// Sleeps until Core Audio reports a change. It never opens an audio stream,
// so it cannot hear anything and needs no microphone permission.

import CoreAudio
import Dispatch

let builtInMicUID = "BuiltInMicrophoneDevice"
let systemObject = AudioObjectID(kAudioObjectSystemObject)
let queue = DispatchQueue(label: "mic-lock")

// If another app keeps changing the input, correct it at most this often
// rather than spinning the CPU in a tug of war.
let minimumInterval: UInt64 = 500_000_000  // nanoseconds
var lastCorrection: UInt64 = 0
var retryPending = false

func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(
        mSelector: selector,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)
}

func defaultInput() -> AudioDeviceID? {
    var property = address(kAudioHardwarePropertyDefaultInputDevice)
    var device = AudioDeviceID(kAudioObjectUnknown)
    var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    let status = AudioObjectGetPropertyData(systemObject, &property, 0, nil, &size, &device)
    return status == noErr ? device : nil
}

/// Nil when the microphone is unavailable.
func builtInMic() -> AudioDeviceID? {
    var property = address(kAudioHardwarePropertyTranslateUIDToDevice)
    var uid = builtInMicUID as CFString
    var device = AudioDeviceID(kAudioObjectUnknown)
    var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    let status = withUnsafeMutablePointer(to: &uid) {
        AudioObjectGetPropertyData(
            systemObject, &property, UInt32(MemoryLayout<CFString>.size), $0, &size, &device)
    }
    return status == noErr && device != kAudioObjectUnknown ? device : nil
}

/// Always runs on `queue`.
func enforce() {
    guard let mic = builtInMic(), defaultInput() != mic else { return }

    let now = DispatchTime.now().uptimeNanoseconds
    if lastCorrection != 0, now - lastCorrection < minimumInterval {
        guard !retryPending else { return }
        retryPending = true
        queue.asyncAfter(deadline: .init(uptimeNanoseconds: lastCorrection + minimumInterval)) {
            retryPending = false
            enforce()
        }
        return
    }
    lastCorrection = now

    var property = address(kAudioHardwarePropertyDefaultInputDevice)
    var device = mic
    let status = AudioObjectSetPropertyData(
        systemObject, &property, 0, nil, UInt32(MemoryLayout<AudioDeviceID>.size), &device)
    print(status == noErr ? "Input set to built-in microphone" : "Could not set input: \(status)")
}

setvbuf(stdout, nil, _IOLBF, 0)

for selector in [
    kAudioHardwarePropertyDefaultInputDevice,  // the input was switched
    kAudioHardwarePropertyDevices,  // a device appeared or disappeared
    kAudioHardwarePropertyServiceRestarted,  // the audio system restarted
] {
    var property = address(selector)
    let status = AudioObjectAddPropertyListenerBlock(systemObject, &property, queue) { _, _ in
        enforce()
    }
    guard status == noErr else {
        print("Could not watch for audio changes: \(status)")
        exit(1)  // launchd restarts us
    }
}

queue.async { enforce() }
dispatchMain()
