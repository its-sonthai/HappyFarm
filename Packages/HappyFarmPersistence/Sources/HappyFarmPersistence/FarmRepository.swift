import Foundation
import HappyFarmCore

public struct FarmSaveEnvelope: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let savedAt: Date
    public let payload: Data
    public let checksum: UInt64

    public init(schemaVersion: Int, savedAt: Date, payload: Data, checksum: UInt64) {
        self.schemaVersion = schemaVersion
        self.savedAt = savedAt
        self.payload = payload
        self.checksum = checksum
    }

    public static func encode(state: FarmState, at date: Date) throws -> FarmSaveEnvelope {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(state)
        return FarmSaveEnvelope(
            schemaVersion: state.schemaVersion,
            savedAt: date,
            payload: data,
            checksum: fnv1a64(data)
        )
    }

    public func decodeState() throws -> FarmState {
        try FarmStateMigrator.decodeAndMigrate(envelope: self)
    }

    public var checksumHex: String {
        String(format: "%016llx", checksum)
    }

    public static func checksum(fromHex hex: String) -> UInt64? {
        UInt64(hex, radix: 16)
    }

    public static func fnv1a64(_ data: Data) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in data {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return hash
    }
}

public enum FarmStateMigrator {
    public static func decodeAndMigrate(envelope: FarmSaveEnvelope) throws -> FarmState {
        guard FarmSaveEnvelope.fnv1a64(envelope.payload) == envelope.checksum else {
            throw FarmPersistenceError.checksumMismatch
        }
        guard envelope.schemaVersion >= 1, envelope.schemaVersion <= FarmState.currentSchemaVersion else {
            throw FarmPersistenceError.unsupportedSchemaVersion(envelope.schemaVersion)
        }

        let decoder = JSONDecoder()
        decoder.dateEncodingStrategy = .iso8601
        var state = try decoder.decode(FarmState.self, from: envelope.payload)

        // Forward schema migrations will be applied sequentially here as schemaVersion grows.
        if state.schemaVersion < FarmState.currentSchemaVersion {
            state.schemaVersion = FarmState.currentSchemaVersion
        }
        return state
    }
}

public enum FarmPersistenceError: Error, Equatable, Sendable {
    case checksumMismatch
    case corruptedArchive
    case unsupportedSchemaVersion(Int)
    case ioFailure(String)
}

public protocol FarmRepository: Sendable {
    func load() throws -> FarmState?
    func save(_ state: FarmState, at date: Date) throws
    func reset() throws
}

public final class InMemoryFarmRepository: FarmRepository, @unchecked Sendable {
    private let lock = NSLock()
    private var primarySlot: FarmSaveEnvelope?
    private var backupSlot: FarmSaveEnvelope?

    public init() {}

    public func load() throws -> FarmState? {
        lock.lock()
        defer { lock.unlock() }

        if let primary = primarySlot {
            if let decoded = try? primary.decodeState() {
                return decoded
            }
        }
        if let backup = backupSlot {
            return try backup.decodeState()
        }
        if primarySlot != nil {
            throw FarmPersistenceError.corruptedArchive
        }
        return nil
    }

    public func save(_ state: FarmState, at date: Date) throws {
        let envelope = try FarmSaveEnvelope.encode(state: state, at: date)
        lock.lock()
        defer { lock.unlock() }
        backupSlot = primarySlot
        primarySlot = envelope
    }

    public func reset() throws {
        lock.lock()
        defer { lock.unlock() }
        primarySlot = nil
        backupSlot = nil
    }
}
