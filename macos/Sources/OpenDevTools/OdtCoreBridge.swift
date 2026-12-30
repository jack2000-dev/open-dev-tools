import COdtCore
import Foundation

enum OdtBridgeError: LocalizedError {
    case encodingFailed
    case trap(code: Int32, message: String)
    case responseTooLarge(UInt64)
    case decodingFailed(String)

    var errorDescription: String? {
        switch self {
        case .encodingFailed: return "Failed to encode request for Blood core"
        case .trap(let code, let msg): return "Blood core trap (\(code)): \(msg)"
        case .responseTooLarge(let n): return "Blood core response exceeded 64 MB cap (\(n) bytes)"
        case .decodingFailed(let detail): return "Failed to decode Blood response: \(detail)"
        }
    }
}

final class OdtCoreBridge: @unchecked Sendable {
    static let shared = OdtCoreBridge()

    private let lock = NSLock()
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let maxAllocationBytes: UInt64 = 64 * 1024 * 1024

    private init() {}

    private func ensureThreadRegistered() {
        let key = "dev.opendevtools.blood.threadEntered"
        let dict = Thread.current.threadDictionary
        if dict[key] == nil {
            if odt_thread_enter() == 0 {
                dict[key] = true
            }
        }
    }

    private func callRaw(_ requestJSON: Data) throws -> Data {
        ensureThreadRegistered()

        if UInt64(requestJSON.count) > maxAllocationBytes {
            throw OdtBridgeError.responseTooLarge(UInt64(requestJSON.count))
        }
        var capacity = min(Int(maxAllocationBytes), max(65_536, requestJSON.count * 2))
        var dummyByte: UInt8 = 0

        for _ in 0..<2 {
            var outBuffer = Data(count: capacity)
            let required: UInt64 = requestJSON.withUnsafeBytes { reqPtr in
                let reqBase = reqPtr.bindMemory(to: UInt8.self).baseAddress
                return outBuffer.withUnsafeMutableBytes { outPtr in
                    let outBase = outPtr.bindMemory(to: UInt8.self).baseAddress
                    if requestJSON.isEmpty {
                        return withUnsafePointer(to: &dummyByte) { dp in
                            odt_eval(dp, 0, outBase, capacity)
                        }
                    }
                    return odt_eval(reqBase, requestJSON.count, outBase, capacity)
                }
            }

            let trapCode = odt_last_trap_code()
            if trapCode != 0 {
                let msg = odt_last_trap_msg().map { String(cString: $0) } ?? "unknown trap"
                throw OdtBridgeError.trap(code: trapCode, message: msg)
            }

            if required <= UInt64(capacity) {
                return outBuffer.prefix(Int(required))
            }
            if required > maxAllocationBytes {
                throw OdtBridgeError.responseTooLarge(required)
            }
            capacity = Int(required) + 64
        }

        throw OdtBridgeError.decodingFailed("Output buffer growth exceeded retry limit")
    }

    func eval<Req: Encodable, Res: Decodable>(_ request: Req, as type: Res.Type) throws -> Res {
        lock.lock()
        defer { lock.unlock() }

        let reqData: Data
        do {
            reqData = try encoder.encode(request)
        } catch {
            throw OdtBridgeError.encodingFailed
        }
        let respData = try callRaw(reqData)
        do {
            return try decoder.decode(Res.self, from: respData)
        } catch {
            #if DEBUG
            let preview = String(data: respData.prefix(240), encoding: .utf8) ?? "<binary>"
            throw OdtBridgeError.decodingFailed("\(error.localizedDescription) — \(preview)")
            #else
            throw OdtBridgeError.decodingFailed(error.localizedDescription)
            #endif
        }
    }
}
