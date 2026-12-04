import Foundation
import GraphAuth
import GraphClient
import OpenAPIAsyncHTTPClient
import OpenAPIRuntime

public struct GraphMailSender: Sendable {
    private let apiClient: Client
    private let senderEmail: String

    public init(client: GraphClient, senderEmail: String) {
        self.init(
            transport: AsyncHTTPClientTransport(),
            middlewares: [client.makeBearerMiddleware()],
            senderEmail: senderEmail
        )
    }

    /// Test seam: lets unit tests capture the outgoing request with a fake
    /// transport instead of calling Graph.
    init(transport: any ClientTransport, middlewares: [any ClientMiddleware], senderEmail: String) {
        self.apiClient = Client(
            serverURL: URL(string: "https://graph.microsoft.com")!,
            transport: transport,
            middlewares: middlewares
        )
        self.senderEmail = senderEmail
    }

    /// Sends `message` from `senderEmail` via Graph `sendMail`.
    ///
    /// - Parameters:
    ///   - message: The message to send.
    ///   - saveToSentItems: Whether Graph keeps a copy in the sender's Sent
    ///     Items folder. Defaults to `true`.
    public func send(_ message: GraphMailMessage, saveToSentItems: Bool = true) async throws {
        // Empty cc / headers are omitted from the JSON body (nil), so a message
        // without them produces the same payload as before.
        let payload = Operations.users_period_user_period_sendMail.Input.Body.jsonPayload(
            Message: .init(
                subject: message.subject,
                body: .init(content: message.htmlBody, contentType: .html),
                toRecipients: message.to.map {
                    .init(emailAddress: .init(address: $0.address, name: $0.name))
                },
                ccRecipients: message.cc.isEmpty ? nil : message.cc.map {
                    .init(emailAddress: .init(address: $0.address, name: $0.name))
                },
                internetMessageHeaders: message.headers.isEmpty ? nil : message.headers.map {
                    .init(name: $0.name, value: $0.value)
                }
            ),
            SaveToSentItems: saveToSentItems
        )
        let response = try await apiClient.users_period_user_period_sendMail(
            path: .init(user_hyphen_id: senderEmail),
            body: .json(payload)
        )
        switch response {
        case .undocumented(let statusCode, _) where (200..<300).contains(statusCode):
            // Graph sendMail returns 202 Accepted on success (per Microsoft's
            // documentation), but the bundled OpenAPI spec only declares 204,
            // so 202 surfaces as .undocumented. Treat any 2xx as success —
            // otherwise every real successful send is misreported as a failure
            // and callers retry with duplicate mail.
            return
        case .noContent:
            return
        case .clientError(let statusCode, _), .serverError(let statusCode, _),
             .undocumented(let statusCode, _):
            throw GraphError.requestFailed(statusCode: statusCode, body: "")
        }
    }
}
