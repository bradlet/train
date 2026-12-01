//
//  CSVTableTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - CSVTable

struct CSVTableTests {

    @Test func headerFindsColumnsByNormalizedName() {
        let header = CSVTable.Header([" Date ", "Perceived Exertion", "NAME", "date"])
        #expect(header.contains("date"))
        #expect(header.contains("perceived_exertion"))
        #expect(header.index(of: ["missing", "name"]) == 2, "falls through to an alias")
        #expect(header.index(of: ["date"]) == 0, "the first occurrence wins")
        #expect(header.value(["name"], in: ["1/1/2026", "", "Run"]) == "Run")
        #expect(header.value(["name"], in: ["1/1/2026"]) == "", "short row reads blank")
        #expect(header.value(["nope"], in: ["x"]) == nil, "absent column reads nil")
    }

    @Test func tokenizeHandlesQuotesNewlinesAndBOM() {
        let records = CSVTable.tokenize("\u{FEFF}a,b\n\"x, y\",\"say \"\"hi\"\"\nthere\"\n")
        #expect(records.count == 2)
        #expect(records[0].fields == ["a", "b"])
        #expect(records[1].fields == ["x, y", "say \"hi\"\nthere"])
        #expect(records[1].startLine == 2)
    }

    @Test func escapeAndDocumentRoundTrip() {
        #expect(CSVTable.escape("plain") == "plain")
        #expect(CSVTable.escape("a,b") == "\"a,b\"")
        #expect(CSVTable.escape("q\"") == "\"q\"\"\"")
        let doc = CSVTable.document([["h1", "h2"], ["a,b", "c"]])
        #expect(doc == "h1,h2\n\"a,b\",c\n")
        #expect(CSVTable.tokenize(doc).map(\.fields) == [["h1", "h2"], ["a,b", "c"]])
    }

    @Test func blankRecordIsDetected() {
        #expect(CSVTable.Record(fields: [" "], startLine: 1).isBlank)
        #expect(!CSVTable.Record(fields: ["", ""], startLine: 1).isBlank)
    }

    @Test func lenientBoolAndNonEmpty() {
        #expect(CSVTable.bool("YES", default: false))
        #expect(!CSVTable.bool("0", default: true))
        #expect(CSVTable.bool(nil, default: true))
        #expect(CSVTable.bool("maybe", default: false) == false)
        #expect(CSVTable.nonEmpty("  x ") == "x")
        #expect(CSVTable.nonEmpty("  ") == nil)
        #expect(CSVTable.nonEmpty(nil) == nil)
    }
}
