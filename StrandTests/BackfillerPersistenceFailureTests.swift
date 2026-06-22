import XCTest
@testable import Strand
import WhoopProtocol
import WhoopStore

/// #601 diagnostic guard: a local history-write failure must be visible in the strap log. The safety
/// behaviour already holds the trim ack so the strap can re-send; these tests pin the missing log lines.
@MainActor
final class BackfillerPersistenceFailureTests: XCTestCase {

    private enum StoreFailure: Error { case insert, cursor }

    private final class SpyStore: BackfillStoreWriting {
        var insertError: Error?
        var cursorError: Error?

        @discardableResult
        func insert(_ streams: Streams, deviceId: String) async throws
            -> (hr: Int, rr: Int, events: Int, battery: Int,
                spo2: Int, skinTemp: Int, resp: Int, gravity: Int) {
            if let insertError { throw insertError }
            return (streams.hr.count, streams.rr.count, streams.events.count, streams.battery.count,
                    streams.spo2.count, streams.skinTemp.count, streams.resp.count, streams.gravity.count)
        }

        func enqueueRawBatch(_ meta: RawBatchMeta, frames: [[UInt8]]) async throws {}
        func setCursor(_ name: String, _ value: Int) async throws {
            if let cursorError { throw cursorError }
        }
        func cursor(_ name: String) async throws -> Int? { nil }
    }

    private func le32(_ v: UInt32) -> [UInt8] {
        [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF), UInt8((v >> 16) & 0xFF), UInt8((v >> 24) & 0xFF)]
    }

    private func le16(_ v: UInt16) -> [UInt8] {
        [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF)]
    }

    /// A HISTORY_END frame with enough metadata bytes for both `classifyHistoricalMeta` and
    /// `Backfiller.endData`. Real hardware carries the extra four bytes after the trim cursor.
    private func historyEnd(trim: UInt32 = 1234) -> [UInt8] {
        let payload = le32(1_700_000_000) + le16(1000) + le32(0) + le32(trim) + le32(0)
        return frameFromPayload(payload, type: 49, seq: 0, cmd: 2)
    }

    private func ordinaryFrame() -> [UInt8] {
        frameFromPayload([0x01, 0x02, 0x03], type: 40, seq: 0, cmd: 0)
    }

    func testDecodedPersistFailureLogsAndHoldsAck() async {
        let store = SpyStore()
        store.insertError = StoreFailure.insert
        var logs: [String] = []
        var didAck = false

        let backfiller = Backfiller(
            store: store,
            deviceId: "test",
            ackTrim: { _, _ in didAck = true },
            log: { logs.append($0) },
            extract: { _, _, _, _, _ in Streams(hr: [HRSample(ts: 1_700_000_000, bpm: 64)]) }
        )

        backfiller.begin(family: .whoop4)
        await backfiller.ingest(ordinaryFrame())
        await backfiller.ingest(historyEnd(trim: 44))

        XCTAssertFalse(didAck, "decoded rows were not durable, so the trim must not be acked")
        XCTAssertTrue(logs.contains(Backfiller.persistenceFailureLine(stage: "decoded history persist", trim: 44)))
    }

    func testCursorPersistFailureLogsAndHoldsAck() async {
        let store = SpyStore()
        store.cursorError = StoreFailure.cursor
        var logs: [String] = []
        var didAck = false

        let backfiller = Backfiller(
            store: store,
            deviceId: "test",
            ackTrim: { _, _ in didAck = true },
            log: { logs.append($0) },
            extract: { _, _, _, _, _ in Streams(hr: [HRSample(ts: 1_700_000_000, bpm: 64)]) }
        )

        backfiller.begin(family: .whoop4)
        await backfiller.ingest(ordinaryFrame())
        await backfiller.ingest(historyEnd(trim: 55))

        XCTAssertFalse(didAck, "the durable cursor did not advance, so the trim must not be acked")
        XCTAssertTrue(logs.contains(Backfiller.persistenceFailureLine(stage: "strap trim cursor persist", trim: 55)))
    }

    func testPersistenceFailureLineNamesRetrySafety() {
        XCTAssertEqual(
            Backfiller.persistenceFailureLine(stage: "decoded history persist", trim: 99),
            "Backfill: decoded history persist failed (trim=99) - holding ack so the strap re-sends; check local storage permissions/free disk and share this strap log."
        )
    }
}
