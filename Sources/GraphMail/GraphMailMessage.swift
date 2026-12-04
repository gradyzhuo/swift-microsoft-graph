public struct GraphMailMessage: Sendable {
    public struct Recipient: Sendable {
        public let name: String?
        public let address: String

        public init(name: String? = nil, address: String) {
            self.name = name
            self.address = address
        }
    }

    /// A custom Internet message header (RFC 5322), sent as Graph's
    /// `internetMessageHeader`.
    ///
    /// Microsoft Graph only accepts custom headers on send, and their names
    /// must start with `X-` (for example `X-Notification-Id`); Graph rejects
    /// the request otherwise. This type does not validate the name itself.
    public struct Header: Sendable {
        public let name: String
        public let value: String

        public init(name: String, value: String) {
            self.name = name
            self.value = value
        }
    }

    public let subject: String
    public let htmlBody: String
    public let textBody: String?
    public let to: [Recipient]
    /// The Cc: recipients. Empty by default.
    public let cc: [Recipient]
    /// Custom Internet message headers. Names must start with `X-`
    /// (see ``Header``). Empty by default.
    public let headers: [Header]

    public init(
        subject: String,
        htmlBody: String,
        textBody: String? = nil,
        to: [Recipient],
        cc: [Recipient] = [],
        headers: [Header] = []
    ) {
        self.subject = subject
        self.htmlBody = htmlBody
        self.textBody = textBody
        self.to = to
        self.cc = cc
        self.headers = headers
    }
}
