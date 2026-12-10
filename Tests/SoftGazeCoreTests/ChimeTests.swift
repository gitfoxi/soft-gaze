import Foundation
import Testing
@testable import SoftGazeCore

@Test func chimeIsSoft() {
    let wav = chimeWAV()
    #expect(String(decoding: wav.prefix(4), as: UTF8.self) == "RIFF")
    #expect(String(decoding: wav[8..<12], as: UTF8.self) == "WAVE")

    let bytes = [UInt8](wav.dropFirst(44))
    let samples = stride(from: 0, to: bytes.count - 1, by: 2).map {
        Double(Int16(bitPattern: UInt16(bytes[$0]) | UInt16(bytes[$0 + 1]) << 8)) / 32768
    }
    let seconds = Double(samples.count) / 44100
    #expect(seconds >= 1 && seconds <= 4)
    let peak = samples.map(abs).max() ?? 0
    #expect(peak > 0.05 && peak <= 0.2)
    #expect(abs(samples.first ?? 1) < 0.001)
    #expect(abs(samples.last ?? 1) < 0.001)
}
