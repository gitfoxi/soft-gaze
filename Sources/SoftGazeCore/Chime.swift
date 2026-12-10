import Foundation

/// The nudge's sound: two soft tones, a fifth apart, as a WAV file. 16-bit mono, 44.1 kHz.
public func chimeWAV() -> Data {
    let rate = 44100.0, length = 3.0
    let tones = [(pitch: 392.0, start: 0.0), (pitch: 587.33, start: 0.35)]
    let count = Int(rate * length)
    var samples = Data(capacity: count * 2)
    for index in 0..<count {
        let time = Double(index) / rate
        var value = 0.0
        for tone in tones where time >= tone.start {
            let t = time - tone.start
            let attack = 1 - exp(-t / 0.08)  // no click at the start
            value += 0.09 * attack * exp(-t / 0.7) * sin(2 * .pi * tone.pitch * t)
        }
        value *= min(1, (length - time) / 0.5)  // fades to silence at the end
        withUnsafeBytes(of: Int16(value * 32767).littleEndian) { samples.append(contentsOf: $0) }
    }

    func bytes<T: FixedWidthInteger>(_ value: T) -> Data { withUnsafeBytes(of: value.littleEndian) { Data($0) } }
    var wav = Data("RIFF".utf8) + bytes(UInt32(36 + samples.count)) + Data("WAVEfmt ".utf8)
    wav += bytes(UInt32(16)) + bytes(UInt16(1)) + bytes(UInt16(1))  // plain samples, one channel
    wav += bytes(UInt32(rate)) + bytes(UInt32(rate) * 2) + bytes(UInt16(2)) + bytes(UInt16(16))
    wav += Data("data".utf8) + bytes(UInt32(samples.count)) + samples
    return wav
}
