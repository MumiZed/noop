import XCTest
import GRDB
@testable import WhoopStore

final class DeviceRegistryStoreTests: XCTestCase {
    private func makeDB() throws -> DatabaseQueue {
        let dbq = try DatabaseQueue()
        try WhoopStore.makeMigrator().migrate(dbq)   // applies through v15, seeds 'my-whoop' active
        return dbq
    }

    func testSeededWhoopIsActive() throws {
        let store = DeviceRegistryStore(dbQueue: try makeDB())
        let devices = try store.all()
        XCTAssertEqual(devices.count, 1)
        XCTAssertEqual(devices.first?.id, "my-whoop")
        XCTAssertEqual(try store.activeDeviceId(), "my-whoop")
    }

    func testSetActiveEnforcesSingleActive() throws {
        let store = DeviceRegistryStore(dbQueue: try makeDB())
        try store.add(PairedDevice(id: "polar-1", brand: "Polar", model: "H10", sourceKind: .liveBLE,
                                   capabilities: [.hr, .hrv], status: .paired, addedAt: 1, lastSeenAt: 1))
        try store.setActive("polar-1")
        XCTAssertEqual(try store.activeDeviceId(), "polar-1")
        let statuses = Dictionary(uniqueKeysWithValues: try store.all().map { ($0.id, $0.status) })
        XCTAssertEqual(statuses["polar-1"], .active)
        XCTAssertEqual(statuses["my-whoop"], .paired)   // the previously-active device was demoted
        XCTAssertEqual(try store.all().filter { $0.status == .active }.count, 1)  // I1
    }

    func testArchiveKeepsRowAndClearsActive() throws {
        let store = DeviceRegistryStore(dbQueue: try makeDB())
        try store.archive("my-whoop")
        XCTAssertEqual(try store.all().first?.status, .archived)   // I4: row kept
        XCTAssertNil(try store.activeDeviceId())
    }

    func testSeededWhoopHasNilPeripheralId() throws {
        // v16 applies cleanly: the seeded my-whoop row exists with peripheralId nil (it connects to
        // "any WHOOP" today; it adopts its peripheral id later).
        let store = DeviceRegistryStore(dbQueue: try makeDB())
        let seeded = try store.all().first
        XCTAssertEqual(seeded?.id, "my-whoop")
        XCTAssertNil(seeded?.peripheralId)
    }

    func testPeripheralIdRoundTripsThroughAddAndAll() throws {
        let store = DeviceRegistryStore(dbQueue: try makeDB())
        let pid = "8E1A2B3C-4D5E-6F70-8192-A3B4C5D6E7F8"
        try store.add(PairedDevice(id: "whoop-\(pid)", brand: "WHOOP", model: "WHOOP 5.0",
                                   peripheralId: pid, sourceKind: .liveBLE,
                                   capabilities: [.hr, .hrv], status: .paired, addedAt: 10, lastSeenAt: 10))
        let fetched = try store.all().first { $0.id == "whoop-\(pid)" }
        XCTAssertEqual(fetched?.peripheralId, pid)
    }

    func testSetPeripheralIdUpdatesIt() throws {
        let store = DeviceRegistryStore(dbQueue: try makeDB())
        XCTAssertNil(try store.all().first { $0.id == "my-whoop" }?.peripheralId)
        let pid = "11111111-2222-3333-4444-555555555555"
        try store.setPeripheralId("my-whoop", peripheralId: pid)
        XCTAssertEqual(try store.all().first { $0.id == "my-whoop" }?.peripheralId, pid)
        // passing nil un-adopts it
        try store.setPeripheralId("my-whoop", peripheralId: nil)
        XCTAssertNil(try store.all().first { $0.id == "my-whoop" }?.peripheralId)
    }

    func testDeviceForPeripheralIdFindsIt() throws {
        let store = DeviceRegistryStore(dbQueue: try makeDB())
        let pid = "ABCDEF01-2345-6789-ABCD-EF0123456789"
        XCTAssertNil(try store.device(forPeripheralId: pid))   // none adopted yet
        try store.setPeripheralId("my-whoop", peripheralId: pid)
        XCTAssertEqual(try store.device(forPeripheralId: pid)?.id, "my-whoop")
        XCTAssertNil(try store.device(forPeripheralId: "no-such-peripheral"))
    }

