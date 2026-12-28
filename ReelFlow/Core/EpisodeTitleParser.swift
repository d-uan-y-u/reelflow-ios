import Foundation

/// 乱标题 → 集号识别 + 排序 + 标题清洗（纯规则，不依赖 AI / 网络）。
///
/// 覆盖的常见命名（示例）：
/// - `云初令 第12集`、`云初令 第十二话`、`第十二期`
/// - `Yunchun& 39;s.Vengeance.2026.S01E01.2160p.IQ.WEB-DL.H265.DDP5.1 [1.68GB]`
/// - `EP12`、`E12`、`Ep.12`、`12.mp4`、`[12] 云初令`
/// - 连写/分隔怪名：`1、11、21、03`、`1零11零2103`、`010203`
/// - 区间：`第1-10集`、`01-10`（展开为 1…10）
///
/// 规则：先找强特征（SxxExx / 第x集 / EPx），再找独立数字；扫描前先把
/// 清晰度、年份、编码、音轨、体积等数字“抹掉”，避免把 2160 / 2026 / 265 / 5.1 当成集号。
enum EpisodeTitleParser {

    // MARK: - 结果模型

    struct Parsed: Equatable {
        var episode: Int?
        var season: Int?
        /// 原文件名本身就是区间（如 `第1-10集` / `01-10` / `全10集`）时给出范围
        var range: ClosedRange<Int>?
        /// 去掉集号、清晰度、编码、字幕组等噪声后的片名
        var cleanTitle: String
    }

    struct SortedFile: Identifiable {
        let id: String
        let raw: RawFile
        let parsed: Parsed
        let originalIndex: Int
        var episode: Int? { parsed.episode }
    }

    // MARK: - 对外入口

    /// 解析单个原始文件名 / 标题
    static func parse(_ raw: String) -> Parsed {
        let normalized = normalize(raw)
        let stem = stripExtension(normalized)

        // 1) SxxExx
        if let m = firstMatch(#"(?:^|[^a-z0-9])s(\d{1,2})[ ._-]?e(\d{1,4})(?![0-9])"#, in: stem) {
            let s = Int(m[1]), e = Int(m[2])
            if let e, e > 0 {
                return Parsed(episode: e, season: s, range: nil, cleanTitle: cleanTitle(stem))
            }
        }

        // 2) 第x集 / 第x话 / 第x期 / 第x回（支持中文数字与区间）
        if let m = firstMatch(#"第\s*([0-9一二三四五六七八九十百千零〇两]+)\s*(?:[-~–—至到]\s*([0-9一二三四五六七八九十百千零〇两]+)\s*)?[集话話期回]"#, in: stem) {
            let a = chineseNumber(m[1])
            let b = m.count > 2 ? chineseNumber(m[2]) : nil
            if let a, a > 0 {
                if let b, b > a { return Parsed(episode: a, season: nil, range: a...b, cleanTitle: cleanTitle(stem)) }
                return Parsed(episode: a, season: nil, range: nil, cleanTitle: cleanTitle(stem))
            }
        }

        // 3) EP / E / Episode 前缀
        if let m = firstMatch(#"(?:^|[^a-z0-9])(?:ep|episode|e)\s*[-_.]?\s*(\d{1,4})(?![0-9])"#, in: stem) {
            if let e = Int(m[1]), e > 0, !noiseNumbers.contains(e) {
                return Parsed(episode: e, season: nil, range: nil, cleanTitle: cleanTitle(stem))
            }
        }

        // 4) 区间但没写“集”字：`01-10`（要求出现在末尾或括号里）
        if let m = firstMatch(#"(?:^|[\s\[\(（【_])(\d{1,3})\s*[-~–—]\s*(\d{1,3})(?:[\s\]\)）】_]|$)"#, in: stem) {
            if let a = Int(m[1]), let b = Int(m[2]), a > 0, b > a, b <= 999, a <= 300, !noiseNumbers.contains(a) {
                return Parsed(episode: a, season: nil, range: a...b, cleanTitle: cleanTitle(stem))
            }
        }

        // 5) 独立数字（先抹掉所有“噪声数字”再找）
        let masked = maskNoiseNumbers(stem)
        let nums = allIntegerMatches(masked)
        let candidates = nums.filter { $0 >= 1 && $0 <= 999 && !noiseNumbers.contains($0) }
        if let e = pickEpisode(from: candidates) {
            return Parsed(episode: e, season: nil, range: nil, cleanTitle: cleanTitle(stem))
        }

        return Parsed(episode: nil, season: nil, range: nil, cleanTitle: cleanTitle(stem))
    }

