import AudioToolbox
import AVFoundation
import CoreAudio

/// Input only. Select the queue's device, never the system or Logic device.
public final class CoreInputDriver: AudioInputDriver {
    public init() {}
    public static let clientFormat = AudioStreamBasicDescription(
        mSampleRate: 48000, mFormatID: kAudioFormatLinearPCM,
        mFormatFlags: kAudioFormatFlagsNativeFloatPacked, mBytesPerPacket: 128,
        mFramesPerPacket: 1, mBytesPerFrame: 128, mChannelsPerFrame: 32,
        mBitsPerChannel: 32, mReserved: 0)

    public func authorize(_ completion: @escaping (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .audio, completionHandler: completion)
    }

    // The first stream alone can be only one stereo pair. Validate the complete
    // input AudioBufferList before using its variable-length buffer array.
    public static func inputChannelCount(in bytes: UnsafeRawBufferPointer) -> Int? {
        let stride = MemoryLayout<AudioBuffer>.stride
        let header = MemoryLayout<AudioBufferList>.size - stride
        guard bytes.count >= MemoryLayout<AudioBufferList>.size else { return nil }
        let count = Int(bytes.loadUnaligned(as: UInt32.self))
        guard count > 0, bytes.count == header + count * stride else { return nil }
        var total: UInt32 = 0
        for index in 0..<count {
            let channels = bytes.loadUnaligned(fromByteOffset: header + index * stride,
                                               as: AudioBuffer.self).mNumberChannels
            guard channels > 0, channels <= UInt32.max - total else { return nil }
            total += channels
        }
        return Int(total)
    }

    private static func inputChannels(_ id: AudioDeviceID) -> Int? {
        var key = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration,
                                             mScope: kAudioDevicePropertyScopeInput, mElement: 0)
        var size: UInt32 = 0
        // Even 32 discrete mono streams need no more space than this.
        let maxSize = MemoryLayout<AudioBufferList>.size + (MeterWindow.trackCount - 1) * MemoryLayout<AudioBuffer>.stride
        guard AudioObjectGetPropertyDataSize(id, &key, 0, nil, &size) == noErr,
              (MemoryLayout<AudioBufferList>.size...maxSize).contains(Int(size)) else { return nil }
        return withUnsafeTemporaryAllocation(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment) { raw in
            guard let base = raw.baseAddress,
                  AudioObjectGetPropertyData(id, &key, 0, nil, &size, base) == noErr,
                  Int(size) == raw.count else { return nil }
            return inputChannelCount(in: UnsafeRawBufferPointer(raw))
        }
    }

    public func devices() -> [QuAudioDevice] {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
        var bytes: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &bytes) == noErr,
              bytes > 0 else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(bytes)/MemoryLayout<AudioDeviceID>.stride)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &bytes, &ids) == noErr else { return [] }
        return ids.compactMap { id in
            func string(_ selector: AudioObjectPropertySelector) -> String? {
                var key = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
                var value: Unmanaged<CFString>?
                var size = UInt32(MemoryLayout.size(ofValue: value))
                guard AudioObjectGetPropertyData(id, &key, 0, nil, &size, &value) == noErr else { return nil }
                return value?.takeRetainedValue() as String?
            }
            guard let uid = string(kAudioDevicePropertyDeviceUID),
                  let name = string(kAudioObjectPropertyName),
                  QuAudioDevice.matches(name, uid: uid) else { return nil }
            var key = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyTransportType,
                mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
            var kind: UInt32 = 0
            var size = UInt32(MemoryLayout.size(ofValue: kind))
            guard AudioObjectGetPropertyData(id, &key, 0, nil, &size, &kind) == noErr,
                  kind == kAudioDeviceTransportTypeUSB else { return nil }
            var rate: Float64 = 0
            size = UInt32(MemoryLayout.size(ofValue: rate))
            key.mSelector = kAudioDevicePropertyNominalSampleRate
            guard AudioObjectGetPropertyData(id, &key, 0, nil, &size, &rate) == noErr,
                  size == MemoryLayout.size(ofValue: rate),
                  let channels = Self.inputChannels(id) else { return nil }
            return QuAudioDevice(uid: uid, name: name, channels: channels, sampleRate: rate, isUSB: true)
        }
    }

    public func open(_ input: QuAudioDevice, window: MeterWindow) throws -> AudioInputStream {
        guard devices().contains(input) else { throw CaptureError.missing }
        var fmt = Self.clientFormat
        var queue: AudioQueueRef?
        let callbackQueue = DispatchQueue(label: "QuAudio.Input", qos: .userInitiated)
        try check(AudioQueueNewInputWithDispatchQueue(&queue, &fmt, 0, callbackQueue) { q, buffer, _, _, _ in
            let count = Int(buffer.pointee.mAudioDataByteSize) / MemoryLayout<Float>.size
            let ptr = buffer.pointee.mAudioData.assumingMemoryBound(to: Float.self)
            window.append(interleaved: UnsafeBufferPointer(start: ptr, count: count))
            AudioQueueEnqueueBuffer(q, buffer, 0, nil)
        })
        guard let queue else { throw CaptureError.missing }
        do {
            let uid = input.uid as CFString
            var selection = Unmanaged.passUnretained(uid)
            var size = UInt32(MemoryLayout.size(ofValue: selection))
            try withExtendedLifetime(uid) {
                try check(AudioQueueSetProperty(queue, kAudioQueueProperty_CurrentDevice, &selection, size))
            }
            var confirmed: Unmanaged<CFString>?
            try check(AudioQueueGetProperty(queue, kAudioQueueProperty_CurrentDevice, &confirmed, &size))
            guard let bound = confirmed?.takeRetainedValue(), bound as String == input.uid else {
                throw CaptureError.missing
            }
            for _ in 0..<4 {
                var buffer: AudioQueueBufferRef?
                try check(AudioQueueAllocateBuffer(queue, 512 * fmt.mBytesPerFrame, &buffer))
                guard let buffer else { throw CaptureError.missing }
                try check(AudioQueueEnqueueBuffer(queue, buffer, 0, nil))
            }
            try check(AudioQueueStart(queue, nil))
            return QueueStream(queue)
        } catch {
            AudioQueueDispose(queue, true)
            throw error
        }
    }
}

private func check(_ code: OSStatus) throws {
    if code != noErr { throw CaptureError.audio(code) }
}
private enum CaptureError: LocalizedError {
    case missing, audio(OSStatus)
    var errorDescription: String? {
        switch self {
        case .missing: return "Could not verify selected Qu-32."
        case .audio(let code): return "Core Audio error \(code)."
        }
    }
}
private final class QueueStream: AudioInputStream {
    private var queue: AudioQueueRef?
    init(_ queue: AudioQueueRef) { self.queue = queue }
    func close() {
        guard let queue else { return }
        self.queue = nil
        AudioQueueStop(queue, true)
        AudioQueueDispose(queue, true)
    }
    deinit { close() }
}
