import Foundation
import HappyFarmCore

#if canImport(SwiftData)
import SwiftData

@Model
public final class FarmSaveRecord {
    public var slot: String
    public var schemaVersion: Int
    public var savedAt: Date
    public var payload: Data
    public var checksumHex: String

    public init(
        slot: String,
        schemaVersion: Int,
        savedAt: Date,
        payload: Data,
        checksumHex: String
    ) {
        self.slot = slot
        self.schemaVersion = schemaVersion
        self.savedAt = savedAt
        self.payload = payload
        self.checksumHex = checksumHex
    }

    func toEnvelope() throws -> FarmSaveEnvelope {
        guard let checksum = FarmSaveEnvelope.checksum(fromHex: checksumHex) else {
            throw FarmPersistenceError.checksumMismatch
        }
        return FarmSaveEnvelope(
            schemaVersion: schemaVersion,
            savedAt: savedAt,
            payload: payload,
            checksum: checksum
        )
    }
}

/// Production SwiftData persistence layer with dual-slot (primary + backup) FNV-1a checksum protection.
/// On every save, the previous valid primary record is rotated into the backup slot before overwriting primary.
/// On load, if the primary slot fails checksum verification or JSON decoding, the backup slot is transparently restored.
public final class SwiftDataFarmRepository: FarmRepository, @unchecked Sendable {
    private enum SlotName {
        static let primary = "primary"
        static let backup = "backup"
    }

    private let lock = NSLock()
    private let container: ModelContainer

    public init(inMemory: Bool = false) throws {
        let schema = Schema([FarmSaveRecord.self])
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: .none
        )
        self.container = try ModelContainer(for: schema, configurations: [config])
    }

    public init(storeURL: URL) throws {
        let schema = Schema([FarmSaveRecord.self])
        let config = ModelConfiguration(
            schema: schema,
            url: storeURL,
            cloudKitDatabase: .none
        )
        self.container = try ModelContainer(for: schema, configurations: [config])
    }

    public func load() throws -> FarmState? {
        lock.lock()
        defer { lock.unlock() }

        let context = ModelContext(container)
        let primaryRecord = try fetchRecord(slot: SlotName.primary, in: context)
        let backupRecord = try fetchRecord(slot: SlotName.backup, in: context)

        if primaryRecord == nil && backupRecord == nil {
            return nil
        }

        if let primaryRecord {
            if let envelope = try? primaryRecord.toEnvelope(),
               let decoded = try? envelope.decodeState() {
                return decoded
            }
        }

        if let backupRecord {
            let backupEnvelope = try backupRecord.toEnvelope()
            let recoveredState = try backupEnvelope.decodeState()

            // Self-heal the corrupted primary slot from the verified backup envelope
            upsert(slot: SlotName.primary, envelope: backupEnvelope, in: context)
            try? context.save()
            return recoveredState
        }

        throw FarmPersistenceError.corruptedArchive
    }

    public func save(_ state: FarmState, at date: Date) throws {
        let envelope = try FarmSaveEnvelope.encode(state: state, at: date)

        lock.lock()
        defer { lock.unlock() }

        let context = ModelContext(container)

        // Promote the current primary record into the backup slot if it is intact
        if let existingPrimary = try fetchRecord(slot: SlotName.primary, in: context),
           let existingEnvelope = try? existingPrimary.toEnvelope(),
           (try? existingEnvelope.decodeState()) != nil {
            upsert(slot: SlotName.backup, envelope: existingEnvelope, in: context)
        }

        upsert(slot: SlotName.primary, envelope: envelope, in: context)
        try context.save()
    }

    public func reset() throws {
        lock.lock()
        defer { lock.unlock() }

        let context = ModelContext(container)
        let records = try context.fetch(FetchDescriptor<FarmSaveRecord>())
        for record in records {
            context.delete(record)
        }
        try context.save()
    }

    // MARK: - Internal Test & Diagnostic Helpers

    internal func corruptPrimaryPayloadForTesting() throws {
        lock.lock()
        defer { lock.unlock() }

        let context = ModelContext(container)
        if let primary = try fetchRecord(slot: SlotName.primary, in: context) {
            primary.payload = Data("corrupted-json-payload".utf8)
            try context.save()
        }
    }

    internal func corruptPrimaryChecksumForTesting() throws {
        lock.lock()
        defer { lock.unlock() }

        let context = ModelContext(container)
        if let primary = try fetchRecord(slot: SlotName.primary, in: context) {
            primary.checksumHex = "0000000000000000"
            try context.save()
        }
    }

    // MARK: - Private SwiftData Queries

    private func fetchRecord(slot: String, in context: ModelContext) throws -> FarmSaveRecord? {
        let targetSlot = slot
        let descriptor = FetchDescriptor<FarmSaveRecord>(
            predicate: #Predicate<FarmSaveRecord> { record in
                record.slot == targetSlot
            }
        )
        return try context.fetch(descriptor).first
    }

    private func upsert(slot: String, envelope: FarmSaveEnvelope, in context: ModelContext) {
        if let existing = try? fetchRecord(slot: slot, in: context) {
            existing.schemaVersion = envelope.schemaVersion
            existing.savedAt = envelope.savedAt
            existing.payload = envelope.payload
            existing.checksumHex = envelope.checksumHex
        } else {
            let record = FarmSaveRecord(
                slot: slot,
                schemaVersion: envelope.schemaVersion,
                savedAt: envelope.savedAt,
                payload: envelope.payload,
                checksumHex: envelope.checksumHex
            )
            context.insert(record)
        }
    }
}
#endif