    /// 批量识别并排序：有集号的按集号升序在前，没识别出来的保持原顺序排在最后
    static func sort(_ files: [RawFile]) -> [SortedFile] {
        var items: [SortedFile] = files.enumerated().map { idx, f in
            SortedFile(id: "\(idx)-\(f.url)", raw: f, parsed: parse(f.name), originalIndex: idx)
        }
        items.sort { a, b in
            switch (a.episode, b.episode) {
            case let (x?, y?):
                if x != y { return x < y }
                return a.originalIndex < b.originalIndex
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return a.originalIndex < b.originalIndex
            }
        }
        // 同集号去重（保留先到的）
        var seen = Set<Int>()
        return items.filter { item in
            guard let e = item.episode else { return true }
            return seen.insert(e).inserted
        }
    }

    /// 把连写的集号串拆成数组，如 `1零11零2103` → [1, 11, 21, 3]，`1、11、21、03` → [1, 11, 21, 3]
    static func parseSequence(_ text: String) -> [Int] {
        let s = normalize(text)
        // 先按常见分隔符（含中文“零/〇”作为分隔）切
        let separators = CharacterSet(charactersIn: "零〇、,，;；/|\\ \t\r\n-_~–—")
        let parts = s.components(separatedBy: separators).filter { !$0.isEmpty }
        if parts.count >= 2 {
            var out: [Int] = []
            for p in parts {
                for n in splitPackedDigits(p) where !out.contains(n) { out.append(n) }
            }
            if out.count >= 2 { return out }
        }
        // 整串都是数字（如 010203 / 1零11零2103 没有分隔符）
        let digitsOnly = s.filter { $0.isNumber }
        let digitOrZeroCount = s.filter { $0.isNumber || "零〇".contains($0) }.count
        if digitsOnly.count >= 2 && digitsOnly.count == digitOrZeroCount {
            let packed = splitPackedDigits(digitsOnly)
            if packed.count >= 2 { return packed }
        }
        return []
    }

    // MARK: - 规则细节

    /// 明确属于“非集号”的数字（清晰度 / 编码 / 帧率 / 声道等）
    private static let noiseNumbers: Set<Int> = [
        264, 265, 266, 480, 540, 576, 720, 1080, 1440, 2160, 4320,
        60, 59, 30, 29, 25, 24, 23, 50
    ]

    private static func pickEpisode(from candidates: [Int]) -> Int? {
        guard !candidates.isEmpty else { return nil }
        if candidates.count == 1 { return candidates[0] }
        // 多个候选：优先取最后一个 ≤ 99 的（集号通常 1~99，且更靠后）
        if let last = candidates.last(where: { $0 <= 99 }) { return last }
        return candidates.last
    }

    /// 把年份、清晰度、编码、音轨、体积等数字替换成空格，避免误识别
    private static func maskNoiseNumbers(_ s: String) -> String {
        var out = s
        let patterns = [
            #"(?:19|20)\d{2}"#,                              // 年份
            #"\d{3,4}\s*[pPiI]"#,                            // 1080p / 2160P
            #"[xX]\s*26[45]"#,                               // x264 / x265
            #"h\.?\s*26[45]"#,                               // H.264 / H265
            #"\b26[45]\b"#,                                  // 裸 264/265
            #"\d{1,2}\s*bit"#,                               // 10bit / 8bit
            #"\d{2,3}\s*fps"#,                               // 60fps
            #"\d+(?:\.\d+)?\s*(?:gb|mb|g\b|m\b)"#,           // 1.68GB
            #"\d+\.\d+"#,                                    // 5.1 / 2.0 声道
            #"(?:ddp|dd|ac3|aac|flac|dts)\s*\d?(?:\.\d)?"#,  // DDP5.1
            #"\d+\s*(?:帧|秒)"#,
            #"\b(?:4k|8k|2k|hdr|dv|sdr)\b"#,
            #"s\d{1,2}"#                                      // 季标记 S01 里的数字
        ]
        for p in patterns {
            out = replacing(p, in: out, with: " ")
        }
        return out
    }

    private static func allIntegerMatches(_ s: String) -> [Int] {
        guard let re = try? NSRegularExpression(pattern: #"\d{1,4}"#) else { return [] }
        let ns = s as NSString
        return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).compactMap { Int(ns.substring(with: $0.range)) }
    }

    /// 把没有分隔符的数字串切成集号：`010203` → [1,2,3]；`2103` → [21,3]
    private static func splitPackedDigits(_ token: String) -> [Int] {
        guard token.allSatisfy(\.isNumber) else { return [] }
        let n = token.count
        if n <= 2 { return [Int(token) ?? 0].filter { $0 > 0 } }
        if n <= 4 {
            // 两位一组，从右往左；长度为奇数时最左一组取 1 位
            var parts: [String] = []
            var idx = token.startIndex
            if n % 2 == 1 {
                parts.append(String(token[idx]))
                idx = token.index(after: idx)
            }
            while idx < token.endIndex {
                let next = token.index(idx, offsetBy: 2)
                parts.append(String(token[idx..<next]))
                idx = next
            }
            return parts.compactMap { Int($0) }.filter { $0 >= 1 && $0 <= 99 }
        }
        // 更长：每两位一组
        var out: [Int] = []
        var idx = token.startIndex
        while idx < token.endIndex {
            let next = token.index(idx, offsetBy: 2, limitedBy: token.endIndex) ?? token.endIndex
            if let v = Int(token[idx..<next]), v >= 1, v <= 99 { out.append(v) }
            idx = next
        }
        return out
    }

