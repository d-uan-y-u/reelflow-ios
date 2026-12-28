import Foundation
import JavaScriptCore
import CryptoKit

/// 猫源运行时：用 JavaScriptCore 直接跑 `.js.md5` 猫源脚本。
/// 暴露给 JS 的兼容层在 `Resources/catvod_shim.js`：
/// `request / req / fetch / md5 / md5X / base64Encode / base64Decode / joinUrl / pd / pdfh / pdfa / pdfna / pdfl`
final class CatVodEngine {

    enum EngineError: LocalizedError {
        case notLoaded
        case initFailed(String)
        case invalidResult

        var errorDescription: String? {
            switch self {
            case .notLoaded: return "猫源脚本尚未加载"
            case .initFailed(let s): return "猫源脚本执行失败：\(s)"
            case .invalidResult: return "猫源脚本返回结构异常"
            }
        }
    }

    private let queue = DispatchQueue(label: "com.qinghe.reelflow.catvod", qos: .userInitiated)
    private var context: JSContext?
    private var bridge: Bridge?

    // MARK: - 加载

    /// 在后台队列加载脚本并执行 init(api)
    func load(script: String, api: String? = nil) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            queue.async {
                do {
                    try self.loadSync(script: script, api: api)
                    cont.resume()
                } catch {
                    cont.resume(throwing: error)
                }
            }
        }
    }

    private func loadSync(script: String, api: String?) throws {
        guard let ctx = JSContext() else { throw EngineError.initFailed("JSContext 创建失败") }
        ctx.exceptionHandler = { _, ex in
            NSLog("[CatVod] JS exception: %@", ex?.toString() ?? "")
        }
        let b = Bridge(api: api ?? "")
        ctx.setObject(b, forKeyedSubscript: "__bridge" as NSString)
        b.js = ctx

        if let shimURL = Bundle.main.url(forResource: "catvod_shim", withExtension: "js"),
           let shim = try? String(contentsOf: shimURL, encoding: .utf8) {
            ctx.evaluateScript(shim)
        }
        if let api, !api.isEmpty {
            ctx.setObject(api, forKeyedSubscript: "__api" as NSString)
        }
        ctx.evaluateScript(script)

        if let initFn = ctx.objectForKeyedSubscript("init"), !initFn.isUndefined, !initFn.isNull {
            _ = initFn.call(withArguments: [api ?? ""])
        }
        if ctx.exception != nil {
            let msg = ctx.exception?.toString() ?? "unknown"
            ctx.exception = nil
            throw EngineError.initFailed(msg)
        }
        self.context = ctx
        self.bridge = b
    }

    // MARK: - 调用猫源约定函数

    func home() async throws -> [[String: Any]] {
        let v = try call("home", args: [])
        if let arr = v.toArray() as? [[String: Any]] { return arr }
        if let dict = v.toDictionary() {
            if let arr = dict["class"] as? [[String: Any]] { return arr }
            if let arr = dict["list"] as? [[String: Any]] { return arr }
        }
        return []
    }

    func category(tid: String, page: Int = 1, filter: Bool = false) async throws -> [[String: Any]] {
        let v = try call("category", args: [tid, page, filter])
        if let arr = v.toArray() as? [[String: Any]] { return arr }
        if let dict = v.toDictionary() {
            if let list = dict["list"] as? [[String: Any]] { return list }
            if let classList = dict["class"] as? [[String: Any]] { return classList }
        }
        return []
    }

    func detail(id: String) async throws -> [String: Any] {
        let v = try call("detail", args: [id])
        if let arr = v.toArray() as? [[String: Any]], let first = arr.first { return first }
        if let dict = v.toDictionary() { return stringKeyed(dict) }
        throw EngineError.invalidResult
    }

    func player(flag: String, id: String) async throws -> [String: Any] {
        let v = try call("playerContent", args: [flag, id])
        return stringKeyed(v.toDictionary())
    }

    private func stringKeyed(_ d: [AnyHashable: Any]) -> [String: Any] {
        var out: [String: Any] = [:]
        for (k, v) in d { out[String(describing: k)] = v }
        return out
    }

    private func call(_ name: String, args: [Any]) throws -> JSValue {
        guard let ctx = context else { throw EngineError.notLoaded }
        return try queue.sync {
            guard let fn = ctx.objectForKeyedSubscript(name) else { throw EngineError.notLoaded }
            guard let v = fn.call(withArguments: args), ctx.exception == nil else {
                let msg = ctx.exception?.toString() ?? "\(name) 执行失败"
                ctx.exception = nil
                throw EngineError.initFailed(msg)
            }
            return v
        }
    }

    // MARK: - 猫源返回解析

    /// 解析 `vod_play_from = "夸克$$$UC"` 与 `vod_play_url = "第01集$url#第02集$url$$$..."` 或 JSON 播放列表 → 详情页「上排选源」
    static func parsePlaySources(from: String, url: String) -> [PlaySource] {
        let froms = from.components(separatedBy: "$$$").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let groups = url.components(separatedBy: "$$$")
        var out: [PlaySource] = []
        for (i, name) in froms.enumerated() {
            let group = i < groups.count ? groups[i] : ""
            let rawFiles = parsePlayList(group)
            guard !rawFiles.isEmpty else { continue }
            let siteKey = guessSiteKey(from: name)
            out.append(PlaySource(id: "\(i)-\(name)",
                                   name: "「盘」\(name)",
                                   siteKey: siteKey,
                                   variants: [PlayVariant(id: "\(i)-default", label: name, quality: nil, files: rawFiles)]))
        }
        return out
    }

    static func parsePlayList(_ s: String) -> [RawFile] {
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        // 1) JSON 列表：[{"name":"第01集","url":"..."}]
        if trimmed.hasPrefix("["), let data = trimmed.data(using: .utf8),
           let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            return arr.compactMap { item in
                let u = (item["url"] as? String) ?? ""
                guard !u.isEmpty else { return nil }
                return RawFile(name: (item["name"] as? String) ?? u, url: u, size: item["size"] as? String)
            }
        }
        // 2) catvod 文本：第01集$http...#第02集$http...
        return trimmed.components(separatedBy: "#").compactMap { line in
            let parts = line.components(separatedBy: "$")
            guard parts.count >= 2 else {
                if line.hasPrefix("http") { return RawFile(name: line, url: line, size: nil) }
                return nil
            }
            let name = parts[0].trimmingCharacters(in: .whitespaces)
            let url = parts[1].trimmingCharacters(in: .whitespaces)
            guard !url.isEmpty else { return nil }
            let size = parts.count > 2 ? parts[2] : nil
            return RawFile(name: name, url: url, size: size)
        }
    }

    static func guessSiteKey(from name: String) -> String {
        let n = name.lowercased()
        if n.contains("夸克") || n.contains("quark") { return "夸克" }
        if n.contains("uc") { return "UC" }
        if n.contains("百度") || n.contains("baidu") { return "百度" }
        if n.contains("阿里") || n.contains("alist") || n.contains("ali") { return "阿里" }
        if n.contains("玩偶") { return "玩偶" }
        if n.contains("木偶") { return "木偶" }
        if n.contains("多多") { return "多多" }
        if n.contains("欧歌") { return "欧歌" }
        return name
    }

    // MARK: - JS ↔ Swift 桥

    @objc protocol BridgeExport: JSExport {
        func __nativeRequest(_ url: String, _ optionsJson: String) -> String
        func md5X(_ s: String) -> String
        func base64Encode(_ s: String) -> String
        func log(_ s: String) -> String
    }

    final class Bridge: NSObject, BridgeExport {
        weak var js: JSContext?
        var api: String

        init(api: String) { self.api = api; super.init() }

        /// 同步请求（catvod 脚本约定 request 返回字符串）；JS 在后台队列执行，不会阻塞主线程
        func __nativeRequest(_ url: String, _ optionsJson: String) -> String {
            guard let u = URL(string: url) else { return "" }
            var opts: [String: Any] = [:]
            if let d = optionsJson.data(using: .utf8),
               let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] { opts = o }

            var req = URLRequest(url: u, timeoutInterval: 15)
            if let m = opts["method"] as? String, !m.isEmpty {
                req.httpMethod = m.uppercased() == "GET" ? "GET" : m.uppercased()
            }
            if let headers = opts["headers"] as? [String: String] {
                for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
            } else if let headers = opts["headers"] as? [String: Any] {
                for (k, v) in headers { req.setValue("\(v)", forHTTPHeaderField: k) }
            }
            if let body = opts["body"] as? String {
                req.httpBody = body.data(using: .utf8)
            } else if let data = opts["data"], JSONSerialization.isValidJSONObject(data),
                      let d = try? JSONSerialization.data(withJSONObject: data) {
                req.httpBody = d
            }

            let sem = DispatchSemaphore(value: 0)
            var result = ""
            let task = URLSession.shared.dataTask(with: req) { data, _, _ in
                if let data, !data.isEmpty { result = String(data: data, encoding: .utf8) ?? "" }
                sem.signal()
            }
            task.resume()
            _ = sem.wait(timeout: .now() + 16)
            return result
        }

        func md5X(_ s: String) -> String {
            Insecure.MD5.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
        }

        func base64Encode(_ s: String) -> String {
            Data(s.utf8).base64EncodedString()
        }

        func log(_ s: String) -> String {
            NSLog("[CatVod] %@", s)
            return ""
        }
    }
}