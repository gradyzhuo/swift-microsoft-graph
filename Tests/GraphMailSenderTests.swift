import Foundation
import HTTPTypes
import OpenAPIRuntime
import Testing
@testable import GraphMail

/// Captures the sendMail request instead of calling Microsoft Graph.
/// No token or credential is involved: the sender is built without the
/// bearer middleware.
private actor CapturingTransport: ClientTransport {
    private(set) var request: HTTPRequest?
    private(set) var body: Data?

    nonisolated func send(
        _ request: HTTPRequest,
        body: HTTPBody?,
        baseURL: URL,
        operationID: String
    ) async throws -> (HTTPResponse, HTTPBody?) {
        var data: Data?
        if let body {
            data = try await Data(collecting: body, upTo: 1 << 20)
        }
        await record(request, data)
        // Graph answers sendMail with 202 Accepted.
        return (HTTPResponse(status: .accepted), nil)
    }

    private func record(_ request: HTTPRequest, _ body: Data?) {
        self.request = request
        self.body = body
    }
}

@Suite struct GraphMailSenderTests {
    private func sendAndCapture(
        _ message: GraphMailMessage,
        saveToSentItems: Bool? = nil
    ) async throws -> (request: HTTPRequest, json: [String: Any]) {
        let transport = CapturingTransport()
        let sender = GraphMailSender(transport: transport, middlewares: [], senderEmail: "noreply@example.com")
        if let saveToSentItems {
            try await sender.send(message, saveToSentItems: saveToSentItems)
        } else {
            try await sender.send(message)
        }
        let request = try #require(await transport.request)
        let body = try #require(await transport.body)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        return (request, json)
    }

    private func message(_ json: [String: Any]) throws -> [String: Any] {
        try #require(json["Message"] as? [String: Any])
    }

    @Test func defaultsKeepPreviousPayload() async throws {
        let (request, json) = try await sendAndCapture(
            GraphMailMessage(
                subject: "Hello",
                htmlBody: "<p>Hi</p>",
                to: [.init(name: "Alice", address: "alice@example.com")]
            )
        )

        #expect(request.method == .post)
        #expect(request.path == "/v1.0/users/noreply%40example.com/sendMail")
        #expect(json["SaveToSentItems"] as? Bool == true)

        let msg = try message(json)
        #expect(msg["subject"] as? String == "Hello")
        let to = try #require(msg["toRecipients"] as? [[String: Any]])
        let toAddress = try #require(to.first?["emailAddress"] as? [String: Any])
        #expect(toAddress["address"] as? String == "alice@example.com")
        #expect(toAddress["name"] as? String == "Alice")
        // Empty cc / headers are omitted entirely.
        #expect(msg["ccRecipients"] == nil)
        #expect(msg["internetMessageHeaders"] == nil)
    }

    @Test func ccRecipientsAreSent() async throws {
        let (_, json) = try await sendAndCapture(
            GraphMailMessage(
                subject: "Hello",
                htmlBody: "<p>Hi</p>",
                to: [.init(address: "alice@example.com")],
                cc: [
                    .init(name: "Bob", address: "bob@example.com"),
                    .init(address: "carol@example.com"),
                ]
            )
        )

        let cc = try #require(try message(json)["ccRecipients"] as? [[String: Any]])
        #expect(cc.count == 2)
        let first = try #require(cc[0]["emailAddress"] as? [String: Any])
        #expect(first["address"] as? String == "bob@example.com")
        #expect(first["name"] as? String == "Bob")
        let second = try #require(cc[1]["emailAddress"] as? [String: Any])
        #expect(second["address"] as? String == "carol@example.com")
        #expect(second["name"] == nil)
    }

    @Test func internetMessageHeadersAreSent() async throws {
        let (_, json) = try await sendAndCapture(
            GraphMailMessage(
                subject: "Hello",
                htmlBody: "<p>Hi</p>",
                to: [.init(address: "alice@example.com")],
                headers: [.init(name: "X-Notification-Id", value: "abc-123")]
            )
        )

        let headers = try #require(try message(json)["internetMessageHeaders"] as? [[String: Any]])
        #expect(headers.count == 1)
        #expect(headers.first?["name"] as? String == "X-Notification-Id")
        #expect(headers.first?["value"] as? String == "abc-123")
    }

    @Test func saveToSentItemsCanBeDisabled() async throws {
        let (_, json) = try await sendAndCapture(
            GraphMailMessage(
                subject: "Hello",
                htmlBody: "<p>Hi</p>",
                to: [.init(address: "alice@example.com")]
            ),
            saveToSentItems: false
        )

        #expect(json["SaveToSentItems"] as? Bool == false)
    }
}