    // MARK: - 标题清洗

    static func cleanTitle(_ raw: String) -> String {
        var s = normalize(raw)
        s = stripExtension(s)
        let drop = [
            #"(?:^|[^a-z0-9])s\d{1,2}[ ._-]?e\d{1,4}(?![0-9])"#,
            #"第\s*[0-9一二三四五六七八九十百千零〇两]+\s*(?:[-~–—至到]\s*[0-9一二三四五六七八九十百千零〇两]+\s*)?[集话話期回]"#,
            #"(?:^|[^a-z0-9])(?:ep|episode|e)\s*[-_.]?\s*\d{1,4}(?![0-9])"#,
            #"\[[^\]]{1,30}\]"#,
            #"【[^】]{1,30}】"#,
            #"（[^）]{1,30}）"#,
            #"\([^\)]{1,30}\)"#,
            #"(?i)\b(?:2160p|1080p|720p|480p|4k|8k|2k|hdr|hdr10|vivid|dv|sdr|10bit|60fps|hevc|avc|x264|x265|h\.?264|h\.?265|web-dl|webrip|web|bluray|bdrip|remux|ddp\d?(?:\.\d)?|dd\d?(?:\.\d)?|aac|ac3|dts|hq|iq|高码|高清|蓝光|中字|双语|中英双字|内封|外挂|全集|更完)\b"#,
            #"(?:19|20)\d{2}"#,
            #"\d+(?:\.\d+)?\s*(?:GB|MB|G|M)\b"#,
            #"(?i)ddp\d+(?:\.\d+)?"#,
            #"(?i)h\.?26[45]"#,
            #"(?i)x26[45]"#,
            #"\b\d{3,4}\b"#
        ]
        for p in drop { s = replacing(p, in: s, with: " ") }
        // 统一分隔符为空格
        s = s.replacingOccurrences(of: #"[._]+"#, with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: #"[\-–—]+\s*$"#, with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: #"[&'`]+s\b"#, with: "s", options: .regularExpression)
        s = s.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
        return s.trimmingCharacters(in: CharacterSet(charactersIn: " ._-—·、，,"))
    }

    // MARK: - 工具

    private static func normalize(_ s: String) -> String {
        var out = ""
        for ch in s {
            if let v = ch.unicodeScalars.first?.value {
                if v >= 0xFF10 && v <= 0xFF19 { out.append(Character(UnicodeScalar(v - 0xFF10 + 0x30)!)); continue } // ０-９
                if v >= 0xFF21 && v <= 0xFF3A { out.append(Character(UnicodeScalar(v - 0xFF21 + 0x41)!)); continue } // Ａ-Ｚ
                if v >= 0xFF41 && v <= 0xFF5A { out.append(Character(UnicodeScalar(v - 0xFF41 + 0x61)!)); continue } // ａ-ｚ
            }
            out.append(ch)
        }
        return out
    }

    private static func stripExtension(_ s: String) -> String {
        let exts = ["mp4", "mkv", "avi", "mov", "m4v", "ts", "flv", "wmv", "rmvb", "mp3", "m3u8"]
        let lower = s.lowercased()
        for ext in exts where lower.hasSuffix("." + ext) {
            return String(s.dropLast(ext.count + 1))
        }
        return s
    }

    private static func chineseNumber(_ s: String) -> Int? {
        if let v = Int(s) { return v }
        let map: [Character: Int] = ["零": 0, "〇": 0, "一": 1, "二": 2, "两": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9]
        let unit: [Character: Int] = ["十": 10, "百": 100, "千": 1000]
        var total = 0
        var current = 0
        var hasDigit = false
        for ch in s {
            if let d = map[ch] {
                current = d
                hasDigit = true
            } else if let u = unit[ch] {
                if !hasDigit { current = 1 }
                total += current * u
                current = 0
                hasDigit = false
            } else {
                return nil
            }
        }
        if hasDigit { total += current }
        return total > 0 ? total : nil
    }

    private static func firstMatch(_ pattern: String, in s: String) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, options: [], range: NSRange(location: 0, length: ns.length)) else { return nil }
        var out: [String] = []
        for i in 0..<m.numberOfRanges {
            let r = m.range(at: i)
            out.append(r.location == NSNotFound ? "" : ns.substring(with: r))
        }
        return out
    }

    private static func replacing(_ pattern: String, in s: String, with repl: String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return s }
        let range = NSRange(location: 0, length: (s as NSString).length)
        return re.stringByReplacingMatches(in: s, options: [], range: range, withTemplate: repl)
    }
}