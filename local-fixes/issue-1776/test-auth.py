#!/usr/bin/env python3
"""Exercise the patched transport with synthetic HTTP responses and no Apple login."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
source = (root / "Dependencies/AltSign/AltSign/Sources/ALTAppleAPI+Authentication.swift").read_text()
transport = source[source.index("private let ALTMaximumGSARetries"):source.index("    func makeTwoFactorCodeRequest(")]
assert transport.count("URLSession(configuration: .ephemeral)") == 1
transport = transport.replace("URLSession(configuration: .ephemeral)", "URLSession(configuration: testConfiguration())") + "\n}\n"

support = r'''
import Foundation

final class ALTAppleAPI {}
struct ALTAnisetteData { let deviceDescription = "Synthetic test client" }
let ALTUnderlyingAppleAPIErrorDomain = "SyntheticAppleError"
struct ALTAppleAPIError: Error {
    enum Code { case incorrectCredentials, invalidAnisetteData, unknown }
    let code: Code
    init(_ code: Code) { self.code = code }
    static func unknown() -> Error { ALTAppleAPIError(.unknown) }
}

final class HTTPStub: URLProtocol {
    static var statuses = [Int]()
    static var responseBody: Data?
    static var requests = [URLRequest]()
    static var sessions = 0
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.requests.append(request)
        let status = Self.statuses.removeFirst()
        let success = try! PropertyListSerialization.data(fromPropertyList:
            ["Response": ["Status": ["ec": 0], "ok": true]], format: .xml, options: 0)
        let data = Self.responseBody ?? (status == 200 ? success : Data("<html>Unavailable</html>".utf8))
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": status == 200 ? "text/x-xml-plist" : "text/html"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

func testConfiguration() -> URLSessionConfiguration {
    HTTPStub.sessions += 1
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [HTTPStub.self]
    return config
}

func run(_ name: String, statuses: [Int], body: Data? = nil, expectedRequests: Int,
         succeeds: Bool, expectedHTTP: Int? = nil) {
    HTTPStub.statuses = statuses
    HTTPStub.responseBody = body
    HTTPStub.requests = []
    HTTPStub.sessions = 0
    let semaphore = DispatchSemaphore(value: 0)
    var result: Result<[String: Any], Error>?
    ALTAppleAPI().sendAuthenticationRequest(parameters: ["o": "synthetic"], anisetteData: ALTAnisetteData()) {
        result = $0
        semaphore.signal()
    }
    precondition(semaphore.wait(timeout: .now() + 25) == .success, "Timed out: \(name)")
    precondition(HTTPStub.requests.count == expectedRequests, "Wrong retry count: \(name)")
    precondition(HTTPStub.sessions == expectedRequests, "Session reused: \(name)")
    for request in HTTPStub.requests {
        precondition(request.httpMethod == "POST")
        precondition(request.value(forHTTPHeaderField: "User-Agent") ==
            "AuthKit/1 (Macintosh; OS X 26.5.2) (com.apple.dt.Xcode/26.0)")
    }
    switch result! {
    case .success(let value):
        precondition(succeeds && value["ok"] as? Bool == true, "Unexpected success: \(name)")
    case .failure(let error):
        precondition(!succeeds, "Unexpected error: \(name): \(error)")
        if let status = expectedHTTP {
            let error = error as NSError
            precondition(error.domain == NSURLErrorDomain && error.code == NSURLErrorBadServerResponse)
            precondition((error.userInfo[NSDebugDescriptionErrorKey] as? String)?.contains("HTTP \(status)") == true)
        }
    }
    print("PASS: \(name)")
}
'''

tests = r'''
run("valid plist", statuses: [200], expectedRequests: 1, succeeds: true)
run("503 then 502 then success", statuses: [503, 502, 200], expectedRequests: 3, succeeds: true)
run("five-attempt limit", statuses: [503, 503, 503, 503, 503], expectedRequests: 5, succeeds: false, expectedHTTP: 503)
run("HTML in 200 response", statuses: [200], body: Data("<html>Unexpected</html>".utf8), expectedRequests: 1, succeeds: false, expectedHTTP: 200)
run("401 is not retried", statuses: [401], expectedRequests: 1, succeeds: false, expectedHTTP: 401)
let array = try! PropertyListSerialization.data(fromPropertyList: ["wrong shape"], format: .binary, options: 0)
run("non-dictionary plist", statuses: [200], body: array, expectedRequests: 1, succeeds: false, expectedHTTP: 200)
let rejected = try! PropertyListSerialization.data(fromPropertyList: ["Response": ["Status": ["ec": -20101]]], format: .xml, options: 0)
run("incorrect credentials are not retried", statuses: [200], body: rejected, expectedRequests: 1, succeeds: false)
let timeout = URLError(.timedOut)
do {
    _ = try ALTAppleAPI().propertyListResponse(data: nil, response: nil, error: timeout)
    preconditionFailure("Transport error was lost")
} catch { precondition((error as NSError).code == NSURLErrorTimedOut) }
print("PASS: preserves transport errors")
'''

with tempfile.TemporaryDirectory(prefix="altstore-auth-tests-") as directory:
    directory = Path(directory)
    swift = directory / "main.swift"
    swift.write_text(support + transport + tests)
    binary = directory / "auth-tests"
    subprocess.run(["xcrun", "swiftc", "-swift-version", "5", "-module-cache-path", "/tmp/altstore-auth-module-cache", str(swift), "-o", str(binary)], check=True)
    subprocess.run([str(binary)], check=True)
