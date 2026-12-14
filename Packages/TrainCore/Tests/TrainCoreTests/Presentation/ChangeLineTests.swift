import Testing
@testable import TrainCore

struct ChangeLineTests {
    /// A plain line defaults to a general change with no diff.
    @Test func plainLine() {
        let line = ChangeLine("Stops the plan")
        #expect(line.kind == .change)
        #expect(!line.isDiff)
        #expect(line.plainText == "Stops the plan")
    }

    /// A before/after line is a diff and reads as one sentence.
    @Test func diffLine() {
        let line = ChangeLine("Tempo run", kind: .edit, before: "6 mi", after: "4 mi")
        #expect(line.isDiff)
        #expect(line.plainText == "Tempo run: 6 mi → 4 mi")
    }

    /// A line with only one side isn't a diff.
    @Test func halfDiffIsNotDiff() {
        #expect(!ChangeLine("x", before: "a").isDiff)
        #expect(!ChangeLine("x", after: "b").isDiff)
    }

    /// Every kind has its own icon.
    @Test func symbolsAreDistinct() {
        let symbols = ChangeKind.allCases.map(\.symbolName)
        #expect(Set(symbols).count == symbols.count)
        #expect(ChangeKind.change.symbolName == "arrow.right.circle")
    }

    /// String summaries convert line for line, keeping order and kind.
    @Test func stringsConvert() {
        let lines = ["a", "b"].changeLines(kind: .remove)
        #expect(lines.map(\.text) == ["a", "b"])
        #expect(lines.allSatisfy { $0.kind == .remove })
    }

    /// A section keeps its header and lines.
    @Test func section() {
        let section = ChangeSection(header: "Tue", lines: [ChangeLine("x")])
        #expect(section.header == "Tue")
        #expect(section.lines.count == 1)
        #expect(ChangeSection(lines: []).header == nil)
    }
}