    func testDayOwnershipUpsertAndRead() throws {
        let store = DeviceRegistryStore(dbQueue: try makeDB())
        try store.setDayOwner(day: "2026-06-15", deviceId: "my-whoop", locked: true)
        XCTAssertEqual(try store.dayOwner("2026-06-15")?.deviceId, "my-whoop")
        XCTAssertEqual(try store.dayOwner("2026-06-15")?.locked, true)
        XCTAssertNil(try store.dayOwner("2000-01-01"))
        // upsert: re-writing the same day replaces the owner + locked flag (no duplicate row)
        try store.setDayOwner(day: "2026-06-15", deviceId: "polar-1", locked: false)
        XCTAssertEqual(try store.dayOwner("2026-06-15")?.deviceId, "polar-1")
        XCTAssertEqual(try store.dayOwner("2026-06-15")?.locked, false)
    }

    func testDeleteAllDataRemovesOnlySelectedImportSource() throws {
        let dbq = try makeDB()
        let store = DeviceRegistryStore(dbQueue: dbq)
        try dbq.write { db in
            try db.execute(sql: "INSERT INTO dailyMetric (deviceId, day, steps) VALUES (?, ?, ?)",
                           arguments: ["apple-health", "2026-06-20", 9000])
            try db.execute(sql: "INSERT INTO dailyMetric (deviceId, day, steps) VALUES (?, ?, ?)",
                           arguments: ["my-whoop", "2026-06-20", 1200])
            try db.execute(sql: "INSERT INTO appleDaily (deviceId, day, steps) VALUES (?, ?, ?)",
                           arguments: ["apple-health", "2026-06-20", 9000])
            try db.execute(sql: "INSERT INTO appleDaily (deviceId, day, steps) VALUES (?, ?, ?)",
                           arguments: ["my-whoop", "2026-06-20", 1200])
            try db.execute(sql: "INSERT INTO metricSeries (deviceId, day, key, value) VALUES (?, ?, ?, ?)",
                           arguments: ["apple-health", "2026-06-20", "steps", 9000.0])
            try db.execute(sql: "INSERT INTO metricSeries (deviceId, day, key, value) VALUES (?, ?, ?, ?)",
                           arguments: ["my-whoop", "2026-06-20", "steps", 1200.0])
            try db.execute(sql: """
                INSERT INTO workout (deviceId, startTs, endTs, sport, source, durationS)
                VALUES (?, ?, ?, ?, ?, ?)
                """, arguments: ["apple-health", 1_782_000_000, 1_782_003_600, "Walking", "apple-health", 3600.0])
            try db.execute(sql: """
                INSERT INTO workout (deviceId, startTs, endTs, sport, source, durationS)
                VALUES (?, ?, ?, ?, ?, ?)
                """, arguments: ["my-whoop", 1_782_010_000, 1_782_013_600, "Running", "whoop", 3600.0])
            try db.execute(sql: "INSERT INTO dayOwnership (day, deviceId, locked) VALUES (?, ?, ?)",
                           arguments: ["2026-06-20", "apple-health", 1])
            try db.execute(sql: "INSERT INTO dayOwnership (day, deviceId, locked) VALUES (?, ?, ?)",
                           arguments: ["2026-06-21", "my-whoop", 1])
        }

        try store.deleteAllData(deviceId: "apple-health")

        try dbq.read { db in
            XCTAssertEqual(try count(db, "dailyMetric", deviceId: "apple-health"), 0)
            XCTAssertEqual(try count(db, "appleDaily", deviceId: "apple-health"), 0)
            XCTAssertEqual(try count(db, "metricSeries", deviceId: "apple-health"), 0)
            XCTAssertEqual(try count(db, "workout", deviceId: "apple-health"), 0)
            XCTAssertEqual(try count(db, "dayOwnership", deviceId: "apple-health"), 0)
            XCTAssertEqual(try count(db, "dailyMetric", deviceId: "my-whoop"), 1)
            XCTAssertEqual(try count(db, "appleDaily", deviceId: "my-whoop"), 1)
            XCTAssertEqual(try count(db, "metricSeries", deviceId: "my-whoop"), 1)
            XCTAssertEqual(try count(db, "workout", deviceId: "my-whoop"), 1)
            XCTAssertEqual(try count(db, "dayOwnership", deviceId: "my-whoop"), 1)
        }
    }

    private func count(_ db: Database, _ table: String, deviceId: String) throws -> Int {
        try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \(table) WHERE deviceId = ?", arguments: [deviceId]) ?? 0
    }
}
