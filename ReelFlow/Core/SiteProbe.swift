import Foundation
import CryptoKit

/// 猫源站点探测：抓取 `.js.md5`（支持 URL 内嵌 Basic Auth）→ 识别 md5 摘要 → 拉取脚本 → 校验 md5 → 判断类型
enum SiteProbe {

    struct Result {
        var ok: Bool
        var kind: String          // CatVod 脚本 / CatPaw 站点包 / 未知
        var message: String
        var md5: String?
        var script: String?
    }

    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 20
        cfg.timeoutIntervalForResource = 45
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

    /// 解析 URL 中的 user:pass 并转成 Basic Auth 头（避免把明文凭据直接塞给 URLSession 出错）
    static func request(for urlString: String) -> (url: URL?, headers: [String: String]) {
        guard var comps = URLComponents(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return (nil, [:])
        }
        var headers: [String: String] = [
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148",
            "Accept": "*/*"
        ]
        if let user = comps.user, let pass = comps.password {
            let token = Data("\(user):\(pass)".utf8).base64EncodedString()
            headers["Authorization"] = "Basic \(token)"
            comps.user = nil
            comps.password = nil
        }
        return (comps.url, headers)
    }

    private static func fetchText(_ urlString: String) async throws -> String {
        let (url, headers) = request(for: urlString)
        guard let url else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw NSError(domain: "SiteProbe", code: http.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"])
        }
        guard let text = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "SiteProbe", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "返回内容不是 UTF-8 文本"])
        }
        return text
    }

    static func md5Hex(_ s: String) -> String {
        Insecure.MD5.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private static func isMD5(_ s: String) -> Bool {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count == 32 else { return false }
        return t.allSatisfy { $0.isHexDigit }
    }

    /// 完整的站点脚本探测（网络 + 校验 + 类型判定；不做 JS 执行）
    static func probe(urlString: String) async -> Result {
        do {
            let first = try await fetchText(urlString)
            var script = first
            var expectedMD5: String?
            if isMD5(first) {
                expectedMD5 = first.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                var scriptURL = urlString
                if scriptURL.hasSuffix(".md5") { scriptURL = String(scriptURL.dropLast(4)) }
                else { scriptURL = scriptURL + ".js" }
                script = try await fetchText(scriptURL)
                let actual = md5Hex(script)
                if actual.lowercased() != (expectedMD5 ?? "") {
                    return Result(ok: false, kind: "未知",
                                  message: "MD5 校验不一致（期望 \(expectedMD5!.prefix(8))… 实际 \(actual.prefix(8))…）",
                                  md5: expectedMD5, script: script)
                }
            }
            let kind = detectKind(script)
            if kind == "CatPaw 站点包" {
                return Result(ok: false, kind: kind,
                              message: "CatPaw websiteBundle（\(script.utf8.count / 1024) KB）· 需要内置 Node 运行时，当前版本暂不执行",
                              md5: expectedMD5 ?? md5Hex(script), script: script)
            }
            if kind == "CatVod 脚本" {
                let engine = CatVodEngine()
                do {
                    try await engine.load(script: script, api: nil)
                    return Result(ok: true, kind: kind,
                                  message: "脚本已通过 JavaScriptCore 加载校验（\(script.utf8.count / 1024) KB）",
                                  md5: expectedMD5 ?? md5Hex(script), script: script)
                } catch {
                    return Result(ok: false, kind: kind, message: "脚本加载失败：\(error.localizedDescription)",
                                  md5: expectedMD5 ?? md5Hex(script), script: script)
                }
            }
            return Result(ok: false, kind: kind,
                          message: "无法识别的脚本格式（\(script.utf8.count / 1024) KB）",
                          md5: expectedMD5, script: script)
        } catch {
            return Result(ok: false, kind: "未知", message: "请求失败：\(error.localizedDescription)", md5: nil, script: nil)
        }
    }

    static func detectKind(_ script: String) -> String {
        let head = String(script.prefix(4000))
        if head.contains("websiteBundle") || script.contains("catServerFactory") || script.contains("__CATPAW") {
            return "CatPaw 站点包"
        }
        if script.contains("playerContent") || script.contains("function home(") || script.contains("homeVod") || script.contains("category(") {
            return "CatVod 脚本"
        }
        return "未知"
    }
}