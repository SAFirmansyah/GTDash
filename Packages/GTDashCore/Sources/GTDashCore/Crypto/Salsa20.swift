import Foundation

/// Defines the expected packet layout and determines the decryption XOR constant
public enum GT7PacketType {
    case standard      // Heartbeat 'A' or 'C'
    case motionB       // Heartbeat 'B'
    case motionTilde   // Heartbeat '~'
}

public struct GT7Salsa20 {
    // Fixed GT7 Cipher Key: "Simulator Interface Packet GT7 ver 0.0"
    private static let key: [UInt8] = Array("Simulator Interface Packet GT7 ver 0.0".utf8)
    
    /// Returns the specific XOR constant required to derive the nonce for a given packet type.
    /// See specification §2.3
    public static func xorConstant(for packetType: GT7PacketType) -> UInt32 {
        switch packetType {
        case .standard: return 0xDEADBEAF
        case .motionB: return 0xDEADBEEF
        case .motionTilde: return 0x55FABB4F
        }
    }
    
    /// Decrypts the raw GT7 telemetry payload using the Salsa20 stream cipher.
    /// - Parameters:
    ///   - data: The encrypted raw UDP bytes received from the PS5.
    ///   - packetType: The type of packet that was requested by the heartbeat (determines the IV derivation).
    /// - Returns: The decrypted payload, or nil if the data is malformed.
    public static func decrypt(data: Data, packetType: GT7PacketType = .standard) -> Data? {
        guard data.count > 0x44 else { return nil }
        
        let iv1 = data.withUnsafeBytes { $0.load(fromByteOffset: 0x40, as: UInt32.self) }
        let iv2 = iv1 ^ xorConstant(for: packetType)
        
        var nonce = [UInt8](repeating: 0, count: 8)
        withUnsafeBytes(of: iv2.littleEndian) { nonce.replaceSubrange(0..<4, with: $0) }
        withUnsafeBytes(of: iv1.littleEndian) { nonce.replaceSubrange(4..<8, with: $0) }
        
        return applySalsa20(data: data, key: key, nonce: nonce)
    }
    
    // MARK: - Salsa20 Core Implementation
    
    private static func applySalsa20(data: Data, key: [UInt8], nonce: [UInt8]) -> Data {
        guard key.count == 32, nonce.count == 8 else { return data }
        
        var outData = Data(count: data.count)
        var block = [UInt8](repeating: 0, count: 64)
        
        outData.withUnsafeMutableBytes { outPtr in
            data.withUnsafeBytes { inPtr in
                let inBytes = inPtr.bindMemory(to: UInt8.self).baseAddress!
                let outBytes = outPtr.bindMemory(to: UInt8.self).baseAddress!
                
                var counter: UInt64 = 0
                var i = 0
                
                while i < data.count {
                    salsa20Block(key: key, nonce: nonce, counter: counter, block: &block)
                    
                    let bytesToProcess = min(64, data.count - i)
                    for j in 0..<bytesToProcess {
                        outBytes[i + j] = inBytes[i + j] ^ block[j]
                    }
                    
                    counter += 1
                    i += 64
                }
            }
        }
        return outData
    }
    
    private static func salsa20Block(key: [UInt8], nonce: [UInt8], counter: UInt64, block: inout [UInt8]) {
        var state = [UInt32](repeating: 0, count: 16)
        
        // Constants "expand 32-byte k"
        state[0] = 0x61707865
        state[5] = 0x3320646e
        state[10] = 0x79622d32
        state[15] = 0x6b206574
        
        // Key
        key.withUnsafeBufferPointer { kPtr in
            let k = kPtr.baseAddress!.withMemoryRebound(to: UInt32.self, capacity: 8) { $0 }
            state[1] = k[0].littleEndian
            state[2] = k[1].littleEndian
            state[3] = k[2].littleEndian
            state[4] = k[3].littleEndian
            state[11] = k[4].littleEndian
            state[12] = k[5].littleEndian
            state[13] = k[6].littleEndian
            state[14] = k[7].littleEndian
        }
        
        // Nonce
        nonce.withUnsafeBufferPointer { nPtr in
            let n = nPtr.baseAddress!.withMemoryRebound(to: UInt32.self, capacity: 2) { $0 }
            state[6] = n[0].littleEndian
            state[7] = n[1].littleEndian
        }
        
        // Counter
        var c = counter
        withUnsafeBytes(of: &c) { cPtr in
            let c32 = cPtr.baseAddress!.withMemoryRebound(to: UInt32.self, capacity: 2) { $0 }
            state[8] = c32[0].littleEndian
            state[9] = c32[1].littleEndian
        }
        
        var x = state
        
        for _ in 0..<10 {
            // Column rounds
            x[ 4] ^= rotl(x[ 0] &+ x[12], 7);  x[ 8] ^= rotl(x[ 4] &+ x[ 0], 9)
            x[12] ^= rotl(x[ 8] &+ x[ 4], 13); x[ 0] ^= rotl(x[12] &+ x[ 8], 18)
            x[ 9] ^= rotl(x[ 5] &+ x[ 1], 7);  x[13] ^= rotl(x[ 9] &+ x[ 5], 9)
            x[ 1] ^= rotl(x[13] &+ x[ 9], 13); x[ 5] ^= rotl(x[ 1] &+ x[13], 18)
            x[14] ^= rotl(x[10] &+ x[ 6], 7);  x[ 2] ^= rotl(x[14] &+ x[10], 9)
            x[ 6] ^= rotl(x[ 2] &+ x[14], 13); x[10] ^= rotl(x[ 6] &+ x[ 2], 18)
            x[ 3] ^= rotl(x[15] &+ x[11], 7);  x[ 7] ^= rotl(x[ 3] &+ x[15], 9)
            x[11] ^= rotl(x[ 7] &+ x[ 3], 13); x[15] ^= rotl(x[11] &+ x[ 7], 18)
            
            // Diagonal rounds
            x[ 1] ^= rotl(x[ 0] &+ x[ 3], 7);  x[ 2] ^= rotl(x[ 1] &+ x[ 0], 9)
            x[ 3] ^= rotl(x[ 2] &+ x[ 1], 13); x[ 0] ^= rotl(x[ 3] &+ x[ 2], 18)
            x[ 6] ^= rotl(x[ 5] &+ x[ 4], 7);  x[ 7] ^= rotl(x[ 6] &+ x[ 5], 9)
            x[ 4] ^= rotl(x[ 7] &+ x[ 6], 13); x[ 5] ^= rotl(x[ 4] &+ x[ 7], 18)
            x[11] ^= rotl(x[10] &+ x[ 9], 7);  x[ 8] ^= rotl(x[11] &+ x[10], 9)
            x[ 9] ^= rotl(x[ 8] &+ x[11], 13); x[10] ^= rotl(x[ 9] &+ x[ 8], 18)
            x[12] ^= rotl(x[15] &+ x[14], 7);  x[13] ^= rotl(x[12] &+ x[15], 9)
            x[14] ^= rotl(x[13] &+ x[12], 13); x[15] ^= rotl(x[14] &+ x[13], 18)
        }
        
        for i in 0..<16 {
            state[i] = state[i] &+ x[i]
        }
        
        state.withUnsafeBufferPointer { statePtr in
            let stateBytes = UnsafeRawBufferPointer(statePtr).bindMemory(to: UInt8.self)
            for i in 0..<64 {
                block[i] = stateBytes[i]
            }
        }
    }
    
    @inline(__always)
    private static func rotl(_ value: UInt32, _ shift: UInt32) -> UInt32 {
        return (value << shift) | (value >> (32 - shift))
    }
}
