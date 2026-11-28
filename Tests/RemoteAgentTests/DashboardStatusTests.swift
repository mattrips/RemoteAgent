import Foundation
import Testing
import HarnessCore
@testable import RemoteAgentService

struct DashboardStatusTests {
    @Test func metadataProbeDoesNotStartWorkerOrCreateSessions() async {
        let worker = WorkerBridge(), id = UUID()
        let result = await worker.dashboardStatus(requestID:id)
        #expect(result.requestID == id && result.kind == "serviceStatus" && result.terminal)
        #expect(result.text == "Unavailable" && result.sessionCount == 0)
        #expect(await worker.requestStartedAt == nil)
        #expect(await worker.configuration == nil)
    }
    @Test func authenticatedHTTPMetadataWorksWithoutAnyLoadedModel() async throws {
        let worker = WorkerBridge(), key = String(repeating:"x",count:44)
        let server = HTTPServer(worker:worker,secret:key,journalDirectory:FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        var port = Int.random(in:50000...55000)
        for _ in 0..<20 { do { try await server.start(port:port); break } catch { port += 1 } }
        do {
            let request = RemoteAgentRequest("service.status")
            var http = URLRequest(url:URL(string:"http://127.0.0.1:\(port)/v1/rpc")!)
            http.httpMethod = "POST"; http.httpBody = try JSONEncoder().encode(request)
            http.setValue("Bearer " + key,forHTTPHeaderField:"Authorization");http.setValue("application/json",forHTTPHeaderField:"Content-Type");http.timeoutInterval = 3
            let (data,response) = try await URLSession.shared.data(for:http)
            #expect((response as? HTTPURLResponse)?.statusCode == 200)
            let lines = data.split(separator:10)
            let event = try JSONDecoder().decode(RemoteAgentEvent.self,from:Data(try #require(lines.last)))
            #expect(event.kind == "serviceStatus" && event.terminal && event.requestID == request.id)
            #expect(await worker.sessionCount == 0)
            #expect(await worker.requestStartedAt == nil)
            await server.stop()
        } catch { await server.stop();throw error }
    }
}
