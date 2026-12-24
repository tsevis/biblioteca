import Foundation
import Testing

@Suite("ProcessRunner")
struct ProcessRunnerTests {
    @Test("A tool whose task was stopped before it launched never runs")
    func cancelledBeforeLaunch() async {
        let clock = ContinuousClock()
        let start = clock.now
        let task = Task { try await ProcessRunner.run(URL(fileURLWithPath: "/bin/sleep"), arguments: ["6"]) }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(clock.now - start < .seconds(4))
    }

    @Test("The last line counts even when the tool does not end it with a newline")
    func keepsUnterminatedLastLine() async throws {
        let lines = try await ProcessRunner.lines(of: URL(fileURLWithPath: "/usr/bin/printf"), arguments: ["α\\nβ"])
        #expect(lines == ["α", "β"])
    }
}
