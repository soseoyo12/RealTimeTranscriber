import Foundation
import CoreAudio

struct AudioDevice: Identifiable, Hashable {
    let id: AudioObjectID
    let name: String
}

enum AudioDeviceError: Error {
    case queryFailed
    case setFailed
}

enum AudioDeviceManager {
    private static let systemObject = AudioObjectID(kAudioObjectSystemObject)

    static func listInputDevices() -> [AudioDevice] {
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        var status = AudioObjectGetPropertyDataSize(systemObject, &propertyAddress, 0, nil, &dataSize)
        guard status == noErr else { return [] }
        let deviceCount = Int(dataSize) / MemoryLayout<AudioObjectID>.size
        var deviceIDs = [AudioObjectID](repeating: 0, count: deviceCount)
        status = AudioObjectGetPropertyData(systemObject, &propertyAddress, 0, nil, &dataSize, &deviceIDs)
        guard status == noErr else { return [] }

        var inputDevices: [AudioDevice] = []
        for deviceID in deviceIDs {
            // Check input stream configuration to ensure it has input channels
            var streamConfigAddress = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyStreamConfiguration,
                mScope: kAudioDevicePropertyScopeInput,
                mElement: kAudioObjectPropertyElementMain
            )
            var propSize: UInt32 = 0
            var status = AudioObjectGetPropertyDataSize(deviceID, &streamConfigAddress, 0, nil, &propSize)
            if status != noErr { continue }
            let rawPtr = UnsafeMutableRawPointer.allocate(byteCount: Int(propSize), alignment: MemoryLayout<AudioBufferList>.alignment)
            defer { rawPtr.deallocate() }
            status = AudioObjectGetPropertyData(deviceID, &streamConfigAddress, 0, nil, &propSize, rawPtr)
            if status != noErr { continue }
            let audioBufferList = UnsafeMutableAudioBufferListPointer(rawPtr.assumingMemoryBound(to: AudioBufferList.self))
            let channelCount = audioBufferList.reduce(0) { $0 + Int($1.mNumberChannels) }
            if channelCount <= 0 { continue }

            // Get device name
            var nameAddress = AudioObjectPropertyAddress(
                mSelector: kAudioObjectPropertyName,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            var cfName: CFString = "" as CFString
            var cfNameSize = UInt32(MemoryLayout<CFString>.size)
            status = AudioObjectGetPropertyData(deviceID, &nameAddress, 0, nil, &cfNameSize, &cfName)
            let name = (status == noErr) ? (cfName as String) : "Device \(deviceID)"
            inputDevices.append(AudioDevice(id: deviceID, name: name))
        }
        return inputDevices
    }

    static func getDefaultInputDeviceID() -> AudioObjectID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var deviceID = AudioObjectID(0)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(systemObject, &address, 0, nil, &size, &deviceID)
        return (status == noErr) ? deviceID : nil
    }

    static func setDefaultInputDevice(id: AudioObjectID) throws {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var newID = id
        let size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectSetPropertyData(systemObject, &address, 0, nil, size, &newID)
        if status != noErr { throw AudioDeviceError.setFailed }
    }
}
